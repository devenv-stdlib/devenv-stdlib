# jj tool declaration shape.
{ stdlib, ... }:
let
  jj = (builtins.head (stdlib.mkTool.specs [ <devenv4monorepo/tools/vcs/jj.nix> ])).spec;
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
    };
  };
}
