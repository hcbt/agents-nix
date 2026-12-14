{
  pkgs,
  catalog ? ../modules/home/catalog.nix,
  integrations ? ../modules/home/integrations.nix,
}:
let
  inherit (pkgs) lib;

  testLib = lib // {
    hm.dag = {
      entryBefore = before: data: {
        inherit before data;
        after = [ ];
      };
      entryAfter = after: data: {
        inherit after data;
        before = [ ];
      };
    };
  };

  stub = {
    options.programs = {
      mcp = {
        enable = lib.mkEnableOption "mcp";
        servers = lib.mkOption {
          type = lib.types.attrsOf lib.types.attrs;
          default = { };
        };
      };

      grok = {
        enable = lib.mkEnableOption "grok";
        enableMcpIntegration = lib.mkOption {
          type = lib.types.bool;
          default = false;
        };
        enableSkillsIntegration = lib.mkOption {
          type = lib.types.bool;
          default = false;
        };
        enableContextIntegration = lib.mkOption {
          type = lib.types.bool;
          default = false;
        };
        skills = lib.mkOption {
          type = lib.types.attrs;
          default = { };
        };
        context = lib.mkOption {
          type = lib.types.nullOr (lib.types.either lib.types.lines lib.types.path);
          default = null;
        };
      };

      muse-code = {
        enable = lib.mkEnableOption "muse";
        enableMcpIntegration = lib.mkOption {
          type = lib.types.bool;
          default = false;
        };
        enableSkillsIntegration = lib.mkOption {
          type = lib.types.bool;
          default = false;
        };
        enableContextIntegration = lib.mkOption {
          type = lib.types.bool;
          default = false;
        };
        skills = lib.mkOption {
          type = lib.types.attrs;
          default = { };
        };
        context = lib.mkOption {
          type = lib.types.nullOr (lib.types.either lib.types.lines lib.types.path);
          default = null;
        };
      };

      omp = {
        enable = lib.mkEnableOption "omp";
        enableMcpIntegration = lib.mkOption {
          type = lib.types.bool;
          default = false;
        };
        enableSkillsIntegration = lib.mkOption {
          type = lib.types.bool;
          default = false;
        };
        enableContextIntegration = lib.mkOption {
          type = lib.types.bool;
          default = false;
        };
        skills = lib.mkOption {
          type = lib.types.attrs;
          default = { };
        };
        context = lib.mkOption {
          type = lib.types.nullOr (lib.types.either lib.types.lines lib.types.path);
          default = null;
        };
      };
    };
  };

  eval =
    extra:
    lib.evalModules {
      modules = [
        { _module.args = { inherit pkgs; }; }
        catalog
        stub
      ]
      ++ extra;
    };

  integrationStub =
    { config, ... }:
    let
      tomlFormat = pkgs.formats.toml { };
      codexCfg = config.programs.codex;
      codexUsesToml =
        codexCfg.package == null || lib.versionAtLeast (lib.getVersion codexCfg.package) "0.2.0";
      codexConfigFile =
        if config.home.preferXdgDirectories && codexUsesToml then
          "/.config/codex/config.toml"
        else if codexUsesToml then
          ".codex/config.toml"
        else
          ".codex/config.yaml";
      inheritedMcp = lib.optionalAttrs (codexCfg.enableMcpIntegration && config.programs.mcp.enable) {
        mcp_servers = config.programs.mcp.servers;
      };
      codexSettings = codexCfg.settings // inheritedMcp;
      mistralVibeCfg = config.programs.mistral-vibe;
      commonAgentOptions = {
        enable = lib.mkEnableOption "test Agent";
        enableMcpIntegration = lib.mkOption {
          type = lib.types.bool;
          default = false;
        };
        skills = lib.mkOption {
          type = lib.types.attrs;
          default = { };
        };
        context = lib.mkOption {
          type = lib.types.nullOr (lib.types.either lib.types.lines lib.types.path);
          default = null;
        };
      };
    in
    {
      options = {
        warnings = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
        };
        home = {
          homeDirectory = lib.mkOption {
            type = lib.types.str;
            default = "/home/test";
          };
          preferXdgDirectories = lib.mkOption {
            type = lib.types.bool;
            default = false;
          };
          file = lib.mkOption {
            type = lib.types.attrsOf (
              lib.types.submodule {
                options = {
                  enable = lib.mkOption {
                    type = lib.types.bool;
                    default = true;
                  };
                  source = lib.mkOption {
                    type = lib.types.nullOr lib.types.path;
                    default = null;
                  };
                  text = lib.mkOption {
                    type = lib.types.nullOr lib.types.lines;
                    default = null;
                  };
                  force = lib.mkOption {
                    type = lib.types.bool;
                    default = false;
                  };
                };
              }
            );
            default = { };
          };
          activation = lib.mkOption {
            type = lib.types.attrsOf lib.types.anything;
            default = { };
          };
        };
        xdg = {
          configHome = lib.mkOption {
            type = lib.types.str;
            default = "/home/test/.config";
          };
          stateHome = lib.mkOption {
            type = lib.types.str;
            default = "/home/test/.local/state";
          };
        };
        programs = {
          claude-code = commonAgentOptions // {
            plugins = lib.mkOption {
              type = lib.types.attrs;
              default = { };
            };
            marketplaces = lib.mkOption {
              type = lib.types.attrs;
              default = { };
            };
          };
          codex = commonAgentOptions // {
            package = lib.mkOption {
              type = lib.types.nullOr lib.types.package;
              default = null;
            };
            settings = lib.mkOption {
              type = lib.types.attrs;
              default = { };
            };
          };
          opencode = commonAgentOptions;
          antigravity-cli = commonAgentOptions // {
            context = lib.mkOption {
              type = lib.types.attrs;
              default = { };
            };
          };
          pi-coding-agent = builtins.removeAttrs commonAgentOptions [ "enableMcpIntegration" ] // {
            configDir = lib.mkOption {
              type = lib.types.str;
              default = ".pi";
            };
          };
          mistral-vibe = {
            enable = lib.mkEnableOption "Mistral Vibe";
            package = lib.mkOption {
              type = lib.types.nullOr lib.types.package;
              default = null;
            };
            settings = lib.mkOption {
              inherit (tomlFormat) type;
              default = { };
            };
          };
        };
      };

      config.home.file."${codexConfigFile}".source = lib.mkIf (codexCfg.enable && codexSettings != { }) (
        tomlFormat.generate "test-codex-config" codexSettings
      );
      config.home.file.".vibe/config.toml".source = lib.mkIf (
        mistralVibeCfg.enable && mistralVibeCfg.settings != { }
      ) (tomlFormat.generate "hm-vibe-config" mistralVibeCfg.settings);
    };

  integrationEvalWithPkgs =
    evalPkgs: extra:
    lib.evalModules {
      specialArgs = {
        pkgs = evalPkgs;
        lib = testLib;
      };
      modules = [
        catalog
        stub
        integrationStub
        integrations
      ]
      ++ extra;
    };
  integrationEval = integrationEvalWithPkgs pkgs;

  base = eval [ ];

  withMcp = eval [
    {
      agents.mcp.enable = true;
      agents.mcp.servers.context7.command = "npx";
    }
  ];

  serversWithoutEnable = eval [
    { agents.mcp.servers.context7.command = "npx"; }
  ];

  grokOn = eval [
    { programs.grok.enable = true; }
  ];

  grokInheritsSkills = eval [
    {
      programs.grok.enable = true;
      programs.grok.enableSkillsIntegration = true;
      agents.skills.review = ./fixtures/standalone;
    }
  ];

  ompOn = eval [
    { programs.omp.enable = true; }
  ];

  ompSkillsOff = eval [
    {
      programs.omp.enable = true;
      agents.skills.review = ./fixtures/standalone;
    }
  ];

  ompInheritsSkills = eval [
    {
      programs.omp.enable = true;
      programs.omp.enableSkillsIntegration = true;
      agents.skills.review = ./fixtures/standalone;
    }
  ];

  ompInheritsContext = eval [
    {
      programs.omp.enable = true;
      programs.omp.enableContextIntegration = true;
      agents.instructions = "be brief";
    }
  ];

  ompTestLib = testLib // {
    hm = testLib.hm // {
      strings.isPathLike = builtins.isPath;
      mcp = {
        transformMcpServer = { server, ... }: server;
        wrapEnvFilesCommand = _: x: x;
      };
    };
  };

  ompModuleStub = {
    options = {
      home = {
        packages = lib.mkOption {
          type = lib.types.listOf lib.types.package;
          default = [ ];
        };
        file = lib.mkOption {
          type = lib.types.attrsOf (
            lib.types.submodule {
              options = {
                enable = lib.mkOption {
                  type = lib.types.bool;
                  default = true;
                };
                source = lib.mkOption {
                  type = lib.types.nullOr lib.types.path;
                  default = null;
                };
                text = lib.mkOption {
                  type = lib.types.nullOr lib.types.lines;
                  default = null;
                };
                force = lib.mkOption {
                  type = lib.types.bool;
                  default = false;
                };
              };
            }
          );
          default = { };
        };
        activation = lib.mkOption {
          type = lib.types.attrsOf lib.types.anything;
          default = { };
        };
      };

      programs.mcp = {
        enable = lib.mkEnableOption "mcp";
        servers = lib.mkOption {
          type = lib.types.attrsOf lib.types.attrs;
          default = { };
        };
      };
    };
  };

  ompEval =
    extra:
    lib.evalModules {
      specialArgs = {
        inherit pkgs;
        lib = ompTestLib;
      };
      modules = [
        { _module.args = { inherit pkgs; }; }
        ompModuleStub
        ../modules/home/omp.nix
      ]
      ++ extra;
    };

  ompDisabled = ompEval [
    {
      programs.omp = {
        enable = false;
        skills.review = ./fixtures/standalone;
        context = "be brief";
        settings.startup.quiet = true;
      };
    }
  ];

  ompFiles = ompEval [
    {
      programs.omp = {
        enable = true;
        skills.review = ./fixtures/standalone;
        context = "be brief";
        settings.startup.quiet = true;
      };
    }
  ];

  ompMcpFiles = ompEval [
    {
      programs.mcp = {
        enable = true;
        servers.ghidra.command = "npx";
      };
      programs.omp = {
        enable = true;
        enableMcpIntegration = true;
      };
    }
  ];

  ompMcpOff = ompEval [
    {
      programs.mcp = {
        enable = true;
        servers.ghidra.command = "npx";
      };
      programs.omp.enable = true;
    }
  ];

  ompConfigActivation = ompFiles.config.home.activation.ompConfig.data;
  ompMcpActivation = ompMcpFiles.config.home.activation.ompMcp.data;

  codexMutable = integrationEval [
    {
      programs.codex = {
        enable = true;
        enableMcpIntegration = true;
        settings.model = "old";
      };
      agents.mcp = {
        enable = true;
        servers.old.command = "old-command";
      };
    }
  ];

  codexImmutable = integrationEval [
    {
      programs.codex = {
        enable = true;
        enableMcpIntegration = true;
        mutableUserSettings = false;
      };
      agents.mcp = {
        enable = true;
        servers.old.command = "old-command";
      };
    }
  ];

  codexEmpty = integrationEval [
    { programs.codex.enable = true; }
  ];

  codexXdg = integrationEval [
    {
      home = {
        homeDirectory = "/home/test";
        preferXdgDirectories = true;
      };
      xdg = {
        configHome = "/home/test/.config";
        stateHome = "/home/test/.local/state";
      };
      programs.codex = {
        enable = true;
        settings.model = "test";
      };
    }
  ];

  oldCodex = pkgs.runCommand "codex-0.1.0" { } "mkdir -p $out";
  codexLegacy = integrationEval [
    {
      programs.codex = {
        enable = true;
        package = oldCodex;
        settings.model = "legacy";
      };
    }
  ];

  behaviorRoot = builtins.placeholder "out";
  codexBehaviorV1 = integrationEval [
    {
      home.homeDirectory = behaviorRoot;
      xdg.stateHome = "${behaviorRoot}/.local/state";
      programs.codex = {
        enable = true;
        enableMcpIntegration = true;
        settings = {
          model = "old";
          tui.theme = "dark";
        };
      };
      agents.mcp = {
        enable = true;
        servers.old.command = "old-command";
      };
    }
  ];
  codexBehaviorV2 = integrationEval [
    {
      home.homeDirectory = behaviorRoot;
      xdg.stateHome = "${behaviorRoot}/.local/state";
      programs.codex = {
        enable = true;
        enableMcpIntegration = true;
        settings = {
          model = "new";
          tui.theme = "light";
        };
      };
      agents.mcp = {
        enable = true;
        servers.new.command = "new-command";
      };
    }
  ];
  concurrentYq = pkgs.writeShellScriptBin "yq" ''
    ${lib.getExe pkgs.yq-go} "$@"
    status=$?
    if [[ "$1" == ea && -n "''${AGENTS_NIX_TEST_TARGET:-}" && ! -e "$AGENTS_NIX_TEST_SENTINEL" ]]; then
      temporary="$AGENTS_NIX_TEST_TARGET.concurrent"
      cp "$AGENTS_NIX_TEST_TARGET" "$temporary"
      ${lib.getExe pkgs.yq-go} -i -p toml -o toml \
        '.projects."/concurrent".trust_level = "trusted"' "$temporary"
      mv "$temporary" "$AGENTS_NIX_TEST_TARGET"
      touch "$AGENTS_NIX_TEST_SENTINEL"
    fi
    exit "$status"
  '';
  concurrentPkgs = pkgs // {
    yq-go = concurrentYq;
  };
  codexBehaviorConcurrent = integrationEvalWithPkgs concurrentPkgs [
    {
      home.homeDirectory = behaviorRoot;
      xdg.stateHome = "${behaviorRoot}/.local/state";
      programs.codex = {
        enable = true;
        enableMcpIntegration = true;
        settings = {
          model = "new";
          tui.theme = "light";
        };
      };
      agents.mcp = {
        enable = true;
        servers.new.command = "new-command";
      };
    }
  ];
  codexBehaviorV1Source = codexBehaviorV1.config.home.file.".codex/config.toml".source;
  captureV1 = codexBehaviorV1.config.home.activation.captureCodexMutableSettings.data;
  mergeV1 = codexBehaviorV1.config.home.activation.mergeCodexMutableSettings.data;
  captureV2 = codexBehaviorV2.config.home.activation.captureCodexMutableSettings.data;
  mergeV2 = codexBehaviorV2.config.home.activation.mergeCodexMutableSettings.data;
  captureConcurrent = codexBehaviorConcurrent.config.home.activation.captureCodexMutableSettings.data;
  mergeConcurrent = codexBehaviorConcurrent.config.home.activation.mergeCodexMutableSettings.data;
  vibeOn = integrationEval [ { programs.mistral-vibe.enable = true; } ];
  vibeSkillsOff = integrationEval [
    {
      programs.mistral-vibe.enable = true;
      agents.skills.review = ./fixtures/standalone;
    }
  ];
  vibeInheritsSkills = integrationEval [
    {
      programs.mistral-vibe.enable = true;
      programs.mistral-vibe.enableSkillsIntegration = true;
      agents.skills.review = ./fixtures/standalone;
    }
  ];
  vibeInheritsContext = integrationEval [
    {
      programs.mistral-vibe.enable = true;
      programs.mistral-vibe.enableContextIntegration = true;
      agents.instructions = "be brief";
    }
  ];
  vibeDisabled = integrationEval [
    {
      programs.mistral-vibe = {
        enable = false;
        skills.review = ./fixtures/standalone;
        context = "be brief";
      };
    }
  ];
  vibeMcp = integrationEval [
    {
      agents.mcp = {
        enable = true;
        servers.ghidra = {
          command = "npx";
          args = [
            "-y"
            "ghidra"
          ];
        };
        servers.linear.url = "https://mcp.linear.app/mcp";
      };
      programs.mistral-vibe = {
        enable = true;
        enableMcpIntegration = true;
        settings = {
          active_model = "devstral-latest";
          mcp_servers = [
            {
              name = "ghidra";
              command = "from-user";
            }
          ];
        };
      };
    }
  ];
  vibeMcpOff = integrationEval [
    {
      agents.mcp = {
        enable = true;
        servers.ghidra.command = "npx";
      };
      programs.mistral-vibe = {
        enable = true;
        settings.active_model = "devstral-latest";
      };
    }
  ];
  vibeMcpSource = vibeMcp.config.home.file.".vibe/config.toml".source;
  vibeMcpOffSource = vibeMcpOff.config.home.file.".vibe/config.toml".source;
  piOn = integrationEval [ { programs.pi-coding-agent.enable = true; } ];
  piSkillsOff = integrationEval [
    {
      programs.pi-coding-agent.enable = true;
      agents.skills.review = ./fixtures/standalone;
    }
  ];
  piInheritsSkills = integrationEval [
    {
      programs.pi-coding-agent.enable = true;
      programs.pi-coding-agent.enableSkillsIntegration = true;
      agents.skills.review = ./fixtures/standalone;
    }
  ];
  piInheritsContext = integrationEval [
    {
      programs.pi-coding-agent.enable = true;
      programs.pi-coding-agent.enableContextIntegration = true;
      agents.instructions = "be brief";
    }
  ];
  piDisabled = integrationEval [
    {
      programs.pi-coding-agent.enable = false;
      agents = {
        mcp = {
          enable = true;
          servers.ghidra.command = "npx";
        };
        skills.review = ./fixtures/standalone;
      };
    }
  ];
  piMcp = integrationEval [
    {
      agents.mcp = {
        enable = true;
        servers.ghidra = {
          command = "npx";
          args = [
            "-y"
            "ghidra"
          ];
        };
        servers.linear.url = "https://mcp.linear.app/mcp";
      };
      programs.pi-coding-agent = {
        enable = true;
        enableMcpIntegration = true;
      };
    }
  ];
  piMcpOff = integrationEval [
    {
      agents.mcp = {
        enable = true;
        servers.ghidra.command = "npx";
      };
      programs.pi-coding-agent.enable = true;
    }
  ];
  piMcpSource = piMcp.config.home.file.".pi/mcp.json".source;

  claudeOn = integrationEval [ { programs.claude-code.enable = true; } ];
  claudeSkillsOff = integrationEval [
    {
      programs.claude-code.enable = true;
      agents.skills.review = ./fixtures/standalone;
    }
  ];
  claudeInheritsSkills = integrationEval [
    {
      programs.claude-code.enable = true;
      programs.claude-code.enableSkillsIntegration = true;
      agents.skills.review = ./fixtures/standalone;
    }
  ];
  claudeInheritsContext = integrationEval [
    {
      programs.claude-code.enable = true;
      programs.claude-code.enableContextIntegration = true;
      agents.instructions = "be brief";
    }
  ];
  claudeMcp = integrationEval [
    {
      agents.mcp.enable = true;
      agents.mcp.servers.ghidra.command = "npx";
      programs.claude-code = {
        enable = true;
        enableMcpIntegration = true;
      };
    }
  ];
  claudePluginAuto = integrationEval [
    {
      programs.claude-code.enable = true;
      programs.claude-code.enableSkillsIntegration = true;
      agents.skills.plugin = ./fixtures/claude-plugin;
    }
  ];
  claudePluginDisabled = integrationEval [
    {
      programs.claude-code.enable = true;
      programs.claude-code.enableSkillsIntegration = true;
      agents.skills.plugin = {
        path = ./fixtures/claude-plugin;
        claudePlugin = false;
        claudeMarketplace = false;
      };
    }
  ];
  claudePluginNested = integrationEval [
    {
      programs.claude-code.enable = true;
      programs.claude-code.enableSkillsIntegration = true;
      agents.skills.nested = {
        path = ./fixtures/claude-nested;
        claudePlugin = "plugin";
      };
    }
  ];
  claudePluginSeparateSkills = integrationEval [
    {
      programs.claude-code.enable = true;
      programs.claude-code.enableSkillsIntegration = true;
      agents.skills.separate = {
        path = ./fixtures/claude-mixed;
        claudePlugin = "plugin";
      };
    }
  ];
