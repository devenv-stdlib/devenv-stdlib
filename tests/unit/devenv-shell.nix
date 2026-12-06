# Production defaultRoots plus tools/, the module set modules/devenv.nix
# loads for `devenv shell`. Host options are the devenv surface that loader
# writes (assertions, enterShell, files, …). Forces preset realize.
{
  lib,
  ...
}:
let
  devenv = import ../../stdlib/devenv.nix { inherit lib; };
  pkgs = throw "devenv-shell test must not force pkgs";
  supported = import ../../stdlib/devenv-supported.nix;
  enableOpt = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
    };
  };
  host = {
    options = {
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
      name = lib.mkOption {
        type = lib.types.str;
        default = "devenv-shell";
      };
      packages = lib.mkOption {
        type = lib.types.listOf lib.types.raw;
        default = [ ];
      };
      env = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        default = { };
      };
      scripts = lib.mkOption {
        type = lib.types.lazyAttrsOf lib.types.anything;
        default = { };
      };
      files = lib.mkOption {
        type = lib.types.lazyAttrsOf lib.types.anything;
        default = { };
      };
      git-hooks = lib.mkOption {
        type = lib.types.lazyAttrsOf lib.types.anything;
        default = { };
      };
      treefmt = lib.mkOption {
        type = lib.types.lazyAttrsOf lib.types.anything;
        default = { };
      };
      processes = lib.mkOption {
        type = lib.types.lazyAttrsOf lib.types.anything;
        default = { };
      };
      languages = lib.genAttrs supported.languages (_: enableOpt);
      services = lib.genAttrs supported.services (_: enableOpt);
    };
  };
  cfg =
    (lib.evalModules {
      modules = [
        {
          _module.args.pkgs = pkgs;
        }
        host
      ]
      ++ devenv.load {
        presets = devenv.defaultRoots ../../presets;
        tools = [ ../../tools ];
      };
    }).config;
in
{
  testDevenvShellLoadsDefaultPresets = {
    expr = {
      mbxApplied = cfg.presets.cache.mr-boxington.result.applied;
      cleanerApplied = cfg.presets.cache.build-cleaner.result.applied;
      antiSlopApplied = cfg.presets.ci.github_actions.anti-slop.result.applied;
    };
    expected = {
      mbxApplied = false;
      cleanerApplied = false;
      antiSlopApplied = false;
    };
  };

  testDevenvShellDoesNotLoadRemovedPresetRoots = {
    expr = lib.filter (name: cfg.presets ? ${name}) [
      "ide"
      "host"
      "terminal"
    ];
    expected = [ ];
  };
}
