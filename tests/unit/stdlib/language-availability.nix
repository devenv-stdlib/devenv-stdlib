# Language availability for intent decisions: a language enabled only by
# another language's devenv module is filtered for unused-category warnings,
# the report and gitignore templates, but not for preset/tool gating.
{ lib, stdlib, ... }:
let
  categoryPolicy = stdlib.categories.policy;
  gitignore = import ../../../stdlib/gitignore.nix { inherit lib; };
  toolLib = import ../../../stdlib/tool.nix { inherit lib; };
  availability = import ../../../stdlib/private/language-availability.nix { inherit lib; };
  devenvLoad = import ../../../stdlib/devenv.nix { inherit lib; };
  mock = import ../../lib/mock-framework.nix { inherit lib; };

  langDir = "/nix/store/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa-source/src/modules/languages";
  projectFile = "/project/devenv.nix";

  declaredLanguages = [
    "c"
    "clojure"
    "crystal"
    "erlang"
    "gleam"
    "java"
    "javascript"
    "ruby"
    "rust"
    "scala"
    "typescript"
  ];

  # Fake option tree with the module-system fields the helper reads.
  # `defs` maps a language to the files that define its enable.
  fakeOptions = defs: {
    languages = lib.genAttrs declaredLanguages (lang: {
      enable = {
        declarations = [ "${langDir}/${lang}.nix" ];
        definitionsWithLocations = map (file: {
          inherit file;
          value = true;
        }) (defs.${lang} or [ ]);
      };
    });
  };

  keeps =
    options: config: lang:
    ((availability.intendedLanguages options config).languages.${lang} or { }).enable or false;

  # --- module-level host -------------------------------------------------

  freeform = lib.types.submodule {
    freeformType = lib.types.lazyAttrsOf lib.types.anything;
  };

  fixtureOptions = {
    name = lib.mkOption {
      type = lib.types.str;
      default = "fixture";
    };
    services = lib.mkOption {
      type = freeform;
      default = { };
    };
    presets = lib.mkOption {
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
      type = lib.types.attrsOf lib.types.anything;
      default = { };
    };
    scripts = lib.mkOption {
      type = lib.types.lazyAttrsOf lib.types.anything;
      default = { };
    };
    tasks = lib.mkOption {
      type = lib.types.lazyAttrsOf lib.types.anything;
      default = { };
    };
  };

  # Real option, declared by the language's own module file (as devenv does).
  languageDecl = lang: {
    _file = "${langDir}/${lang}.nix";
    options.languages.${lang}.enable = lib.mkEnableOption lang;
  };

  # Faithful replica of devenv's rust.nix:422 (mkDefault under mkIf).
  rustModule =
    { config, lib, ... }:
    {
      _file = "${langDir}/rust.nix";
      config = lib.mkIf config.languages.rust.enable {
        languages.c.enable = lib.mkDefault true;
      };
    };

  # A project module outside the language directory.
  outsideModule =
    { config, lib, ... }:
    {
      _file = projectFile;
      config = lib.mkIf config.languages.rust.enable {
        languages.c.enable = true;
      };
    };

  # A project module that only sets a default: priority 1000, like Rust's.
  projectDefaultModule = {
    _file = projectFile;
    languages.c.enable = lib.mkDefault true;
  };

  # A real tool module under the C category: its category assertion is the
  # capability side, and its gitignore declaration is the escape hatch for a
  # project that compiles C artifacts without enabling the C language.
  cTool = toolLib.moduleOf (
    toolLib.fromDeclaration "inline" {
      name = "c-tool";
      category = "lang.c.linters";
      install.kind = "project";
      gitignore = [ ".c-tool-cache/" ];
    }
  );

  evalHostModules =
    extraModules: extra:
    lib.evalModules {
      modules = [
        { _module.args.pkgs = { }; }
        {
          options = fixtureOptions;
          config = extra;
        }
        (languageDecl "rust")
        (languageDecl "c")
        rustModule
      ]
      ++ extraModules
      ++ devenvLoad.modulesFor mock.loadArgs;
    };

  evalHost = extra: evalHostModules [ ] extra;

  hostConfig =
    extra:
    (evalHost (
      {
        stdlib.gitignore.enable = true;
      }
      // extra
    )).config;

  cWarnings = cfg: lib.filter (w: lib.hasPrefix "category lang.c" w) cfg.warnings;
  rustWarned = cfg: lib.any (w: lib.hasPrefix "category lang.rust" w) cfg.warnings;

  statusWarning = cfg: lib.findFirst (w: lib.hasInfix "stdlib status:" w) "" cfg.warnings;

  reportHas = path: cfg: lib.elem "  - ${path}" (lib.splitString "\n" (statusWarning cfg));

  cAssertions = cfg: lib.filter (a: lib.hasInfix "category lang.c" (a.message or "")) cfg.assertions;
  rustAsserted = cfg: lib.any (a: lib.hasInfix "category lang.rust" (a.message or "")) cfg.assertions;

  gitignoreText =
    cfg:
    let
      entry = lib.findFirst (g: g.path == ".gitignore") null cfg.stdlib.generated;
    in
    if entry == null then "" else builtins.readFile entry.source;

  hasC = text: lib.hasInfix "Module.symvers" text;
  hasRust = text: lib.elem "target" (lib.splitString "\n" text);
