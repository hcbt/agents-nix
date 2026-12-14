{ lib }:
let
  # Project files do not use Home Manager's MCP transformers. String env
  # values pass through; `{ file = path; }` becomes a wrapper at install
  # time only for stdio servers when pkgs is available (see wrapEnv).
  asStringEnv = env: lib.mapAttrs (_: v: if builtins.isAttrs v && v ? file then v.file else v) env;

  jsonServer =
    server:
    lib.filterAttrs (_: v: v != null && v != { } && v != [ ]) {
      command = server.command or null;
      args = server.args or null;
      env = if server ? env then asStringEnv server.env else null;
      url = server.url or null;
      headers = server.headers or null;
      type = server.type or null;
    };

  opencodeServer =
    server:
    if server ? url then
      {
        type = "remote";
        inherit (server) url;
      }
      // lib.optionalAttrs (server ? headers) { inherit (server) headers; }
    else
      {
        type = "local";
        command = [ server.command ] ++ (server.args or [ ]);
      }
      // lib.optionalAttrs (server ? env) { environment = asStringEnv server.env; };
  vibeTransport =
    server:
    let
      declared = server.transport or server.type or null;
    in
    if declared == "http" || declared == "streamable-http" || declared == "stdio" then
      declared
    else if server ? url then
      "http"
    else
      "stdio";

  vibeServer =
    name: server:
    lib.filterAttrs (_: v: v != null && v != { } && v != [ ]) {
      inherit name;
      transport = vibeTransport server;
      command = server.command or null;
      args = server.args or null;
      url = server.url or null;
      env = if server ? env then asStringEnv server.env else null;
      headers = server.headers or null;
    };

  asVibeServerList =
    servers:
    if builtins.isList servers then
      servers
    else if builtins.isAttrs servers then
      lib.mapAttrsToList (name: value: value // { inherit name; }) servers
    else
      [ ];

in
{
  inherit jsonServer opencodeServer vibeServer;

  vibeServers = servers: lib.mapAttrsToList vibeServer servers;

  # User entries win on the same name. A partial user entry keeps inherited fields.
  mergeVibeMcpServers =
    inherited: userServers:
    let
      user = asVibeServerList userServers;
      named = servers: lib.filter (server: server ? name && server.name != null) servers;
      unnamed = servers: lib.filter (server: !(server ? name) || server.name == null) servers;
      byName =
        servers: lib.listToAttrs (map (server: lib.nameValuePair server.name server) (named servers));
    in
    lib.mapAttrsToList (_: server: server) (lib.recursiveUpdate (byName inherited) (byName user))
    ++ unnamed user;

  mcpJson = servers: { mcpServers = lib.mapAttrs (_: jsonServer) servers; };

  grokToml = servers: { mcp_servers = lib.mapAttrs (_: jsonServer) servers; };

  codexToml = servers: { mcp_servers = lib.mapAttrs (_: jsonServer) servers; };

  opencodeJson = servers: { mcp = lib.mapAttrs (_: opencodeServer) servers; };

  vibeToml = servers: { mcp_servers = lib.mapAttrsToList vibeServer servers; };
}
