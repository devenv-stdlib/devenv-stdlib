# devenv loader coverage for rust.mold: it turns on upstream's
# languages.rust.mold.enable on Linux, stays inert on Darwin and when Rust is
# off, and composes with rust.forge for the three compiler/linker combinations.
{ lib, ... }:
let
  devenvLoad = import <devenv4monorepo/stdlib/devenv.nix> { inherit lib; };

  freeform = lib.types.submodule {
    freeformType = lib.types.lazyAttrsOf lib.types.anything;
  };

  baseOptions = {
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
  };

  # A host that declares upstream's rust options, like a real devenv shell.
  # No freeformType: a freeform `languages` forces the whole submodule and
  # makes a preset that writes into it recurse through its own `when`.
  hostOptions = {
    languages = lib.mkOption {
      type = lib.types.submodule {
        options.rust = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
          };
          mold.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
          };
          lld.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
          };
          wild.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
          };
        };
      };
      default = { };
    };
  };

  # Only the platform differs between the two stubs.
  linuxPkgs = {
    stdenv.hostPlatform = {
      isLinux = true;
      system = "x86_64-linux";
    };
  };

  darwinPkgs = {
    stdenv.hostPlatform = {
      isLinux = false;
      system = "aarch64-darwin";
    };
  };

  eval =
    pkgs: extra:
    (lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        { options = baseOptions // hostOptions; }
        { config = extra; }
      ]
      ++ devenvLoad.modulesFor {
        categoryRoots = [ <devenv4monorepo/presets/rust> ];
        tools = [ <devenv4monorepo/tools/lang/rust> ];
      };
    }).config;

  rustOn = {
    languages.rust.enable = true;
    presets.rust.mold.enable = true;
  };

  # One row per compiler/linker combination: which presets applied and whether
  # upstream's mold option ended up enabled.
  combos =
    compilers: extra:
    let
      cfg = eval linuxPkgs (
        lib.recursiveUpdate (
          rustOn
          // {
            supported.rust.compilers = compilers;
          }
        ) extra
      );
    in
    {
      mold = cfg.presets.rust.mold.result.applied;
      forge = cfg.presets.rust.forge.result.applied;
      moldEnabled = cfg.languages.rust.mold.enable;
    };
in
{
  # Linux + Rust on: the preset applies and turns on upstream's option.
  testMoldOnLinux = {
    expr = combos [ "cargo" ] { };
    expected = {
      mold = true;
      forge = false;
      moldEnabled = true;
    };
  };

  # Rust off: category policy keeps the preset inert and the option stays at
  # its default (the fixture declares it, as a real host does).
  testMoldWithoutRust = {
    expr =
      let
        cfg = eval linuxPkgs {
          languages.rust.enable = false;
          presets.rust.mold.enable = true;
        };
      in
      {
        applied = cfg.presets.rust.mold.result.applied;
        enabled = cfg.languages.rust.mold.enable;
      };
    expected = {
      applied = false;
      enabled = false;
    };
  };

  # Darwin: the preset applies, but the value gate keeps the option false.
  testMoldInertOnDarwin = {
    expr =
      let
        cfg = eval darwinPkgs rustOn;
      in
      {
        applied = cfg.presets.rust.mold.result.applied;
        enabled = cfg.languages.rust.mold.enable;
      };
    expected = {
      applied = true;
      enabled = false;
    };
  };

  # The three combinations the requirement names: mold alone, forge alone,
  # both. forge's own preset still follows supported.rust.compilers.
  testMoldAndForgeCombinations = {
    expr = {
      moldOnly = combos [ "cargo" ] { };
      forgeOnly = combos [ "forge" ] {
        presets.rust.mold.enable = false;
        presets.rust.forge.enable = true;
      };
      both = combos [
        "cargo"
        "forge"
      ] { presets.rust.forge.enable = true; };
    };
    expected = {
      moldOnly = {
        mold = true;
        forge = false;
        moldEnabled = true;
      };
      forgeOnly = {
        mold = false;
        forge = true;
        moldEnabled = false;
      };
      both = {
        mold = true;
        forge = true;
        moldEnabled = true;
      };
    };
  };

  # Priority 1250: a consumer's plain definition wins.
  testMoldConsumerPlainOverrideWins = {
    expr =
      (eval linuxPkgs (
        rustOn
        // {
          languages.rust.mold.enable = false;
        }
      )).languages.rust.mold.enable;
    expected = false;
  };

  # Priority 1250: a consumer's mkDefault definition also wins.
  testMoldConsumerDefaultOverrideWins = {
    expr =
      (eval linuxPkgs (
        rustOn
        // {
          languages.rust.mold.enable = lib.mkDefault false;
        }
      )).languages.rust.mold.enable;
    expected = false;
  };

  # The realized decision, not a copy of the predicate: a category-policy veto
  # keeps mold off.
  testMoldFollowsPolicyOff = {
    expr =
      let
        cfg = eval linuxPkgs (
          rustOn
          // {
            stdlib.categories.policies.rust.mode = "off";
          }
        );
      in
      {
        applied = cfg.presets.rust.mold.result.applied;
        enabled = cfg.languages.rust.mold.enable;
      };
    expected = {
      applied = false;
      enabled = false;
    };
  };

  # A policy availability override applies the preset even without
  # languages.rust.enable, and mold follows it on.
  testMoldFollowsPolicyAvailableOverride = {
    expr =
      let
        cfg = eval linuxPkgs {
          presets.rust.mold.enable = true;
          stdlib.categories.policies.rust.available = true;
        };
      in
      {
        applied = cfg.presets.rust.mold.result.applied;
        enabled = cfg.languages.rust.mold.enable;
      };
    expected = {
      applied = true;
      enabled = true;
    };
  };

  # Opt-in by default: Rust on and the preset untouched must not apply.
  testMoldOffByDefault = {
    expr =
      let
        cfg = eval linuxPkgs { languages.rust.enable = true; };
      in
      {
        applied = cfg.presets.rust.mold.result.applied;
        enabled = cfg.languages.rust.mold.enable;
        presetOption = cfg.presets.rust.mold.enable;
      };
    expected = {
      applied = false;
      enabled = false;
      presetOption = false;
    };
  };

  # The module is imported with the preset off too: a consumer's plain
  # definition still wins over the framework's 1250.
  testMoldConsumerOverrideWithoutPreset = {
    expr = (eval linuxPkgs { languages.rust.mold.enable = true; }).languages.rust.mold.enable;
    expected = true;
  };

  # Same with mkDefault (1000): the consumer still wins over 1250.
  testMoldConsumerDefaultOverrideWithoutPreset = {
    expr =
      (eval linuxPkgs { languages.rust.mold.enable = lib.mkDefault true; }).languages.rust.mold.enable;
    expected = true;
  };

  # Enabling mold does not turn on the other explicit linkers. Upstream rejects
  # the combination, so the preset must leave them alone.
  testMoldLeavesOtherLinkersAlone = {
    expr =
      let
        cfg = eval linuxPkgs rustOn;
      in
      {
        inherit (cfg.languages.rust) mold lld wild;
      };
    expected = {
      mold.enable = true;
      lld.enable = false;
      wild.enable = false;
    };
  };
}
