{ lib, ... }:
let
  stdlib = import <devenv4monorepo/stdlib> { inherit lib; };
  discovered = stdlib.mkTool.specs [ <devenv4monorepo/tools/scanners/opengrep.nix> ];
  byName = lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d) discovered);
  opengrep = byName.opengrep.spec;
in
{
  testStdlibOpengrepIsABinaryScanner = {
    expr = {
      inherit (opengrep)
        category
        upgrade
        defaultEnable
        path
        ;
      inherit (opengrep.install) kind;
      packageIsFn = builtins.isFunction opengrep.install.package;
    };
    expected = {
      category = "scanners";
      upgrade = "self";
      defaultEnable = false;
      kind = "binary";
      packageIsFn = true;
      path = [
        "scanners"
        "opengrep"
      ];
    };
  };
}
