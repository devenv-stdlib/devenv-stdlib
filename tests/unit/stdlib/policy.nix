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

  obligations = import ../../../stdlib/obligations.nix { inherit lib; };

  # The policy module alone over the host, for a table with consumer extras.
  evalPolicy =
    obligationTable: extra:
    lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        host
        { config = extra; }
        (policy.module {
          presetDecls = [ ];
          toolSpecs = [ ];
          linterCatalog = { };
          inherit obligationTable;
        })
      ];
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

  # openMessage is the MSG-OBLIG-OPEN body: header, aligned rows, hints.
  testPolicyOpenMessageShape = {
    expr =
      let
        msg = policy.openMessage {
          open = [ { id = "docs.link-check"; } ];
          suggest = _: [ ];
        };
        two = policy.openMessage {
          open = [
            { id = "docs.link-check"; }
            { id = "nix.format"; }
          ];
          suggest = id: [ "presets.acme.${id}" ];
        };
      in
      {
        singular = lib.hasInfix "1 obligation is open." msg;
        noProvider = lib.hasInfix "(no framework provider)" msg;
        plural = lib.hasInfix "2 obligations are open." two;
        listsProvider = lib.hasInfix "presets.acme.nix.format" two;
        hasHints = lib.hasInfix "providedBy" two && lib.hasInfix "waiver" two;
      };
    expected = {
      singular = true;
      noProvider = true;
      plural = true;
      listsProvider = true;
      hasHints = true;
    };
  };

  # The id field is 32 columns wide: providers of a short id start at
  # index 34 (the 35th column; substring is 0-based).
  testPolicyOpenMessageAlignment = {
    expr =
      let
        msg = policy.openMessage {
          open = [ { id = "docs.link-check"; } ];
          suggest = _: [ "presets.acme.x" ];
        };
        row = lib.findFirst (line: lib.hasInfix "docs.link-check" line) "" (lib.splitString "\n" msg);
      in
      lib.substring 34 7 row;
    expected = "presets";
  };

  # Consumer extra ids have no length limit; the message must still render.
  testPolicyOpenMessageLongIdDoesNotThrow = {
    expr =
      let
        long = "consumer.extra.obligation.id.that.is.long";
        id32 = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
        render =
          id:
          policy.openMessage {
            open = [ { inherit id; } ];
            suggest = _: [ "presets.acme.x" ];
          };
        rendered = builtins.tryEval (render long);
      in
      {
        longerThan32 = builtins.stringLength long > 32;
        inherit (rendered) success;
        keepsSpaceAfterLongId = lib.hasInfix "${long} presets.acme.x" (
          if rendered.success then rendered.value else ""
        );
        keepsSpaceAfter32 = lib.hasInfix "${id32} presets.acme.x" (render id32);
      };
    expected = {
      longerThan32 = true;
      success = true;
      keepsSpaceAfterLongId = true;
      keepsSpaceAfter32 = true;
    };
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

  # Global strict = false: every open id warns, nothing fails.
  testPolicyGlobalSoftWarns = {
    expr =
      let
        e = eval { stdlib.policy.strict = false; };
      in
      {
        # Soft (assertion = true) entries like the category census are not
        # failures; only a failing assertion would contradict the grace.
        assertions = lib.filter (a: !a.assertion) e.config.assertions;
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

  # A valid global grace clears every open id.
  testPolicyGlobalGracePasses = {
    expr =
      let
        e = eval {
          stdlib.policy.today = today;
          stdlib.policy.graceUntil = future;
        };
      in
      {
        # Soft (assertion = true) entries like the category census are not
        # failures; only a failing assertion would contradict the grace.
        assertions = lib.filter (a: !a.assertion) e.config.assertions;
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
        valid =
          accepted
            (eval { stdlib.policy.graceUntil = "2026-12-31"; }).config.stdlib.policy.graceUntil;
      };
    expected = {
      global = false;
      perId = false;
      today = false;
      valid = true;
    };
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

  # A consumer extra id gets the same option tree and resolution as the pin
  # ids: family mode, per-id waiver and grace.
  testPolicyExtraObligationIds = {
    expr =
      let
        table = obligations.withExtra { } [ { id = "acme.license"; } ];
        mk = extra: (evalPolicy table extra).config;
        base = mk { };
        fails = cfg: lib.any (a: !a.assertion && lib.hasInfix "acme.license" a.message) cfg.assertions;
        warns = cfg: lib.any (w: lib.hasInfix "acme.license" w) cfg.warnings;
      in
      {
        family = base.stdlib.policy ? acme;
        capability = base.stdlib.policy.acme ? license;
        open = fails base;
        waived = fails (mk {
          stdlib.policy.acme.license.waiver = "not needed";
        });
        providedBy = fails (mk {
          stdlib.policy.acme.license.providedBy = [ "outside" ];
        });
        familyOff = fails (mk {
          stdlib.policy.acme.mode = "off";
        });
        familyWarn = warns (mk {
          stdlib.policy.acme.mode = "warn";
        });
        grace = fails (mk {
          stdlib.policy.today = today;
          stdlib.policy.acme.license.graceUntil = future;
        });
        pinnedFamily = base.stdlib.policy ? docs;
      };
    expected = {
      family = true;
      capability = true;
      open = true;
      waived = false;
      providedBy = false;
      familyOff = false;
      familyWarn = true;
      grace = false;
      pinnedFamily = true;
    };
  };
}
