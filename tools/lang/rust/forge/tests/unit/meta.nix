# forge is a Rust-language tool that installs Foundry from nixpkgs.
{ lib, ... }:
let
  stdlib = import <devenv4monorepo/stdlib> { inherit lib; };
  discovered = stdlib.mkTool.specs [ <devenv4monorepo/tools/lang/rust/forge.nix> ];
  byName = lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d) discovered);
  forge = byName."forge".spec;
in
{
  testStdlibForgeIsFoundryNixTool = {
    expr = {
      inherit (forge)
        category
        defaultEnable
        path
        gitignore
        ;
      inherit (forge.install) kind attr;
    };
    expected = {
      category = "lang.rust";
      defaultEnable = false;
      kind = "nix";
      attr = "foundry";
      path = [
        "rust"
        "forge"
      ];
      gitignore = [
        "/out/"
        "/cache/"
      ];
    };
  };
}
