{ lib, ... }:
let
  stdlib = import <devenv4monorepo/stdlib> { inherit lib; };
  discovered = stdlib.mkTool.specs [ <devenv4monorepo/tools/vcs/entire.nix> ];
  byName = lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d) discovered);
  entire = byName."entire".spec;
  taskLeaves =
    let
      raw = entire.tasks or { };
      resolved = if builtins.isFunction raw then raw { pkgs = { }; } else raw;
    in
    lib.sort (a: b: a < b) (builtins.attrNames resolved);
in
{
  testStdlibEntireIsNixTool = {
    expr = {
      inherit (entire)
        category
        upgrade
        defaultEnable
        path
        ;
      inherit (entire.install) kind attr;
      packageIsFn = builtins.isFunction entire.install.package or null;
      inherit taskLeaves;
    };
    expected = {
      category = "vcs";
      upgrade = "flake";
      defaultEnable = false;
      kind = "nix";
      attr = "entire";
      packageIsFn = false;
      path = [
        "vcs"
        "entire"
      ];
      taskLeaves = [ ];
    };
  };
}
