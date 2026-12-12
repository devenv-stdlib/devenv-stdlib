# stdlib.log / report inventory / mock CI matrix preset (mock-framework only).
{
  lib,
  versions,
  ...
}:
let
  stdlib = import ../../../stdlib { inherit lib; };
  devenvLoad = import ../../../stdlib/devenv.nix { inherit lib; };
  mock = import ../../lib/mock-framework.nix { inherit lib; };

  freeform = lib.types.submodule {
    freeformType = lib.types.lazyAttrsOf lib.types.anything;
  };

  eval =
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
            demo = lib.mkOption {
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
            tasks = lib.mkOption {
              type = freeform;
              default = { };
            };
          };
          config = extra;
        }
      ]
      ++ devenvLoad.modulesFor mock.loadArgs;
    }).config;

  contains = needle: haystack: lib.hasInfix needle haystack;
in
{
  # REP-17: every documented function, not a sample.
  testStdlibLogApiSurface = {
    expr =
      let
        names = [
          "trace"
          "debug"
          "info"
          "warn"
          "warnIf"
          "trace'"
          "debug'"
          "info'"
          "warn'"
        ];
      in
      {
        inherit (stdlib.log) usingNixLog;
        allFunctions = lib.all (name: builtins.isFunction stdlib.log.${name}) names;
      };
    expected = {
      usingNixLog = false;
      allFunctions = true;
    };
  };

  testReportInventoryListsHooksAndPresets = {
    expr =
      let
        inv = stdlib.report.inventory {
          presets = {
            python = {
              lint = {
                ruff = {
                  enable = true;
                  result = {
                    applied = true;
                    triggered = true;
                    inert = false;
                  };
                };
              };
            };
            demo = {
              inert = {
                enable = true;
                result = {
                  applied = false;
                  triggered = true;
                  inert = true;
                };
              };
            };
          };
          tools = {
            alacritty = {
              enable = true;
            };
            warp = {
              enable = false;
            };
          };
          gitHooks = {
            ruff = {
              enable = true;
            };
            lychee = {
              enable = false;
            };
            nixfmt = {
              enable = true;
            };
          };
          matrix = versions.languageMatrixReport {
            pythonOn = true;
            python = versions.emptyPython // {
              min = "3.12";
            };
          };
        };
        text = stdlib.report.formatReport inv;
      in
      {
        inherit (inv.presets) applied inert;
        tools = inv.tools.enabled;
        hooks = inv.gitHooks.enabled;
        matrixEmpty = inv.matrix.empty;
        hasRuffPath = contains "python.lint.ruff" text;
        hasMatrix = contains "Build matrix" text;
        hasPython = contains "python:" text;
        hasNaviHint = contains stdlib.report.toolsNaviHint text;
      };
    expected = {
      applied = [ "python.lint.ruff" ];
      inert = [ "demo.inert" ];
      tools = [ "alacritty" ];
      hooks = [
        "nixfmt"
        "ruff"
      ];
      matrixEmpty = false;
      hasRuffPath = true;
      hasMatrix = true;
      hasPython = true;
      hasNaviHint = true;
    };
  };

  testReportInventoryWalksNamespacedToolTrees = {
    expr =
      let
        inv = stdlib.report.inventory {
          tools = {
            python = {
              lint = {
                ruff = {
                  enable = true;
                };
                pyright = {
                  enable = false;
                };
              };
            };
            javascript = {
              lint = {
                prettier = {
                  enable = true;
                };
              };
            };
            alacritty = {
              enable = true;
            };
            warp = {
              enable = false;
            };
          };
        };
        text = stdlib.report.formatReport inv;
      in
      {
        tools = inv.tools.enabled;
        hasNamespaced = contains "python.lint.ruff" text;
        notNone = !(contains "Enabled tools: (none)" text);
      };
    expected = {
      tools = [
        "alacritty"
        "javascript.lint.prettier"
        "python.lint.ruff"
      ];
      hasNamespaced = true;
      notNone = true;
    };
  };

  testReportGeneratedFilesDryRunOnEnterShell = {
    expr =
      let
        inv = stdlib.report.inventory {
          generated = [
            {
              path = ".github/workflows/test.yml";
              task = "ci:update-language-matrix";
              script = "sync-language-versions-workflow";
              source = "/nix/store/eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee-test.yml";
            }
            {
              path = ".github/workflows/pr-metrics.yml";
              task = "ci:update-pr-metrics";
              script = "sync-pr-metrics-workflow";
              source = "/nix/store/ffffffffffffffffffffffffffffffff-pr-metrics.yml";
            }
          ];
        };
        text = stdlib.report.formatReport inv;
        enter = stdlib.report.mkEnterShellSnippet inv;
      in
      {
        paths = map (g: g.path) inv.generated;
        formatListsMatrix = contains ".github/workflows/test.yml ← ci:update-language-matrix" text;
        formatListsPrMetrics = contains ".github/workflows/pr-metrics.yml ← ci:update-pr-metrics" text;
        formatListsComposite = contains "stdlib:update-generated" text;
        enterHasCmp = contains "cmp -s" enter;
        enterHasStaleHint = contains "is stale — run: devenv tasks run ci:update-language-matrix" enter;
        enterHasComposite = contains "Regenerate all with: devenv tasks run stdlib:update-generated" enter;
        enterHasCompositeOnce =
          builtins.length (
            lib.splitString "Regenerate all with: devenv tasks run stdlib:update-generated" enter
          )
          - 1 == 1;
        enterHasUpToDate = contains "Generated files: up to date" enter;
      };
    expected = {
      paths = [
        ".github/workflows/test.yml"
        ".github/workflows/pr-metrics.yml"
      ];
      formatListsMatrix = true;
      formatListsPrMetrics = true;
      formatListsComposite = true;
      enterHasCmp = true;
      enterHasStaleHint = true;
      enterHasComposite = true;
      enterHasCompositeOnce = true;
      enterHasUpToDate = true;
    };
  };

  testReportEnsureNewlineDryRunDoesNotCmpSource = {
    expr =
      let
        inv = stdlib.report.inventory {
          generated = [
            {
              path = "example.lock";
              task = "example:ensure-newline";
              script = "sync-example-lock";
              mode = "ensure-newline";
            }
          ];
        };
        enter = stdlib.report.mkEnterShellSnippet inv;
      in
      {
        inherit ((builtins.head inv.generated)) mode;
        usesTail = contains "tail -c1" enter;
        namesFile = contains "example.lock is stale" enter;
        noCmpAgainstEmptySource = !(contains "cmp -s ''" enter);
      };
    expected = {
      mode = "ensure-newline";
      usesTail = true;
      namesFile = true;
      noCmpAgainstEmptySource = true;
    };
  };

  # Block mode: the writer owns the splice, so its --dry-run is the only check.
  testReportBlockModeDryRunsScript = {
    expr =
      let
        inv = stdlib.report.inventory {
          generated = [
            {
              path = ".gitignore";
              task = "stdlib:update-gitignore";
              script = "sync-gitignore";
              mode = "block";
            }
          ];
        };
        enter = stdlib.report.mkEnterShellSnippet inv;
        runs = lib.splitString "sync-gitignore" enter;
        dryRuns = lib.splitString "sync-gitignore --dry-run" enter;
      in
      {
        inherit ((builtins.head inv.generated)) mode;
        scriptDryRun = builtins.length dryRuns == 2;
        onlyDryRun = builtins.length runs == builtins.length dryRuns;
        noCmp = !(contains "cmp -s" enter);
        namesFile = contains ".gitignore is stale" enter;
      };
    expected = {
      mode = "block";
      scriptDryRun = true;
      onlyDryRun = true;
      noCmp = true;
      namesFile = true;
    };
  };

  testMockCiLanguageMatrixPresetOwnsWorkflow = {
    expr =
      let
        cfg = eval {
          languages.python.enable = true;
          supported.python.min = "3.12";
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
        hasCompositeTask = cfg.tasks ? "stdlib:update-generated";
        enterWritesMatrix = contains "sync-language-versions-workflow" cfg.enterShell;
        enterHasStaleHint = contains "ci:update-language-matrix" cfg.enterShell;
        reportWarning = lib.any (w: lib.hasInfix "stdlib status:" w) cfg.warnings;
        enterHasReport = contains "stdlib status:" cfg.enterShell;
        hooksIncludeRuff = (cfg.git-hooks.hooks.mock-ruff or { }).enable or false;
        reportListsHooks = lib.any (w: lib.hasInfix "mock-ruff" w) cfg.warnings;
        reportListsGenerated = lib.any (w: lib.hasInfix ".github/workflows/test.yml" w) cfg.warnings;
      };
    expected = {
      applied = true;
      attrpath = true;
      hasMarker = true;
      matrixEmpty = false;
      hasSync = true;
      hasUpdateTask = true;
      hasCompositeTask = true;
      enterWritesMatrix = false;
      enterHasStaleHint = true;
      reportWarning = true;
      enterHasReport = true;
      hooksIncludeRuff = true;
      reportListsHooks = true;
      reportListsGenerated = true;
    };
  };

  testReportListsToolsEnabledByThinPresets = {
    expr =
      let
        cfg = eval {
          languages.python.enable = true;
          supported.python.min = "3.12";
        };
        report = lib.findFirst (w: lib.hasInfix "stdlib status:" w) "" cfg.warnings;
      in
      {
        ruffEnable = cfg.tools.mock-ruff.enable;
        pyrightEnable = cfg.tools.mock-pyright.enable;
        reportListsRuff = contains "  - mock-ruff" report;
        reportListsPyright = contains "  - mock-pyright" report;
        toolsNotNone = !(contains "Enabled tools: (none)" report);
      };
    expected = {
      ruffEnable = true;
      pyrightEnable = true;
      reportListsRuff = true;
      reportListsPyright = true;
      toolsNotNone = true;
    };
  };

  testReportHintsNaviForToolUsage = {
    expr =
      let
        withTools = stdlib.report.formatReport (
          stdlib.report.inventory {
            tools = {
              ruff = {
                enable = true;
              };
            };
          }
        );
        withoutTools = stdlib.report.formatReport (
          stdlib.report.inventory {
            tools = { };
          }
        );
        hint = stdlib.report.toolsNaviHint;
      in
      {
        inherit hint;
        withToolsHasHint = contains hint withTools;
        withoutToolsHasHint = contains hint withoutTools;
        exactWording = hint == "Use navi <tool name> to understand its usage.";
        afterEnabledTools =
          (contains "Enabled tools:\n  - ruff\n${hint}" withTools)
          && (contains "Enabled tools: (none)\n${hint}" withoutTools);
      };
    expected = {
      hint = "Use navi <tool name> to understand its usage.";
      withToolsHasHint = true;
      withoutToolsHasHint = true;
      exactWording = true;
      afterEnabledTools = true;
    };
  };

  testReportCanBeDisabled = {
    expr =
      let
        cfg = eval {
          stdlib.report.enable = false;
        };
      in
      {
        reportWarning = lib.any (w: lib.hasInfix "stdlib status:" w) cfg.warnings;
        enterShellClear = !(lib.hasInfix "stdlib status:" cfg.enterShell);
      };
    expected = {
      reportWarning = false;
      enterShellClear = true;
    };
  };

  testMatrixReportEmpty = {
    expr = (versions.languageMatrixReport { }).empty;
    expected = true;
  };

  testFlattenPresetLeavesIncludesHubChildren = {
    expr = map (l: l.id) (
      stdlib.report.flattenPresetLeaves {
        strict = false;
        hub = {
          enable = true;
          result.applied = true;
          child = {
            enable = false;
            result.applied = false;
          };
        };
      }
    );
    expected = [
      "hub"
      "hub.child"
    ];
  };

  # The summary is a contract: every section, in order, with the navi hint
  # right after Enabled tools and Generated files last when non-empty.
  testReportFormatSectionOrderGolden = {
    expr = stdlib.report.formatReport (
      stdlib.report.inventory {
        presets = {
          python.lint.ruff = {
            enable = true;
            result = {
              applied = true;
              triggered = true;
              inert = false;
            };
          };
          demo.inert = {
            enable = true;
            result = {
              applied = false;
              triggered = true;
              inert = true;
            };
          };
          demo.off = {
            enable = false;
            result = {
              applied = false;
              triggered = false;
              inert = true;
            };
          };
        };
        tools = {
          ruff.enable = true;
          warp.enable = false;
        };
        gitHooks = {
          nixfmt.enable = true;
          ruff.enable = true;
          lychee.enable = false;
        };
        treefmtPrograms = {
          nixfmt.enable = true;
          ruff.enable = true;
          ruff-check.enable = true;
        };
        treefmtFormatters = {
          biome-lint = { };
        };
        generated = [
          {
            path = ".github/workflows/test.yml";
            task = "ci:update-language-matrix";
            source = "/nix/store/ssssssssssssssssssssssssssssssss-test.yml";
          }
        ];
      }
    );
    expected = lib.concatStringsSep "\n" [
      "stdlib status:"
      "Applied presets:"
      "  - python.lint.ruff"
      "Inert presets (triggered, not applied):"
      "  - demo.inert"
      "Enabled tools:"
      "  - ruff"
      "Use navi <tool name> to understand its usage."
      "Enabled linters (treefmt):"
      "  - biome-lint"
      "  - nixfmt"
      "  - ruff-check"
      "Enabled git-hooks / pre-commit:"
      "  - nixfmt"
      "  - ruff"
      "Unused available categories: (none)"
      "Build matrix: (not available in this evaluator)"
      "Generated files (devenv tasks run stdlib:update-generated):"
      "  - .github/workflows/test.yml ← ci:update-language-matrix"
    ];
  };

  # Three matrix states: absent, empty plan, populated plan (enabled rows only).
  testReportFormatMatrixVariants = {
    expr =
      let
        fmt = matrix: stdlib.report.formatReport (stdlib.report.inventory { inherit matrix; });
        empty = fmt {
          empty = true;
          runners = [ "ubuntu-latest" ];
          languages = { };
        };
        full = fmt {
          empty = false;
          runners = [ "ubuntu-latest" ];
          languages = {
            python = {
              enabled = true;
              rows = [
                {
                  os = "ubuntu-latest";
                  implementation = "cpython";
                  python_version = "3.12";
                }
                {
                  os = "ubuntu-latest";
                  implementation = "cpython";
                  python_version = "3.13";
                }
              ];
            };
            rust = {
              enabled = false;
              rows = [ { os = "ubuntu-latest"; } ];
            };
            go = {
              enabled = true;
              rows = [ ];
            };
          };
        };
        absent = fmt null;
      in
      {
        hasEmpty = contains "Build matrix: empty (no-language-matrix)" empty;
        emptyRunners = contains "  runners: ubuntu-latest" empty;
        hasHeader = contains "Build matrix (test.yml strategy):" full;
        hasPython = contains "  - python: ubuntu-latest/cpython/3.12, ubuntu-latest/cpython/3.13" full;
        noRust = !(contains "rust:" full);
        hasGoNoRows = contains "  - go: (enabled, no version rows)" full;
        absent = contains "Build matrix: (not available in this evaluator)" absent;
      };
    expected = {
      hasEmpty = true;
      emptyRunners = true;
      hasHeader = true;
      hasPython = true;
      noRust = true;
      hasGoNoRows = true;
      absent = true;
    };
  };

  testReportInventoryPresetDisabled = {
    expr =
      (stdlib.report.inventory {
        presets = {
          a = {
            enable = false;
            result = { };
          };
          b = {
            enable = true;
            result.applied = true;
          };
        };
      }).presets;
    expected = {
      applied = [ "b" ];
      inert = [ ];
      disabled = [ "a" ];
    };
  };

  testReportInventoryGeneratedDefaults = {
    expr =
      builtins.head
        (stdlib.report.inventory {
          generated = [
            {
              path = "tracked.txt";
              task = "example:update";
            }
          ];
        }).generated;
    expected = {
      path = "tracked.txt";
      task = "example:update";
      script = null;
      source = "";
      mode = "copy";
    };
  };

  testReportFormatGeneratedEmpty = {
    expr = stdlib.report.formatGenerated [ ];
    expected = [ ];
  };

  # The enterShell summary is a single-quoted printf: every quote escapes.
  testReportEnterShellEscapesSingleQuotes = {
    expr =
      let
        enter = stdlib.report.mkEnterShellSnippet (
          stdlib.report.inventory {
            unusedCategories = [ "lang.o'brien" ];
          }
        );
      in
      {
        raw = contains "lang.o'brien" enter;
        escaped = contains "lang.o'\\''brien" enter;
      };
    expected = {
      raw = false;
      escaped = true;
    };
  };

  # enterShell only compares; the write is the user's task.
  testReportEnterShellDryRunIsReadOnly = {
    expr =
      let
        enter = stdlib.report.mkEnterShellSnippet (
          stdlib.report.inventory {
            generated = [
              {
                path = "tracked.txt";
                task = "example:update";
                source = "/nix/store/ssssssssssssssssssssssssssssssss-tracked.txt";
              }
            ];
          }
        );
      in
      {
        hasCmp = contains "cmp -s" enter;
        noCopy = !(contains "cp " enter);
        noMove = !(contains "mv " enter);
        noMkdir = !(contains "mkdir" enter);
      };
    expected = {
      hasCmp = true;
      noCopy = true;
      noMove = true;
      noMkdir = true;
    };
  };

  testReportEnterShellCanBeDisabled = {
    expr =
      let
        cfg = eval {
          stdlib.report.enterShell = false;
        };
      in
      {
        warning = lib.any (w: lib.hasInfix "stdlib status:" w) cfg.warnings;
        enter = lib.hasInfix "stdlib status:" cfg.enterShell;
      };
    expected = {
      warning = true;
      enter = false;
    };
  };

  # Both channels are on by default (Q1 would change this).
  testReportDefaultPrintsBothChannels = {
    expr =
      let
        cfg = eval { };
        hasSummary = text: lib.hasInfix "stdlib status:" text;
      in
      {
        warning = lib.any hasSummary cfg.warnings;
        enterShell = hasSummary cfg.enterShell;
      };
    expected = {
      warning = true;
      enterShell = true;
    };
  };

  # REP-02: no Generated files section when the inventory has none.
  testReportFormatOmitsEmptyGeneratedSection = {
    expr =
      let
        text = stdlib.report.formatReport (stdlib.report.inventory { });
      in
      {
        noGeneratedSection = !(contains "Generated files" text);
        hasMatrix = contains "Build matrix:" text;
      };
    expected = {
      noGeneratedSection = true;
      hasMatrix = true;
    };
  };

  # REP-02: every empty section reads (none); Generated files is absent.
  testReportFormatEmptyInventoryGolden = {
    expr = stdlib.report.formatReport (stdlib.report.inventory { });
    expected = ''
      stdlib status:
      Applied presets: (none)
      Inert presets (triggered, not applied): (none)
      Enabled tools: (none)
      Use navi <tool name> to understand its usage.
      Enabled linters (treefmt): (none)
      Enabled git-hooks / pre-commit: (none)
      Unused available categories: (none)
      Build matrix: (not available in this evaluator)'';
  };

  testReportOptionsDefault = {
    expr =
      let
        cfg = eval { };
      in
      {
        inherit (cfg.stdlib.report) enable enterShell;
      };
    expected = {
      enable = true;
      enterShell = true;
    };
  };

  # A node with a bool enable is a leaf; module internals under it are not
  # walked (config.tools.<name> is a module instance).
  testReportToolInventoryStopsAtEnableLeaf = {
    expr = map (l: l.id) (
      stdlib.report.flattenToolLeaves {
        ruff = {
          enable = true;
          _module.args.config.tools.inner.enable = true;
          meta.description = "linter";
        };
        python.lint.pyright.enable = false;
      }
    );
    expected = [
      "python.lint.pyright"
      "ruff"
    ];
  };
}
