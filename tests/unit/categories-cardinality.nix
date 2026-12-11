# Exclusive cardinality, must-pick, unused warn/strict, unrelated
# participation, registry knobs and hybrid discovery on lib.devenv.load
# (#215): CAT-07–23.
{ lib, ... }:
let
  stdlib = import ../../stdlib { inherit lib; };
  discovery = import ../../stdlib/category-discovery.nix { inherit lib; };
  host = import ../lib/devenv-host.nix { inherit lib stdlib; };
  inherit (stdlib.categories.policy) mkOverlayPolicy;
  fixtures = ../fixtures/categories-cardinality;
  toolsIn = dir: [ (fixtures + "/${dir}") ];
  pkgs = throw "cardinality tests must not force pkgs";
  sort = lib.sort (a: b: a < b);
  merge = lib.recursiveUpdate;

  eval =
    args: extra:
    lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        host
        extra
        (stdlib.devenv.load args)
      ];
    };
  config = args: extra: (eval args { config = extra; }).config;

  failingWith =
    prefix: args: extra:
    sort (
      map (a: a.message) (
        lib.filter (a: !a.assertion && lib.hasPrefix prefix a.message) (config args extra).assertions
      )
    );
  cardinalityFailures = failingWith "stdlib.categories: ";
  mustPickFailures = failingWith "stdlib.categories.mustPick";
  censusFailures = failingWith "stdlib.categories.categoryRegistry";

  # "category <path>: available but unused …" lines, as sorted paths.
  unusedIn =
    messages:
    sort (
      map (m: lib.removePrefix "category " (lib.head (lib.splitString ":" m))) (
        lib.filter (m: lib.hasInfix ": available but unused" m) messages
      )
    );
  unusedWarned = args: extra: unusedIn (config args extra).warnings;
  unusedFailed =
    args: extra:
    unusedIn (map (a: a.message) (lib.filter (a: !a.assertion) (config args extra).assertions));

  unrelatedWarnings =
    args: extra:
    sort (lib.filter (lib.hasInfix "looks unrelated") (map lib.trim (config args extra).warnings));

  exclusive = toolsIn "tools-exclusive";

  pickOverlay = {
    lang = {
      python.formatter.cardinality = "exactly-one";
      go.formatter.cardinality = "exactly-one";
      rust.formatter.cardinality = "zero-or-one";
    };
    services.postgres.client.cardinality = "exactly-one";
  };
  pick = {
    categories = pickOverlay;
    tools = toolsIn "tools-pick";
  };
  pyGoOn = {
    languages.python.enable = true;
    languages.go.enable = true;
  };
  mustPickMessage =
    path:
    "stdlib.categories: category ${path}: exactly-one node requires one enabled tool (must-pick; got 0)";

  formB = {
    tree.rnd.lab.categoryPolicy = "rl-training";
    policies.rl-training = mkOverlayPolicy { message = "RL lab"; };
  };
  unrelated = {
    categories = formB;
    tools = toolsIn "tools-unrelated";
    presets = [ (fixtures + "/presets-unrelated") ];
  };
  unrelatedOn = {
    languages.python.enable = true;
    services.postgres.enable = true;
    stdlib.categories.policies.rl-training.mode = "on";
    tools = {
      py-shell.enable = true;
      py-related.enable = true;
      pg-shell.enable = true;
      rl-stray.enable = true;
      unbound-shell.enable = true;
    };
    presets.team.py-bundle.enable = true;
  };
  silence = id: "set stdlib.categories.policies.${id}.unrelatedParticipation.warn = false to silence";
  unrelatedExpected = {
    pgShell = "category policy services.postgres: tool pg-shell participates via categoryPolicy but its category shell looks unrelated (expected under services.postgres); ${silence "\"services.postgres\""}";
    pyBundle = "category policy python: preset team.py-bundle participates via categoryPolicy but its attrpath team.py-bundle looks unrelated (expected under python); ${silence "python"}";
    pyShell = "category policy python: tool py-shell participates via categoryPolicy but its category shell looks unrelated (expected under lang.python); ${silence "python"}";
    rlStray = "category policy rl-training: tool rl-stray participates via categoryPolicy but its category shell looks unrelated (expected under rnd.lab); ${silence "rl-training"}";
  };

  liveModules = fixtures + "/devenv-modules";
  newlangHost = {
    options.languages.newlang.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
    };
  };
  live = {
    devenvModules = liveModules;
    tools = toolsIn "tools-live";
  };
  registryNodes = args: extra: (config args extra).stdlib.categories.categoryRegistry.nodes;
