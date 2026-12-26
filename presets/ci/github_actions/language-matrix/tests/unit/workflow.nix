# Real CI matrix preset: owns workflow sync + report surface (not mocked).
{ lib, ... }:
let
  devenvLoad = import <devenv4monorepo/stdlib/devenv.nix> { inherit lib; };
  presetRoot = <devenv4monorepo/presets>;
  toolsRoot = <devenv4monorepo/tools>;

  freeform = lib.types.submodule {
    freeformType = lib.types.lazyAttrsOf lib.types.anything;
  };

  eval =
    extra:
    let
      # A list is separate modules (devenv.nix and devenv.local.nix). One
      # attrset stays a single module.
      parts = if builtins.isList extra then extra else [ extra ];
    in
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
        {
          options = {
            name = lib.mkOption {
              type = lib.types.str;
              default = "fixture";
            };
            languages = lib.mkOption {
              type = freeform;
              default = { };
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
            git-hooks.enable = lib.mkOption {
              type = lib.types.bool;
              default = false;
            };
            git-hooks.hooks = lib.mkOption {
              type = lib.types.attrsOf lib.types.anything;
              default = { };
            };
            # Real language formatters (rustfmt/gofmt/prettier/ruff) set
            # treefmt.config; stub the option so owner-suite evals that load
            # tools/ without devenv's treefmt module still type-check.
            treefmt = lib.mkOption {
              type = freeform;
              default = { };
            };
            # The docs.lint preset is loaded from defaultRoots and sets
            # project.linters; stub the option so evals without devenv's
            # linters module type-check.
            linters = lib.mkOption {
              type = freeform;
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
            tasks = lib.mkOption {
              type = freeform;
              default = { };
            };
          };
        }
      ]
      ++ map (config: { inherit config; }) parts
      ++ devenvLoad.modulesFor {
        categoryRoots = devenvLoad.defaultRoots presetRoot;
        tools = [ toolsRoot ];
      };
    }).config;

  contains = needle: haystack: lib.hasInfix needle haystack;