in
assert lib.assertMsg (
  base.options ? agents
) "catalogs must be declared at agents, not programs.agents";
assert lib.assertMsg (!(base.options.agents ? enable)) "agents.enable must not exist";
assert lib.assertMsg (base.options.agents.mcp ? enable) "agents.mcp.enable must exist";
assert lib.assertMsg (!base.config.agents.mcp.enable) "agents.mcp.enable defaults to false";
assert lib.assertMsg (!base.config.programs.mcp.enable) "empty import must not enable programs.mcp";
assert lib.assertMsg withMcp.config.programs.mcp.enable
  "agents.mcp.enable must assign programs.mcp.enable";
assert lib.assertMsg (
  withMcp.config.programs.mcp.servers ? context7
) "agents.mcp.servers must assign programs.mcp.servers";
assert lib.assertMsg (
  !serversWithoutEnable.config.programs.mcp.enable
) "filled servers without agents.mcp.enable must not assign programs.mcp";
assert lib.assertMsg (
  !grokOn.config.programs.grok.enableMcpIntegration
) "enabling grok must not set enableMcpIntegration";
assert lib.assertMsg (
  !grokOn.config.programs.grok.enableSkillsIntegration
) "enabling grok must not set enableSkillsIntegration";
assert lib.assertMsg (
  grokInheritsSkills.config.programs.grok.skills ? review
) "enableSkillsIntegration must inherit the skills catalog";
assert lib.assertMsg (
  !ompOn.config.programs.omp.enableMcpIntegration
) "enabling omp must not set enableMcpIntegration";
assert lib.assertMsg (
  !ompOn.config.programs.omp.enableSkillsIntegration
) "enabling omp must not set enableSkillsIntegration";
assert lib.assertMsg (
  !ompOn.config.programs.omp.enableContextIntegration
) "enabling omp must not set enableContextIntegration";
assert lib.assertMsg (
  !(ompSkillsOff.config.programs.omp.skills ? review)
) "a filled skills catalog without enableSkillsIntegration must not inherit";
assert lib.assertMsg (
  ompInheritsSkills.config.programs.omp.skills ? review
) "omp enableSkillsIntegration must inherit the skills catalog";
assert lib.assertMsg (
  ompInheritsContext.config.programs.omp.context == "be brief"
) "omp enableContextIntegration must inherit user instructions";
assert lib.assertMsg (
  !(ompDisabled.config.home.file ? ".omp/agent/skills/review")
) "disabled omp must not write user-home skill dests";
assert lib.assertMsg (
  !(ompDisabled.config.home.activation ? ompConfig)
) "disabled omp must not copy config.yml";
assert lib.assertMsg (
  ompFiles.config.home.file ? ".omp/agent/skills/review"
) "omp skills must write ~/.omp/agent/skills/<id>";
assert lib.assertMsg (
  ompFiles.config.home.file.".omp/agent/AGENTS.md".text == "be brief"
) "omp context must write ~/.omp/agent/AGENTS.md";
assert lib.assertMsg (
  ompFiles.config.home.activation ? ompConfig
) "omp settings must copy a writable ~/.omp/agent/config.yml";
assert lib.assertMsg (
  ompMcpFiles.config.home.activation ? ompMcp
) "omp MCP inheritance must copy a writable ~/.omp/agent/mcp.json";
assert lib.assertMsg (
  !(ompMcpOff.config.home.activation ? ompMcp)
) "omp without enableMcpIntegration must not write mcp.json";
assert lib.assertMsg codexMutable.config.programs.codex.mutableUserSettings
  "programs.codex.mutableUserSettings must default to true";
