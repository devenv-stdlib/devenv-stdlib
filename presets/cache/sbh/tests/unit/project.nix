# devenv loader coverage for cache.sbh (project-only).
#
# The preset is default-on and gated on Rust availability, so these cases pin
# both halves: no Rust means inert, Rust (via languages.rust.enable or the
# categoryPolicies override) means the tool, the package and the daemon
# process all appear without the consumer naming them.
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
    # devenv's process registry; the tool leaf writes here only when the host
    # declares it, so the fixture has to opt in to cover the daemon.
    processes = lib.mkOption {
      type = lib.types.attrsOf freeform;
      default = { };
    };
    languages = lib.mkOption {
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
            sbh = "sbh-fixture";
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

  summarize = cfg: {
    inherit (cfg.presets.cache.sbh) enable;
    inherit (cfg.presets.cache.sbh.result) applied;
    tool = cfg.tools.sbh.enable;
    hasPackage = builtins.elem "sbh-fixture" cfg.packages;
    hasDaemon = cfg.processes ? sbh;
    hasDoctorTask = cfg.tasks ? "sbh:doctor";
    hasStatusTask = cfg.tasks ? "sbh:status";
  };
in
{
  # Default-on: the option is true out of the box, but with no Rust the `when`
  # gate leaves the preset inert and nothing reaches the shell.
  testCacheSbhInertWithoutRust = {
    expr = summarize (eval { });
    expected = {
      enable = true;
      applied = false;
      tool = false;
      hasPackage = false;
      hasDaemon = false;
      hasDoctorTask = false;
      hasStatusTask = false;
    };
  };

  testCacheSbhAppliesWhenRustEnabled = {
    expr = summarize (eval {
      languages.rust.enable = true;
    });
    expected = {
      enable = true;
      applied = true;
      tool = true;
      hasPackage = true;
      hasDaemon = true;
      hasDoctorTask = true;
      hasStatusTask = true;
    };
  };

  # (2.0 dropped the flat stdlib.categoryPolicies override; languages.rust is
  # the trigger, covered above.)

  testCacheSbhOptOut = {
    expr = summarize (eval {
      languages.rust.enable = true;
      presets.cache.sbh.enable = false;
    });
    expected = {
      enable = false;
      applied = false;
      tool = false;
      hasPackage = false;
      hasDaemon = false;
      hasDoctorTask = false;
      hasStatusTask = false;
    };
  };

  # tools.sbh.daemon = false keeps the CLI and the tasks, drops the process.
  testCacheSbhDaemonCanBeDisabled = {
    expr = summarize (eval {
      languages.rust.enable = true;
      tools.sbh.daemon = false;
    });
    expected = {
      enable = true;
      applied = true;
      tool = true;
      hasPackage = true;
      hasDaemon = false;
      hasDoctorTask = true;
      hasStatusTask = true;
    };
  };

  testCacheSbhDaemonRunsTheMonitoringLoop = {
    expr =
      let
        cfg = eval { languages.rust.enable = true; };
      in
      lib.hasInfix "sbh daemon --config" cfg.processes.sbh.exec;
    expected = true;
  };
}
