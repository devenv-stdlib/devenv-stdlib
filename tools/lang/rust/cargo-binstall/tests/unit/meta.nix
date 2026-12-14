# cargo-binstall is a Rust-language tool that installs from nixpkgs.
{ lib, ... }:
let
  stdlib = import <devenv4monorepo/stdlib> { inherit lib; };
  discovered = stdlib.mkTool.specs [ <devenv4monorepo/tools/lang/rust/cargo-binstall.nix> ];
  byName = lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d) discovered);
  cargoBinstall = byName."cargo-binstall".spec;
in
{
  testStdlibCargoBinstallIsNixTool = {
    expr = {
      inherit (cargoBinstall)
        category
        defaultEnable
        path
        ;
      inherit (cargoBinstall.install) kind attr;
    };
    expected = {
      category = "lang.rust";
      defaultEnable = false;
      kind = "nix";
      attr = "cargo-binstall";
      path = [
        "rust"
        "cargo-binstall"
      ];
    };
  };
}
