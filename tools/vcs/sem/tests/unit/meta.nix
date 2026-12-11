{ lib, ... }:
let
  stdlib = import <devenv4monorepo/stdlib> { inherit lib; };
  discovered = stdlib.mkTool.specs [ <devenv4monorepo/tools/vcs/sem.nix> ];
  byName = lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d) discovered);
  sem = byName."sem".spec;
in
{
  testStdlibSemIsBinary = {
    expr = {
      inherit (sem)
        category
        upgrade
        defaultEnable
        path
        ;
      inherit (sem.install) kind;
      packageIsFn = builtins.isFunction sem.install.package;
    };
    expected = {
      category = "vcs";
      upgrade = "self";
      defaultEnable = false;
      kind = "binary";
      packageIsFn = true;
      path = [
        "vcs"
        "sem"
      ];
    };
  };
}
