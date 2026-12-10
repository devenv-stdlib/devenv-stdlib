# Dogfood-default Spec Kit Specify CLI (catalog pin + PATH wrapper + tasks).
# Scaffold stays opt-in via speckit:init. Docs: docs/content/speckit.md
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
  installName = lib.replaceStrings [ ":" "/" ] [ "-" "-" ] miseKey;
  miseBin = lib.getExe pkgs.mise;
  toolPath = lib.makeBinPath [
    pkgs.mise
    pkgs.uv
    pkgs.coreutils
  ];
  # Resolve the pinned catalog tool through mise (same idea as aletheore).
  envPrefix = ''
    export PATH=${lib.escapeShellArg toolPath}:$PATH
    export MISE_PIPX_UVX=1
  '';
  run = args: ''
    ${envPrefix}
    exec ${miseBin} exec ${lib.escapeShellArg "${miseKey}@${pin}"} -- ${lib.escapeShellArg bin} ${args}
  '';
  # Non-exec form so init can chain cursor-agent then OpenCode install.
  invoke = args: ''
    ${envPrefix}
    ${miseBin} exec ${lib.escapeShellArg "${miseKey}@${pin}"} -- ${lib.escapeShellArg bin} ${args}
  '';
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
  # Dogfood barrel imports this module — put `specify` on PATH by default.
  packages = [ (package pkgs) ];

  scripts = {
    "speckit:init".exec = ''
      set -euo pipefail
      cd "$DEVENV_ROOT"
      if [ -d .specify ]; then
        echo "speckit:init: .specify/ already exists — skip or remove it first" >&2
        exit 1
      fi
      # Primary: Cursor (this dogfood). Keep OpenCode for a possible later migrate.
      ${invoke "init --here --force --non-interactive --integration cursor-agent --ignore-agent-tools"}
      ${invoke "integration install opencode"}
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
      # Primary: Cursor (this dogfood). Keep OpenCode for a possible later migrate.
      ${invoke "init --here --force --non-interactive --integration cursor-agent --ignore-agent-tools"}
      ${invoke "integration install opencode"}
    '';
    "speckit:version".exec = ''
      set -euo pipefail
      cd "$DEVENV_ROOT"
      ${run "version"}
    '';
  };
}