in
{
  # CAT-07: two enabled tools on one exclusive node fail, naming node and tools.
  # Tools on a child node (terminal.mux) are a separate node.
  testCat07ExclusiveMoreThanOneFails = {
    expr = {
      exactlyOne = cardinalityFailures { tools = exclusive; } {
        tools = {
          term-b.enable = true;
          term-a.enable = true;
          mux-a.enable = true;
        };
      };
      zeroOrOne = cardinalityFailures { tools = exclusive; } {
        tools = {
          term-a.enable = true;
          mux-a.enable = true;
          mux-b.enable = true;
        };
      };
      overlayNode = cardinalityFailures pick (
        merge pyGoOn {
          tools.py-fmt-a.enable = true;
          tools.py-fmt-b.enable = true;
        }
      );
    };
    expected = {
      exactlyOne = [
        "stdlib.categories: category terminal: exactly-one node allows at most one enabled tool (got 2: term-a, term-b)"
      ];
      zeroOrOne = [
        "stdlib.categories: category terminal.mux: zero-or-one node allows at most one enabled tool (got 2: mux-a, mux-b)"
      ];
      overlayNode = [
        "stdlib.categories: category lang.python.formatter: exactly-one node allows at most one enabled tool (got 2: py-fmt-a, py-fmt-b)"
      ];
    };
  };

  # CAT-08: zero (or one) enabled on an exclusive node passes.
  testCat08ExclusiveZeroPasses = {
    expr = {
      none = cardinalityFailures { tools = exclusive; } { };
      one = cardinalityFailures { tools = exclusive; } { tools.term-a.enable = true; };
      pin = cardinalityFailures { } { };
    };
    expected = {
      none = [ ];
      one = [ ];
      pin = [ ];
    };
  };

  # CAT-09: must-pick for all languages fails each available language whose
  # exactly-one node is empty. Unavailable languages and zero-or-one nodes
  # (lang.rust.formatter) are skipped.
  testCat09MustPickAllLanguages = {
    expr = {
      empty = cardinalityFailures pick (merge pyGoOn { stdlib.categories.mustPick.languages = "all"; });
      goPicked = cardinalityFailures pick (
        merge pyGoOn {
          languages.rust.enable = true;
          tools.go-fmt.enable = true;
          stdlib.categories.mustPick.languages = "all";
        }
      );
      unavailable = cardinalityFailures pick { stdlib.categories.mustPick.languages = "all"; };
      modeOff = cardinalityFailures pick (
        merge pyGoOn {
          stdlib.categories.mustPick.languages = "all";
          stdlib.categories.policies.go.mode = "off";
        }
      );
    };
    expected = {
      empty = [
        (mustPickMessage "lang.go.formatter")
        (mustPickMessage "lang.python.formatter")
      ];
      goPicked = [ (mustPickMessage "lang.python.formatter") ];
      unavailable = [ ];
      modeOff = [ (mustPickMessage "lang.python.formatter") ];
    };
  };

  # CAT-10: must-pick for one language fails that scope only.
  testCat10MustPickOneLanguage = {
    expr = {
      python = cardinalityFailures pick (
        merge pyGoOn { stdlib.categories.mustPick.languages = "python"; }
      );
      goList = cardinalityFailures pick (
        merge pyGoOn { stdlib.categories.mustPick.languages = [ "go" ]; }
      );
    };
    expected = {
      python = [ (mustPickMessage "lang.python.formatter") ];
      goList = [ (mustPickMessage "lang.go.formatter") ];
    };
  };

  # CAT-11: a selected set of languages and fixtures fails only listed empties.
  testCat11MustPickSelectedSet = {
    expr = {
      set = cardinalityFailures pick (
        merge pyGoOn {
          services.postgres.enable = true;
          tools.py-fmt-a.enable = true;
          stdlib.categories.mustPick = {
            languages = [
              "python"
              "go"
            ];
            fixtures = [ "postgres" ];
          };
        }
      );
      fixturesAll = cardinalityFailures pick {
        services.postgres.enable = true;
        stdlib.categories.mustPick.fixtures = "all";
      };
      fixturePicked = cardinalityFailures pick {
        services.postgres.enable = true;
        tools.pg-client.enable = true;
        stdlib.categories.mustPick.fixtures = "postgres";
      };
    };
    expected = {
      set = [
        (mustPickMessage "lang.go.formatter")
        (mustPickMessage "services.postgres.client")
      ];
      fixturesAll = [ (mustPickMessage "services.postgres.client") ];
      fixturePicked = [ ];
    };
  };

  testMustPickUnknownIds = {
    expr = mustPickFailures pick {
      stdlib.categories.mustPick = {
        languages = [
          "python"
          "pythn"
        ];
        fixtures = [ "nosuchservice" ];
      };
    };
    expected = [
      "stdlib.categories.mustPick.fixtures: unknown fixture id(s): nosuchservice"
      "stdlib.categories.mustPick.languages: unknown language id(s): pythn"
    ];
  };

  # CAT-12: must-pick is off by default, so an empty exactly-one node passes.
  testCat12MustPickOffByDefault = {
    expr = {
      failures = cardinalityFailures pick pyGoOn;
      default = (config pick { }).stdlib.categories.mustPick;
    };
    expected = {
      failures = [ ];
      default = {
        languages = [ ];
        fixtures = [ ];
      };
    };
  };

  # CAT-13: enable ∧ ¬strict warns about an available, unused category.
  # A directly enabled loaded tool counts as usage.
  testCat13UnusedWarns = {
    expr = {
      warned = unusedWarned { } { languages.zig.enable = true; };
      failed = unusedFailed { } { languages.zig.enable = true; };
      toolCounts = unusedWarned { tools = toolsIn "tools-unrelated"; } {
        languages.python.enable = true;
        tools.py-related.enable = true;
      };
      disabled = unusedWarned { } {
        languages.zig.enable = true;
        stdlib.categories.warnings.enable = false;
      };
    };
    expected = {
      warned = [
        "lang.zig"
        "lang.zig.linters"
      ];
      failed = [ ];
      toolCounts = [ ];
      disabled = [ ];
    };
  };

  # CAT-14: warnings.strict turns unused warnings into failures.
  testCat14UnusedStrictFails = {
    expr =
      let
        strict = {
          languages.zig.enable = true;
          stdlib.categories.warnings.strict = true;
        };
      in
      {
        failed = unusedFailed { } strict;
        warned = unusedWarned { } strict;
        offWins = unusedFailed { } (merge strict { stdlib.categories.warnings.enable = false; });
        message = lib.findFirst (m: lib.hasPrefix "category lang.zig:" m) null (
          map (a: a.message) (config { } strict).assertions
        );
      };
    expected = {
      failed = [
        "lang.zig"
        "lang.zig.linters"
      ];
      warned = [ ];
      offWins = [ ];
      message = "category lang.zig: available but unused (no enabled tool or applied preset under this category)";
    };
  };

  # CAT-15: an enabled leaf that names a policy from an unrelated path warns.
  # Explicit bindings on related paths (py-related) and unbound leaves
  # (categoryPolicy = false) do not.
  testCat15UnrelatedParticipationWarns = {
    expr = unrelatedWarnings unrelated unrelatedOn;
    expected = with unrelatedExpected; [
      pyBundle
      pyShell
      rlStray
      pgShell
    ];
  };

  testCat15UnrelatedNeedsEnabledLeaf = {
    expr = unrelatedWarnings unrelated { languages.python.enable = true; };
    expected = [ ];
  };

  testCat15UnrelatedStaysWarningUnderStrict = {
    expr =
      let
        cfg = config unrelated (merge unrelatedOn { stdlib.categories.warnings.strict = true; });
      in
      {
        warned = builtins.length (lib.filter (lib.hasInfix "looks unrelated") cfg.warnings);
        failed = lib.filter (a: !a.assertion && lib.hasInfix "looks unrelated" a.message) cfg.assertions;
      };
    expected = {
      warned = 4;
      failed = [ ];
    };
  };

  # CAT-16: per-policy opt-out silences only that policy.
  testCat16UnrelatedPerPolicyOptOut = {
    expr = unrelatedWarnings unrelated (
      merge unrelatedOn {
        stdlib.categories.policies = {
          python.unrelatedParticipation.warn = false;
          rl-training.unrelatedParticipation.warn = false;
        };
      }
    );
    expected = [ unrelatedExpected.pgShell ];
  };

  # CAT-17: the global switch (and warnings.enable) silence every policy.
  testCat17UnrelatedGlobalDisable = {
    expr = {
      global = unrelatedWarnings unrelated (
        merge unrelatedOn { stdlib.categories.warnings.unrelatedParticipation.enable = false; }
      );
      allWarnings = unrelatedWarnings unrelated (
        merge unrelatedOn { stdlib.categories.warnings.enable = false; }
      );
    };
    expected = {
      global = [ ];
      allWarnings = [ ];
    };
  };

  # CAT-18: overlay-only paths are never reported as unused (v1).
  testCat18OverlayOnlyUnusedSkipped = {
    expr =
      unusedWarned
        {
          categories = {
            tree = {
              lang.python.spikes = { };
              rnd.lab.categoryPolicy = "rl-training";
            };
            policies.rl-training = mkOverlayPolicy { };
          };
        }
        {
          languages.python.enable = true;
          stdlib.categories.policies.rl-training.mode = "on";
        };
    expected = [
      "lang.python"
      "lang.python.linters"
    ];
  };

  # CAT-19: registry knobs are off by default; sparse nodes stay valid and
  # only hand-listed names appear.
  testCat19RegistrySparseDefault = {
    expr =
      let
        nodes = registryNodes { tools = exclusive; } { tools.term-a.enable = true; };
      in
      {
        census = censusFailures { tools = exclusive; } { tools.term-a.enable = true; };
        terminal = nodes ? terminal;
        inherit (nodes) harness;
        cpu = nodes."profilers.cpu";
        knobs = {
          inherit ((config { } { }).stdlib.categories.categoryRegistry) autofill requireCensus;
        };
      };
    expected = {
      census = [ ];
      terminal = false;
      harness = [
        "opencode"
        "claude-code"
        "codex"
      ];
      cpu = [
        "samply"
        "py-spy"
        "cargo-flamegraph"
        "pprof"
      ];
      knobs = {
        autofill = false;
        requireCensus = false;
      };
    };
  };

  # CAT-20: autofill adds every loaded leaf's name to its category node,
  # overlay nodes included, after any hand-listed names.
  testCat20RegistryAutofill = {
    expr =
      let
        nodes =
          registryNodes
            {
              categories.rnd.box = { };
              tools = exclusive ++ toolsIn "tools-overlay-registry";
            }
            {
              stdlib.categories.categoryRegistry.autofill = true;
            };
      in
      {
        inherit (nodes) terminal;
        mux = nodes."terminal.mux";
        box = nodes."rnd.box";
        ruff = lib.elem "ruff" nodes."lang.python.linters";
        cpuHead = lib.take 4 nodes."profilers.cpu";
        cpuUnique = nodes."profilers.cpu" == lib.unique nodes."profilers.cpu";
      };
    expected = {
      terminal = [
        "term-a"
        "term-b"
      ];
      mux = [
        "mux-a"
        "mux-b"
      ];
      box = [ "box-tool" ];
      ruff = true;
      cpuHead = [
        "samply"
        "py-spy"
        "cargo-flamegraph"
        "pprof"
      ];
      cpuUnique = true;
    };
  };

  # CAT-21: requireCensus fails for loaded leaves missing from their node,
  # in one message. Hand lists (pin and overlay `tools`) and autofill satisfy it.
  testCat21RegistryRequireCensus = {
    expr =
      let
        args = {
          categories.rnd.box.tools = [ "box-tool" ];
          tools = exclusive ++ toolsIn "tools-overlay-registry";
        };
        census = {
          stdlib.categories.categoryRegistry.requireCensus = true;
        };
        failures = censusFailures args census;
        message = lib.head failures;
      in
      {
        count = builtins.length failures;
        prefix = lib.hasPrefix "stdlib.categories.categoryRegistry: requireCensus: tools missing from their category node: " message;
        termA = lib.hasInfix "term-a (terminal)" message;
        ruff = lib.hasInfix "ruff (lang.python.linters)" message;
        handListedPin = lib.hasInfix "samply" message;
        handListedOverlay = lib.hasInfix "box-tool" message;
        hint = lib.hasInfix "stdlib.categories.categoryRegistry.autofill = true" message;
        withAutofill = censusFailures args (
          merge census { stdlib.categories.categoryRegistry.autofill = true; }
        );
      };
    expected = {
      count = 1;
      prefix = true;
      termA = true;
      ruff = true;
      handListedPin = false;
      handListedOverlay = false;
      hint = true;
      withAutofill = [ ];
    };
  };

  testOverlayRegistryToolsValidated = {
    expr =
      let
        problemOf =
          arg:
          ((import ../../stdlib/category-overlay.nix { inherit lib; }).scope arg { inherit stdlib; }).problem;
      in
      {
        notList = problemOf { rnd.box.tools = "box-tool"; };
        notStrings = problemOf { rnd.box.tools = [ 1 ]; };
        duplicate = problemOf {
          rnd.box.tools = [
            "a"
            "a"
          ];
        };
        ok = problemOf { rnd.box.tools = [ "box-tool" ]; };
      };
    expected = {
      notList = "stdlib.devenv.load: categories overlay: rnd.box: tools must be a list of tool names";
      notStrings = "stdlib.devenv.load: categories overlay: rnd.box: tools must be a list of tool names";
      duplicate = "stdlib.devenv.load: categories overlay: rnd.box: tools lists a name twice";
      ok = null;
    };
  };

  # CAT-22: with devenvModules, load discovers language/service ids live
  # (files and directories with default.nix), merged with the snapshot.
  # default.nix, _*.nix, dotted files and directories (dotted.nix/) and
  # non-.nix entries are not ids.
  testCat22HybridDiscoveryLive = {
    expr =
      let
        ids = discovery.ids liveModules;
        snapshot = stdlib.devenvSupported;
      in
      {
        inherit (ids) source;
        newLanguages = lib.subtractLists snapshot.languages ids.languages;
        newServices = lib.subtractLists snapshot.services ids.services;
        keepsSnapshot =
          lib.subtractLists ids.languages snapshot.languages == [ ]
          && lib.subtractLists ids.services snapshot.services == [ ];
        sorted = ids.languages == sort ids.languages;
        srcLayout =
          lib.subtractLists snapshot.languages
            (discovery.ids (fixtures + "/devenv-src")).languages;
        outPath = (discovery.ids { outPath = liveModules; }).source;
      };
    expected = {
      source = "live";
      newLanguages = [
        "dirlang"
        "newlang"
      ];
      newServices = [ "newsvc" ];
      keepsSnapshot = true;
      sorted = true;
      srcLayout = [ "srclang" ];
      outPath = "live";
    };
  };

  testCat22LiveIdsWireCategories = {
    expr =
      let
        run =
          extra:
          lib.evalModules {
            modules = [
              { _module.args.pkgs = pkgs; }
              host
              newlangHost
              { config = extra; }
              (stdlib.devenv.load live)
            ];
          };
        policyFailures =
          extra:
          map (a: a.message) (
            lib.filter (a: !a.assertion && lib.hasPrefix "category newlang" a.message)
              (run extra).config.assertions
          );
      in
      {
        toolLoads = (run { }).options.tools ? newlang-lint;
        needsLanguage = builtins.length (policyFailures {
          tools.newlang-lint.enable = true;
        });
        withLanguage = policyFailures {
          tools.newlang-lint.enable = true;
          languages.newlang.enable = true;
        };
        unused = unusedIn (run { languages.newlang.enable = true; }).config.warnings;
        mustPickAccepts = mustPickFailures live { stdlib.categories.mustPick.languages = [ "newlang" ]; };
      };
    expected = {
      toolLoads = true;
      needsLanguage = 1;
      withLanguage = [ ];
      unused = [
        "lang.newlang"
        "lang.newlang.linters"
      ];
      mustPickAccepts = [ ];
    };
  };

  # A preset naming a live-discovered tool as a mkTool attrset resolves its
  # category against the load's scope, not the snapshot.
  testLivePresetInlineToolResolves = {
    expr =
      let
        cfg =
          (lib.evalModules {
            modules = [
              { _module.args.pkgs = pkgs; }
              host
              newlangHost
              {
                config = {
                  languages.newlang.enable = true;
                  presets.newlang.bundle.enable = true;
                };
              }
              (stdlib.devenv.load (live // { presets = [ (fixtures + "/presets-live") ]; }))
            ];
          }).config;
      in
      {
        inherit (cfg.presets.newlang.bundle.result) applied;
        toolEnabled = cfg.tools.newlang-lint.enable;
      };
    expected = {
      applied = true;
      toolEnabled = true;
    };
  };

  testDevenvModulesWithoutLanguagesDirFails = {
    expr = builtins.length (stdlib.devenv.load { devenvModules = fixtures + "/tools-live"; }).imports;
    expectedError.type = "ThrownError";
    expectedError.msg = "devenvModules .*tools-live has no languages/ directory";
  };

  testDevenvModulesRejectsOtherTypes = {
    expr = builtins.length (stdlib.devenv.load { devenvModules = 1; }).imports;
    expectedError.type = "ThrownError";
    expectedError.msg = "devenvModules is the devenv modules directory";
  };

  # CAT-23: without devenvModules (and in path-free lib) ids are the snapshot.
  testCat23HybridDiscoverySnapshot = {
    expr =
      let
        ids = discovery.ids null;
      in
      {
        inherit (ids) source;
        languages = ids.languages == stdlib.devenvSupported.languages;
        services = ids.services == stdlib.devenvSupported.services;
        pathFree = lib.elem "lang.newlang" stdlib.categories.paths;
        liveToolWithoutModules =
          (builtins.tryEval (eval { tools = toolsIn "tools-live"; } { }).options.tools.newlang-lint).success;
      };
    expected = {
      source = "snapshot";
      languages = true;
      services = true;
      pathFree = false;
      liveToolWithoutModules = false;
    };
  };
}
