# devenv loader coverage for cache.mr-boxington (project-only).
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
            # Stub avoids fetchurl in unit eval.
            mr-boxington = "mbx-fixture";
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
  testCacheMrBoxingtonEnablesLocalTool = {
    expr =
      let
        cfg = eval {
          presets.cache.mr-boxington.enable = true;
          tasks."devenv:files" = { };
        };
        result = cfg.presets.cache.mr-boxington.result;
      in
      {
        inherit (cfg.presets.cache.mr-boxington) enable;
        inherit (result) applied includeTools;
        tool = cfg.tools.mr-boxington.enable;
        hasSetupTask = cfg.tasks ? "mr-boxington:setup";
        setupAfter = cfg.tasks."mr-boxington:setup".after;
        enterShellAfter = cfg.tasks."devenv:enterShell".after;
        hasDoctorTask = cfg.tasks ? "mr-boxington:doctor";
        hasGcTask = cfg.tasks ? "mr-boxington:gc";
        hasStatsTask = cfg.tasks ? "mr-boxington:stats";
        hasPackage = builtins.elem "mbx-fixture" cfg.packages;
        hasShim = lib.hasInfix "_mbx_shim" cfg.enterShell;
      };
    expected = {
      enable = true;
      applied = true;
      includeTools = [ "mr-boxington" ];
      tool = true;
      hasSetupTask = true;
      setupAfter = [ "devenv:files" ];
      enterShellAfter = [ "mr-boxington:setup" ];
      hasDoctorTask = true;
      hasGcTask = true;
      hasStatsTask = true;
      hasPackage = true;
      hasShim = true;
    };
  };

  testCacheMrBoxingtonAddsNoUnverifiedEdges = {
    expr =
      let
        cfg = eval {
          presets.cache.mr-boxington.enable = true;
          tasks."mise:install" = { };
          tasks."devenv:files" = { };
        };
      in
      {
        setupAfter = cfg.tasks."mr-boxington:setup".after;
        enterShellAfter = cfg.tasks."devenv:enterShell".after;
      };
    expected = {
      setupAfter = [ "devenv:files" ];
      enterShellAfter = [ "mr-boxington:setup" ];
    };
  };

  testCacheMrBoxingtonDefaultsOff = {
    expr =
      let
        cfg = eval { };
      in
      {
        enable = cfg.presets.cache.mr-boxington.enable;
        tool = cfg.tools.mr-boxington.enable;
        applied = cfg.presets.cache.mr-boxington.result.applied;
        hasSetupTask = cfg.tasks ? "mr-boxington:setup";
        hasDoctorTask = cfg.tasks ? "mr-boxington:doctor";
        hasPackage = builtins.elem "mbx-fixture" cfg.packages;
        hasShim = lib.hasInfix "_mbx_shim" cfg.enterShell;
      };
    expected = {
      enable = false;
      tool = false;
      applied = false;
      hasSetupTask = false;
      hasDoctorTask = false;
      hasPackage = false;
      hasShim = false;
    };
  };

  testCacheMrBoxingtonHasNoScopeOption = {
    expr =
      (builtins.tryEval (
        builtins.deepSeq
          (eval {
            presets.cache.mr-boxington.enable = true;
            presets.cache.mr-boxington.scope = "local";
          }).packages
          true
      )).success;
    expected = false;
  };
}
