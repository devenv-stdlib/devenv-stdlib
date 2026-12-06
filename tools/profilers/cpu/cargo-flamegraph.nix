# Rust flamegraphs. The package also ships a flamegraph binary.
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
    name = "cargo-flamegraph";
    category = "profilers.cpu";
    attr = "cargo-flamegraph";
  }
