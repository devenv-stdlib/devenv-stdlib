# devenv loader coverage for cache.build-cleaner (project-only).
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
    # devenv.load always imports `lower` (writes the Serena project file).
    files = lib.mkOption {
      type = lib.types.attrsOf freeform;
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
            build-cleaner = "build-cleaner-fixture";
          };
        }
        {
          options = fixtureOptions;
          config = extra;
        }
      ]
      ++ devenvLoad.modulesFor {
        categoryRoots = [ <devenv4monorepo/presets/cache> ];
        tools = [ <devenv4monorepo/tools/cache> ];
      };
    }).config;
in
{
  testCacheBuildCleanerEnablesLocalTool = {
    expr =
      let
        cfg = eval { presets.cache.build-cleaner.enable = true; };
        result = cfg.presets.cache.build-cleaner.result;
      in
      {
        inherit (cfg.presets.cache.build-cleaner) enable;
        inherit (result) applied includeTools;
        tool = cfg.tools.build-cleaner.enable;
        hasPackage = builtins.elem "build-cleaner-fixture" cfg.packages;
        hasDryRunTask = cfg.tasks ? "build-cleaner:dry-run";
      };
    expected = {
      enable = true;
      applied = true;
      includeTools = [ "build-cleaner" ];
      tool = true;
      hasPackage = true;
      hasDryRunTask = true;
    };
  };

  testCacheBuildCleanerDefaultsOff = {
    expr =
      let
        cfg = eval { };
      in
      {
        enable = cfg.presets.cache.build-cleaner.enable;
        tool = cfg.tools.build-cleaner.enable;
        applied = cfg.presets.cache.build-cleaner.result.applied;
        hasPackage = builtins.elem "build-cleaner-fixture" cfg.packages;
        hasDryRunTask = cfg.tasks ? "build-cleaner:dry-run";
      };
    expected = {
      enable = false;
      tool = false;
      applied = false;
      hasPackage = false;
      hasDryRunTask = false;
    };
  };

  testCacheBuildCleanerHasNoScopeOption = {
    expr =
      (builtins.tryEval (
        builtins.deepSeq
          (eval {
            presets.cache.build-cleaner.enable = true;
            presets.cache.build-cleaner.scope = "local";
          }).packages
          true
      )).success;
    expected = false;
  };
}
