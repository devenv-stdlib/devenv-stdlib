# lane tool declaration shape.
{ stdlib, ... }:
let
  lane = (builtins.head (stdlib.mkTool.specs [ <devenv4monorepo/tools/vcs/lane.nix> ])).spec;
in
{
  testStdlibLaneIsCatalogTool = {
    expr = {
      inherit (lane)
        category
        upgrade
        defaultEnable
        path
        ;
      inherit (lane.install) kind name;
    };
    expected = {
      category = "vcs";
      upgrade = "catalog";
      defaultEnable = false;
      kind = "catalog";
      name = "lane";
      path = [
        "vcs"
        "lane"
      ];
    };
  };
}
