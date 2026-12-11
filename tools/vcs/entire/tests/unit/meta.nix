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
  testStdlibEntireIsGithubReleaseTool = {
    expr = {
      inherit (entire)
        category
        upgrade
        defaultEnable
        path
        ;
      inherit (entire.install) kind;
      packageIsFn = builtins.isFunction entire.install.package or null;
      inherit taskLeaves;
    };
    expected = {
      category = "vcs";
      upgrade = "self";
      defaultEnable = false;
      kind = "binary";
      packageIsFn = true;
      path = [
        "vcs"
        "entire"
      ];
      taskLeaves = [ ];
    };
  };
}
