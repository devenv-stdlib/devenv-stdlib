# dura: background snapshots of uncommitted work for recovery.
# Enabled by the dogfood bundle (bundle/project/baseline.nix). The process
# runs the polling daemon; shell entry registers this repository with it.
{ lib, ... }:
{
  name = "dura";
  category = "durability";
  description = "background snapshots of uncommitted changes on dura/<sha> branches";
  install = {
    kind = "nix";
    attr = "dura";
  };
  minVersion = "0.2.0";
  tasks =
    { pkgs, ... }:
    let
      # Owner suites stub pkgs without dura; fall back to the bare name there.
      dura = if pkgs ? dura then lib.getExe pkgs.dura else "dura";
    in
    {
      status = {
        exec = ''
          set -euo pipefail
          ${dura} status
        '';
      };
    };
  project =
    { pkgs, options, ... }:
    let
      dura = if pkgs ? dura then lib.getExe pkgs.dura else "dura";
    in
    {
      # A custom project replaces install.kind = nix's default package, so add
      # it here (unit fixtures may stub pkgs without dura).
      packages = lib.optional (pkgs ? dura) pkgs.dura;
      # Hosts without devenv's processes module (unit-suite fixtures) skip it.
      enterShell = ''
        if ! ${dura} watch "$DEVENV_ROOT" >/dev/null 2>&1; then
          echo "dura: could not register $DEVENV_ROOT (daemon not running yet)" >&2
        fi
      '';
    }
    // lib.optionalAttrs (options ? processes) {
      processes.dura.exec = "${dura} serve";
    };
}
