# EXE-01–EXE-13: opt-in execution assertions.
# Reuses the feature suites so each scenario has one definition.
harness@{ lib, stdlib, ... }:
let
  e2e = import ../lib/e2e.nix { inherit lib; };

  execLib = import ../../stdlib/assert/exec.nix { inherit lib; };
  host = import ../lib/devenv-host.nix { inherit lib stdlib; };
  commands = [
    {
      name = "network";
      argv = [
        "curl"
        "https://example.com"
      ];
    }
  ];
  eval =
    pkgs: modules:
    lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        host
        { config.stdlib."assert".exec = { inherit commands; }; }
        (stdlib.devenv.load { })
      ]
      ++ modules;
    };
  warnings = cfg: lib.filter (lib.hasPrefix "stdlib.assert.exec:") cfg.warnings;
  execRows = cfg: lib.filter (a: lib.hasPrefix "stdlib.assert.exec:" a.message) cfg.assertions;
  disabled = "stdlib.assert.exec: 1 command(s) configured but disabled (default off for security on a tempered codebase): network. Enable with stdlib.assert.exec.enable = true, devenv.local.nix, or STDLIB_ASSERT_EXEC_ENABLE=1. Why: https://devenv-stdlib.github.io/devenv-stdlib/#exec-asserts-and-tempered-codebases";
in
e2e.select harness [
  {
    file = ./stdlib/exec-asserts.nix;
    cases = {
      testExe01EmptyDefault = "testModuleOptionDefaults";
      testExe02ConfiguredButOff = "testModuleOffDoesNotRun";
      testExe03EnvEnable = "testEffectiveEnableFormula";
      testExe04EnvExactValue = "testEnvExactness";
      testExe10DisabledLoaderWarningForGatedTool = "testLoaderWarnsOnceForGatedTool";
      testExe07EnabledFailure = "testModuleEnabledFailingCommand";
      testExe08EnabledSuccess = "testModuleEnabledRuns";
      testExe09InvalidArgv = "testArgvProblem";
      testExe10DisabledOnce = "testLoaderWarnsOnceForCommands";
    };
  }
]
// {
  testExe05AmbientCiDoesNotEnable = {
    expr =
      let
        enabled = execLib.effectiveEnable {
          enable = false;
          getEnv =
            name:
            {
              CI = "true";
              GITHUB_ACTIONS = "true";
            }
            .${name} or "";
        };
        cfg =
          (eval {
            runCommandLocal =
              name: _: _:
              throw "unexpected command execution: ${name}";
          } [ { config.env.CI = "true"; } ]).config;
      in
      {
        inherit enabled;
        warning = execLib.disabledWarning {
          names = [ "network" ];
          execEnabled = enabled;
        };
        rows = execRows cfg;
        warnings = warnings cfg;
      };
    expected = {
      enabled = false;
      warning = disabled;
      rows = [ ];
      warnings = [ disabled ];
    };
  };

  # EXE-06: a local module merged into the consumer enables the command.
  testExe06LocalModuleEnables = {
    expr =
      let
        cfg =
          (eval {
            runCommandLocal =
              _: _: _:
              ../fixtures/exec-asserts/ok;
          } [ ../fixtures/exec-asserts/devenv.local.nix ]).config;
      in
      {
        enable = cfg.stdlib."assert".exec.enable;
        rows = map (a: a.assertion) (execRows cfg);
        warnings = warnings cfg;
      };
    expected = {
      enable = true;
      rows = [ true ];
      warnings = [ ];
    };
  };

  testExe11DisabledWarningDocsUrl = {
    expr = warnings (eval { } [ ]).config;
    expected = [ disabled ];
  };

  # EXE-12: the command is an ordinary sandboxed build, and a network failure
  # becomes MSG-EXEC-FAIL.
  testExe12NoNetwork = {
    expr =
      let
        captured =
          name: env: script:
          if
            env == { } && lib.hasPrefix "stdlib-exec-" name && lib.hasInfix (lib.escapeShellArg "curl") script
          then
            ../fixtures/exec-asserts/fail
          else
            throw "unexpected sandbox configuration: ${builtins.toJSON env}";
        cfg =
          (eval { runCommandLocal = captured; } [
            ../fixtures/exec-asserts/devenv.local.nix
          ]).config;
      in
      execRows cfg;
    expected = [
      {
        assertion = false;
        message = "stdlib.assert.exec: network failed with exit code 3";
      }
    ];
  };

  testExe13NoEnableInCiOption = {
    expr = builtins.attrNames (eval { } [ ]).options.stdlib."assert".exec;
    expected = [
      "commands"
      "enable"
    ];
  };
}
