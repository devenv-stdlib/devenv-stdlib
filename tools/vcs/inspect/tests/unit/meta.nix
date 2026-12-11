{ lib, ... }:
let
  stdlib = import <devenv4monorepo/stdlib> { inherit lib; };
  discovered = stdlib.mkTool.specs [ <devenv4monorepo/tools/vcs/inspect.nix> ];
  byName = lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d) discovered);
  inspect = byName."inspect".spec;
in
{
  testStdlibInspectIsBinary = {
    expr = {
      inherit (inspect)
        category
        upgrade
        defaultEnable
        path
        ;
      inherit (inspect.install) kind;
      packageIsFn = builtins.isFunction inspect.install.package;
    };
    expected = {
      category = "vcs";
      upgrade = "self";
      defaultEnable = false;
      kind = "binary";
      packageIsFn = true;
      path = [
        "vcs"
        "inspect"
      ];
    };
  };
}
