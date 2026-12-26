# Tool version gates (#216): parse/satisfies/assertMin helpers, the probe
# gate, and the single MSG-EXEC-DISABLED warning. No devenv evaluation.
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  messages = stdlib."assert".messages;
  v = stdlib.tool.version;

  spec =
    extra:
    {
      name = "demo";
      category = "scanners";
      install = {
        kind = "nix";
        attr = "hello";
      };
      upgrade = "flake";
    }
    // extra;

  # Fake pkgs: `hello` is derivation-shaped so lib.getExe resolves it.
  pkgs = {
    hello =
      (builtins.derivation {
        name = "fake-hello";
        system = builtins.currentSystem;
        builder = "/bin/sh";
      })
      // {
        meta.mainProgram = "hello";
      };
  };
in
{
  testParseCLIOutput = {
    expr = v.parse "ruff 0.5.7 (abc123)";
    expected = "0.5.7";
  };

  testParseDropsBuildMetadata = {
    expr = v.parse "1.2.3+build.5";
    expected = "1.2.3";
  };

  testParseKeepsPreRelease = {
    expr = v.parse "1.2.3-rc1";
    expected = "1.2.3-rc1";
  };

  testParseVowelPrefix = {
    expr = v.parse "v2.0.1";
    expected = "2.0.1";
  };

  testParseUnparsable = {
    expr = v.parse "no version here";
    expected = null;
  };

  testSatisfiesUnknownInstalled = {
    expr = v.satisfies {
      installed = null;
      min = "1.0.0";
    };
    expected = false;
  };

  testSatisfiesPreReleaseBelow = {
    expr = v.satisfies {
      installed = "1.2.3-rc1";
      min = "1.2.3";
    };
    expected = false;
  };

  testSatisfiesEqualWithPadding = {
    expr = v.satisfies {
      installed = "1.0";
      min = "1.0.0";
    };
    expected = true;
  };

  testSatisfiesPreReleaseOrder = {
    expr = v.satisfies {
      installed = "1.0.0-rc2";
      min = "1.0.0-rc1";
    };
    expected = true;
  };

  testAssertMinUsesLockedMessage = {
    expr =
      (v.assertMin {
        name = "demo";
        min = "2.0.0";
        installed = "1.9.0";
      }).message;
    expected = messages."MSG-MINVER".format {
      name = "demo";
      actual = "1.9.0";
      required = "2.0.0";
    };
  };

  testAssertMinUnknownInstalled = {
    expr =
      (v.assertMin {
        name = "demo";
        min = "2.0.0";
        installed = null;
      }).message;
    expected = messages."MSG-MINVER".format {
      name = "demo";
      actual = "<unknown>";
      required = "2.0.0";
    };
  };

  testGateOffWithoutExec = {
    expr = v.gate {
      execEnabled = false;
      inherit pkgs;
      spec = spec { minVersion = "2.0.0"; };
    };
    expected = [ ];
  };

  testGateEmptyWithoutMinVersion = {
    expr = v.gate {
      execEnabled = true;
      inherit pkgs;
      spec = spec { };
    };
    expected = [ ];
  };

  testGateProbesProgram = {
    expr = map (a: a.message) (
      v.gate {
        execEnabled = true;
        inherit pkgs;
        spec = spec { minVersion = "2.0.0"; };
        probe = _: _: "hello 2.1.0";
      }
    );
    expected = [
      (messages."MSG-MINVER".format {
        name = "demo";
        actual = "2.1.0";
        required = "2.0.0";
      })
    ];
  };

  testGateFailsClosedOnUnparsableProbe = {
    expr = map (a: a.assertion) (
      v.gate {
        execEnabled = true;
        inherit pkgs;
        spec = spec { minVersion = "2.0.0"; };
        probe = _: _: "no version";
      }
    );
    expected = [ false ];
  };

  testGateFailsClosedWithoutProgram = {
    expr = map (a: a.assertion) (
      v.gate {
        execEnabled = true;
        inherit pkgs;
        spec = spec {
          minVersion = "2.0.0";
          install = {
            kind = "project";
          };
        };
      }
    );
    expected = [ false ];
  };

  testDisabledWarningSingleSorted = {
    expr = v.disabledWarning {
      gated = [
        "b"
        "a"
      ];
      execEnabled = false;
    };
    expected = messages."MSG-EXEC-DISABLED".format {
      n = 2;
      names = "b, a";
      docsUrl = messages.docsUrlExec;
    };
  };

  testNoDisabledWarningWhenEnabled = {
    expr = v.disabledWarning {
      gated = [ "a" ];
      execEnabled = true;
    };
    expected = null;
  };

  # The default probe stores stdout before stderr, so a version mentioned in a
  # diagnostic on stderr cannot override the version printed on stdout.
  testProbeCapturesStdoutBeforeStderr = {
    expr =
      let
        row = builtins.head (
          v.gate {
            execEnabled = true;
            spec = spec { minVersion = "2.0.0"; };
            pkgs = pkgs // {
              runCommandLocal =
                _name: _env: script:
                if
                  lib.hasInfix "--version > probe-stdout 2> probe-stderr" script
                  && lib.hasInfix "cat probe-stdout" script
                  && lib.hasInfix "cat probe-stderr" script
                then
                  ../../fixtures/tool-version/at-least.txt
                else
                  throw "probe does not capture stdout and stderr separately";
            };
          }
        );
      in
      row.assertion;
    expected = true;
  };
}
