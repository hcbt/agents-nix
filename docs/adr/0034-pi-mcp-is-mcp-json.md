# Pi MCP is mcp.json

Pi Coding Agent reads user MCP servers from `mcp.json` inside `programs.pi-coding-agent.configDir` (default `~/.pi/agent`) and project servers from `.pi/mcp.json`, in the shape `{ "mcpServers": { ... } }`. It does not read `.mcp.json`. This flake adds `programs.pi-coding-agent.enableMcpIntegration`, which writes `${configDir}/mcp.json` from `programs.mcp.servers`, and moves the devenv project dest to the `.pi/mcp.json` holdout.

Home Manager already owns `enable`, `package`, `configDir`, `settings`, `context`, `appendSystem`, `models`, and `keybindings` for Pi (ADR 0003). This flake adds only the MCP option and the skill files Pi has no option for. User skills stay at `${configDir}/skills/<id>`; project skills stay at the shared `.agents/skills`, which Pi scans as an Agent Skills location. Context stays on Home Manager's `context` option.

The project `.pi/mcp.json` is read only after project trust is granted. The user file is a generated store symlink, so activation replaces it; runtime servers added with `pi mcp add` are not preserved. There is no mutable merge, matching the Mistral Vibe decision and avoiding a second Codex-style shim.

This supersedes the `.mcp.json` entry for `pi-coding-agent` in ADR 0030. The v1 list is unchanged.

## Considered options

Keeping `.mcp.json` was rejected: Pi never reads that filename. Writing `mcpServers` into `settings.json` was rejected: Pi keeps MCP in `mcp.json`. A project `.pi/skills` holdout was rejected because Pi already scans `.agents/skills` (ADR 0020). A mutable `mcp.json` merge was rejected for the same reason as Mistral Vibe: Home Manager publishes the file, and a runtime merge is not justified without a Home Manager bug.
