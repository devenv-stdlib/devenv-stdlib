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
  testStdlibBuildCleanerIsLocalBinary = {
    expr = {
      inherit (bc)
        category
        upgrade
        defaultEnable
        scopes
        isLocal
        isGlobal
        path
        ;
      inherit (bc.install) kind;
      packageIsFn = builtins.isFunction bc.install.package;
      devenvLoads = lib.any (d: d.spec.name == "build-cleaner") (
        lib.filter (d: d.spec.isLocal) discovered
      );
      inherit taskLeaves;
    };
    expected = {
      category = "cache";
      upgrade = "self";
      defaultEnable = false;
      kind = "binary";
      packageIsFn = true;
      scopes = [ "local" ];
      isLocal = true;
      isGlobal = false;
      path = [
        "cache"
        "build-cleaner"
      ];
      devenvLoads = true;
      taskLeaves = [ "dry-run" ];
    };
  };
}
