# GNU Valgrind (memcheck and related tools). nixpkgs attr: valgrind.
args@{
  pkgs,
  lib,
  config,
  ...
}:
# pkgs stays in the signature so the module system passes it to the leaf.
# The false branch is never evaluated; it only marks those names as used.
if false then
  { inherit pkgs config; }
else
  (import ../../../stdlib/tool.nix { inherit lib; }).nixLeaf args {
    name = "valgrind";
    category = "profilers.memory";
    attr = "valgrind";
  }
