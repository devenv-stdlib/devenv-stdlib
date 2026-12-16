# devenv loader coverage for scanners.trivy: opt-in, selects the tool,
# enables the trivy linter and adds the package.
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
    git-hooks.hooks = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = { };
    };
    linters = lib.mkOption {
      type = freeform;
      default = { };
    };
    files = lib.mkOption {
      type = lib.types.attrsOf freeform;
      default = { };
    };
    scripts = lib.mkOption {
      type = lib.types.attrsOf freeform;
      default = { };
    };
    tasks = lib.mkOption {
      type = freeform;
      default = { };
    };
  };

  eval =
    extra:
    (lib.evalModules {
      modules = [
        {
          _module.args.pkgs = {
            trivy = "trivy-fixture";
          };
        }
        {
          options = fixtureOptions;
          config = extra;
        }
      ]
      ++ devenvLoad.modulesFor {
        categoryRoots = [ <devenv4monorepo/presets/scanners> ];
        tools = [ <devenv4monorepo/tools/scanners> ];
      };
    }).config;

  result =
    extra:
    let
      cfg = eval extra;
      preset = cfg.presets.scanners.trivy;
    in
    {
      inherit (preset) enable;
      inherit (preset.result) applied triggered;
      tool = cfg.tools.trivy.enable;
      linter = cfg.linters.trivy.enable or false;
      hasPackage = builtins.elem "trivy-fixture" cfg.packages;
    };
in
{
  testScannersTrivyOptIn = {
    expr = result { presets.scanners.trivy.enable = true; };
    expected = {
      enable = true;
      applied = true;
      triggered = true;
      tool = true;
      linter = true;
      hasPackage = true;
    };
  };

  testScannersTrivyDefaultsOff = {
    expr = result { };
    expected = {
      enable = false;
      applied = false;
      triggered = false;
      tool = false;
      linter = false;
      hasPackage = false;
    };
  };
}
