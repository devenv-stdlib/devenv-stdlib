# Opt-in Spec Kit wrappers (dogfood barrel). Catalog pin installs via mise;
# these tasks do not scaffold until you run them. Docs: docs/content/speckit.md
{
  pkgs,
  lib,
  stdlib,
  ...
}:
let
  nonNix = stdlib.catalog;
  entry = nonNix.entryByName "specify";
  pin = if entry == null then "1.5.0" else entry.pin;
  miseKey = if entry == null || entry.mise == null then "pipx:specify-cli" else entry.mise;
  bin = "specify";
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
    "speckit:init".exec = ''
      set -euo pipefail
      cd "$DEVENV_ROOT"
      if [ -d .specify ]; then
        echo "speckit:init: .specify/ already exists — skip or remove it first" >&2
        exit 1
      fi
      ${run "init --here --force --non-interactive --integration cursor-agent --ignore-agent-tools"}
    '';
    "speckit:version".exec = ''
      set -euo pipefail
      cd "$DEVENV_ROOT"
      ${run "version"}
    '';
  };

  tasks = {
    "speckit:init".exec = ''
      set -euo pipefail
      cd "$DEVENV_ROOT"
      if [ -d .specify ]; then
        echo "speckit:init: .specify/ already exists — skip or remove it first" >&2
        exit 1
      fi
      ${run "init --here --force --non-interactive --integration cursor-agent --ignore-agent-tools"}
    '';
    "speckit:version".exec = ''
      set -euo pipefail
      cd "$DEVENV_ROOT"
      ${run "version"}
    '';
  };
}
