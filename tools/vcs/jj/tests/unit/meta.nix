{ lib, ... }:
let
  stdlib = import <devenv4monorepo/stdlib> { inherit lib; };
  discovered = stdlib.mkTool.specs [ <devenv4monorepo/tools/vcs/jj.nix> ];
  byName = lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d) discovered);
  jj = byName."jj".spec;
in
{
  testStdlibJjIsNixTool = {
    expr = {
      inherit (jj)
        category
        upgrade
        defaultEnable
        path
        ;
      inherit (jj.install) kind attr;
      hasProject = jj ? project;
    };
    expected = {
      category = "vcs";
      upgrade = "flake";
      defaultEnable = false;
      kind = "nix";
      attr = "jujutsu";
      path = [
        "vcs"
        "jj"
      ];
      hasProject = true;
    };
  };
}
