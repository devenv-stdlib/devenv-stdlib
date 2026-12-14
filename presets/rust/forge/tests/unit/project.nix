# devenv loader coverage for rust.forge: supported.rust.compilers selects it,
# and both cargo and forge can be on at once. The default stays cargo.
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

  # Stub the forge release derivation so the eval stays offline.
  eval =
    extra:
    let
      parts = if builtins.isList extra then extra else [ extra ];
    in
    (lib.evalModules {
      modules = [
        {
          _module.args.pkgs = {
            rust-forge = "forge-fixture";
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
    presets.rust.forge.enable = true;
    # Default-on Cargo plugins are out of scope here.
    presets.rust.cargo-nextest.enable = false;
    presets.rust.cargo-make.enable = false;
  };

  selected =
    compilers:
    let
      cfg = eval (
        rustOn
        // {
          supported.rust.compilers = compilers;
        }
      );
    in
    {
      inherit (cfg.supported.rust) compilers;
      applied = cfg.presets.rust.forge.result.applied;
      tool = cfg.tools.forge.enable;
      inherit (cfg) packages;
    };
in
{
  # No compiler list set: the rust toolchain stays cargo/rustc and forge is not
  # installed, even with the forge preset enabled.
  testRustCompilerDefaultStaysCargo = {
    expr =
      let
        cfg = eval {
          languages.rust.enable = true;
          presets.rust.supported.enable = true;
          presets.rust.forge.enable = true;
          presets.rust.cargo-nextest.enable = false;
          presets.rust.cargo-make.enable = false;
        };
      in
      {
        inherit (cfg.supported.rust) compilers;
        applied = cfg.presets.rust.forge.result.applied;
        tool = cfg.tools.forge.enable;
        inherit (cfg) packages;
      };
    expected = {
      compilers = [ "cargo" ];
      applied = false;
      tool = false;
      packages = [ ];
    };
  };

  testRustCompilerCargoAlone = {
    expr = selected [ "cargo" ];
    expected = {
      compilers = [ "cargo" ];
      applied = false;
      tool = false;
      packages = [ ];
    };
  };

  testRustCompilerForgeAlone = {
    expr = selected [ "forge" ];
    expected = {
      compilers = [ "forge" ];
      applied = true;
      tool = true;
      packages = [ "forge-fixture" ];
    };
  };

  # Both frontends: cargo stays the base toolchain and forge is added beside it.
  testRustCompilerCargoAndForgeTogether = {
    expr = selected [
      "cargo"
      "forge"
    ];
    expected = {
      compilers = [
        "cargo"
        "forge"
      ];
      applied = true;
      tool = true;
      packages = [ "forge-fixture" ];
    };
  };

  # Two modules each list part of the set; entries merge once, first-seen.
  testRustCompilerListsMerge = {
    expr =
      (eval [
        {
          languages.rust.enable = true;
          presets.rust.supported.enable = true;
          supported.rust.compilers = [ "cargo" ];
        }
        { supported.rust.compilers = [ "forge" ]; }
      ]).supported.rust.compilers;
    expected = [
      "cargo"
      "forge"
    ];
  };

  # forge is pointed at this shell's toolchain; without forge in the list
  # the shell hook stays out.
  testRustForgePinsShellToolchain = {
    expr =
      let
        on = eval (
          rustOn
          // {
            supported.rust.compilers = [
              "cargo"
              "forge"
            ];
          }
        );
        off = eval rustOn;
      in
      {
        cargo = lib.hasInfix "FORGE_CARGO" on.enterShell;
        rustc = lib.hasInfix "FORGE_RUSTC" on.enterShell;
        absent = !(lib.hasInfix "FORGE_CARGO" off.enterShell);
      };
    expected = {
      cargo = true;
      rustc = true;
      absent = true;
    };
  };
}
