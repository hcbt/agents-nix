{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.agents;
  agentsLib = import ../../lib { inherit lib; };

  bundled = agentsLib.bundle {
    inherit pkgs;
    inherit (cfg) skills;
  };

  inheritSkills = agentCfg: agentCfg.enable && agentCfg.enableSkillsIntegration && cfg.skills != { };

  inheritInstructions =
    agentCfg: agentCfg.enable && agentCfg.enableContextIntegration && cfg.instructions != null;

  claudeCfg = config.programs.claude-code;
  claudeUsesPlugins = claudeCfg ? plugins;
  claudePlugins = agentsLib.claudePlugins cfg.skills;
  claudeMarketplaces = agentsLib.claudeMarketplaces cfg.skills;
  claudeBundled = agentsLib.bundle {
    inherit pkgs;
    skills = if claudeUsesPlugins then agentsLib.claudeSkillsWithoutPlugins cfg.skills else cfg.skills;
  };

  codexCfg = config.programs.codex;
  codexUsesToml =
    codexCfg.package == null || lib.versionAtLeast (lib.getVersion codexCfg.package) "0.2.0";
  codexUsesXdg = config.home.preferXdgDirectories && codexUsesToml;
  codexXdgConfigHome = lib.removePrefix config.home.homeDirectory config.xdg.configHome;
  codexConfigDir = if codexUsesXdg then "${codexXdgConfigHome}/codex" else ".codex";
  codexConfigFile = "${codexConfigDir}/config.toml";
  codexConfigSource = lib.attrByPath [ codexConfigFile "source" ] null config.home.file;
  codexGeneratesSettings =
    (codexCfg.settings != null && codexCfg.settings != { })
    || (
      codexCfg.enableMcpIntegration && config.programs.mcp.enable && config.programs.mcp.servers != { }
    )
    || (codexCfg.plugins or [ ]) != [ ]
    || (codexCfg.marketplaces or { }) != { };
  codexMutableSettingsEnabled =
    codexCfg.enable && codexCfg.mutableUserSettings && codexUsesToml && codexGeneratesSettings;
  codexMutableSettings = codexMutableSettingsEnabled && codexConfigSource != null;
  codexConfigPath = "${config.home.homeDirectory}/${codexConfigFile}";
  codexStateDir = "${config.xdg.stateHome}/agents-nix/codex";
  codexOwnershipSnapshot = "${codexStateDir}/managed-settings.toml";
  codexPendingSnapshot = "${codexStateDir}/pending-managed-settings.toml";
  codexRecoveryCopy = "${codexStateDir}/config.toml.previous";
  codexReplaceMcpOnAdoption = codexCfg.enableMcpIntegration && config.programs.mcp.enable;

  codexMutableSettingsCommand = pkgs.writeShellApplication {
    name = "agents-nix-codex-mutable-settings";
    excludeShellChecks = [ "SC2016" ];
    runtimeInputs = [
      pkgs.coreutils
      pkgs.yq-go
    ];
    text = ''
      set -euo pipefail
      umask 077

      action="$1"
      target="$2"
      static_settings="$3"
      ownership_snapshot="$4"
      pending_snapshot="$5"
      recovery_copy="$6"
      replace_mcp_on_adoption="$7"
      state_dir="''${ownership_snapshot%/*}"

      mkdir -p "$state_dir"
      chmod 0700 "$state_dir"

      if [[ "$action" == capture ]]; then
        rm -f "$pending_snapshot"
        if [[ -L "$target" ]]; then
          link_target="$(readlink "$target")"
          if [[ "$link_target" == /nix/store/* ]]; then
            cp -L "$target" "$pending_snapshot"
            chmod 0600 "$pending_snapshot"
          fi
        fi
        exit 0
      fi

      if [[ "$action" != merge ]]; then
        echo "unknown action: $action" >&2
        exit 2
      fi

      if ! yq -p toml -o json '.' "$static_settings" >/dev/null; then
        echo "generated Codex settings are not valid TOML: $static_settings" >&2
        exit 1
      fi

      install_snapshot() {
        snapshot_tmp="$(mktemp "$state_dir/.managed-settings.XXXXXX")"
        cp "$static_settings" "$snapshot_tmp"
        chmod 0600 "$snapshot_tmp"
        mv -f "$snapshot_tmp" "$ownership_snapshot"
        rm -f "$pending_snapshot"
      }

      target_dir="''${target%/*}"
      mkdir -p "$target_dir"

      for attempt in 1 2 3; do
        work_dir="$(mktemp -d "$state_dir/merge.XXXXXX")"
        input="$work_dir/input.toml"
        old_managed="$work_dir/old-managed.toml"
        candidate="$work_dir/candidate.toml"
        input_existed=false

        if [[ -e "$target" || -L "$target" ]]; then
          cp -L "$target" "$input"
          input_existed=true
        else
          printf '\n' > "$input"
        fi

        if ! yq -p toml -o json '.' "$input" >/dev/null; then
          echo "existing Codex settings are not valid TOML: $target" >&2
          rm -rf "$work_dir"
          exit 1
        fi

        if [[ -f "$pending_snapshot" ]]; then
          cp "$pending_snapshot" "$old_managed"
        elif [[ -f "$ownership_snapshot" ]]; then
          cp "$ownership_snapshot" "$old_managed"
        elif [[ "$replace_mcp_on_adoption" == true ]]; then
          yq -p toml -o toml '(.mcp_servers // {}) as $mcp | {"mcp_servers": $mcp}' \
            "$input" > "$old_managed"
        else
          printf '\n' > "$old_managed"
        fi

        if ! yq ea -p toml -o toml \
          'select(fi == 0) as $dynamic |
           select(fi == 1) as $old |
           select(fi == 2) as $new |
           ($old | [.. |
             select(((tag != "!!map") or (length == 0)) and ((path | length) > 0)) |
             path]) as $managed |
           (($dynamic | delpaths($managed)) * $new)' \
          "$input" "$old_managed" "$static_settings" > "$candidate"; then
          echo "failed to merge Codex settings: $target" >&2
          rm -rf "$work_dir"
          exit 1
        fi

        if ! yq -p toml -o json '.' "$candidate" >/dev/null; then
          echo "merged Codex settings are not valid TOML: $target" >&2
          rm -rf "$work_dir"
          exit 1
        fi

        if [[ ! -L "$target" ]] && \
          [[ "$(yq ea -p toml -o json 'select(fi == 0) == select(fi == 1)' \
            "$input" "$candidate")" == true ]]; then
          install_snapshot
          rm -rf "$work_dir"
          exit 0
        fi

        unchanged=false
        if [[ "$input_existed" == true ]]; then
          if [[ ( -e "$target" || -L "$target" ) ]] && cmp -s "$input" "$target"; then
            unchanged=true
          fi
        elif [[ ! -e "$target" && ! -L "$target" ]]; then
          unchanged=true
        fi

        if [[ "$unchanged" != true ]]; then
          rm -rf "$work_dir"
          if [[ "$attempt" == 3 ]]; then
            echo "Codex settings changed repeatedly during Home Manager activation; stop Codex and retry" >&2
            exit 1
          fi
          continue
        fi

        if [[ "$input_existed" == true ]]; then
          recovery_tmp="$(mktemp "$state_dir/.config.toml.previous.XXXXXX")"
          cp "$input" "$recovery_tmp"
          chmod 0600 "$recovery_tmp"
        else
          recovery_tmp=""
        fi

        target_tmp="$(mktemp "$target_dir/.config.toml.agents-nix.XXXXXX")"
        cp "$candidate" "$target_tmp"
        chmod 0600 "$target_tmp"

        unchanged=false
        if [[ "$input_existed" == true ]]; then
          if [[ ( -e "$target" || -L "$target" ) ]] && cmp -s "$input" "$target"; then
            unchanged=true
          fi
        elif [[ ! -e "$target" && ! -L "$target" ]]; then
          unchanged=true
        fi

        if [[ "$unchanged" != true ]]; then
          rm -f "$target_tmp"
          [[ -z "$recovery_tmp" ]] || rm -f "$recovery_tmp"
          rm -rf "$work_dir"
          if [[ "$attempt" == 3 ]]; then
            echo "Codex settings changed repeatedly during Home Manager activation; stop Codex and retry" >&2
            exit 1
          fi
          continue
        fi

        if [[ -n "$recovery_tmp" ]]; then
          mv -f "$recovery_tmp" "$recovery_copy"
        fi
        mv -f "$target_tmp" "$target"
        install_snapshot
        rm -rf "$work_dir"
        exit 0
      done
    '';
  };

  mcpFiles = import ../../lib/mcp-files.nix { inherit lib; };
  jsonFormat = pkgs.formats.json { };
  tomlFormat = pkgs.formats.toml { };

  piCfg = config.programs.pi-coding-agent;
  piSkillFiles = lib.mapAttrs' (
    id: src:
    lib.nameValuePair "${piCfg.configDir}/skills/${id}" {
      source = src;
    }
  ) bundled;
  piInheritsMcp =
    piCfg.enable
    && piCfg.enableMcpIntegration
    && config.programs.mcp.enable
    && config.programs.mcp.servers != { };
  piPreparedServers =
    if lib ? hm && lib.hm ? mcp && lib.hm.mcp ? transformMcpServer then
      lib.mapAttrs (
        name: server:
        lib.hm.mcp.transformMcpServer {
          inherit server;
          extraTransforms = lib.optional (lib.hm.mcp ? wrapEnvFilesCommand) (
            lib.hm.mcp.wrapEnvFilesCommand { inherit pkgs name; }
          );
        }
      ) config.programs.mcp.servers
    else
      config.programs.mcp.servers;
  piMcpJson = {
    mcpServers = piPreparedServers;
  };

  vibeCfg = config.programs.mistral-vibe;
  vibeInheritsMcp =
    vibeCfg.enable
    && vibeCfg.enableMcpIntegration
    && config.programs.mcp.enable
    && config.programs.mcp.servers != { };
  vibePreparedServers =
    if lib ? hm && lib.hm ? mcp && lib.hm.mcp ? transformMcpServer then
      lib.mapAttrs (
        name: server:
        lib.hm.mcp.transformMcpServer {
          inherit server;
          extraTransforms = lib.optional (lib.hm.mcp ? wrapEnvFilesCommand) (
            lib.hm.mcp.wrapEnvFilesCommand { inherit pkgs name; }
          );
        }
      ) config.programs.mcp.servers
    else
      config.programs.mcp.servers;
  vibeSettings =
    vibeCfg.settings
    // lib.optionalAttrs vibeInheritsMcp {
      mcp_servers = mcpFiles.mergeVibeMcpServers (mcpFiles.vibeServers vibePreparedServers) (
        vibeCfg.settings.mcp_servers or [ ]
      );
    };
  vibeSkillFiles = lib.mapAttrs' (
    id: src:
    lib.nameValuePair ".vibe/skills/${id}" {
      source = src;
    }
  ) vibeCfg.skills;
  vibeContextIsPath =
    vibeCfg.context != null
    && (
      builtins.isPath vibeCfg.context
      || lib.isDerivation vibeCfg.context
      || (
        builtins.isString vibeCfg.context
        && lib.hasPrefix "/" vibeCfg.context
        && !lib.hasInfix "\n" vibeCfg.context
      )
    );
in
{
  options.programs = {
    claude-code = {
      enableSkillsIntegration = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Inherit skills from {option}`agents.skills`.";
      };
      enableContextIntegration = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Inherit user instructions from {option}`agents.instructions`.";
      };
    };

    codex = {
      mutableUserSettings = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = ''
          Whether Codex can update its user settings file. When enabled,
          Home Manager's generated settings are merged into a writable file while
          preserving Codex runtime state. This is a compatibility shim for Home
          Manager issue #9397.
        '';
      };
      enableSkillsIntegration = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Inherit skills from {option}`agents.skills`.";
      };
      enableContextIntegration = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Inherit user instructions from {option}`agents.instructions`.";
      };
    };

    opencode = {
      enableSkillsIntegration = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Inherit skills from {option}`agents.skills`.";
      };
      enableContextIntegration = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Inherit user instructions from {option}`agents.instructions`.";
      };
    };

    antigravity-cli = {
      enableSkillsIntegration = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Inherit skills from {option}`agents.skills`.";
      };
      enableContextIntegration = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Inherit user instructions from {option}`agents.instructions`.";
      };
    };

    pi-coding-agent = {
      enableMcpIntegration = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Write {option}`programs.mcp.servers` to
          {file}`~/.pi/agent/mcp.json` as {option}`mcpServers`.
          The path follows {option}`programs.pi-coding-agent.configDir`.
        '';
      };
      enableSkillsIntegration = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Inherit skills from {option}`agents.skills`.";
      };
      enableContextIntegration = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Inherit user instructions from {option}`agents.instructions`.";
      };
    };

    mistral-vibe = {
      enableMcpIntegration = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Merge {option}`programs.mcp.servers` into
          {file}`~/.vibe/config.toml` as {option}`settings.mcp_servers`.
          An entry in {option}`settings.mcp_servers` wins on the same name.
        '';
      };
      enableSkillsIntegration = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Inherit skills from {option}`agents.skills`.";
      };
      enableContextIntegration = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Inherit user instructions from {option}`agents.instructions`.";
      };
      skills = lib.mkOption {
        type = lib.types.attrsOf lib.types.path;
        default = { };
        description = ''
          Skill directories written to {file}`~/.vibe/skills/<name>/`.
          Each value is a directory containing {file}`SKILL.md`.
        '';
      };
      context = lib.mkOption {
        type = lib.types.nullOr (lib.types.either lib.types.lines lib.types.path);
        default = null;
        description = ''
          User-scope instructions written to {file}`~/.vibe/AGENTS.md`.
          Null skips the file.
        '';
      };
    };
  };

  config = {
    warnings = lib.optional (codexCfg.enable && codexCfg.mutableUserSettings && !codexUsesToml) ''
      `programs.codex.mutableUserSettings` applies only to Codex 0.2.0 or later;
      the legacy YAML settings file remains immutable.
    '';

    programs = {
      claude-code = lib.mkIf config.programs.claude-code.enable (
        lib.mkMerge [
          (lib.mkIf (inheritSkills config.programs.claude-code) (
            lib.optionalAttrs (claudeBundled != { }) { skills = claudeBundled; }
            // lib.optionalAttrs (claudeUsesPlugins && claudePlugins != { }) {
              plugins = claudePlugins;
            }
            // lib.optionalAttrs ((claudeCfg ? marketplaces) && claudeMarketplaces != { }) {
              marketplaces = claudeMarketplaces;
            }
          ))
          (lib.mkIf (inheritInstructions config.programs.claude-code) {
            context = lib.mkDefault cfg.instructions;
          })
        ]
      );

      codex = lib.mkIf config.programs.codex.enable (
        lib.mkMerge [
          (lib.mkIf (inheritSkills config.programs.codex) { skills = bundled; })
          (lib.mkIf (inheritInstructions config.programs.codex) {
            context = lib.mkDefault cfg.instructions;
          })
        ]
      );

      opencode = lib.mkIf config.programs.opencode.enable (
        lib.mkMerge [
          (lib.mkIf (inheritSkills config.programs.opencode) { skills = bundled; })
          (lib.mkIf (inheritInstructions config.programs.opencode) {
            context = lib.mkDefault cfg.instructions;
          })
        ]
      );

      antigravity-cli = lib.mkIf config.programs.antigravity-cli.enable (
        lib.mkMerge [
          (lib.mkIf (inheritSkills config.programs.antigravity-cli) { skills = bundled; })
          (lib.mkIf (inheritInstructions config.programs.antigravity-cli) {
            context.AGENTS = cfg.instructions;
          })
        ]
      );

      pi-coding-agent = lib.mkIf piCfg.enable (
        lib.mkIf (inheritInstructions piCfg) {
          context = lib.mkDefault cfg.instructions;
        }
      );

      mistral-vibe = lib.mkIf vibeCfg.enable (
        lib.mkMerge [
          (lib.mkIf (inheritSkills vibeCfg) { skills = bundled; })
          (lib.mkIf (inheritInstructions vibeCfg) {
            context = lib.mkDefault cfg.instructions;
          })
        ]
      );

    };

    home.file = lib.mkMerge [
      (lib.mkIf (piCfg.enable && inheritSkills piCfg) piSkillFiles)
      (lib.mkIf piInheritsMcp {
        "${piCfg.configDir}/mcp.json".source = jsonFormat.generate "pi-coding-agent-mcp.json" piMcpJson;
      })
      (lib.mkIf codexMutableSettingsEnabled {
        "${codexConfigFile}".enable = lib.mkForce false;
      })
      (lib.mkIf (vibeCfg.enable && vibeCfg.skills != { }) vibeSkillFiles)
      (lib.mkIf (vibeCfg.enable && vibeCfg.context != null) (
        if vibeContextIsPath then
          {
            ".vibe/AGENTS.md" = {
              source = vibeCfg.context;
              force = true;
            };
          }
        else
          {
            ".vibe/AGENTS.md" = {
              text = vibeCfg.context;
              force = true;
            };
          }
      ))
      (lib.mkIf vibeInheritsMcp {
        ".vibe/config.toml".source = lib.mkForce (
          tomlFormat.generate "mistral-vibe-config.toml" vibeSettings
        );
      })
    ];

    home.activation = lib.mkIf codexMutableSettings {
      captureCodexMutableSettings = lib.hm.dag.entryBefore [ "linkGeneration" ] ''
        if [[ -z "''${DRY_RUN_CMD:-}" ]]; then
          ${lib.getExe codexMutableSettingsCommand} \
            capture \
            ${lib.escapeShellArg codexConfigPath} \
            ${lib.escapeShellArg codexConfigSource} \
            ${lib.escapeShellArg codexOwnershipSnapshot} \
            ${lib.escapeShellArg codexPendingSnapshot} \
            ${lib.escapeShellArg codexRecoveryCopy} \
            ${lib.boolToString codexReplaceMcpOnAdoption}
        fi
      '';
      mergeCodexMutableSettings = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        if [[ -z "''${DRY_RUN_CMD:-}" ]]; then
          ${lib.getExe codexMutableSettingsCommand} \
            merge \
            ${lib.escapeShellArg codexConfigPath} \
            ${lib.escapeShellArg codexConfigSource} \
            ${lib.escapeShellArg codexOwnershipSnapshot} \
            ${lib.escapeShellArg codexPendingSnapshot} \
            ${lib.escapeShellArg codexRecoveryCopy} \
            ${lib.boolToString codexReplaceMcpOnAdoption}
        fi
      '';
    };
  };
}
