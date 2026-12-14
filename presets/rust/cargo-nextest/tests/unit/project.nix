# devenv loader coverage for rust.cargo-nextest: on by default when Rust is
# available, inert otherwise, and still switchable off.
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
    languages = lib.mkOption {
      type = freeform;
      default = { };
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
    # rustfmt sets treefmt.config even while its preset is off.
    treefmt = lib.mkOption {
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
            cargo-nextest = "nextest-fixture";
            cargo-make = "make-fixture";
          };
        }
        {
          options = fixtureOptions;
          config = extra;
        }
      ]
      ++ devenvLoad.modulesFor {
        categoryRoots = [ <devenv4monorepo/presets/rust> ];
        tools = [ <devenv4monorepo/tools/lang/rust> ];
      };
    }).config;

  result =
    extra:
    let
      cfg = eval extra;
      preset = cfg.presets.rust.cargo-nextest;
    in
    {
      inherit (preset) enable;
      inherit (preset.result) applied triggered;
      tool = cfg.tools.cargo-nextest.enable;
      hasPackage = builtins.elem "nextest-fixture" cfg.packages;
      hasRunTask = cfg.tasks ? "cargo-nextest:run";
    };
in
{
  testRustCargoNextestOnByDefault = {
    expr = result { languages.rust.enable = true; };
    expected = {
      enable = true;
      applied = true;
      triggered = true;
      tool = true;
      hasPackage = true;
      hasRunTask = true;
    };
  };

  testRustCargoNextestInertWithoutRust = {
    expr = result { };
    expected = {
      enable = true;
      applied = false;
      triggered = false;
      tool = false;
      hasPackage = false;
      hasRunTask = false;
    };
  };

  testRustCargoNextestCanBeDisabled = {
    expr = result {
      languages.rust.enable = true;
      presets.rust.cargo-nextest.enable = false;
    };
    expected = {
      enable = false;
      applied = false;
      triggered = false;
      tool = false;
      hasPackage = false;
      hasRunTask = false;
    };
  };
}
