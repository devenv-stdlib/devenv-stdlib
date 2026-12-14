# cargo-expand is a Rust-language tool that installs from nixpkgs.
{ lib, ... }:
let
  stdlib = import <devenv4monorepo/stdlib> { inherit lib; };
  discovered = stdlib.mkTool.specs [ <devenv4monorepo/tools/lang/rust/cargo-expand.nix> ];
  byName = lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d) discovered);
  cargoExpand = byName."cargo-expand".spec;
  taskLeaves = lib.sort (a: b: a < b) (builtins.attrNames (cargoExpand.tasks or { }));
in
{
  testStdlibCargoExpandIsNixTool = {
    expr = {
      inherit (cargoExpand)
        category
        defaultEnable
        path
        ;
      inherit (cargoExpand.install) kind attr;
      inherit taskLeaves;
    };
    expected = {
      category = "lang.rust";
      defaultEnable = false;
      kind = "nix";
      attr = "cargo-expand";
      path = [
        "rust"
        "cargo-expand"
      ];
      taskLeaves = [ "expand" ];
    };
  };
}