in
{
  testLanguageAvailabilityHelperCases = {
    expr = {
      noOptions = keeps null { languages.c.enable = true; } "c";
      missingLanguagesOption = keeps { } { languages.c.enable = true; } "c";
      missingLanguageOption = keeps {
        languages.rust.enable = {
          declarations = [ "${langDir}/rust.nix" ];
          definitionsWithLocations = [ ];
        };
      } { languages.c.enable = true; } "c";
      missingDefinitions = keeps {
        languages.c.enable = {
          declarations = [ "${langDir}/c.nix" ];
        };
        languages.rust.enable = { };
      } { languages.c.enable = true; } "c";
      missingDeclarations = keeps {
        languages.c.enable = {
          definitionsWithLocations = [
            {
              file = "${langDir}/rust.nix";
              value = true;
            }
          ];
        };
        languages.rust.enable = { };
      } { languages.c.enable = true; } "c";
      nullFile = keeps (fakeOptions { c = [ null ]; }) { languages.c.enable = true; } "c";
      nonStringFile = keeps (fakeOptions { c = [ 42 ]; }) { languages.c.enable = true; } "c";
      unknownFile = keeps (fakeOptions { c = [ "<unknown-file>" ]; }) { languages.c.enable = true; } "c";
      nonLanguageSibling = keeps (fakeOptions { c = [ "${langDir}/overrides.nix" ]; }) {
        languages.c.enable = true;
      } "c";
      languageSibling = keeps (fakeOptions { c = [ "${langDir}/rust.nix" ]; }) {
        languages.c.enable = true;
      } "c";
      twoLanguageSiblings = keeps (fakeOptions {
        c = [
          "${langDir}/rust.nix"
          "${langDir}/ruby.nix"
        ];
      }) { languages.c.enable = true; } "c";
      explicitProject = keeps (fakeOptions { c = [ projectFile ]; }) { languages.c.enable = true; } "c";
      explicitPlusImplied = keeps (fakeOptions {
        c = [
          projectFile
          "${langDir}/rust.nix"
        ];
      }) { languages.c.enable = true; } "c";
      cliStyle = keeps (fakeOptions { c = [ "<command line>" ]; }) { languages.c.enable = true; } "c";
      freeformLanguageAbsentFromOptions = keeps { } { languages.python.enable = true; } "python";
    };
    expected = {
      noOptions = true;
      missingLanguagesOption = true;
      missingLanguageOption = true;
      missingDefinitions = true;
      missingDeclarations = true;
      nullFile = true;
      nonStringFile = true;
      unknownFile = true;
      nonLanguageSibling = true;
      languageSibling = false;
      twoLanguageSiblings = false;
      explicitProject = true;
      explicitPlusImplied = true;
      cliStyle = true;
      freeformLanguageAbsentFromOptions = true;
    };
  };

  testLanguageAvailabilityPolicyAndMode = {
    expr =
      let
        filtered = availability.intendedLanguages;
        impliedOptions = fakeOptions { c = [ "${langDir}/rust.nix" ]; };
      in
      {
        available = categoryPolicy.policies.c.available { languages.c.enable = true; };
        modeOn = categoryPolicy.policies.c.available {
          stdlib.categories.policies.c.mode = "on";
        };
        modeOff = categoryPolicy.policies.c.available {
          languages.c.enable = true;
          stdlib.categories.policies.c.mode = "off";
        };
        impliedPlusAvailable = categoryPolicy.policies.c.available (
          filtered impliedOptions {
            languages.c.enable = true;
            stdlib.categories.policies.c.available = true;
          }
        );
        impliedPlusModeOn = categoryPolicy.policies.c.available (
          filtered impliedOptions {
            languages.c.enable = true;
            stdlib.categories.policies.c.mode = "on";
          }
        );
        explicitPlusModeOff = categoryPolicy.policies.c.available (
          filtered (fakeOptions { c = [ projectFile ]; }) {
            languages.c.enable = true;
            stdlib.categories.policies.c.mode = "off";
          }
        );
        noOptionsKeepsPolicy = categoryPolicy.policies.c.available (
          filtered null { languages.c.enable = true; }
        );
      };
    expected = {
      available = true;
      modeOn = true;
      modeOff = false;
      impliedPlusAvailable = true;
      impliedPlusModeOn = true;
      explicitPlusModeOff = false;
      noOptionsKeepsPolicy = true;
    };
  };

  testLanguageAvailabilityWarningsDropsImplied = {
    expr =
      let
        cfg = hostConfig { languages.rust.enable = true; };
      in
      {
        cWarnings = cWarnings cfg;
        rustWarned = rustWarned cfg;
      };
    expected = {
      cWarnings = [ ];
      rustWarned = true;
    };
  };

  testLanguageAvailabilityWarningsStrictDropsImplied = {
    expr =
      let
        cfg = hostConfig {
          languages.rust.enable = true;
          stdlib.categories.warnings.strict = true;
        };
      in
      {
        cAssertions = cAssertions cfg;
        rustAsserted = rustAsserted cfg;
      };
    expected = {
      cAssertions = [ ];
      rustAsserted = true;
    };
  };

  testLanguageAvailabilityReportDropsImplied = {
    expr =
      let
        cfg = hostConfig { languages.rust.enable = true; };
      in
      {
        hasC = reportHas "lang.c" cfg;
        hasRust = reportHas "lang.rust" cfg;
      };
    expected = {
      hasC = false;
      hasRust = true;
    };
  };

  testLanguageAvailabilityGitignoreDropsImplied = {
    expr =
      let
        text = gitignoreText (hostConfig {
          languages.rust.enable = true;
        });
      in
      {
        hasC = hasC text;
        hasRust = hasRust text;
      };
    expected = {
      hasC = false;
      hasRust = true;
    };
  };

  # stdlib.gitignore.languages.c = true is an opt-out knob, not a
  # force-include: it equals unset.
  testLanguageAvailabilityGitignoreOptInIsNotForceInclude = {
    expr =
      let
        options = fakeOptions { c = [ "${langDir}/rust.nix" ]; };
        ids =
          extra:
          map (d: d.id) (
            gitignore.defaults (
              {
                config = {
                  languages.c.enable = true;
                };
                inherit options;
              }
              // extra
            )
          );
      in
      {
        unset = ids { };
        optIn = ids { languages.c = true; };
      };
    expected = {
      unset = [ ];
      optIn = [ ];
    };
  };

  testLanguageAvailabilityExplicitRestoresAll = {
    expr =
      let
        cfg = hostConfig {
          languages.rust.enable = true;
          languages.c.enable = true;
        };
      in
      {
        cWarnings = cWarnings cfg != [ ];
        reportHasC = reportHas "lang.c" cfg;
        gitignoreHasC = hasC (gitignoreText cfg);
      };
    expected = {
      cWarnings = true;
      reportHasC = true;
      gitignoreHasC = true;
    };
  };

  # Capability side on the real module host: Rust-only (C enabled by the Rust
  # replica) plus an enabled C tool loads cleanly, while the same tool without
  # Rust or C fails its category assertion (control).
  testLanguageAvailabilityCapabilityUnchanged = {
    expr =
      let
        cfgOf =
          extra:
          (evalHostModules [ cTool ] (
            {
              stdlib.gitignore.enable = true;
            }
            // extra
          )).config;
        implied = cfgOf {
          languages.rust.enable = true;
          tools.c-tool.enable = true;
        };
        control = cfgOf { tools.c-tool.enable = true; };
        failedC =
          cfg: lib.filter (a: !a.assertion && lib.hasInfix "category c:" (a.message or "")) cfg.assertions;
        raw = {
          languages.c.enable = true;
        };
        filtered = availability.intendedLanguages (fakeOptions { c = [ "${langDir}/rust.nix" ]; }) raw;
      in
      {
        impliedToolEnabled = implied.tools.c-tool.enable or false;
        impliedNoWarning = cWarnings implied == [ ];
        impliedNoFailedC = failedC implied == [ ];
        impliedNoCTemplate = !(hasC (gitignoreText implied));
        impliedDeclaredLine = lib.elem ".c-tool-cache/" (lib.splitString "\n" (gitignoreText implied));
        controlFailedC = failedC control != [ ];
        rawAvailable = categoryPolicy.policies.c.available raw;
        filteredEnable = filtered.languages.c.enable;
        rawAssertion = lib.all (a: a.assertion) (categoryPolicy.toolAssertions raw "lang.c.linters");
      };
    expected = {
      impliedToolEnabled = true;
      impliedNoWarning = true;
      impliedNoFailedC = true;
      impliedNoCTemplate = true;
      impliedDeclaredLine = true;
      controlFailedC = true;
      rawAvailable = true;
      filteredEnable = false;
      rawAssertion = true;
    };
  };

  # A member enabled only by the other member's language module: the intent
  # side drops it, the any-of capability predicate on the unfiltered config
  # stays available.
  testLanguageAvailabilityAnyOfCapabilityUnchanged = {
    expr =
      let
        raw = {
          languages.javascript.enable = true;
        };
        filtered = availability.intendedLanguages (fakeOptions {
          javascript = [ "${langDir}/typescript.nix" ];
        }) raw;
      in
      {
        intentDropsJavascript = filtered.languages.javascript.enable;
        capabilityStays = categoryPolicy.policies.javascript-or-typescript.available raw;
        neither = categoryPolicy.policies.javascript-or-typescript.available { };
      };
    expected = {
      intentDropsJavascript = false;
      capabilityStays = true;
      neither = false;
    };
  };

  # A module outside the language directory sets the enable under mkIf:
  # evaluation terminates and the enable is explicit. A project
  # `lib.mkDefault true` next to Rust's `mkDefault` also stays available: both
  # definitions have priority 1000 and both win; the project's one does not
  # come from a language module file, so the enable is explicit.
  testLanguageAvailabilityOutsideModuleTerminates = {
    expr =
      let
        evaluated =
          modules:
          evalHostModules modules {
            stdlib.gitignore.enable = true;
            languages.rust.enable = true;
          };
        plain = (evaluated [ outsideModule ]).config;
        projectDefault = (evaluated [ projectDefaultModule ]).config;
        projectDefaultDefs =
          (evaluated [ projectDefaultModule ]).options.languages.c.enable.definitionsWithLocations;
      in
      {
        plainHasC = cWarnings plain != [ ];
        plainReportHasC = reportHas "lang.c" plain;
        defaultHasC = cWarnings projectDefault != [ ];
        defaultReportHasC = reportHas "lang.c" projectDefault;
        defaultGitignoreHasC = hasC (gitignoreText projectDefault);
        defaultDefs = lib.sort (a: b: a < b) (map (d: d.file) projectDefaultDefs);
      };
    expected = {
      plainHasC = true;
      plainReportHasC = true;
      defaultHasC = true;
      defaultReportHasC = true;
      defaultGitignoreHasC = true;
      defaultDefs = lib.sort (a: b: a < b) [
        projectFile
        "${langDir}/rust.nix"
      ];
    };
  };
}
