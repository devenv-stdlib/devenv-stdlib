# tuist is a Rust-language tool that installs the Tuist CLI from its pinned
# release archive.
{ lib, ... }:
let
  stdlib = import <devenv4monorepo/stdlib> { inherit lib; };
  discovered = stdlib.mkTool.specs [ <devenv4monorepo/tools/lang/rust/tuist.nix> ];
  byName = lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d) discovered);
  tuist = byName."tuist".spec;
in
{
  testStdlibTuistIsBinaryReleaseTool = {
    expr = {
      inherit (tuist)
        category
        defaultEnable
        path
        gitignore
        upgrade
        ;
      inherit (tuist.install) kind;
      packageIsFn = builtins.isFunction tuist.install.package;
    };
    expected = {
      category = "lang.rust";
      defaultEnable = false;
      path = [
        "rust"
        "tuist"
      ];
      gitignore = [ ];
      upgrade = "self";
      kind = "binary";
      packageIsFn = true;
    };
  };
}
