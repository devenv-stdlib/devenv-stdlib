# Exec asserts (#306): the effective-enable formula, argv validation, the
# single MSG-EXEC-DISABLED warning, the sandboxed run, and the loader wiring.
# Builds are injected: no command runs and no pkgs is forced unless a test
# turns exec asserts on.
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  execLib = import ../../../stdlib/assert/exec.nix { inherit lib; };
  messages = stdlib."assert".messages;
  devenvLoad = import ../../../stdlib/devenv.nix { inherit lib; };
  mock = import ../../lib/mock-framework.nix { inherit lib; };
  host = import ../../lib/devenv-host.nix { inherit lib stdlib; };

  fixtures = ../../fixtures/exec-asserts;
  # A builder shaped like pkgs.runCommandLocal: the fixture stands in for the
  # derivation output, so readFile sees exit / stdout.
  buildFrom =
    fixture: _name: _env: _script:
    fixtures + "/${fixture}";

  # The exec module alone, on a host with assertions.
  evalExec =
    {
      pkgs ? { },
      config ? { },
    }:
    (lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        {
          options.assertions = lib.mkOption {
            type = lib.types.listOf lib.types.anything;
            default = [ ];
          };
        }
        execLib.module
        { inherit config; }
      ];
    }).config;

  # The loader's modules over a devenv-like host, to see the one warning.
  evalLoaded =
    extra:
    (lib.evalModules {
      modules = [
        {
          _module.args.pkgs = {
            writeText = name: text: {
              inherit name text;
              outPath = "/tmp/${name}";
            };
          };
        }
        host
        extra
      ]
      ++ devenvLoad.modulesFor mock.loadArgs;
    }).config;

  # The same host with one gated tool from the fixture tree.
  evalGatedTool =
    extra:
    (lib.evalModules {
      modules = [
        { _module.args.pkgs = { }; }
        host
        extra
      ]
      ++ (devenvLoad.modulesFor { tools = [ ../../fixtures/exec-asserts/tools ]; });
    }).config;

  execWarnings = cfg: lib.filter (w: lib.hasPrefix "stdlib.assert.exec:" w) cfg.warnings;
