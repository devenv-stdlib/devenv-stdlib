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
  tasks =
    { pkgs, ... }:
    {
      status = {
        exec = ''
          set -euo pipefail
          ${lib.getExe pkgs.dura} status
        '';
      };
    };
  project =
    { pkgs, ... }:
    {
      processes.dura.exec = "${lib.getExe pkgs.dura} serve";
      enterShell = ''
        if ! ${lib.getExe pkgs.dura} watch "$DEVENV_ROOT" >/dev/null 2>&1; then
          echo "dura: could not register $DEVENV_ROOT (daemon not running yet)" >&2
        fi
      '';
    };
}
