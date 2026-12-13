# The framework catalog as the published loader returns it, the module
# modules/devenv.nix imports for `devenv shell`. Host options are the devenv
# surface that loader writes (assertions, enterShell, files, …). Forces
# preset realize.
{
  lib,
  ...
}:
let
  stdlib = import ../../stdlib { inherit lib; };
  pkgs = throw "devenv-shell test must not force pkgs";
  supported = stdlib.devenvSupported;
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
      # modules/linters (through load) overrides devenv:treefmt:run.
      tasks = lib.mkOption {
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
        (stdlib.devenv.load { })
      ];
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

  testTreefmtExcludesCopierAnswers = {
    expr = lib.all (path: lib.elem path cfg.treefmt.config.settings.global.excludes) [
      ".copier-answers*.yml"
      "**/.copier-answers*.yml"
    ];
    expected = true;
  };
}