assert lib.assertMsg (
  !codexMutable.config.home.file.".codex/config.toml".enable
) "mutable Codex settings must disable Home Manager's generated symlink";
assert lib.assertMsg (
  codexMutable.config.home.activation ? captureCodexMutableSettings
) "mutable Codex settings must capture the previous generated settings before linkGeneration";
assert lib.assertMsg (
  codexMutable.config.home.activation ? mergeCodexMutableSettings
) "mutable Codex settings must merge after linkGeneration";
assert lib.assertMsg codexImmutable.config.home.file.".codex/config.toml".enable
  "mutableUserSettings = false must retain Home Manager's generated symlink";
assert lib.assertMsg (
  !codexImmutable.config.home.activation ? mergeCodexMutableSettings
) "mutableUserSettings = false must not install a mutable settings activation";
assert lib.assertMsg codexEmpty.config.home.file.".codex/config.toml".enable
  "empty Codex settings must not create or disable a generated settings file";
assert lib.assertMsg (
  !codexXdg.config.home.file."/.config/codex/config.toml".enable
) "mutable Codex settings must follow Home Manager's XDG config path";
assert lib.assertMsg (
  !codexLegacy.config.home.activation ? mergeCodexMutableSettings
) "legacy YAML Codex settings must remain immutable";
assert lib.assertMsg (
  codexLegacy.config.warnings != [ ]
) "legacy YAML Codex settings must warn that mutableUserSettings does not apply";
assert lib.assertMsg (
  !vibeOn.config.programs.mistral-vibe.enableMcpIntegration
) "enabling mistral-vibe must not set enableMcpIntegration";
assert lib.assertMsg (
  !vibeOn.config.programs.mistral-vibe.enableSkillsIntegration
) "enabling mistral-vibe must not set enableSkillsIntegration";
assert lib.assertMsg (
  !vibeOn.config.programs.mistral-vibe.enableContextIntegration
) "enabling mistral-vibe must not set enableContextIntegration";
assert lib.assertMsg (
  !(vibeSkillsOff.config.programs.mistral-vibe.skills ? review)
) "a filled skills catalog without enableSkillsIntegration must not inherit into mistral-vibe";
assert lib.assertMsg (
  vibeInheritsSkills.config.programs.mistral-vibe.skills ? review
) "mistral-vibe enableSkillsIntegration must inherit the skills catalog";
assert lib.assertMsg (
  vibeInheritsSkills.config.home.file ? ".vibe/skills/review"
) "mistral-vibe skills must write ~/.vibe/skills/<id>";
assert lib.assertMsg (
  vibeInheritsContext.config.programs.mistral-vibe.context == "be brief"
) "mistral-vibe enableContextIntegration must inherit user instructions";
assert lib.assertMsg (
  vibeInheritsContext.config.home.file.".vibe/AGENTS.md".text == "be brief"
) "mistral-vibe context must write ~/.vibe/AGENTS.md";
assert lib.assertMsg (
  !(vibeDisabled.config.home.file ? ".vibe/skills/review")
) "disabled mistral-vibe must not write user-home skill dests";
assert lib.assertMsg (
  !(vibeDisabled.config.home.file ? ".vibe/AGENTS.md")
) "disabled mistral-vibe must not write ~/.vibe/AGENTS.md";
assert lib.assertMsg (
  vibeMcpSource != null
) "mistral-vibe MCP inheritance must write ~/.vibe/config.toml";
assert lib.assertMsg (
  vibeMcpOffSource != null
) "mistral-vibe settings must still write ~/.vibe/config.toml when MCP inheritance is off";
assert lib.assertMsg (
  !piOn.config.programs.pi-coding-agent.enableMcpIntegration
) "enabling pi-coding-agent must not set enableMcpIntegration";
assert lib.assertMsg (
  !piOn.config.programs.pi-coding-agent.enableSkillsIntegration
) "enabling pi-coding-agent must not set enableSkillsIntegration";
assert lib.assertMsg (
  !piOn.config.programs.pi-coding-agent.enableContextIntegration
) "enabling pi-coding-agent must not set enableContextIntegration";
assert lib.assertMsg (
  !(piSkillsOff.config.home.file ? ".pi/skills/review")
) "a filled skills catalog without enableSkillsIntegration must not inherit into pi-coding-agent";
assert lib.assertMsg (
  piInheritsSkills.config.home.file ? ".pi/skills/review"
) "pi-coding-agent enableSkillsIntegration must write ~/.pi/agent/skills/<id>";
assert lib.assertMsg (
  piInheritsContext.config.programs.pi-coding-agent.context == "be brief"
) "pi-coding-agent enableContextIntegration must inherit user instructions";
assert lib.assertMsg (
  !(piDisabled.config.home.file ? ".pi/mcp.json")
) "disabled pi-coding-agent must not write mcp.json";
assert lib.assertMsg (
  !(piMcpOff.config.home.file ? ".pi/mcp.json")
) "pi-coding-agent without enableMcpIntegration must not write mcp.json";
assert lib.assertMsg (
  piMcpSource != null
) "pi-coding-agent MCP inheritance must write mcp.json in configDir";
assert lib.assertMsg (
  !claudeOn.config.programs.claude-code.enableMcpIntegration
) "enabling claude-code must not set enableMcpIntegration";
assert lib.assertMsg (
  !claudeOn.config.programs.claude-code.enableSkillsIntegration
) "enabling claude-code must not set enableSkillsIntegration";
assert lib.assertMsg (
  !claudeOn.config.programs.claude-code.enableContextIntegration
) "enabling claude-code must not set enableContextIntegration";
assert lib.assertMsg (
  !(claudeSkillsOff.config.programs.claude-code.skills ? review)
) "a filled skills catalog without enableSkillsIntegration must not inherit into claude-code";
assert lib.assertMsg (
  claudeInheritsSkills.config.programs.claude-code.skills ? review
) "claude-code enableSkillsIntegration must inherit the skills catalog";
assert lib.assertMsg (
  claudeInheritsContext.config.programs.claude-code.context == "be brief"
) "claude-code enableContextIntegration must inherit user instructions";
assert lib.assertMsg claudeMcp.config.programs.claude-code.enableMcpIntegration
  "claude-code enableMcpIntegration must evaluate alongside agents.mcp";
