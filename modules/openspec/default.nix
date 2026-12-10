# Dogfood-default OpenSpec CLI (catalog pin + PATH wrapper + tasks).
# Scaffold stays opt-in via openspec:init. Docs: docs/content/openspec.md
{
  pkgs,
  lib,
  stdlib,
  ...
}:
let
  nonNix = stdlib.catalog;
  entry = nonNix.entryByName "openspec";
  pin = if entry == null then "2.3.0" else entry.pin;
  miseKey = if entry == null || entry.mise == null then "npm:@fission-ai/openspec" else entry.mise;
  bin = "openspec";
  installName = lib.replaceStrings [ ":" "/" ] [ "-" "-" ] miseKey;
  miseBin = lib.getExe pkgs.mise;
  toolPath = lib.makeBinPath [
    pkgs.mise
    pkgs.uv
    pkgs.coreutils
  ];
  # Resolve the pinned catalog tool through mise (same idea as aletheore).
  run = args: ''
    export PATH=${lib.escapeShellArg toolPath}:$PATH
    export MISE_PIPX_UVX=1
    exec ${miseBin} exec ${lib.escapeShellArg "${miseKey}@${pin}"} -- ${lib.escapeShellArg bin} ${args}
  '';
  # Prefer the catalog-pinned install dir so a newer side install cannot shadow
  # the pin; `mise exec` with @pin is the fallback.
  package =
    pkgs:
    pkgs.writeShellScriptBin bin ''
      set -euo pipefail
      installs="''${XDG_DATA_HOME:-$HOME/.local/share}/mise/installs"
      for cand in \
        "$installs"/${lib.escapeShellArg installName}/${lib.escapeShellArg pin}/bin/${lib.escapeShellArg bin} \
        "$installs"/${lib.escapeShellArg installName}/${lib.escapeShellArg pin}/${lib.escapeShellArg bin}; do
        if [ -f "$cand" ] && [ -x "$cand" ]; then
          exec "$cand" "$@"
        fi
      done
      export PATH=${lib.escapeShellArg toolPath}:$PATH
      export MISE_PIPX_UVX=1
      exec ${miseBin} exec ${lib.escapeShellArg "${miseKey}@${pin}"} -- ${lib.escapeShellArg bin} "$@"
    '';
in
{
  # Dogfood barrel imports this module — put `openspec` on PATH by default.
  packages = [ (package pkgs) ];

  scripts = {
    "openspec:init".exec = ''
      set -euo pipefail
      cd "$DEVENV_ROOT"
      if [ -d openspec ]; then
        echo "openspec:init: openspec/ already exists — skip or remove it first" >&2
        exit 1
      fi
      ${run "init --tools cursor,opencode --scope project"}
    '';
    "openspec:update".exec = ''
      set -euo pipefail
      cd "$DEVENV_ROOT"
      ${run "update"}
    '';
    "openspec:validate".exec = ''
      set -euo pipefail
      cd "$DEVENV_ROOT"
      ${run "validate --all"}
    '';
  };

  tasks = {
    "openspec:init".exec = ''
      set -euo pipefail
      cd "$DEVENV_ROOT"
      if [ -d openspec ]; then
        echo "openspec:init: openspec/ already exists — skip or remove it first" >&2
        exit 1
      fi
      ${run "init --tools cursor,opencode --scope project"}
    '';
    "openspec:update".exec = ''
      set -euo pipefail
      cd "$DEVENV_ROOT"
      ${run "update"}
    '';
    "openspec:validate".exec = ''
      set -euo pipefail
      cd "$DEVENV_ROOT"
      ${run "validate --all"}
    '';
  };
}
