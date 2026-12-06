# devenv loader coverage: the profiler leaves install into the devenv shell.
{ lib, ... }:
let
  devenvLoad = import <devenv4monorepo/stdlib/devenv.nix> { inherit lib; };

  freeform = lib.types.submodule {
    freeformType = lib.types.lazyAttrsOf lib.types.anything;
  };

  hostOptions = {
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
    # devenv.load always imports `lower` (writes the Serena project file).
    files = lib.mkOption {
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
            cargo-valgrind = "cargo-valgrind-fixture";
            valgrind = "valgrind-fixture";
          };
        }
        {
          options = hostOptions;
          config = extra;
        }
      ]
      ++ devenvLoad.load {
        presets = [ ];
        tools = [ <devenv4monorepo/tools/profilers> ];
      };
    }).config;
in
{
  testCargoValgrindInstallsIntoShellWithValgrind = {
    expr =
      let
        off = eval { };
        on = eval { tools.cargo-valgrind.enable = true; };
      in
      {
        offPackages = off.packages;
        valgrind = on.tools.valgrind.enable;
        onPackages = lib.sort (a: b: a < b) on.packages;
        failed = lib.filter (a: !a.assertion) on.assertions;
      };
    expected = {
      offPackages = [ ];
      valgrind = true;
      onPackages = [
        "cargo-valgrind-fixture"
        "valgrind-fixture"
      ];
      failed = [ ];
    };
  };
}