assert lib.assertMsg (
  claudePluginAuto.config.programs.claude-code.plugins ? plugin
) "a Source with .claude-plugin/plugin.json must become a Claude plugin";
assert lib.assertMsg (
  !(claudePluginAuto.config.programs.claude-code.skills ? plugin-from-plugin)
) "a Claude plugin Source must not also flatten its skills";
assert lib.assertMsg (
  claudePluginAuto.config.programs.claude-code.marketplaces ? plugin
) "a Source with .claude-plugin/marketplace.json must become a Claude marketplace";
assert lib.assertMsg (
  !(claudePluginDisabled.config.programs.claude-code.plugins ? plugin)
) "claudePlugin = false must keep the Source out of Claude plugins";
assert lib.assertMsg (
  claudePluginDisabled.config.programs.claude-code.skills ? plugin-from-plugin
) "claudePlugin = false must keep the Source as flattened skills";
assert lib.assertMsg (
  !(claudePluginDisabled.config.programs.claude-code.marketplaces ? plugin)
) "claudeMarketplace = false must keep the Source out of Claude marketplaces";
assert lib.assertMsg (
  claudePluginNested.config.programs.claude-code.plugins ? nested
) "claudePlugin = \"subdir\" must use that subdirectory as the plugin root";
assert lib.assertMsg (
  toString claudePluginNested.config.programs.claude-code.plugins.nested
  == "${toString ./fixtures/claude-nested}/plugin"
) "claudePlugin = \"subdir\" must resolve relative to the Source";
assert lib.assertMsg (
  claudePluginSeparateSkills.config.programs.claude-code.skills ? separate-mixed
) "a plugin rooted outside the skill root must not remove the Source's flattened skills";
pkgs.runCommand "eval-hm-ok"
  {
    nativeBuildInputs = [
      pkgs.coreutils
      pkgs.yq-go
    ];
  }
  ''
    set -euo pipefail
    config="$out/.codex/config.toml"
    state="$out/.local/state/agents-nix/codex"

    # Migrate the old Home Manager store symlink to a writable file.
    mkdir -p "$out/.codex"
    ln -s ${codexBehaviorV1Source} "$config"
    ${captureV1}
    ${mergeV1}
    test -f "$config"
    test ! -L "$config"
    test -f "$state/managed-settings.toml"
    test "$(stat -c %a "$state")" = 700
    test "$(stat -c %a "$config")" = 600
    test "$(stat -c %a "$state/managed-settings.toml")" = 600
    test "$(yq -r '.model' "$config")" = old
    test "$(yq -r '.mcp_servers.old.command' "$config")" = old-command

    # Preserve Runtime state while replacing and removing Declarative settings.
    yq -i -p toml -o toml \
      '.projects."/repo".trust_level = "trusted" |
       .tui.model_availability_nux.seen_count = 2 |
       .projects."/repo".trust_level line_comment = "runtime comment"' \
      "$config"
    ${captureV2}
    ${mergeV2}
    test "$(yq -r '.model' "$config")" = new
    test "$(yq -r '.tui.theme' "$config")" = light
    test "$(yq -r '.tui.model_availability_nux.seen_count' "$config")" = 2
    test "$(yq -r '.projects."/repo".trust_level' "$config")" = trusted
    test "$(yq -r '.mcp_servers.new.command' "$config")" = new-command
    test "$(yq -r '.mcp_servers.old' "$config")" = null
    grep -q '# runtime comment' "$config"
    test -f "$state/config.toml.previous"

    # A Home Manager rollback restores Declarative settings but keeps Runtime state.
    ${captureV1}
    ${mergeV1}
    test "$(yq -r '.model' "$config")" = old
    test "$(yq -r '.tui.theme' "$config")" = dark
    test "$(yq -r '.tui.model_availability_nux.seen_count' "$config")" = 2
    test "$(yq -r '.projects."/repo".trust_level' "$config")" = trusted
    test "$(yq -r '.mcp_servers.old.command' "$config")" = old-command
    test "$(yq -r '.mcp_servers.new' "$config")" = null

    # A semantic no-op leaves the live file byte-for-byte unchanged.
    cp "$config" "$out/noop-before.toml"
    ${captureV1}
    ${mergeV1}
    cmp "$out/noop-before.toml" "$config"

    # A concurrent Codex write causes a retry and is included in the merge.
    export AGENTS_NIX_TEST_TARGET="$config"
    export AGENTS_NIX_TEST_SENTINEL="$out/concurrent-write-observed"
    ${captureConcurrent}
    ${mergeConcurrent}
    unset AGENTS_NIX_TEST_TARGET AGENTS_NIX_TEST_SENTINEL
    test -f "$out/concurrent-write-observed"
    test "$(yq -r '.model' "$config")" = new
    test "$(yq -r '.projects."/concurrent".trust_level' "$config")" = trusted

    # On first adoption of a regular file, MCP is declarative-only while other
    # Runtime state is retained.
    rm -f \
      "$config" \
      "$state/managed-settings.toml" \
      "$state/pending-managed-settings.toml" \
      "$state/config.toml.previous"
    printf '%s\n' \
      '[projects."/adopted"]' \
      'trust_level = "trusted"' \
      '[mcp_servers.runtime]' \
      'command = "runtime-command"' > "$config"
    ${captureV1}
    ${mergeV1}
    test "$(yq -r '.projects."/adopted".trust_level' "$config")" = trusted
    test "$(yq -r '.mcp_servers.old.command' "$config")" = old-command
    test "$(yq -r '.mcp_servers.runtime' "$config")" = null

    # Malformed TOML fails without changing either the live file or snapshot.
    cp "$state/managed-settings.toml" "$out/snapshot-before.toml"
    printf '%s\n' '[broken' > "$config"
    cp "$config" "$out/malformed-before.toml"
    if (${mergeV1}); then
      echo "malformed Codex settings unexpectedly succeeded" >&2
      exit 1
    fi
    cmp "$out/malformed-before.toml" "$config"
    cmp "$out/snapshot-before.toml" "$state/managed-settings.toml"

    # OMP config.yml and mcp.json are writable regular files, not store symlinks.
    export HOME="$out/omp-home"
    run() { "$@"; }
    mkdir -p "$HOME"
    ${ompConfigActivation}
    test -f "$HOME/.omp/agent/config.yml"
    test ! -L "$HOME/.omp/agent/config.yml"
    test "$(stat -c %a "$HOME/.omp/agent/config.yml")" = 600
    grep -q 'quiet: true' "$HOME/.omp/agent/config.yml"
    ${ompMcpActivation}
    test -f "$HOME/.omp/agent/mcp.json"
    test ! -L "$HOME/.omp/agent/mcp.json"
    test "$(stat -c %a "$HOME/.omp/agent/mcp.json")" = 600
    test "$(yq -r '.mcpServers.ghidra.command' "$HOME/.omp/agent/mcp.json")" = npx


    # Mistral Vibe merges catalog MCP into config.toml. The user's server wins
    # on name and keeps inherited fields the user did not set.
    test "$(yq -p toml -r '.active_model' ${vibeMcpSource})" = devstral-latest
    test "$(yq -p toml -r '.mcp_servers[] | select(.name == "ghidra") | .command' ${vibeMcpSource})" = from-user
    test "$(yq -p toml -r '.mcp_servers[] | select(.name == "ghidra") | .transport' ${vibeMcpSource})" = stdio
    test "$(yq -p toml -r '.mcp_servers[] | select(.name == "ghidra") | .args[0]' ${vibeMcpSource})" = "-y"
    test "$(yq -p toml -r '.mcp_servers[] | select(.name == "linear") | .transport' ${vibeMcpSource})" = http
    test "$(yq -p toml -r '.mcp_servers[] | select(.name == "linear") | .url' ${vibeMcpSource})" = https://mcp.linear.app/mcp
    test "$(yq -p toml -r '.mcp_servers' ${vibeMcpOffSource})" = null
    test "$(yq -p toml -r '.active_model' ${vibeMcpOffSource})" = devstral-latest

    # Pi reads user servers from mcp.json in configDir.
    test "$(yq -r '.mcpServers.ghidra.command' ${piMcpSource})" = npx
    test "$(yq -r '.mcpServers.ghidra.args[0]' ${piMcpSource})" = "-y"
    test "$(yq -r '.mcpServers.linear.url' ${piMcpSource})" = https://mcp.linear.app/mcp
    test "$(yq -r '.mcpServers.linear.type' ${piMcpSource})" = null
    touch "$out/passed"
  ''
