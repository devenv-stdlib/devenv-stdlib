# Opt-in OpenSpec wrappers (dogfood barrel). Catalog pin installs via mise;
# these tasks do not scaffold until you run them. Docs: docs/content/openspec.md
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
  miseKey =
    if entry == null || entry.mise == null then "npm:@fission-ai/openspec" else entry.mise;
  bin = "openspec";
  miseBin = lib.getExe pkgs.mise;
  toolPath = lib.makeBinPath [
    pkgs.mise
    pkgs.uv
    pkgs.coreutils
  ];
  # Resolve the pinned catalog tool through mise (same idea as aletheore).
  run =
    args:
    ''
      export PATH=${lib.escapeShellArg toolPath}:$PATH
      export MISE_PIPX_UVX=1
      exec ${miseBin} exec ${lib.escapeShellArg "${miseKey}@${pin}"} -- ${lib.escapeShellArg bin} ${args}
    '';
in
{
  scripts = {
    "openspec:init".exec = ''
      set -euo pipefail
      cd "$DEVENV_ROOT"
      if [ -d openspec ]; then
        echo "openspec:init: openspec/ already exists — skip or remove it first" >&2
        exit 1
      fi
      ${run "init --tools cursor --scope project"}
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
      ${run "init --tools cursor --scope project"}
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
