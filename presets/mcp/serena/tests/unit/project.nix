# devenv loader coverage for mcp.serena: the preset enables the tool, which
# generates .serena/project.yml; the preset is off by default.
{ lib, ... }:
let
  devenvLoad = import <devenv4monorepo/stdlib/devenv.nix> { inherit lib; };

  fileSpec = lib.types.submodule {
    freeformType = lib.types.lazyAttrsOf lib.types.anything;
  };

  freeform = lib.types.submodule {
    freeformType = lib.types.lazyAttrsOf lib.types.anything;
  };

  fixtureOptions = {
    name = lib.mkOption {
      type = lib.types.str;
      default = "fixture";
    };
    packages = lib.mkOption {
      type = lib.types.listOf lib.types.anything;
      default = [ ];
    };
    assertions = lib.mkOption {
      type = lib.types.listOf lib.types.anything;
      default = [ ];
    };
    warnings = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };
    enterShell = lib.mkOption {
      type = lib.types.lines;
      default = "";
    };
    tasks = lib.mkOption {
      type = freeform;
      default = { };
    };
    scripts = lib.mkOption {
      type = lib.types.attrsOf freeform;
      default = { };
    };
    files = lib.mkOption {
      type = lib.types.attrsOf fileSpec;
      default = { };
    };
  };

  eval =
    extra:
    (lib.evalModules {
      modules = [
        { _module.args.pkgs = { }; }
        {
          options = fixtureOptions;
          config = extra;
        }
        { stdlib.report.enable = false; }
      ]
      ++ devenvLoad.modulesFor {
        categoryRoots = [ <devenv4monorepo/presets/mcp> ];
        tools = [ <devenv4monorepo/tools/mcp> ];
      };
    }).config;
in
{
  testMcpSerenaEnablesTool = {
    expr =
      let
        cfg = eval { presets.mcp.serena.enable = true; };
        result = cfg.presets.mcp.serena.result;
      in
      {
        inherit (cfg.presets.mcp.serena) enable;
        inherit (result) applied includeTools;
        tool = cfg.tools.serena.enable;
        hasConfig = cfg.files ? ".serena/project.yml";
      };
    expected = {
      enable = true;
      applied = true;
      includeTools = [ "serena" ];
      tool = true;
      hasConfig = true;
    };
  };

  testMcpSerenaDefaultsOff = {
    expr =
      let
        cfg = eval { };
      in
      {
        inherit (cfg.presets.mcp.serena) enable;
        inherit (cfg.presets.mcp.serena.result) applied;
        tool = cfg.tools.serena.enable;
        hasConfig = cfg.files ? ".serena/project.yml";
      };
    expected = {
      enable = false;
      applied = false;
      tool = false;
      hasConfig = false;
    };
  };
}
