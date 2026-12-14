# devenv loader + thin-preset API coverage against mock-framework only.
# Real language preset goldens belong in per-owner suites under presets/**/tests.
{
  lib,
  ...
}:
let
  devenvLoad = import ../../../stdlib/devenv.nix { inherit lib; };
  stdlib = import ../../../stdlib { inherit lib; };
  mock = import ../../lib/mock-framework.nix { inherit lib; };
  presetLib = import ../../../stdlib/preset.nix { inherit lib; };
  shapes = ../../fixtures/preset-shapes;

  # Whether one category root of single-purpose preset files loads.
  shapeLoads =
    case:
    (builtins.tryEval (map (decl: decl.name) (devenvLoad.declsOf [ (shapes + "/${case}/shapes") ] { })))
    .success;

  freeform = lib.types.submodule {
    freeformType = lib.types.lazyAttrsOf lib.types.anything;
  };

  fixtureOptions = {
    name = lib.mkOption {
      type = lib.types.str;
      default = "fixture";
    };
    languages = lib.mkOption {
      type = freeform;
      default = { };
    };
    demo = lib.mkOption {
      type = freeform;
      default = { };
    };
    services.postgres.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
    };
    packages = lib.mkOption {
      type = lib.types.listOf lib.types.anything;
      default = [ ];
    };
    tasks = lib.mkOption {
      type = freeform;
      default = { };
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
    files = lib.mkOption {
      type = lib.types.attrsOf freeform;
      default = { };
    };
    scripts = lib.mkOption {
      type = lib.types.attrsOf freeform;
      default = { };
    };
  };

  # loaded: the modules a load call returned. extra: config for the fixture host.
  evalLoaded =
    loaded: extra:
    (lib.evalModules {
      modules = [
        {
          _module.args.pkgs = {
            usql = "usql-fixture";
            hello = "hello-fixture";
          };
        }
        {
          options = fixtureOptions;
          config = extra;
        }
      ]
      ++ loaded;
    }).config;

  eval = evalLoaded (devenvLoad.modulesFor mock.loadArgs);

  # The core loader modules only (no catalog): stdlib options, generated-file
  # task and report. Keeps generated-file tests away from preset payloads.
  evalCore =
    extra:
    evalLoaded (devenvLoad.modulesFor { }) {
      tasks = { };
      scripts = { };
      stdlib = extra.stdlib or { };
    };

  hookOn = cfg: name: (cfg.git-hooks.hooks.${name} or { }).enable or false;
  failedAssertions = cfg: lib.filter (a: !a.assertion) cfg.assertions;
