# Unused-category warnings for available language/service categories.
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  # Private helpers (unusedPaths / unusedWarnings) — not on public lib.categories.warnings.
  categoryWarnings = import ../../../stdlib/category-warnings.nix { inherit lib; };

  warnFor =
    {
      config ? { },
      tools ? [ ],
      leaves ? [ ],
    }:
    categoryWarnings.unusedWarnings {
      inherit config tools leaves;
      presets = { };
    };

  hasWarn = path: warnings: lib.any (w: lib.hasInfix "category ${path}:" w) warnings;

  fixture = ../../fixtures/shared-language-warnings;
  devenvLoad = import ../../../stdlib/devenv.nix { inherit lib; };
  freeform = lib.types.submodule {
    freeformType = lib.types.lazyAttrsOf lib.types.anything;
  };
  evalLoaded =
    extra:
    (lib.evalModules {
      modules = [
        { _module.args.pkgs = { }; }
        {
          options = {
            languages = lib.mkOption {
              type = freeform;
              default = { };
            };
            services = lib.mkOption {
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
          };
          config = lib.mkMerge [
            {
              languages.javascript.enable = true;
              languages.typescript.enable = true;
            }
            extra
          ];
        }
      ]
      ++ devenvLoad.modulesFor {
        presetDirs = [ (fixture + "/presets") ];
        tools = [ (fixture + "/tools") ];
      };
    }).config;

  languageWarnings =
    extra:
    let
      cfg = evalLoaded extra;
    in
    lib.filter (path: hasWarn path cfg.warnings) [
      "lang.javascript"
      "lang.javascript.linters"
      "lang.typescript"
      "lang.typescript.linters"
    ];
in
{
  testCategoryWarningsApiExport = {
    expr = {
      nested = stdlib.categories ? warnings;
      flatGone = !(stdlib ? categoryWarnings);
      publicHidesUnused = !(stdlib.categories.warnings ? unusedWarnings);
      privateHasUnused = categoryWarnings ? unusedWarnings;
      nChecks = builtins.length categoryWarnings.checks;
    };
    expected = {
      nested = true;
      flatGone = true;
      publicHidesUnused = true;
      privateHasUnused = true;
      # 58 langs × 2 (lang + linters) + 43 services
      nChecks = 159;
    };
  };

  testCategoryWarningsSilentWhenUnavailable = {
    expr = warnFor { } == [ ];
    expected = true;
  };

  testCategoryWarningsWhenLanguageAvailableUnused = {
    expr =
      let
        ws = warnFor {
          config = {
            languages.zig.enable = true;
          };
        };
      in
      {
        hasZig = hasWarn "lang.zig" ws;
        hasZigLinters = hasWarn "lang.zig.linters" ws;
        noPython = !(hasWarn "lang.python" ws);
      };
    expected = {
      hasZig = true;
      hasZigLinters = true;
      noPython = true;
    };
  };

  testCategoryWarningsClearedByAppliedPreset = {
    expr =
      let
        ws = warnFor {
          config = {
            languages.python.enable = true;
          };
          leaves = [
            {
              path = [
                "python"
                "lint"
                "ruff"
              ];
              result = {
                applied = true;
                triggered = true;
                inert = false;
              };
            }
          ];
        };
      in
      {
        noPython = !(hasWarn "lang.python" ws);
        noLinters = !(hasWarn "lang.python.linters" ws);
      };
    expected = {
      noPython = true;
      noLinters = true;
    };
  };

  testCategoryWarningsLintersOnlyWhenParentHasNonLintPreset = {
    expr =
      let
        ws = warnFor {
          config = {
            languages.python.enable = true;
          };
          leaves = [
            {
              path = [
                "python"
                "ide"
              ];
              result = {
                applied = true;
                triggered = true;
                inert = false;
              };
            }
          ];
        };
      in
      {
        noPython = !(hasWarn "lang.python" ws);
        hasLinters = hasWarn "lang.python.linters" ws;
      };
    expected = {
      noPython = true;
      hasLinters = true;
    };
  };

  testCategoryWarningsClearedByEnabledTool = {
    expr =
      let
        ws = warnFor {
          config = {
            languages.python.enable = true;
          };
          tools = [
            {
              name = "ruff";
              category = "lang.python.linters";
              enable = true;
            }
          ];
        };
      in
      {
        # Tool under linters also covers the lang.python prefix.
        noPython = !(hasWarn "lang.python" ws);
        noLinters = !(hasWarn "lang.python.linters" ws);
      };
    expected = {
      noPython = true;
      noLinters = true;
    };
  };

  # Docs site (and other TS-only consumers) enable languages.typescript and get
  # Prettier via javascript.lint.prettier (javascript-or-typescript). That must
  # clear lang.typescript.linters — not only lang.javascript.linters.
  testCategoryWarningsSharedJsTsLintClearsTypescriptLinters = {
    expr =
      let
        ws = warnFor {
          config = {
            languages.typescript.enable = true;
          };
          leaves = [
            {
              path = [
                "javascript"
                "lint"
                "prettier"
              ];
              categoryPolicy = "javascript-or-typescript";
              result = {
                applied = true;
                triggered = true;
                inert = false;
              };
            }
            {
              path = [
                "typescript"
                "bundler"
              ];
              result = {
                applied = true;
                triggered = true;
                inert = false;
              };
            }
          ];
        };
      in
      {
        noTypescript = !(hasWarn "lang.typescript" ws);
        noTypescriptLinters = !(hasWarn "lang.typescript.linters" ws);
        # javascript itself is not available → no javascript warnings either.
        noJavascript = !(hasWarn "lang.javascript" ws);
        noJavascriptLinters = !(hasWarn "lang.javascript.linters" ws);
      };
    expected = {
      noTypescript = true;
      noTypescriptLinters = true;
      noJavascript = true;
      noJavascriptLinters = true;
    };
  };

  testCategoryWarningsSharedJsTsToolClearsTypescriptLinters = {
    expr =
      let
        ws = warnFor {
          config = {
            languages.typescript.enable = true;
          };
          tools = [
            {
              name = "prettier";
              category = "lang.javascript.linters";
              categoryPolicy = "javascript-or-typescript";
              enable = true;
            }
          ];
          leaves = [
            {
              path = [
                "typescript"
                "debtmap"
              ];
              result = {
                applied = true;
                triggered = true;
                inert = false;
              };
            }
          ];
        };
      in
      {
        noTypescriptLinters = !(hasWarn "lang.typescript.linters" ws);
      };
    expected = {
      noTypescriptLinters = true;
    };
  };

  testCategoryWarningsLoadedPresetsRespectSharedPolicy = {
    expr = {
      none = languageWarnings { };
      jsLocal = languageWarnings { presets.javascript.lint.local.enable = true; };
      jsDefault = languageWarnings { presets.javascript.lint.default-policy.enable = true; };
      jsShared = languageWarnings { presets.javascript.lint.shared.enable = true; };
      tsLocal = languageWarnings { presets.typescript.lint.local.enable = true; };
      tsShared = languageWarnings { presets.typescript.lint.shared.enable = true; };
      both = languageWarnings {
        presets.javascript.lint.local.enable = true;
        presets.typescript.lint.local.enable = true;
      };
    };
    expected = {
      none = [
        "lang.javascript"
        "lang.javascript.linters"
        "lang.typescript"
        "lang.typescript.linters"
      ];
      jsLocal = [
        "lang.typescript"
        "lang.typescript.linters"
      ];
      jsDefault = [
        "lang.typescript"
        "lang.typescript.linters"
      ];
      jsShared = [ ];
      tsLocal = [
        "lang.javascript"
        "lang.javascript.linters"
      ];
      tsShared = [ ];
      both = [ ];
    };
  };

  testCategoryWarningsLoadedToolsRespectSharedPolicy = {
    expr = {
      jsLocal = languageWarnings { tools.js-local.enable = true; };
      jsShared = languageWarnings { tools.js-shared.enable = true; };
      tsLocal = languageWarnings { tools.ts-local.enable = true; };
      tsShared = languageWarnings { tools.ts-shared.enable = true; };
      disabled = languageWarnings { tools.js-shared.enable = false; };
    };
    expected = {
      jsLocal = [
        "lang.typescript"
        "lang.typescript.linters"
      ];
      jsShared = [ ];
      tsLocal = [
        "lang.javascript"
        "lang.javascript.linters"
      ];
      tsShared = [ ];
      disabled = [
        "lang.javascript"
        "lang.javascript.linters"
        "lang.typescript"
        "lang.typescript.linters"
      ];
    };
  };

  testCategoryWarningsToolIndexRespectsSharedPolicy =
    let
      indexed =
        extra:
        languageWarnings {
          stdlib.categories.warnings.toolIndex = [
            (
              {
                name = "external";
                category = "lang.javascript.linters";
                enable = true;
              }
              // extra
            )
          ];
        };
    in
    {
      expr = {
        local = indexed { };
        shared = indexed { categoryPolicy = "javascript-or-typescript"; };
        disabled = indexed {
          categoryPolicy = "javascript-or-typescript";
          enable = false;
        };
      };
      expected = {
        local = [
          "lang.typescript"
          "lang.typescript.linters"
        ];
        shared = [ ];
        disabled = [
          "lang.javascript"
          "lang.javascript.linters"
          "lang.typescript"
          "lang.typescript.linters"
        ];
      };
    };

  testCategoryWarningsSharedPolicyMatchesReportAndStrict =
    let
      reportLines =
        extra:
        let
          cfg = evalLoaded extra;
          warnings = lib.filter (w: !(lib.hasPrefix "category " w)) cfg.warnings;
        in
        {
          typescript = lib.any (w: lib.hasInfix "lang.typescript.linters" w) warnings;
          javascript = lib.any (w: lib.hasInfix "lang.javascript.linters" w) warnings;
        };
      strict = evalLoaded {
        presets.javascript.lint.local.enable = true;
        stdlib.categories.warnings.strict = true;
      };
    in
    {
      expr = {
        local = reportLines { presets.javascript.lint.local.enable = true; };
        shared = reportLines { presets.javascript.lint.shared.enable = true; };
        strict = map (a: a.message) (
          lib.filter (a: !a.assertion && lib.hasPrefix "category " a.message) strict.assertions
        );
      };
      expected = {
        local = {
          typescript = true;
          javascript = false;
        };
        shared = {
          typescript = false;
          javascript = false;
        };
        strict = map categoryWarnings.mkWarning [
          "lang.typescript"
          "lang.typescript.linters"
        ];
      };
    };

  testCategoryWarningsServiceUnused = {
    expr =
      let
        ws = warnFor {
          config = {
            services.postgres.enable = true;
          };
        };
      in
      {
        hasPostgres = hasWarn "services.postgres" ws;
        noRedis = !(hasWarn "services.redis" ws);
      };
    expected = {
      hasPostgres = true;
      noRedis = true;
    };
  };

  testCategoryWarningsOptOutModule = {
    expr =
      let
        freeform = lib.types.submodule {
          freeformType = lib.types.lazyAttrsOf lib.types.anything;
        };
        eval =
          extra:
          (lib.evalModules {
            modules = [
              categoryWarnings.optionsModule
              categoryWarnings.module
              {
                options = {
                  languages = lib.mkOption {
                    type = freeform;
                    default = { };
                  };
                  services = lib.mkOption {
                    type = freeform;
                    default = { };
                  };
                  presets = lib.mkOption {
                    type = freeform;
                    default = { };
                  };
                  warnings = lib.mkOption {
                    type = lib.types.listOf lib.types.str;
                    default = [ ];
                  };
                };
                config = extra;
              }
            ];
          }).config;
        on = eval {
          languages.zig.enable = true;
        };
        off = eval {
          languages.zig.enable = true;
          stdlib.categories.warnings.enable = false;
        };
        strict = eval {
          languages.zig.enable = true;
          stdlib.categories.warnings.strict = true;
        };
      in
      {
        onHas = hasWarn "lang.zig" on.warnings;
        offEmpty = off.warnings == [ ];
        strictWithoutAssertionsFails = !(builtins.tryEval (builtins.deepSeq strict.warnings true)).success;
      };
    expected = {
      onHas = true;
      offEmpty = true;
      strictWithoutAssertionsFails = true;
    };
  };

  # A service preset under services.<id> clears the service category.
  testCategoryWarningsServicePresetClears = {
    expr =
      let
        ws = warnFor {
          config.services.postgres.enable = true;
          leaves = [
            {
              path = [
                "services"
                "postgres"
              ];
              result.applied = true;
            }
          ];
        };
      in
      hasWarn "services.postgres" ws;
    expected = false;
  };

  # One line per warning: no trailing newline in a warnings-list entry.
  testCategoryWarningsWarningText = {
    expr = categoryWarnings.mkWarning "lang.zig";
    expected = "category lang.zig: available but unused (no enabled tool or applied preset under this category)";
  };

  testCategoryWarningsPrefixesAreSegmentWise = {
    expr = {
      dotPath = categoryWarnings.pathHasPrefix [ "python" ] [ "python" "lint" "ruff" ];
      nearMiss = categoryWarnings.pathHasPrefix [ "python" ] [ "pythonista" ];
      exact = categoryWarnings.pathHasPrefix [ "python" "lint" ] [ "python" "lint" ];
      longerPrefix = categoryWarnings.pathHasPrefix [ "python" "lint" "ruff" ] [ "python" "lint" ];
      categoryExact = categoryWarnings.categoryHasPrefix "lang.python" "lang.python";
      categoryChild = categoryWarnings.categoryHasPrefix "lang.python" "lang.python.linters";
      categoryNearMiss = categoryWarnings.categoryHasPrefix "lang.python" "lang.pythonx";
    };
    expected = {
      dotPath = true;
      nearMiss = false;
      exact = true;
      longerPrefix = false;
      categoryExact = true;
      categoryChild = true;
      categoryNearMiss = false;
    };
  };

  testCategoryWarningsSiblings = {
    expr = {
      tsOfJs = categoryWarnings.siblingsOf "javascript";
      jsOfTs = categoryWarnings.siblingsOf "typescript";
      noneForPython = categoryWarnings.siblingsOf "python";
    };
    expected = {
      tsOfJs = [ "typescript" ];
      jsOfTs = [ "javascript" ];
      noneForPython = [ ];
    };
  };

  testCategoryWarningsOptionsDefaults = {
    expr = {
      inherit
        ((lib.evalModules {
          modules = [ categoryWarnings.optionsModule ];
        }).config.stdlib.categories.warnings
        )
        enable
        toolIndex
        ;
    };
    expected = {
      enable = true;
      toolIndex = [ ];
    };
  };
}
