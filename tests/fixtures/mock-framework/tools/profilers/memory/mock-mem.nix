# nixLeaf shape: enabling the tool puts pkgs.<attr> in the devenv shell.
args@{
  pkgs,
  lib,
  config,
  ...
}:
if false then
  { inherit pkgs config; }
else
  (import ../../../lib.nix { inherit lib; }).tool.nixLeaf args {
    name = "mock-mem";
    category = "profilers.memory";
    attr = "hello";
  }
