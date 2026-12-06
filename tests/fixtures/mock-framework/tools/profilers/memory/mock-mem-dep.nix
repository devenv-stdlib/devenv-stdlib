# Depends on mock-mem to exercise dependsOn in discover/meta and the loader.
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
    name = "mock-mem-dep";
    category = "profilers.memory";
    attr = "hello";
    dependsOn = [ "mock-mem" ];
  }
