# cargo-make is a Rust-language tool that installs from nixpkgs.
{ lib, ... }:
let
  stdlib = import <devenv4monorepo/stdlib> { inherit lib; };
  discovered = stdlib.mkTool.specs [ <devenv4monorepo/tools/lang/rust/cargo-make.nix> ];
  byName = lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d) discovered);
  cargoMake = byName."cargo-make".spec;
  taskLeaves = lib.sort (a: b: a < b) (builtins.attrNames (cargoMake.tasks or { }));
in
{
  testStdlibCargoMakeIsNixTool = {
    expr = {
      inherit (cargoMake)
        category
        defaultEnable
        path
        ;
      inherit (cargoMake.install) kind attr;
      inherit taskLeaves;
    };
    expected = {
      category = "lang.rust";
      defaultEnable = false;
      kind = "nix";
      attr = "cargo-make";
      path = [
        "rust"
        "cargo-make"
      ];
      taskLeaves = [
        "list"
        "run"
      ];
    };
  };
}
