# devenv loader coverage for rust.tuist: the preset applies only while Rust is
# available, and applying it enables the tool leaf, installs the fixture and
# exports TUIST_CARGO_EXECUTABLE.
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

  # Stub the tuist release derivation so the eval stays offline.
  eval =
    extra:
    let
      parts = if builtins.isList extra then extra else [ extra ];
    in
    (lib.evalModules {
      modules = [
        {
          _module.args.pkgs = {
            tuist = "tuist-fixture";
          };
        }
        { options = fixtureOptions; }
      ]
      ++ map (config: { inherit config; }) parts
      ++ devenvLoad.modulesFor {
        categoryRoots = [ <devenv4monorepo/presets/rust> ];
        tools = [ <devenv4monorepo/tools/lang/rust> ];
      };
    }).config;

  rustOn = {
    languages.rust.enable = true;
    presets.rust.supported.enable = true;
    presets.rust.tuist.enable = true;
    # Default-on Cargo plugins are out of scope here.
    presets.rust.cargo-nextest.enable = false;
    presets.rust.cargo-make.enable = false;
  };

  summary = cfg: {
    applied = cfg.presets.rust.tuist.result.applied;
    tool = cfg.tools.tuist.enable;
    inherit (cfg) packages;
    cargoExecutable = lib.hasInfix "TUIST_CARGO_EXECUTABLE" cfg.enterShell;
  };
in
{
  # The preset is off by default even when Rust is available.
  testRustTuistDefaultOff = {
    expr = summary (eval {
      languages.rust.enable = true;
      presets.rust.supported.enable = true;
      presets.rust.cargo-nextest.enable = false;
      presets.rust.cargo-make.enable = false;
    });
    expected = {
      applied = false;
      tool = false;
      packages = [ ];
      cargoExecutable = false;
    };
  };

  # Enabled without Rust: the `when` keeps it inert.
  testRustTuistDoesNotApplyWithoutRust = {
    expr = summary (eval {
      presets.rust.tuist.enable = true;
      presets.rust.cargo-nextest.enable = false;
      presets.rust.cargo-make.enable = false;
    });
    expected = {
      applied = false;
      tool = false;
      packages = [ ];
      cargoExecutable = false;
    };
  };

  # Enabled with Rust: the tool leaf turns on with the fixture package and the
  # shell points Tuist at this shell's cargo.
  testRustTuistAppliesWithRust = {
    expr = summary (eval rustOn);
    expected = {
      applied = true;
      tool = true;
      packages = [ "tuist-fixture" ];
      cargoExecutable = true;
    };
  };
}
