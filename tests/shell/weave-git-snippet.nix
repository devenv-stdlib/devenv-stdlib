# Render enterShell for stdlib.vcs.weave (used by weave-git-wiring.bats).
{
  lib ? import <nixpkgs/lib>,
}:
let
  stdlib = import ../../stdlib { inherit lib; };
  host = import ../lib/devenv-host.nix { inherit lib stdlib; };
in
(lib.evalModules {
  modules = [
    host
    { stdlib.vcs.weave.enable = true; }
    (stdlib.devenv.load { })
  ];
}).config.enterShell or ""
