# agents-nix

Home Manager and devenv modules that declare CLI coding agents and the catalogs they share.

`CLAUDE.md` is a symlink to this file. Edit this file only.

## Develop

Run commands inside the dev shell: `nix develop -c <cmd>`.

Read `CONTEXT.md` before naming a domain concept. Its terms are the vocabulary for code, options, and commits.

### Change the flake

1. Add or extend an `assert` in the matching `tests/eval-*.nix` for every new behavior.
2. Change the module or lib for that behavior (branches below).
3. Format the Nix you touched: `nix fmt <file>`.
4. Run `nix flake check`.

The change is done when the check passes and every new behavior has an assert.

**Catalog inheritance for Grok, Muse, or OMP** — `modules/home/catalog.nix`, assert in `tests/eval-hm.nix`.

**Catalog inheritance for claude-code, codex, opencode, antigravity-cli, pi-coding-agent, mistral-vibe** — `modules/home/integrations.nix`, assert in `tests/eval-hm.nix`. Where Home Manager already declares an option, assign `config` and add new options only. Mistral Vibe MCP is `mcp_servers` in `config.toml`, not `.mcp.json`. Pi MCP is `mcp.json` in `configDir` (user) and `.pi/mcp.json` (project), not `.mcp.json`. User-home skills are `~/.vibe/skills`. User instructions are `~/.vibe/AGENTS.md`. Project MCP is `.vibe/config.toml`. Project skills join `.agents/skills`.

**Grok or Muse module** — `modules/home/grok.nix` or `modules/home/muse-code.nix`. `settings` keys are camelCase in Nix; `toFileKeys` writes snake_case.

**OMP module** — `modules/home/omp.nix`. `settings` keys stay camelCase in YAML. `config.yml` and `mcp.json` are writable copies.

**Project-local dests or MCP files** — `lib/install.nix`, `lib/mcp-files.nix`, `modules/devenv/default.nix`, assert in `tests/eval-devenv.nix`. Per-Agent `enableMcpIntegration` / `enableSkillsIntegration`. Unmarked skill dests are refused. Differing MCP dests become `*.old`. `enterShell` stays in a subshell.

**Skill ids, packs, standalone entries** — `lib/discover.nix`, `lib/bundle.nix`.

**Settings key conversion** — `lib/file-keys.nix`, assert in `tests/eval-keys.nix`.

**A new check file** — register it under `outputs.checks` in `flake.nix`.

**A new harness** — the v1 Agent list is closed. Adding one touches `modules/home/integrations.nix`, `modules/devenv/default.nix`, and both `tests/eval-*.nix`.
