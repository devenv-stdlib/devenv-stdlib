# devenv-tasks-mcp: serve this project's devenv tasks as MCP tools over HTTP.
# Runs as a devenv process (`devenv up`); the server reconciles its tool list
# with the tasks it discovers, so task edits need no restart. server.py and
# tasks.py live beside this module.
#
# Host/port default to 127.0.0.1:8765 and can be overridden with
# DEVENV_MCP_HOST / DEVENV_MCP_PORT.
{
  pkgs,
  ...
}:
let
  # The interpreter carries fastmcp from the pinned nixpkgs.
  python = pkgs.python3.withPackages (ps: [ ps.fastmcp ]);
in
{
  packages = [ python ];

  processes.devenv-tasks-mcp.exec = ''
    # Reference the directory so server.py and tasks.py share one store path
    # and the script can still import its sibling module.
    exec ${python}/bin/python ${./.}/server.py \
      --project-root "''${DEVENV_ROOT:-$PWD}" \
      --host "''${DEVENV_MCP_HOST:-127.0.0.1}" \
      --port "''${DEVENV_MCP_PORT:-8765}"
  '';
}
