# Fail-closed obligations: with nothing enabled, applicable ids are open;
# enabling a provider or writing a waiver clears them (decision 12 / I12–I13).
# Soft knobs (#225): family modes, dated grace and the global strict switch.
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  inherit (stdlib) policy;
  host = import ../../lib/devenv-host.nix { inherit lib stdlib; };
  pkgs = {
    commitlint = "/commitlint";
    gitleaks = "/gitleaks";
    proselint = "/proselint";
    taplo = "/taplo";
    lychee = {
      outPath = "/lychee";
      meta.mainProgram = "lychee";
    };
    writeShellScriptBin = name: _: "/${name}";
  };

  eval =
    extra:
    lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        host
        { config = extra; }
        (stdlib.devenv.load { })
      ];
    };

  failedMessages = e: map (a: a.message) (lib.filter (a: !a.assertion) e.config.assertions);
  # The loader also reports a stdlib status line; obligation messages are the
  # ones with the framework prefix.
  obligationWarnings = e: lib.filter (w: lib.hasPrefix "devenv-stdlib: " w) e.config.warnings;
  names = needle: strings: lib.any (s: lib.hasInfix needle s) strings;
  fails = e: needle: names needle (failedMessages e);
  warns = e: needle: names needle (obligationWarnings e);
  occurrences = needle: haystack: builtins.length (lib.splitString needle haystack) - 1;

  # One applicable obligation entry, for calling resolve directly.
  entry = id: {
    inherit id;
    applies = _: true;
    description = "test obligation";
  };

  resolveOutcome =
    now: extra: id:
    (policy.resolve {
      inherit ((eval extra)) config;
      presetDecls = [ ];
      toolSpecs = [ ];
      linterCatalog = { };
      inherit now;
    } (entry id)).outcome;

  today = "2026-06-15";
  future = "2026-07-01";
  past = "2026-06-14";
