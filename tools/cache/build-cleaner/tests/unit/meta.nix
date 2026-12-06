{ lib, ... }:
let
  stdlib = import <devenv4monorepo/stdlib> { inherit lib; };
  discovered = stdlib.mkTool.specs [ <devenv4monorepo/tools/cache/build-cleaner.nix> ];
  byName = lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d) discovered);
  bc = byName."build-cleaner".spec;
  taskLeaves =
    let
      raw = bc.tasks or { };
      resolved = if builtins.isFunction raw then raw { pkgs = { }; } else raw;
    in
    lib.sort (a: b: a < b) (builtins.attrNames resolved);
in
{
  testStdlibBuildCleanerIsBinary = {
    expr = {
      inherit (bc)
        category
        upgrade
        defaultEnable
        path
        ;
      inherit (bc.install) kind;
      packageIsFn = builtins.isFunction bc.install.package;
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
        "build-cleaner"
      ];
      taskLeaves = [ "dry-run" ];
    };
  };
}
