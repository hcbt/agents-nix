# Mistral Vibe is a v1 Agent

Home Manager already ships `programs.mistral-vibe` (`enable`, `package`, `settings` → `~/.vibe/config.toml`). This flake extends that module and adds `mistral-vibe` to the closed v1 list. It does not redeclare the options Home Manager owns.

User-home skills go to `~/.vibe/skills/<id>`. User instructions go to `~/.vibe/AGENTS.md`. MCP inheritance is merged into the generated `config.toml` as `mcp_servers`, a list of tables (`name`, `transport`, and the catalog fields Vibe accepts). The Agent's `settings.mcp_servers` entry wins on the same name; a partial entry keeps inherited fields. That merged file replaces Home Manager's generated source. It stays a store symlink, the same as Home Manager's own settings file. This flake does not add a Codex-style runtime merge: the next activation overwrites declared values.

Project skills join `.agents/skills` because Vibe already scans that path. Project MCP is a holdout `.vibe/config.toml` containing only `mcp_servers`, because Vibe does not read `.mcp.json`. Vibe merges that file over the user config for keys it sets.

The v1 list is now: `grok`, `muse-code`, `claude-code`, `codex`, `opencode`, `antigravity-cli`, `pi-coding-agent`, `omp`, `mistral-vibe`. Still closed. This extends the list in ADR 0032 and the dest list in ADR 0030.

## Considered options

A full module in the Grok shape was rejected: Home Manager already owns `enable`, `package`, and `settings` (ADR 0003). Joining `.mcp.json` was rejected: Vibe loads MCP from `config.toml` only. A project `.vibe/skills` holdout was rejected because Vibe already scans `.agents/skills` (ADR 0020). A mutable three-way merge of `config.toml` was rejected: Home Manager already publishes that file as a generated symlink, and a second Codex-style shim is not justified by a Home Manager bug.