in
{
  # Nothing enabled: always-on obligations are open. Languages off, so
  # language-gated ids are not demanded.
  testPolicyFailsClosedWithNothingEnabled = {
    expr =
      let
        e = eval { };
        failed = lib.filter (a: !a.assertion) e.config.assertions;
      in
      {
        hasFailure = failed != [ ];
        namesPipeline = lib.any (a: lib.hasInfix "ci.pipeline" a.message) failed;
        namesNixfmt = lib.any (a: lib.hasInfix "nix.format" a.message) failed;
        namesShfmt = lib.any (a: lib.hasInfix "shell.format" a.message) failed;
        omitsPython = !(lib.any (a: lib.hasInfix "python.format" a.message) failed);
      };
    expected = {
      hasFailure = true;
      namesPipeline = true;
      namesNixfmt = true;
      namesShfmt = true;
      omitsPython = true;
    };
  };

  # A waiver with a non-empty reason clears that obligation.
  testPolicyWaiverClearsObligation = {
    expr =
      let
        e = eval {
          stdlib.policy.docs.link-check.waiver = "network flake rate; scheduled check later";
        };
        failed = lib.filter (a: !a.assertion) e.config.assertions;
      in
      lib.any (a: lib.hasInfix "docs.link-check" a.message) failed;
    expected = false;
  };

  # Default strict keeps the hard message: no soft header, no warnings.
  testPolicyHardMessageStaysHard = {
    expr =
      let
        e = eval { };
        messages = failedMessages e;
      in
      {
        hardHeader = lib.any (m: lib.hasInfix "obligations are open." m && !lib.hasInfix "soft" m) messages;
        warnings = obligationWarnings e;
      };
    expected = {
      hardHeader = true;
      warnings = [ ];
    };
  };

  # A family mode warn turns its open ids into one soft warning, not a failure.
  testPolicyFamilyWarn = {
    expr =
      let
        e = eval { stdlib.policy.docs.mode = "warn"; };
      in
      {
        fails = fails e "docs.link-check";
        warns = warns e "docs.link-check";
        softHeader = lib.all (w: lib.hasInfix "(stdlib.policy is soft: warning, not error)" w) (
          obligationWarnings e
        );
        wrapsOnce = lib.all (w: occurrences "warning, not error" w == 1) (obligationWarnings e);
      };
    expected = {
      fails = false;
      warns = true;
      softHeader = true;
      wrapsOnce = true;
    };
  };

  # A family mode off neither fails nor warns.
  testPolicyFamilyOff = {
    expr =
      let
        e = eval { stdlib.policy.docs.mode = "off"; };
      in
      {
        fails = fails e "docs.link-check";
        warns = warns e "docs.link-check";
        outcome = resolveOutcome today { stdlib.policy.docs.mode = "off"; } "docs.link-check";
      };
    expected = {
      fails = false;
      warns = false;
      outcome = "off";
    };
  };

  # A family mode strict fails even when the global switch is soft.
  testPolicyFamilyStrictUnderGlobalSoft = {
    expr =
      let
        e = eval {
          stdlib.policy.strict = false;
          stdlib.policy.docs.mode = "strict";
        };
      in
      {
        fails = fails e "docs.link-check";
        warns = warns e "docs.link-check";
      };
    expected = {
      fails = true;
      warns = false;
    };
  };

  # Family strict = false is the warn shorthand.
  testPolicyFamilyStrictFalseWarns = {
    expr =
      let
        e = eval { stdlib.policy.docs.strict = false; };
      in
      {
        fails = fails e "docs.link-check";
        warns = warns e "docs.link-check";
      };
    expected = {
      fails = false;
      warns = true;
    };
  };

  # Global strict = false: every open id warns, nothing fails. Other loader
  # modules also add passing assertions (registry census, cardinality), so
  # compare failures only.
  testPolicyGlobalSoftWarns = {
    expr =
      let
        e = eval { stdlib.policy.strict = false; };
      in
      {
        assertions = failedMessages e;
        warns = warns e "docs.link-check";
        allSoft = lib.all (w: lib.hasInfix "(stdlib.policy is soft: warning, not error)" w) (
          obligationWarnings e
        );
      };
    expected = {
      assertions = [ ];
      warns = true;
      allSoft = true;
    };
  };

  # Per-id grace still beats an explicit family strict.
  testPolicyPerIdGraceBeatsFamilyStrict = {
    expr =
      let
        extra = {
          stdlib.policy.today = today;
          stdlib.policy.docs.mode = "strict";
          stdlib.policy.docs.link-check.graceUntil = future;
        };
        e = eval extra;
      in
      {
        fails = fails e "docs.link-check";
        warns = warns e "docs.link-check";
        outcome = resolveOutcome today extra "docs.link-check";
      };
    expected = {
      fails = false;
      warns = false;
      outcome = "grace";
    };
  };

  # A past per-id grace falls through to the strict default.
  testPolicyPastGraceFallsThrough = {
    expr =
      let
        extra = {
          stdlib.policy.today = today;
          stdlib.policy.docs.link-check.graceUntil = past;
        };
        e = eval extra;
      in
      {
        fails = fails e "docs.link-check";
        outcome = resolveOutcome today extra "docs.link-check";
      };
    expected = {
      fails = true;
      outcome = "fail";
    };
  };

  # A valid global grace clears every open id. Passing assertions from other
  # loader modules are not policy failures, so compare failures only.
  testPolicyGlobalGracePasses = {
    expr =
      let
        e = eval {
          stdlib.policy.today = today;
          stdlib.policy.graceUntil = future;
        };
      in
      {
        assertions = failedMessages e;
        warnings = obligationWarnings e;
      };
    expected = {
      assertions = [ ];
      warnings = [ ];
    };
  };

  # A provider on the id wins over its grace.
  testPolicyMetBeatsGrace = {
    expr =
      let
        extra = {
          stdlib.policy.today = today;
          stdlib.policy.docs.link-check.graceUntil = future;
          stdlib.policy.docs.link-check.providedBy = [ "checked by the docs team" ];
        };
        r = policy.resolve {
          inherit ((eval extra)) config;
          presetDecls = [ ];
          toolSpecs = [ ];
          linterCatalog = { };
          now = today;
        } (entry "docs.link-check");
      in
      {
        inherit (r) outcome held by;
        fails = fails (eval extra) "docs.link-check";
      };
    expected = {
      outcome = "met";
      held = true;
      by = "checked by the docs team";
      fails = false;
    };
  };

  # Grace only accepts YYYY-MM-DD; non-dates fail option checking.
  testPolicyRejectsInvalidGraceDate = {
    expr =
      let
        accepted = value: (builtins.tryEval value).success;
      in
      {
        global =
          accepted
            (eval { stdlib.policy.graceUntil = "next week"; }).config.stdlib.policy.graceUntil;
        perId =
          accepted
            (eval { stdlib.policy.docs.link-check.graceUntil = "2026-6-1"; })
            .config.stdlib.policy.docs.link-check.graceUntil;
        today = accepted (eval { stdlib.policy.today = "today"; }).config.stdlib.policy.today;
        impossible =
          accepted
            (eval { stdlib.policy.graceUntil = "2026-02-31"; }).config.stdlib.policy.graceUntil;
        valid =
          accepted
            (eval { stdlib.policy.graceUntil = "2026-12-31"; }).config.stdlib.policy.graceUntil;
      };
    expected = {
      global = false;
      perId = false;
      today = false;
      impossible = false;
      valid = true;
    };
  };

  # Shape is not enough: the date has to exist on the calendar.
  testPolicyIsDateChecksCalendar = {
    expr = {
      valid = policy.isDate "2026-12-31";
      leap = policy.isDate "2024-02-29";
      notLeap = policy.isDate "2023-02-29";
      centuryLeap = policy.isDate "2000-02-29";
      centuryNotLeap = policy.isDate "1900-02-29";
      april31 = policy.isDate "2026-04-31";
      feb31 = policy.isDate "2026-02-31";
      unpadded = policy.isDate "2026-6-1";
      partial = policy.isDate "2026";
      garbage = policy.isDate "today";
    };
    expected = {
      valid = true;
      leap = true;
      notLeap = false;
      centuryLeap = true;
      centuryNotLeap = false;
      april31 = false;
      feb31 = false;
      unpadded = false;
      partial = false;
      garbage = false;
    };
  };

  # Epoch days to civil dates, pinned at known values.
  testPolicyCivilFromDays = {
    expr = map policy.civilFromDays [
      0
      11016
      20088
    ];
    expected = [
      "1970-01-01"
      "2000-02-29"
      "2024-12-31"
    ];
  };

  # todayFrom is the pure part of todayOf: env and clock injected.
  testPolicyTodayFrom = {
    expr = {
      pinned = policy.todayFrom {
        env = "2026-01-01";
        clock = "2026-02-02";
      } { inherit today; };
      env = policy.todayFrom {
        env = future;
        clock = today;
      } { };
      clock = policy.todayFrom { clock = today; } { };
      none = policy.todayFrom { } { };
      badEnv = (builtins.tryEval (policy.todayFrom { env = "2026-6-1"; } { })).success;
    };
    expected = {
      pinned = today;
      env = future;
      clock = today;
      none = null;
      badEnv = false;
    };
  };

  # resolve rejects an unpadded now instead of comparing it as a string. A
  # grace date makes the comparison force now.
  testPolicyResolveRejectsBadNow = {
    expr =
      (builtins.tryEval (
        resolveOutcome "2026-6-1" { stdlib.policy.graceUntil = future; } "docs.link-check"
      )).success;
    expected = false;
  };

  # The precedence ladder, read straight off resolve with a pinned date.
  testPolicyResolvePrecedence = {
    expr =
      let
        outcome = extra: resolveOutcome today extra "docs.link-check";
      in
      {
        open = outcome { };
        familyWarn = outcome { stdlib.policy.docs.mode = "warn"; };
        familyOff = outcome { stdlib.policy.docs.mode = "off"; };
        familyStrictUnderGlobalSoft = outcome {
          stdlib.policy.strict = false;
          stdlib.policy.docs.mode = "strict";
        };
        familyStrictShorthandUnderGlobalSoft = outcome {
          stdlib.policy.strict = false;
          stdlib.policy.docs.strict = true;
        };
        familySoft = outcome { stdlib.policy.docs.strict = false; };
        globalSoft = outcome { stdlib.policy.strict = false; };
        globalSoftAndGrace = outcome {
          stdlib.policy.strict = false;
          stdlib.policy.graceUntil = future;
        };
        globalGrace = outcome { stdlib.policy.graceUntil = future; };
        globalGracePast = outcome { stdlib.policy.graceUntil = past; };
        perIdGrace = outcome {
          stdlib.policy.docs.mode = "strict";
          stdlib.policy.docs.link-check.graceUntil = future;
        };
        perIdGracePastFallsToWarn = outcome {
          stdlib.policy.docs.mode = "warn";
          stdlib.policy.docs.link-check.graceUntil = past;
        };
        met = outcome {
          stdlib.policy.docs.link-check.graceUntil = future;
          stdlib.policy.docs.link-check.waiver = "not applicable";
        };
      };
    expected = {
      open = "fail";
      familyWarn = "warn";
      familyOff = "off";
      familyStrictUnderGlobalSoft = "fail";
      familyStrictShorthandUnderGlobalSoft = "fail";
      familySoft = "warn";
      globalSoft = "warn";
      globalSoftAndGrace = "warn";
      globalGrace = "grace";
      globalGracePast = "fail";
      perIdGrace = "grace";
      perIdGracePastFallsToWarn = "warn";
      met = "met";
    };
  };

  # Grace runs through its last day and needs a date to compare against.
  testPolicyGraceActive = {
    expr = {
      lastDay = policy.graceActive {
        now = today;
        graceUntil = today;
      };
      future = policy.graceActive {
        now = today;
        graceUntil = future;
      };
      past = policy.graceActive {
        now = today;
        graceUntil = past;
      };
      noNow = policy.graceActive {
        now = null;
        graceUntil = future;
      };
      noGrace = policy.graceActive {
        now = today;
        graceUntil = null;
      };
    };
    expected = {
      lastDay = true;
      future = true;
      past = false;
      noNow = false;
      noGrace = false;
    };
  };

  # `today` pins the date grace is compared against.
  testPolicyTodayOfPinned = {
    expr = {
      pinned = policy.todayOf { inherit today; };
      other = policy.todayOf { today = past; };
    };
    expected = {
      pinned = today;
      other = past;
    };
  };
}
