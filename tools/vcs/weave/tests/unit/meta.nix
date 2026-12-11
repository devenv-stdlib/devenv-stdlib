{ lib, ... }:
let
  stdlib = import <devenv4monorepo/stdlib> { inherit lib; };
  discovered = stdlib.mkTool.specs [ <devenv4monorepo/tools/vcs/weave.nix> ];
  byName = lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d) discovered);
  weave = byName."weave".spec;
in
{
  testStdlibWeaveIsBinary = {
    expr = {
      inherit (weave)
        category
        upgrade
        defaultEnable
        path
        ;
      inherit (weave.install) kind;
      packageIsFn = builtins.isFunction weave.install.package;
    };
    expected = {
      category = "vcs";
      upgrade = "self";
      defaultEnable = false;
      kind = "binary";
      packageIsFn = true;
      path = [
        "vcs"
        "weave"
      ];
    };
  };
}
