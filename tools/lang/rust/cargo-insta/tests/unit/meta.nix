# cargo-insta is a Rust-language tool that installs from nixpkgs.
{ lib, ... }:
let
  stdlib = import <devenv4monorepo/stdlib> { inherit lib; };
  discovered = stdlib.mkTool.specs [ <devenv4monorepo/tools/lang/rust/cargo-insta.nix> ];
  byName = lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d) discovered);
  cargoInsta = byName."cargo-insta".spec;
  taskLeaves = lib.sort (a: b: a < b) (builtins.attrNames (cargoInsta.tasks or { }));
in
{
  testStdlibCargoInstaIsNixTool = {
    expr = {
      inherit (cargoInsta)
        category
        defaultEnable
        path
        ;
      inherit (cargoInsta.install) kind attr;
      inherit taskLeaves;
    };
    expected = {
      category = "lang.rust";
      defaultEnable = false;
      kind = "nix";
      attr = "cargo-insta";
      path = [
        "rust"
        "cargo-insta"
      ];
      taskLeaves = [ "review" ];
    };
  };
}
