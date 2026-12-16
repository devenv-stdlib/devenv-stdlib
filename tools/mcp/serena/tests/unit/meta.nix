{ lib, ... }:
let
  stdlib = import <devenv4monorepo/stdlib> { inherit lib; };
  discovered = stdlib.mkTool.specs [ <devenv4monorepo/tools/mcp/serena.nix> ];
  byName = lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d) discovered);
  serena = byName."serena".spec;
in
{
  testMcpSerenaIsProjectInstall = {
    expr = {
      inherit (serena)
        category
        defaultEnable
        path
        upgrade
        ;
      inherit (serena.install) kind;
      hasOptions = serena ? options;
      hasProject = serena ? project;
    };
    expected = {
      category = "mcp";
      defaultEnable = false;
      kind = "project";
      path = [
        "mcp"
        "serena"
      ];
      upgrade = "none";
      hasOptions = true;
      hasProject = true;
    };
  };
}