in
{
  testPresetLibExportsOnlyThinHelpers = {
    expr = builtins.attrNames presetLib;
    expected = [
      "getPresetAttr"
      "mkRef"
      "normalizePath"
      "normalizeTool"
      "normalizeTools"
      "pathString"
      "realize"
      "refsFromPaths"
    ];
  };

  testMockPythonLintRuffAttrpath = {
    expr =
      let
        refs = devenvLoad.refsOf mock.presetRoots;
      in
      {
        inherit (refs.python.lint.mock-ruff) path;
        id = presetLib.pathString refs.python.lint.mock-ruff.path;
      };
    expected = {
      path = [
        "python"
        "lint"
        "mock-ruff"
      ];
      id = "python.lint.mock-ruff";
    };
  };

  # The documented list form of refsOfTools must not force `.skills` on a
  # list; a tool file that names `skills` still gets an empty attrset.
  testRefsOfToolsListForm = {
    expr =
      let
        roots = [ ../../fixtures/tool-roots/skills-arg ];
        refs = devenvLoad.refsOfTools roots;
      in
      {
        categories = builtins.attrNames refs;
        name = refs.cache.shape-skills-arg._ref.name;
      };
    expected = {
      categories = [ "cache" ];
      name = "shape-skills-arg";
    };
  };

  testMockRefsOfMatchesLoadedDeclPath = {
    expr =
      let
        tools = devenvLoad.refsOfTools [ mock.tools ];
        refs = devenvLoad.refsOf mock.presetRoots;
        ruff = lib.findFirst (d: d.name == "python.lint.mock-ruff") null (
          devenvLoad.declsOf mock.presetRoots tools
        );
      in
      {
        ref = refs.python.lint.mock-ruff.path;
        decl = ruff.path;
      };
    expected = {
      ref = [
        "python"
        "lint"
        "mock-ruff"
      ];
      decl = [
        "python"
        "lint"
        "mock-ruff"
      ];
    };
  };

  testMockPythonLintPyrightToolAttrpath = {
    expr =
      let
        tools = devenvLoad.refsOfTools [ mock.tools ];
        normalized = presetLib.normalizeTool tools.python.lint.mock-pyright;
      in
      {
        inherit (tools.python.lint.mock-pyright._ref) path;
        inherit (normalized) name;
      };
    expected = {
      path = [
        "python"
        "lint"
        "mock-pyright"
      ];
      name = "mock-pyright";
    };
  };

  testMockLanguagesOffPresetsInert = {
    expr =
      let
        cfg = eval { };
      in
      {
        ruff = hookOn cfg "mock-ruff";
        tool = (cfg.tools.mock-ruff or { }).enable or false;
        failed = failedAssertions cfg;
      };
    expected = {
      ruff = false;
      tool = false;
      failed = [ ];
    };
  };

  testMockThinPresetEnablesLocalTool = {
    expr =
      let
        cfg = eval { languages.python.enable = true; };
      in
      {
        tool = cfg.tools.mock-ruff.enable;
        hook = hookOn cfg "mock-ruff";
        format = hookOn cfg "mock-ruff-format";
      };
    expected = {
      tool = true;
      hook = true;
      format = true;
    };
  };

  testMockPresetEnableFalseStaysInert = {
    expr =
      let
        cfg = eval {
          languages.python.enable = true;
          presets.python.lint.mock-ruff.enable = false;
        };
      in
      {
        ruff = hookOn cfg "mock-ruff";
        tool = (cfg.tools.mock-ruff or { }).enable or false;
      };
    expected = {
      ruff = false;
      tool = false;
    };
  };

  testMockTypePresetUsesLintToolAttrpath = {
    expr =
      let
        cfg = eval { languages.python.enable = true; };
      in
      {
        # python.type.mock-pyright includes tools.python.lint.mock-pyright
        tool = cfg.tools.mock-pyright.enable;
        hook = hookOn cfg "mock-pyright";
      };
    expected = {
      tool = true;
      hook = true;
    };
  };

  testMockStrictGateThrows = {
    expr =
      (builtins.tryEval (
        let
          cfg = eval {
            demo.enable = true;
          };
        in
        builtins.seq cfg.assertions cfg.warnings
      )).success;
    expected = false;
  };

  testMockStrictGateWarnsWhenNotStrict = {
    expr =
      let
        cfg = eval {
          demo.enable = true;
          presets.demo.strict-gate.strict = false;
        };
      in
      {
        failed = failedAssertions cfg;
        warned = lib.any (w: lib.hasInfix "demo.strict-gate" w) cfg.warnings;
      };
    expected = {
      failed = [ ];
      warned = true;
    };
  };

  testMockGlobalStrictFalseWarns = {
    expr =
      let
        cfg = eval {
          demo.enable = true;
          presets.strict = false;
        };
      in
      {
        failed = failedAssertions cfg;
        warned = cfg.warnings != [ ];
      };
    expected = {
      failed = [ ];
      warned = true;
    };
  };

  testMockStrictGateAppliesWithToken = {
    expr =
      let
        cfg = eval {
          demo.enable = true;
          demo.token = "ok";
        };
      in
      {
        inherit (cfg.presets.demo.strict-gate.result) applied;
        failed = failedAssertions cfg;
      };
    expected = {
      applied = true;
      failed = [ ];
    };
  };

  testMockPostgresExemplar = {
    expr =
      let
        off = eval { };
        on = eval { services.postgres.enable = true; };
      in
      {
        offPackages = off.packages;
        onPackages = on.packages;
      };
    expected = {
      offPackages = [ ];
      onPackages = [ "usql-fixture" ];
    };
  };

  # A preset that names a tool the host did not load gets a warning, not a
  # silent drop.
  testMissingPresetToolWarns = {
    expr =
      let
        cfg = evalLoaded (devenvLoad.modulesFor {
          categoryRoots = [ ../../fixtures/preset-shapes/missing-tool/shapes ];
        }) { };
      in
      {
        applied = cfg.presets.shapes.typo.result.applied;
        warned = lib.any (
          w: lib.hasInfix "shapes.typo" w && lib.hasInfix "not enabled: tool" w
        ) cfg.warnings;
      };
    expected = {
      applied = true;
      warned = true;
    };
  };

  testMockIdePresetIsOneTool = {
    expr =
      let
        tools = devenvLoad.refsOfTools [ mock.tools ];
        decls = devenvLoad.declsOf mock.presetRoots tools;
        ide = lib.findFirst (d: d.name == "ide.mock-ide") null decls;
      in
      {
        inherit (ide) path;
        toolName = (builtins.head ide.tools)._ref.path;
      };
    expected = {
      path = [
        "ide"
        "mock-ide"
      ];
      toolName = [
        "ide"
        "mock-ide"
      ];
    };
  };

  testMockPresetExtraOptionIsDeclared = {
    expr = (eval { }).presets.terminal.mock-provider.provider;
    expected = "alacritty";
  };

  testMockLocalToolAutoLowersTasks = {
    expr =
      let
        cfg = eval { languages.python.enable = true; };
        t = cfg.tasks."mock-check:verify" or null;
      in
      {
        tool = cfg.tools.mock-check.enable;
        hasTask = t != null;
        exec = if t == null then null else t.exec or null;
      };
    expected = {
      tool = true;
      hasTask = true;
      exec = "echo mock-check-verify";
    };
  };

  testMockFunctionProjectReceivesOptions = {
    expr =
      let
        cfg = eval { };
      in
      cfg.stdlib.markers.functionProjectSawName or false;
    expected = true;
  };

  testMockLeafReceivesStdlib = {
    expr =
      let
        markers = (eval { }).stdlib.markers;
      in
      {
        file = markers.stdlibArgFile or null;
        payload = markers.stdlibArgPayload or null;
        module = markers.stdlibArgModule or null;
      };
    expected = {
      file = stdlib.version;
      payload = stdlib.apiVersion;
      module = true;
    };
  };

  testOrdinaryModuleReceivesStdlib = {
    expr =
      (evalLoaded (
        devenvLoad.modulesFor mock.loadArgs
        ++ [
          (
            { stdlib, ... }:
            {
              stdlib.markers.ordinaryModuleSaw = stdlib.version;
            }
          )
        ]
      ) { }).stdlib.markers.ordinaryModuleSaw;
    expected = stdlib.version;
  };

  # The fields a preset file may declare. A change here is a change to the
  # public contract.
  testPresetFields = {
    expr = devenvLoad.presetFields;
    expected = [
      "path"
      "description"
      "when"
      "requires"
      "tools"
      "includes"
      "provides"
      "project"
      "module"
      "exportTasks"
      "workflows"
      "defaultEnable"
      "categoryPolicy"
      "extraOptions"
      "gitignore"
    ];
  };

  testPresetShapes = {
    expr = lib.genAttrs [
      "valid"
      "unknown-field"
      "unknown-include"
      "include-cycle"
      "include-string"
      "path-mismatch"
      "not-a-declaration"
    ] shapeLoads;
    expected = {
      valid = true;
      unknown-field = false;
      unknown-include = false;
      include-cycle = false;
      include-string = false;
      path-mismatch = false;
      not-a-declaration = false;
    };
  };

  # The file location is the identity; the mock opt-in preset declares no path.
  testPresetPathIsOptional = {
    expr =
      let
        decls = devenvLoad.declsOf mock.presetRoots (devenvLoad.refsOfTools [ mock.tools ]);
      in
      (lib.findFirst (decl: decl.name == "demo.opt-in") null decls).path;
    expected = [
      "demo"
      "opt-in"
    ];
  };

  testPresetIncludesTurnOnIncludedPresets = {
    expr =
      let
        markers =
          extra:
          let
            found = (eval extra).stdlib.markers;
          in
          {
            optIn = found.optIn or false;
            # This one defaults itself off with mkDefault in its module, so
            # the include has to outrank a default.
            optInModule = found.optInModule or false;
          };
      in
      {
        off = markers { };
        included = markers { presets.demo.bundle.enable = true; };
        # A plain definition in the project still wins over the include.
        overridden = markers {
          presets.demo.bundle.enable = true;
          presets.demo.opt-in.enable = false;
          presets.demo.opt-in-module.enable = false;
        };
      };
    expected = {
      off = {
        optIn = false;
        optInModule = false;
      };
      included = {
        optIn = true;
        optInModule = true;
      };
      overridden = {
        optIn = false;
        optInModule = false;
      };
    };
  };

  testPresetDescriptionReachesTheEnableOption = {
    expr =
      (lib.evalModules {
        modules = [
          { _module.args.pkgs = { }; }
          { options = fixtureOptions; }
        ]
        ++ devenvLoad.modulesFor mock.loadArgs;
      }).options.presets.demo.opt-in.enable.description;
    expected = "Apply the demo.opt-in preset when its when condition holds. Mock opt-in preset.";
  };

  testMockPresetExportsAndComposesTasks = {
    expr =
      let
        cfg = eval { presets.demo.task-workflow.enable = true; };
        sample = cfg.tasks."mock-cpu:sample" or null;
        report = cfg.tasks."mock-cpu:report" or null;
      in
      {
        hasSample = sample != null;
        hasReport = report != null;
        sampleBefore = if sample == null then [ ] else sample.before or [ ];
        reportAfter = if report == null then [ ] else report.after or [ ];
        sampleExec = if sample == null then null else sample.exec or null;
      };
    expected = {
      hasSample = true;
      hasReport = true;
      sampleBefore = [ "demo:build" ];
      reportAfter = [ "demo:build" ];
      sampleExec = "echo mock-cpu-sample";
    };
  };

  # #180: a preset that enables a tool and exports it has one body source. The
  # tool's lowered exec wins over the exported override, the workflow edge on
  # the same task still lands, and an already module-property field survives.
  # Pre-change the override is a conflicting definition.
  testMockExportAndEnableShareOneTaskBody = {
    expr =
      let
        cfg = eval { presets.demo.task-override.enable = true; };
        sample = cfg.tasks."mock-cpu:sample";
      in
      builtins.tryEval {
        inherit (sample) exec;
        before = sample.before or [ ];
        statsExec = cfg.tasks."mock-cpu:stats".exec;
      };
    expected = {
      success = true;
      value = {
        exec = "echo mock-cpu-sample";
        before = [ "demo:build" ];
        statsExec = "echo exported-stats";
      };
    };
  };

  # A preset that is not applied must not evaluate its task exports (the
  # taskConfig comment in devenv-modules.nix depends on mkIf push-down).
  testPresetNotAppliedSkipsExports = {
    expr =
      let
        cfg = eval { presets.demo.task-throw.enable = true; };
        forced = builtins.tryEval (builtins.deepSeq cfg.tasks cfg.tasks);
      in
      {
        inherit (forced) success;
        hasDemoTasks = lib.any (name: lib.hasPrefix "demo:" name) (builtins.attrNames cfg.tasks);
      };
    expected = {
      success = true;
      hasDemoTasks = false;
    };
  };

  # A tool-ref without `_ref` still normalizes from its path, but `_ref.path`
  # wins when both exist (#184).
  testNormalizeToolPrefersRefPayload = {
    expr =
      let
        ref = {
          _type = "tool-ref";
          path = [
            "stale"
            "leaf"
          ];
          _ref = {
            path = [
              "profilers"
              "cpu"
              "mock-cpu"
            ];
            name = "mock-cpu";
            tasks = { };
          };
        };
        plain = {
          _type = "tool-ref";
          path = [
            "profilers"
            "cpu"
            "mock-cpu"
          ];
        };
      in
      {
        payload = presetLib.normalizeTool ref;
        legacy = presetLib.normalizeTool plain;
        # A ref whose children are named `name` and `category` still wins on
        # `_ref`: the meta heuristic must not read it as a mkTool declaration.
        childNamed = presetLib.normalizeTool {
          _ref = {
            path = [
              "profilers"
              "cpu"
              "mock-cpu"
            ];
            name = "mock-cpu";
            tasks = { };
          };
          name = {
            _ref = {
              path = [
                "child"
                "name"
              ];
              name = "name";
              tasks = { };
            };
          };
          category = {
            _ref = {
              path = [
                "child"
                "category"
              ];
              name = "category";
              tasks = { };
            };
          };
        };
      };
    expected = {
      payload = {
        path = [
          "profilers"
          "cpu"
          "mock-cpu"
        ];
        name = "mock-cpu";
      };
      legacy = {
        path = [
          "profilers"
          "cpu"
          "mock-cpu"
        ];
        name = "mock-cpu";
      };
      childNamed = {
        path = [
          "profilers"
          "cpu"
          "mock-cpu"
        ];
        name = "mock-cpu";
      };
    };
  };

  # stdlib.generated contract: one entry per path. A duplicate lands as a
  # failed assertion naming the path (evalModules does not throw on them;
  # devenv checks assertions).
  testGeneratedRejectsDuplicatePath = {
    expr =
      let
        failed =
          entries:
          map (a: a.message) (
            lib.filter (a: !a.assertion) (evalCore { stdlib.generated = entries; }).assertions
          );
        ok = {
          path = "a.txt";
          task = "a:update";
          script = "sync-a";
          source = "/nix/store/x";
        };
      in
      {
        one = failed [ ok ];
        duplicate = failed [
          ok
          (
            ok
            // {
              path = "a.txt";
              task = "b:update";
            }
          )
        ];
        distinct = failed [
          ok
          (
            ok
            // {
              path = "b.txt";
              task = "b:update";
            }
          )
        ];
      };
    expected = {
      one = [ ];
      duplicate = [ "stdlib.generated: duplicate path a.txt: one entry per file" ];
      distinct = [ ];
    };
  };

  testGeneratedPathStaysUnderTheRoot = {
    expr =
      let
        accepts =
          path:
          (builtins.tryEval (
            builtins.deepSeq (evalCore {
              stdlib.generated = [
                {
                  inherit path;
                  task = "a:update";
                  script = "sync-a";
                  source = "/nix/store/x";
                }
              ];
            }) true
          )).success;
      in
      {
        relative = accepts ".github/workflows/test.yml";
        absolute = accepts "/etc/passwd";
        parent = accepts "../outside.txt";
        empty = accepts "";
      };
    expected = {
      relative = true;
      absolute = false;
      parent = false;
      empty = false;
    };
  };

  # `stdlib:update-generated` forwards its arguments to every writer, so
  # `devenv tasks run stdlib:update-generated -- --dry-run` compares only.
  testUpdateGeneratedTaskForwardsArguments = {
    expr =
      let
        cfg = evalCore {
          stdlib.generated = [
            {
              path = "a.txt";
              task = "a:update";
              script = "sync-a";
              source = "/nix/store/x";
            }
          ];
        };
      in
      {
        hasTask = cfg.tasks ? "stdlib:update-generated";
        forwards = lib.hasInfix ''"$@"'' (cfg.tasks."stdlib:update-generated".exec or "");
        runsScript = lib.hasInfix "sync-a" (cfg.tasks."stdlib:update-generated".exec or "");
      };
    expected = {
      hasTask = true;
      forwards = true;
      runsScript = true;
    };
  };
}
