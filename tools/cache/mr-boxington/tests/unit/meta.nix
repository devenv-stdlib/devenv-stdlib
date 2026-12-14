{ lib, ... }:
let
  stdlib = import <devenv4monorepo/stdlib> { inherit lib; };
  # Owner suite: load only this leaf (discover on tools/<…>/<name>/ is empty — tests/ skipped).
  discovered = stdlib.mkTool.specs [ <devenv4monorepo/tools/cache/mr-boxington.nix> ];
  byName = lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d) discovered);
  mbx = byName."mr-boxington".spec;
  taskLeaves =
    let
      raw = mbx.tasks or { };
      resolved = if builtins.isFunction raw then raw { pkgs = { }; } else raw;
    in
    lib.sort (a: b: a < b) (builtins.attrNames resolved);
in
{
  testStdlibMrBoxingtonIsBinary = {
    expr = {
      inherit (mbx)
        category
        upgrade
        defaultEnable
        path
        ;
      inherit (mbx.install) kind;
      packageIsFn = builtins.isFunction mbx.install.package;
      inherit taskLeaves;
    };
    expected = {
      category = "cache";
      upgrade = "self";
      defaultEnable = false;
      kind = "binary";
      packageIsFn = true;
      path = [
        "cache"
        "mr-boxington"
      ];
      taskLeaves = [
        "doctor"
        "gc"
        "stats"
      ];
    };
  };

  # x86_64-darwin has no upstream asset: the package guards with a throw
  # instead of a fetchurl error. A pkgs.mr-boxington override still wins.
  testStdlibMrBoxingtonGuardsUnsupportedDarwin = {
    expr = {
      guarded =
        (builtins.tryEval (
          mbx.install.package {
            stdenv.hostPlatform.system = "x86_64-darwin";
          }
        )).success;
      override = mbx.install.package { mr-boxington = "mbx-fixture"; };
    };
    expected = {
      guarded = false;
      override = "mbx-fixture";
    };
  };
}
