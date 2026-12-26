# OBL-01–OBL-19: obligation providers, soft modes, and grace dates.
# Reuses the feature suites so each scenario has one definition.
harness@{ lib, stdlib, ... }:
let
  e2e = import ../lib/e2e.nix { inherit lib; };

  host = import ../lib/devenv-host.nix { inherit lib stdlib; };
  eval =
    extra:
    (lib.evalModules {
      modules = [
        { _module.args.pkgs = { }; }
        host
        { config = extra; }
        (stdlib.devenv.load {
          tools = [ ../fixtures/cross-layer/tools ];
          categories.lang.python.cross = { };
          obligations = [ { id = "acme.license"; } ];
        })
      ];
    }).config;
  today = "2026-06-15";
  state =
    extra:
    let
      cfg = eval (
        lib.recursiveUpdate {
          languages.python.enable = true;
          stdlib.policy.today = today;
        } extra
      );
      has = lib.hasInfix "acme.license";
    in
    {
      failed = lib.any (a: !a.assertion && has a.message) cfg.assertions;
      warnings = builtins.length (lib.filter (w: lib.hasPrefix "devenv-stdlib:" w && has w) cfg.warnings);
    };
  failed = {
    failed = true;
    warnings = 0;
  };
  passed = {
    failed = false;
    warnings = 0;
  };
  warned = {
    failed = false;
    warnings = 1;
  };
in
e2e.select harness [
  {
    file = ./stdlib/policy.nix;
    cases = {
      testObl01DefaultStrict = "testPolicyFailsClosedWithNothingEnabled";
      testObl04Waiver = "testPolicyWaiverClearsObligation";
      testObl05GlobalSoft = "testPolicyGlobalSoftWarns";
      testObl06FamilyWarn = "testPolicyFamilyWarn";
      testObl07FamilyOff = "testPolicyFamilyOff";
      testObl08FamilyStrictUnderGlobalSoft = "testPolicyFamilyStrictUnderGlobalSoft";
      testObl11GlobalGraceFuture = "testPolicyGlobalGracePasses";
      testObl12PrecedenceAndGlobalGracePast = "testPolicyResolvePrecedence";
      testObl13MetBeatsGrace = "testPolicyMetBeatsGrace";
      testObl14PerIdGraceBeatsFamilyStrict = "testPolicyPerIdGraceBeatsFamilyStrict";
      testObl18InvalidGraceDate = "testPolicyRejectsInvalidGraceDate";
      testObl19HardMessageStaysHard = "testPolicyHardMessageStaysHard";
    };
  }
  {
    file = ./stdlib/load.nix;
    cases = {
      testObl16ExtraObligationsAppend = "testLoadExtraObligations";
      testObl17ExtraObligationCollision = "testLoadProblemMessages";
    };
  }
]
// {
  testObl02MetViaProvides = {
    expr = {
      off = state { };
      on = state { tools.cross-a.enable = true; };
    };
    expected = {
      off = failed;
      on = passed;
    };
  };

  testObl03MetViaProvidedBy = {
    expr = state { stdlib.policy.acme.license.providedBy = [ "external license check" ]; };
    expected = passed;
  };

  testObl09PerIdGraceFuture = {
    expr = state { stdlib.policy.acme.license.graceUntil = "2026-07-01"; };
    expected = passed;
  };

  testObl10PerIdGracePast = {
    expr = {
      strict = state { stdlib.policy.acme.license.graceUntil = "2026-06-14"; };
      soft = state {
        stdlib.policy.acme = {
          mode = "warn";
          license.graceUntil = "2026-06-14";
        };
      };
    };
    expected = {
      strict = failed;
      soft = warned;
    };
  };

  testObl12GlobalGracePast = {
    expr = {
      strict = state { stdlib.policy.graceUntil = "2026-06-14"; };
      soft = state {
        stdlib.policy = {
          strict = false;
          graceUntil = "2026-06-14";
        };
      };
    };
    expected = {
      strict = failed;
      soft = warned;
    };
  };

  testObl15FamilyWarnBeatsGlobalStrict = {
    expr = state {
      stdlib.policy = {
        strict = true;
        acme.mode = "warn";
      };
    };
    expected = warned;
  };

  testObl18DatetimeRejected = {
    expr =
      (builtins.tryEval
        (eval { stdlib.policy.acme.license.graceUntil = "2026-07-01T00:00:00"; })
        .stdlib.policy.acme.license.graceUntil
      ).success;
    expected = false;
  };

  # OBL-19: the soft warning reuses openMessage once.
  testObl19SoftWarningOnce = {
    expr =
      let
        cfg = eval {
          languages.python.enable = true;
          stdlib.policy.acme.mode = "warn";
        };
      in
      lib.filter (lib.hasPrefix "devenv-stdlib:") cfg.warnings;
    expected = [
      (stdlib.policy.openMessage {
        open = [ { id = "acme.license"; } ];
        suggest = _: [ "tools.cross-a" ];
        soft = true;
      })
    ];
  };
}