in
{
  # effective enable = option || getEnv "STDLIB_ASSERT_EXEC_ENABLE" == "1".
  testEffectiveEnableFormula = {
    expr = {
      option = execLib.effectiveEnable {
        enable = true;
        getEnv = _: "0";
      };
      envOne = execLib.effectiveEnable {
        enable = false;
        getEnv = name: if name == "STDLIB_ASSERT_EXEC_ENABLE" then "1" else "";
      };
      off = execLib.effectiveEnable {
        enable = false;
        getEnv = _: "0";
      };
    };
    expected = {
      option = true;
      envOne = true;
      off = false;
    };
  };

  # Only the exact value 1 enables; CI is never consulted.
  testEnvExactness = {
    expr = {
      one = execLib.effectiveEnable {
        getEnv = _: "1";
      };
      trueString = execLib.effectiveEnable {
        getEnv = _: "true";
      };
      yes = execLib.effectiveEnable {
        getEnv = _: "yes";
      };
      space = execLib.effectiveEnable {
        getEnv = _: " 1";
      };
      empty = execLib.effectiveEnable {
        getEnv = _: "";
      };
      ciOnly = execLib.effectiveEnable {
        getEnv = name: if name == "CI" then "true" else "";
      };
    };
    expected = {
      one = true;
      trueString = false;
      yes = false;
      space = false;
      empty = false;
      ciOnly = false;
    };
  };

  # Argv only: a shell string, an empty list, or a non-string word is a problem.
  testArgvProblem = {
    expr = {
      shellString = execLib.argvProblem "a" "echo hi";
      empty = execLib.argvProblem "a" [ ];
      notAList = execLib.argvProblem "a" null;
      nonString = execLib.argvProblem "a" [
        "echo"
        1
      ];
      ok = execLib.argvProblem "a" [
        "echo"
        "hi"
      ];
      emptyWord = execLib.argvProblem "a" [
        "echo"
        ""
      ];
    };
    expected = {
      shellString = messages."MSG-EXEC-ARGV".format { name = "a"; };
      empty = messages."MSG-EXEC-ARGV".format { name = "a"; };
      notAList = messages."MSG-EXEC-ARGV".format { name = "a"; };
      nonString = messages."MSG-EXEC-ARGV".format { name = "a"; };
      ok = null;
      emptyWord = null;
    };
  };

  testCommandNamesSortedAndUnique = {
    expr = execLib.commandNames [
      {
        name = "b";
        argv = [ "b" ];
      }
      {
        name = "a";
        argv = [ "a" ];
      }
      {
        name = "b";
        argv = [ "bb" ];
      }
      [
        "c"
        "--flag"
      ]
    ];
    expected = [
      "a"
      "b"
      "c"
    ];
  };

  # One warning lists every configured-but-off name, sorted, with the locked
  # docs URL. None when enabled or when nothing is configured.
  testDisabledWarningOnce = {
    expr = {
      warn = execLib.disabledWarning {
        names = [
          "b"
          "a"
          "a"
        ];
        execEnabled = false;
      };
      enabled = execLib.disabledWarning {
        names = [ "a" ];
        execEnabled = true;
      };
      none = execLib.disabledWarning {
        names = [ ];
        execEnabled = false;
      };
    };
    expected = {
      warn = messages."MSG-EXEC-DISABLED".format {
        n = 2;
        names = "a, b";
        docsUrl = messages.docsUrlExec;
      };
      enabled = null;
      none = null;
    };
  };

  # The sandbox script runs argv as words (no shell re-parse of the argv) and
  # records the exit code instead of failing the build.
  testScriptOfQuotesArgv = {
    expr =
      let
        script = execLib.scriptOf [
          "echo"
          "a b"
          "$HOME"
        ];
      in
      {
        quoted = lib.hasInfix "'a b'" script;
        literal = lib.hasInfix "'$HOME'" script;
        recordsExit = lib.hasInfix "\"$out/exit\"" script;
        alwaysOk = lib.hasInfix "exit 0" script;
      };
    expected = {
      quoted = true;
      literal = true;
      recordsExit = true;
      alwaysOk = true;
    };
  };

  testRunReadsExitAndOutput = {
    expr = execLib.run {
      pkgs = { };
      name = "fail";
      argv = [ "false" ];
      build = buildFrom "fail";
    };
    expected = {
      code = 3;
      output = "boom\n";
    };
  };

  # An entry's packages become the sandbox build inputs (PATH), since the
  # sandbox starts bare.
  testRunPassesPackages = {
    expr = execLib.run {
      pkgs = { };
      name = "with-package";
      argv = [
        "jq"
        "--version"
      ];
      packages = [ "jq-fixture" ];
      build =
        _name: env: _script:
        if env.nativeBuildInputs == [ "jq-fixture" ] then
          fixtures + "/ok"
        else
          throw "packages not passed as nativeBuildInputs";
    };
    expected = {
      code = 0;
      output = "ok\n";
    };
  };

  # Assertion rows: exit 0 passes, non-zero fails with locked MSG-EXEC-FAIL.
  testAssertionRows = {
    expr = {
      ok = execLib.assertionOf {
        pkgs = { };
        name = "ok";
        argv = [ "true" ];
        build = buildFrom "ok";
      };
      fail = execLib.assertionOf {
        pkgs = { };
        name = "fail";
        argv = [ "false" ];
        build = buildFrom "fail";
      };
    };
    expected = {
      ok = {
        assertion = true;
        message = messages."MSG-EXEC-FAIL".format {
          name = "ok";
          code = 0;
        };
      };
      fail = {
        assertion = false;
        message = messages."MSG-EXEC-FAIL".format {
          name = "fail";
          code = 3;
        };
      };
    };
  };

  # Invalid argv throws MSG-EXEC-ARGV before any build.
  testInvalidArgvThrows = {
    expr = execLib.run {
      pkgs = throw "pkgs forced";
      name = "a";
      argv = "echo hi";
    };
    expectedError.type = "ThrownError";
    expectedError.msg = "stdlib[.]assert[.]exec: a: argv must be a non-empty list";
  };

  # The option module: defaults, no enableInCI, and the run/argv assertions.
  testModuleOptionDefaults = {
    expr =
      let
        cfg = evalExec { };
      in
      {
        enable = cfg.stdlib."assert".exec.enable;
        commands = cfg.stdlib."assert".exec.commands;
        noEnableInCI = !(cfg.stdlib."assert".exec ? enableInCI);
        assertions = cfg.assertions;
      };
    expected = {
      enable = false;
      commands = [ ];
      noEnableInCI = true;
      assertions = [ ];
    };
  };

  testModuleOffDoesNotRun = {
    expr =
      (evalExec {
        pkgs = throw "pkgs forced";
        config.stdlib."assert".exec.commands = [
          {
            name = "a";
            argv = [ "true" ];
          }
        ];
      }).assertions;
    expected = [ ];
  };

  testModuleEnabledRuns = {
    expr =
      let
        cfg = evalExec {
          pkgs.runCommandLocal = buildFrom "ok";
          config.stdlib."assert".exec = {
            enable = true;
            commands = [
              {
                name = "ok";
                argv = [ "true" ];
                packages = [ "dep-fixture" ];
              }
            ];
          };
        };
      in
      map (a: a.assertion) cfg.assertions;
    expected = [ true ];
  };

  # The module hands an entry's packages to the builder.
  testModulePassesPackages = {
    expr =
      let
        cfg = evalExec {
          pkgs.runCommandLocal =
            _name: env: _script:
            if env.nativeBuildInputs == [ "dep-fixture" ] then
              fixtures + "/ok"
            else
              throw "packages not passed as nativeBuildInputs";
          config.stdlib."assert".exec = {
            enable = true;
            commands = [
              {
                name = "ok";
                argv = [ "true" ];
                packages = [ "dep-fixture" ];
              }
            ];
          };
        };
      in
      map (a: a.assertion) cfg.assertions;
    expected = [ true ];
  };

  testModuleEnabledFailingCommand = {
    expr =
      let
        cfg = evalExec {
          pkgs.runCommandLocal = buildFrom "fail";
          config.stdlib."assert".exec = {
            enable = true;
            commands = [
              {
                name = "fail";
                argv = [ "false" ];
              }
            ];
          };
        };
      in
      map (a: a.message) (lib.filter (a: !a.assertion) cfg.assertions);
    expected = [
      (messages."MSG-EXEC-FAIL".format {
        name = "fail";
        code = 3;
      })
    ];
  };

  testModuleShellStringFailsArgv = {
    expr =
      let
        cfg = evalExec {
          config.stdlib."assert".exec.commands = [ "echo hi" ];
        };
      in
      map (a: a.message) (lib.filter (a: !a.assertion) cfg.assertions);
    expected = [ (messages."MSG-EXEC-ARGV".format { name = "<unnamed>"; }) ];
  };

  # The loader emits one MSG-EXEC-DISABLED for several configured commands,
  # and none when exec is enabled or nothing is configured.
  testLoaderWarnsOnceForCommands = {
    expr =
      let
        twoOff = execWarnings (evalLoaded {
          stdlib."assert".exec.commands = [
            {
              name = "b";
              argv = [ "true" ];
            }
            {
              name = "a";
              argv = [ "true" ];
            }
          ];
        });
        enabled = execWarnings (evalLoaded {
          stdlib."assert".exec = {
            enable = true;
            commands = [
              {
                name = "a";
                argv = [ "true" ];
              }
            ];
          };
        });
        empty = execWarnings (evalLoaded { });
      in
      {
        twoOff = map (
          w:
          w == messages."MSG-EXEC-DISABLED".format {
            n = 2;
            names = "a, b";
            docsUrl = messages.docsUrlExec;
          }
        ) twoOff;
        enabled = enabled;
        empty = empty;
      };
    expected = {
      twoOff = [ true ];
      enabled = [ ];
      empty = [ ];
    };
  };

  # A gated tool counts in the same single warning: the message is one list of
  # sorted names, commands and tools together (EXE-05).
  testLoaderWarnsOnceForGatedTool = {
    expr =
      let
        gated = execWarnings (evalGatedTool {
          tools.demo.enable = true;
        });
        both = execWarnings (evalGatedTool {
          tools.demo.enable = true;
          stdlib."assert".exec.commands = [
            {
              name = "aaa";
              argv = [ "true" ];
            }
          ];
        });
      in
      {
        gated = map (
          w:
          w == messages."MSG-EXEC-DISABLED".format {
            n = 1;
            names = "demo";
            docsUrl = messages.docsUrlExec;
          }
        ) gated;
        both = map (
          w:
          w == messages."MSG-EXEC-DISABLED".format {
            n = 2;
            names = "aaa, demo";
            docsUrl = messages.docsUrlExec;
          }
        ) both;
      };
    expected = {
      gated = [ true ];
      both = [ true ];
    };
  };
}
