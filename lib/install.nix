{ lib }:
let
  inherit (import ./bundle.nix { inherit lib; }) bundle;
  inherit (import ./mcp-files.nix { inherit lib; })
    mcpJson
    codexToml
    opencodeJson
    vibeToml
    ;

  markerName = ".agents-nix-managed.json";

  skillsHook =
    {
      bundleDrv,
      agentsSkills,
      claudeBundleDrv,
      claudePluginDrv,
    }:
    ''
      install_skills_dir() {
        local dest="$1"
        local bundle="$2"
        if [ -e "$dest" ] && [ ! -f "$dest/${markerName}" ]; then
          echo "agents-nix: refusing to replace unmarked $dest" >&2
          exit 1
        fi
        mkdir -p "$dest"
        find "$dest" -mindepth 1 -maxdepth 1 ! -name '${markerName}' -exec rm -rf {} +
        for skill in "$bundle"/*; do
          [ -e "$skill" ] || continue
          ln -s "$skill" "$dest/$(basename "$skill")"
        done
        printf '%s\n' '{"version":1,"kind":"skills"}' > "$dest/${markerName}"
      }

      install_plugins_dir() {
        local dest="$1"
        local plugins="$2"
        for plugin in "$plugins"/*; do
          [ -e "$plugin" ] || continue
          local name
          name="$(basename "$plugin")"
          if [ -e "$dest/$name" ] || [ -L "$dest/$name" ]; then
            echo "agents-nix: Claude plugin $name collides with a skill in $dest" >&2
            exit 1
          fi
          ln -s "$plugin" "$dest/$name"
        done
      }

      ${lib.optionalString (agentsSkills && bundleDrv != null) ''
        install_skills_dir "$PWD/.agents/skills" ${lib.escapeShellArg (toString bundleDrv)}
      ''}
      ${lib.optionalString (claudeBundleDrv != null) ''
        install_skills_dir "$PWD/.claude/skills" ${lib.escapeShellArg (toString claudeBundleDrv)}
        ${lib.optionalString (claudePluginDrv != null) ''
          install_plugins_dir "$PWD/.claude/skills" ${lib.escapeShellArg (toString claudePluginDrv)}
        ''}
      ''}
    '';

  mcpHook =
    cmpBin: files:
    lib.concatMapStringsSep "\n" (
      spec:
      lib.optionalString (spec.src != null) ''
        take_file() {
          local file="$1"
          local src="$2"
          mkdir -p "$(dirname "$file")"
          if [ -e "$file" ] && ${lib.escapeShellArg cmpBin} -s "$file" "$src"; then
            return 0
          fi
          if [ -e "$file" ]; then
            rm -rf "$file.old"
            mv "$file" "$file.old"
          fi
          rm -f "$file"
          cp "$src" "$file"
          chmod u+w "$file"
        }
        take_file "$PWD/${spec.rel}" ${lib.escapeShellArg (toString spec.src)}
      ''
    ) files;
in
{
  inherit markerName;

  mkProjectHook =
    {
      pkgs,
      skills ? { },
      mcpServers ? { },
      mcpDests ? [ ],
      agentsSkills ? false,
      claudeSkills ? false,
      claudeSkillEntries ? skills,
      claudePlugins ? { },
    }:
    let
      mkBundleDrv =
        entries:
        let
          attrs = bundle {
            inherit pkgs;
            skills = entries;
          };
        in
        if attrs == { } then
          null
        else
          pkgs.runCommand "agent-skills-bundle" { } ''
            mkdir -p "$out"
            ${lib.concatMapStringsSep "\n" (
              id: "ln -s ${lib.escapeShellArg (toString attrs.${id})} \"$out/${id}\""
            ) (lib.attrNames attrs)}
          '';
      bundleDrv = mkBundleDrv skills;
      emptyBundleDrv = pkgs.runCommand "agent-skills-empty" { } ''mkdir -p "$out"'';
      claudeBundleDrv =
        if !claudeSkills then
          null
        else
          let
            drv = mkBundleDrv claudeSkillEntries;
          in
          if drv != null then
            drv
          else if claudePlugins != { } then
            emptyBundleDrv
          else
            null;
      claudePluginDrv =
        if claudePlugins == { } then
          null
        else
          pkgs.runCommand "agent-claude-plugins" { } ''
            mkdir -p "$out"
            ${lib.concatMapStringsSep "\n" (
              name: "ln -s ${lib.escapeShellArg "${claudePlugins.${name}}"} \"$out/${name}\""
            ) (lib.attrNames claudePlugins)}
          '';
      jsonFormat = pkgs.formats.json { };
      tomlFormat = pkgs.formats.toml { };
      mcpSrc =
        rel:
        if rel == ".mcp.json" || rel == ".agents/mcp_config.json" then
          jsonFormat.generate "mcp.json" (mcpJson mcpServers)
        else if rel == ".codex/config.toml" then
          tomlFormat.generate "codex-mcp.toml" (codexToml mcpServers)
        else if rel == "opencode.json" then
          jsonFormat.generate "opencode-mcp.json" (opencodeJson mcpServers)
        else if rel == ".pi/mcp.json" then
          jsonFormat.generate "pi-mcp.json" (mcpJson mcpServers)
        else if rel == ".vibe/config.toml" then
          tomlFormat.generate "vibe-mcp.toml" (vibeToml mcpServers)
        else
          throw "agents-nix: unknown MCP dest ${rel}";
      mcpFiles = map (rel: {
        inherit rel;
        src = mcpSrc rel;
      }) mcpDests;
    in
    ''
      (
        set -euo pipefail
        ${skillsHook {
          inherit
            bundleDrv
            agentsSkills
            claudeBundleDrv
            claudePluginDrv
            ;
        }}
        ${mcpHook "${pkgs.diffutils}/bin/cmp" mcpFiles}
      )
    '';
}
