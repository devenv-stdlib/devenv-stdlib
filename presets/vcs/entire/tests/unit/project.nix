# devenv loader coverage for vcs.entire (project-only).
{ lib, ... }:
let
  devenvLoad = import <devenv4monorepo/stdlib/devenv.nix> { inherit lib; };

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
  };

  eval =
    extra:
    (lib.evalModules {
      modules = [
        {
          _module.args.pkgs = {
            entire = "entire-fixture";
          };
        }
        {
          options = fixtureOptions;
          config = extra;
        }
      ]
      ++ devenvLoad.modulesFor {
        categoryRoots = [ <devenv4monorepo/presets/vcs> ];
        tools = [ <devenv4monorepo/tools/vcs> ];
      };
    }).config;
in
{
  testVcsEntireEnablesLocalTool = {
    expr =
      let
        cfg = eval { presets.vcs.entire.enable = true; };
        result = cfg.presets.vcs.entire.result;
      in
      {
        inherit (cfg.presets.vcs.entire) enable;
        inherit (result) applied includeTools;
        tool = cfg.tools.entire.enable;
        hasPackage = builtins.elem "entire-fixture" cfg.packages;
      };
    expected = {
      enable = true;
      applied = true;
      includeTools = [ "entire" ];
      tool = true;
      hasPackage = true;
    };
  };

  testVcsEntireDefaultsOff = {
    expr =
      let
        cfg = eval { };
      in
      {
        enable = cfg.presets.vcs.entire.enable;
        tool = cfg.tools.entire.enable;
        applied = cfg.presets.vcs.entire.result.applied;
        hasPackage = builtins.elem "entire-fixture" cfg.packages;
      };
    expected = {
      enable = false;
      tool = false;
      applied = false;
      hasPackage = false;
    };
  };

  testVcsEntireHasNoScopeOption = {
    expr =
      (builtins.tryEval (
        builtins.deepSeq
          (eval {
            presets.vcs.entire.enable = true;
            presets.vcs.entire.scope = "local";
          }).packages
          true
      )).success;
    expected = false;
  };
}
