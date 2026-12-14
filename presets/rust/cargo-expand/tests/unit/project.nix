# devenv loader coverage for rust.cargo-expand: opt-in, inert without Rust.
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
            cargo-expand = "expand-fixture";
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
      preset = cfg.presets.rust.cargo-expand;
    in
    {
      inherit (preset) enable;
      inherit (preset.result) applied triggered;
      tool = cfg.tools."cargo-expand".enable;
      hasPackage = builtins.elem "expand-fixture" cfg.packages;
    };
in
{
  testRustCargoExpandOptIn = {
    expr = result {
      languages.rust.enable = true;
      presets.rust.cargo-expand.enable = true;
    };
    expected = {
      enable = true;
      applied = true;
      triggered = true;
      tool = true;
      hasPackage = true;
    };
  };

  testRustCargoExpandDefaultsOff = {
    expr = result { languages.rust.enable = true; };
    expected = {
      enable = false;
      applied = false;
      triggered = false;
      tool = false;
      hasPackage = false;
    };
  };

  testRustCargoExpandInertWithoutRust = {
    expr = result { presets.rust.cargo-expand.enable = true; };
    expected = {
      enable = true;
      applied = false;
      triggered = false;
      tool = false;
      hasPackage = false;
    };
  };
}
