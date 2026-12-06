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
  testStdlibMrBoxingtonIsLocalBinary = {
    expr = {
      inherit (mbx)
        category
        upgrade
        defaultEnable
        scopes
        isLocal
        isGlobal
        path
        ;
      inherit (mbx.install) kind;
      packageIsFn = builtins.isFunction mbx.install.package;
      devenvLoads = lib.any (d: d.spec.name == "mr-boxington") (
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
        "mr-boxington"
      ];
      devenvLoads = true;
      taskLeaves = [
        "doctor"
        "gc"
        "stats"
      ];
    };
  };
}
