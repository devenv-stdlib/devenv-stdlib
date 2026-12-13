# forge is a Rust-language tool that installs the Forge codegen backend from
# its pinned release archive.
{ lib, ... }:
let
  stdlib = import <devenv4monorepo/stdlib> { inherit lib; };
  discovered = stdlib.mkTool.specs [ <devenv4monorepo/tools/lang/rust/forge.nix> ];
  byName = lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d) discovered);
  forge = byName."forge".spec;
in
{
  testStdlibForgeIsBinaryReleaseTool = {
    expr = {
      inherit (forge)
        category
        defaultEnable
        path
        gitignore
        upgrade
        ;
      inherit (forge.install) kind;
      packageIsFn = builtins.isFunction forge.install.package;
    };
    expected = {
      category = "lang.rust";
      defaultEnable = false;
      path = [
        "rust"
        "forge"
      ];
      gitignore = [ ];
      upgrade = "self";
      kind = "binary";
      packageIsFn = true;
    };
  };
}