in
{
  testCiLanguageMatrixPresetOwnsWorkflow = {
    expr =
      let
        cfg = eval {
          languages.python.enable = true;
          supported.python.min = "3.12";
          # Decision 12: presets default off; turn on what this suite exercises.
          presets.ci.github_actions.language-matrix.enable = true;
          presets.python.supported.enable = true;
          presets.python.lint.ruff.enable = true;
        };
      in
      {
        applied = cfg.presets.ci.github_actions.language-matrix.result.applied or false;
        attrpath = contains "ci.github_actions.language-matrix" (
          lib.concatStringsSep "\n" (map (w: w) cfg.warnings)
        );
        hasMarker = cfg.stdlib.markers ? ciMatrix;
        matrixEmpty = (cfg.stdlib.markers.ciMatrix or { }).empty or true;
        hasSync = cfg.scripts ? sync-language-versions-workflow;
        hasUpdateTask = cfg.tasks ? "ci:update-language-matrix";
        hasActionlintSync = cfg.scripts ? sync-language-versions-actionlint;
        hasActionlintTask = cfg.tasks ? "ci:update-actionlint";
        actionlintGenerated = lib.any (g: g.path == ".github/actionlint.yaml") cfg.stdlib.generated;
        actionlintListsRunner =
          contains "ubuntu-26.04"
            (lib.findFirst (g: g.path == ".github/actionlint.yaml") {
              source.text = "";
            } cfg.stdlib.generated).source.text;
        hasCompositeTask = cfg.tasks ? "stdlib:update-generated";
        enterWritesMatrix = contains "sync-language-versions-workflow" cfg.enterShell;
        enterHasStaleHint = contains "ci:update-language-matrix" cfg.enterShell;
        reportWarning = lib.any (w: lib.hasInfix "stdlib status:" w) cfg.warnings;
        enterHasReport = contains "stdlib status:" cfg.enterShell;
        reportListsHooks = lib.any (w: lib.hasInfix "ruff" w) cfg.warnings;
        # Ruff lives on treefmt (ruff-check / ruff-format), not git-hooks.ruff.
        treefmtIncludesRuff =
          ((cfg.treefmt.config.programs.ruff-check or { }).enable or false)
          && ((cfg.treefmt.config.programs.ruff-format or { }).enable or false);
      };
    expected = {
      applied = true;
      attrpath = true;
      hasMarker = true;
      matrixEmpty = false;
      hasSync = true;
      hasUpdateTask = true;
      hasActionlintSync = true;
      hasActionlintTask = true;
      actionlintGenerated = true;
      actionlintListsRunner = true;
      hasCompositeTask = true;
      enterWritesMatrix = false;
      enterHasStaleHint = true;
      reportWarning = true;
      enterHasReport = true;
      reportListsHooks = true;
      treefmtIncludesRuff = true;
    };
  };

  # Two modules each add part of the runtime set. The merged options keep
  # one entry per value, in first-seen order, and the workflow matches one
  # module that listed that set.
  testCiLanguageMatrixDuplicateMultiRuntimesCollapse = {
    expr =
      let
        bounds = {
          languages.javascript.enable = true;
          languages.python.enable = true;
          languages.rust.enable = true;
          presets.ci.github_actions.language-matrix.enable = true;
          presets.javascript.supported.enable = true;
          presets.python.supported.enable = true;
          presets.rust.supported.enable = true;
          supported.javascript.nodejs.min = "22";
          supported.javascript.nodejs.max = "22";
          supported.javascript.bun.min = "1";
          supported.javascript.bun.max = "1";
          supported.javascript.deno.min = "2.9";
          supported.javascript.deno.max = "2.9";
          supported.python.min = "3.12";
          supported.python.max = "3.12";
          supported.rust.min = "1.85.0";
        };
        withLists =
          lists:
          lib.recursiveUpdate bounds {
            supported.javascript.runtimes = lists.runtimes;
            supported.python.implementations = lists.implementations;
            supported.rust.channels = lists.channels;
          };
        once = eval (withLists {
          runtimes = [
            "nodejs"
            "bun"
            "deno"
          ];
          implementations = [
            "cpython"
            "pypy"
          ];
          channels = [
            "stable"
            "beta"
            "nightly"
          ];
        });
        twice = eval [
          (withLists {
            runtimes = [
              "nodejs"
              "bun"
            ];
            implementations = [ "cpython" ];
            channels = [
              "stable"
              "beta"
            ];
          })
          (withLists {
            runtimes = [
              "bun"
              "deno"
            ];
            implementations = [
              "pypy"
              "cpython"
            ];
            channels = [
              "nightly"
              "stable"
            ];
          })
        ];
        rows = cfg: lang: cfg.stdlib.markers.ciMatrix.languages.${lang}.rows;
        yml =
          cfg:
          (lib.findFirst (g: g.path == ".github/workflows/test.yml") {
            source.text = "";
          } cfg.stdlib.generated).source.text;
      in
      {
        jsMerged =
          twice.supported.javascript.runtimes == [
            "nodejs"
            "bun"
            "deno"
          ];
        pyMerged =
          twice.supported.python.implementations == [
            "cpython"
            "pypy"
          ];
        rustMerged =
          twice.supported.rust.channels == [
            "stable"
            "beta"
            "nightly"
          ];
        jsRows = rows once "javascript" == rows twice "javascript";
        pyRows = rows once "python" == rows twice "python";
        rustRows = rows once "rust" == rows twice "rust";
        workflow = yml once == yml twice;
      };
    expected = {
      jsMerged = true;
      pyMerged = true;
      rustMerged = true;
      jsRows = true;
      pyRows = true;
      rustRows = true;
      workflow = true;
    };
  };

  testCiLanguageMatrixRunsHooksOnce = {
    expr =
      let
        base = {
          languages.python.enable = true;
          languages.rust.enable = true;
          supported.python.min = "3.12";
          supported.rust.min = "1.85.0";
          presets.ci.github_actions.language-matrix.enable = true;
          presets.python.supported.enable = true;
          presets.rust.supported.enable = true;
          git-hooks.enable = true;
          git-hooks.hooks.example.enable = true;
          tasks."devenv:git-hooks:run".exec = "prek run --all-files";
        };
        yml =
          cfg:
          (lib.findFirst (g: g.path == ".github/workflows/test.yml") {
            source.text = "";
          } cfg.stdlib.generated).source.text;
        mode =
          hooks:
          eval (
            lib.recursiveUpdate base {
              presets.ci.github_actions.language-matrix.hooks = hooks;
            }
          );
        separate = eval base;
        external = mode "external";
        each = mode "matrix";
        skipped = eval (
          lib.recursiveUpdate base {
            presets.ci.github_actions.language-matrix.runTestHooks = false;
          }
        );
        count =
          needle: text: lib.length (lib.filter (line: lib.hasInfix needle line) (lib.splitString "\n" text));
      in
      {
        separateLint = contains "  language-matrix-lint:\n    name: Lint (prek)" (yml separate);
        lintLanguages = contains "devenv --option languages.python.enable:bool true --option languages.rust.enable:bool true tasks run ci:language-matrix-lint" (
          yml separate
        );
        dependencies = count "needs: language-matrix-lint" (yml separate);
        skippedCells = count "language-matrix.runTestHooks:bool false test" (yml separate);
        externalLint = contains "language-matrix-lint:" (yml external);
        externalSkips = count "language-matrix.runTestHooks:bool false test" (yml external);
        eachLint = contains "language-matrix-lint:" (yml each);
        eachSkips = contains "runTestHooks" (yml each);
        defaultHook = separate.tasks."devenv:git-hooks:run".exec;
        skippedHook = skipped.tasks."devenv:git-hooks:run".exec;
        lintDependsOnHooks = lib.elem "devenv:git-hooks:run" separate.tasks."ci:language-matrix-lint".after;
      };
    expected = {
      separateLint = true;
      lintLanguages = true;
      dependencies = 2;
      skippedCells = 2;
      externalLint = false;
      externalSkips = 2;
      eachLint = false;
      eachSkips = false;
      defaultHook = "prek run --all-files";
      skippedHook = "echo \"Git hooks run in the lint job.\"";
      lintDependsOnHooks = true;
    };
  };

  testCiLanguageMatrixTypeScriptOverrideGating = {
    expr =
      let
        base = {
          presets.ci.github_actions.language-matrix.enable = true;
          presets.typescript.ci-matrix.enable = true;
          presets.javascript.supported.enable = true;
        };
        override = {
          stdlib.categories.policies.typescript.available = true;
        };
        runtimes = {
          supported.javascript.runtimes = [ "nodejs" ];
          supported.javascript.nodejs.min = "22";
        };
        result =
          configs:
          let
            cfg = eval (lib.foldl' lib.recursiveUpdate base configs);
            generated =
              builtins.tryEval
                (lib.findFirst (g: g.path == ".github/workflows/test.yml") {
                  source.text = "";
                } cfg.stdlib.generated).source.text;
          in
          if !generated.success then
            "error"
          else if contains "\n  javascript:" generated.value then
            "javascript"
          else
            "none";
      in
      {
        overrideEmpty = result [ override ];
        overrideExplicitEmpty = result [
          override
          { supported.javascript.runtimes = [ ]; }
        ];
        modeOnEmpty = result [ { stdlib.categories.policies.typescript.mode = "on"; } ];
        overrideRuntimes = result [
          override
          runtimes
        ];
        enabledEmpty = result [ { languages.typescript.enable = true; } ];
        enabledRuntimes = result [
          { languages.typescript.enable = true; }
          runtimes
        ];
        disabledEmpty = result [ ];
        modeOff = result [
          override
          runtimes
          { stdlib.categories.policies.typescript.mode = "off"; }
        ];
        javascriptEnabledEmpty = result [
          override
          { languages.javascript.enable = true; }
        ];
      };
    expected = {
      overrideEmpty = "none";
      overrideExplicitEmpty = "none";
      modeOnEmpty = "none";
      overrideRuntimes = "javascript";
      enabledEmpty = "error";
      enabledRuntimes = "javascript";
      disabledEmpty = "none";
      modeOff = "none";
      javascriptEnabledEmpty = "error";
    };
  };

}
