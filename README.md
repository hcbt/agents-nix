# agents-nix

[![ci](https://github.com/hcbt/agents-nix/actions/workflows/ci.yml/badge.svg)](https://github.com/hcbt/agents-nix/actions/workflows/ci.yml)

Home Manager and devenv modules that declare CLI coding agents and the catalogs they share: MCP servers, skills, and user instructions.

## Add the flake

```nix
inputs.agents-nix.url = "github:hcbt/agents-nix";
```

## Home Manager

```nix
{
  imports = [ inputs.agents-nix.homeManagerModules.default ];

  agents = {
    skills.pack-a = inputs.pack-a;
    skills.my-review = ./review;
    mcp.enable = true;
    mcp.servers.context7 = {
      command = "npx";
      args = [ "-y" "@upstash/context7-mcp" ];
    };
    instructions = ./AGENTS.md;
  };

  programs.grok.enable = true;
  programs.grok.enableMcpIntegration = true;
  programs.grok.enableSkillsIntegration = true;
  programs.grok.enableContextIntegration = true;
}
```

Catalogs live at `agents.*`. `agents.mcp.enable` assigns `programs.mcp` and does not turn on any harness integration flag. Each enabled `programs.<agent>` inherits a catalog only when that agent sets `enableMcpIntegration`, `enableSkillsIntegration`, or `enableContextIntegration`.

### Claude Code plugins

Claude Code reads two things from the same Source: flattened skills and native plugins. When `programs.claude-code.enableSkillsIntegration` is on, every `agents.skills` Source that has `.claude-plugin/plugin.json` at its root is installed as a personal plugin through `programs.claude-code.plugins`, and every Source with `.claude-plugin/marketplace.json` is registered in `programs.claude-code.marketplaces`. A Source is removed from `programs.claude-code.skills` only when its plugin root contains its skill root, so the same skills do not load twice. A plugin rooted elsewhere in the Source keeps the flattened skills.

```nix
agents.skills = {
  # Root plugin: detected automatically.
  superpowers = inputs.skills-superpowers;

  # Plugin root nested in a Source that other Agents consume as a skill pack.
  context7 = {
    path = inputs.skills-context7;
    subdir = "plugins/agent-plugins/context7/skills";
    claudePlugin = "plugins/claude/context7";
    claudeMarketplace = true;
  };

  # Keep a plugin-shaped Source as flattened skills for Claude too.
  mattpocock = {
    path = inputs.skills-mattpocock;
    claudePlugin = false;
    claudeMarketplace = false;
  };
};

programs.claude-code = {
  enable = true;
  enableMcpIntegration = true;  # Home Manager writes the MCP plugin
  enableSkillsIntegration = true;  # skills plus the plugin Sources above
  enableContextIntegration = true;  # agents.instructions to ~/.claude/CLAUDE.md
};
```

`claudePlugin` and `claudeMarketplace` accept `true` (Source root), a subdirectory string relative to the Source, or `false` to opt out. `null` (the default) auto-detects the manifest. Home Manager writes plugins to `programs.claude-code.plugins`; devenv symlinks them into the project's `.claude/skills/<source>`, which Claude Code loads as a `@skills-dir` plugin. Project marketplace registration stays in Home Manager.

## devenv

```nix
{ inputs, ... }:
{
  imports = [ inputs.agents-nix.devenvModules.default ];

  agents.skills.pack-a = inputs.pack-a;
  agents.mcp.servers.context7 = {
    command = "npx";
    args = [ "-y" "@upstash/context7-mcp" ];
  };
  agents.grok.enableMcpIntegration = true;
  agents.grok.enableSkillsIntegration = true;
}
```

Filling a catalog writes nothing until an Agent’s matching integration flag is on. MCP dests: `.mcp.json` (Claude, Grok, Muse, OMP), `.pi/mcp.json` (Pi), `.agents/mcp_config.json` (Antigravity), `.codex/config.toml`, `.vibe/config.toml` (Mistral Vibe), `opencode.json`. Skills dests: `.agents/skills` (including Pi and Mistral Vibe), and `.claude/skills` when Claude’s skills flag is on. Shared dests are one file. Unmarked skill directories are left alone. An existing MCP dest that differs is renamed to `*.old` and replaced.

## lib

`discover`, `bundle`, and `mkProjectHook` for flakes that are not using Home Manager or devenv.

## Development

This repo uses the flake directly, not devenv. `nix develop` gives `git` and treefmt (`nixfmt` + `prettier`), plus the tools for every git hook through `git-hooks`' `enabledPackages`. The shell's `shellHook` installs the hooks into `.git/hooks`, so committing runs treefmt, `statix`, `deadnix`, `actionlint`, `yamllint`, `markdownlint-cli2`, and `typos`. `nix fmt` runs the same treefmt configuration.

## Checks

`nix flake check` runs `eval-hm`, `eval-devenv`, `eval-keys`, `treefmt`, and `pre-commit` on the systems the flake supports. `treefmt` checks formatting; `pre-commit` runs treefmt and the linters above. GitHub Actions runs the same check on `ubuntu-latest` and `macos-latest`, and evaluates every supported system with `--all-systems --no-build`.

## License

MIT — see [LICENSE](LICENSE).
