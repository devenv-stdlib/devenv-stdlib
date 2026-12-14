# cargo-nextest is a Rust-language tool that installs from nixpkgs.
{ lib, ... }:
let
  stdlib = import <devenv4monorepo/stdlib> { inherit lib; };
  discovered = stdlib.mkTool.specs [ <devenv4monorepo/tools/lang/rust/cargo-nextest.nix> ];
  byName = lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d) discovered);
  nextest = byName."cargo-nextest".spec;
  taskLeaves = lib.sort (a: b: a < b) (builtins.attrNames (nextest.tasks or { }));
in
{
  testStdlibCargoNextestIsNixTool = {
    expr = {
      inherit (nextest)
        category
        defaultEnable
        path
        ;
      inherit (nextest.install) kind attr;
      inherit taskLeaves;
    };
    expected = {
      category = "lang.rust";
      defaultEnable = false;
      kind = "nix";
      attr = "cargo-nextest";
      path = [
        "rust"
        "cargo-nextest"
      ];
      taskLeaves = [ "run" ];
    };
  };
}
