# The devenv loader. `load` is published as lib.devenv.load: it returns one
# devenv module holding the framework catalog (../presets and ../tools) plus
# the caller's own preset and tool directories.
#
# Preset identity is a nested attrpath mirroring tool categories
# (python.lint.ruff), not a flat string name. Condition checks go through
# realize in stdlib/preset.nix.
#
# Tool inclusion uses the same attrpath style (python.lint.pyright), via
# tool-ref values from toolLib.refsFromSpecs. Enable options stay at
# tools.<leaf>.enable.
#
# Tools may declare devenv task leaves (`tasks`) and lower them on enable.
# Thin presets may `exportTasks` (tool refs) and `workflows` (compose
# before/after around an anchor) — see stdlib/tasks.nix.
#
# Skills are first-class too (stdlib/skills.nix): a `skills` directory of
# declarations gives skills.<name>.enable options and the skills:install /
# skills:update tasks. Tools may require skills with mkTool `requiresSkills`.
#
# Preset files, their project payloads and ordinary modules can name a
# `stdlib` argument: the published attrset this loader was built with.
#
# Logging goes through stdlib.log (nix-log is private). End-of-eval report
# uses module warnings + enterShell — no wrapper scripts. Tracked generated
# files are tasks + enterShell dry-run, not enterShell writers.
#
# Tool declarations live under tools/** and become devenv modules here
# (stdlib/tool.nix). Thin presets list tool attrpath refs; when applied they
# set tools.<leaf>.enable = true.
{
  lib,
  nix-log ? null,
  # The published attrset. stdlib/default.nix passes itself; a direct import
  # of this file builds one with the same nix-log.
  stdlib ? import ./default.nix { inherit lib nix-log; },
}:
let
  # Arguments a leaf may name beside the ones its kind always receives.
  leafArgs = { inherit stdlib; };

  leafLib = import ./leaf.nix { inherit lib; };
  obligations = import ./obligations.nix { inherit lib; };
  policy = import ./policy.nix { inherit lib; };
  categoryOverlay = import ./category-overlay.nix { inherit lib; };
  categoryCardinality = import ./category-cardinality.nix { inherit lib; };
  categoryRegistry = import ./category-registry.nix { inherit lib; };

  # Category tree, category policies, unused warnings and the tool and
  # preset libs that resolve against them, for one load.categories value
  # (null = pin) over the language/service ids from devenvModules (null =
  # snapshot). `obligationTable` is the pin table plus consumer extra ids
  # (stdlib/obligations.nix) for this load call. `problem` is the overlay
  # error to throw, or null.
  scopeFor =
    {
      categories ? null,
      devenvModules ? null,
      obligationTable ? obligations,
    }:
    let
      scope = categoryOverlay.scopeWith devenvModules categories leafArgs;
      toolLib = import ./tool.nix {
        inherit lib stdlib obligationTable;
        inherit (scope) categories categoryPolicy;
      };
    in
    scope
    // {
      inherit toolLib;
      # The preset registry resolves categories against the same merged tree
      # as the tools, so caller/overlay categories get the cardinality check.
      presetLib = import ./preset.nix {
        inherit lib toolLib;
        inherit (scope) categories;
      };
      categoryWarnings = import ./category-warnings.nix {
        inherit lib;
        inherit (scope) categoryPolicy;
      };
      # Preset and tool declarations check their `provides` against this
      # table, so extra ids are valid in consumer leaves too.
      discovery = import ./private/devenv-discovery.nix {
        inherit
          lib
          stdlib
          leafLib
          presetLib
          toolLib
          loadLib
          ;
        obligations = obligationTable;
      };
    };
  pinScope = scopeFor { };

  inherit (pinScope) presetLib discovery;
  tasksLib = import ./tasks.nix { inherit lib; };
  skillsLib = import ./skills.nix { inherit lib stdlib; };
  skillsCatalog = import ./private/skills-catalog.nix {
    inherit lib;
    skills = skillsLib;
  };
  skillsMandate = import ./private/skills-mandate-module.nix {
    inherit lib;
    skills = skillsLib;
    messages = stdlib."assert".messages;
  };
  loadLib = import ./load.nix { inherit lib; };
  gitignore = import ./gitignore.nix { inherit lib; };
  vcsWeave = import ./vcs/weave.nix { inherit lib; };
  inherit (stdlib) log report;

  modules = import ./private/devenv-modules.nix {
    inherit
      lib
      stdlib
      leafLib
      log
      report
      ;
    inherit discovery;
  };
  # One root per devenv language dir under presets/, plus services/, ci/,
  # cache/ (compile-cache / cleaner presets such as mr-boxington),
  # vcs/ (forge CLIs such as entire), scanners/, durability/, docs/ (prose
  # linters for projects with documentation) and mcp/ (coding-harness MCP
  # server presets such as Serena).
  # Missing dirs are skipped so scaffolds can land before leaves exist.
  # fixtures/ is deliberately absent: those presets are test exemplars, not
  # shipped catalog entries.
  defaultRoots =
    root:
    let
      supported = import ./devenv-supported.nix;
      existing = path: if builtins.pathExists path then [ path ] else [ ];
    in
    lib.concatMap (lang: existing (root + "/${lang}")) supported.languages
    ++ existing (root + "/services")
    ++ existing (root + "/ci")
    ++ existing (root + "/vcs")
    ++ existing (root + "/scanners")
    ++ existing (root + "/cache")
    ++ existing (root + "/durability")
    ++ existing (root + "/docs")
    ++ existing (root + "/mcp");
  # Ordinary modules loaded beside the catalog can name `stdlib` too.
  stdlibArgModule = {
    _module.args.stdlib = stdlib;
  };

  # devenv modules for explicit roots and nothing else. The published loader
  # adds the framework catalog; tests load the mock tree through this.
  # categoryRoots are category directories (presets/python → python.*).
  # presetDirs hold category directories (./presets → python.*, ci.*).
  # `categories` is a load.categories overlay (stdlib/category-overlay.nix);
  # `devenvModules` is devenv's module tree for live language/service ids
  # (stdlib/category-discovery.nix). `_*.nix` helpers and tests/ directories
  # are skipped.
  modulesFor =
    {
      categoryRoots ? [ ],
      presetDirs ? [ ],
      tools ? [ ],
      skills ? [ ],
      frameworkSkills ? false,
      categories ? null,
      devenvModules ? null,
      obligationTable ? obligations,
    }:
    let
      scope = scopeFor { inherit categories devenvModules obligationTable; };
      consumerSkills = skillsLib.specs (loadLib.discover skills);
      discoveredSkills = if frameworkSkills then skillsCatalog.merge consumerSkills else consumerSkills;
      skillRefs = skillsLib.refsFromSpecs discoveredSkills;
      discoveredTools = scope.toolLib.specsWith { skills = skillRefs; } (loadLib.discover tools);
      toolSpecs = map (found: found.spec) discoveredTools;
      toolRefs = scope.toolLib.refsFromSpecs discoveredTools;
      decls = scope.discovery.declsFromEntries (
        scope.discovery.entriesOf categoryRoots ++ scope.discovery.entriesOfDirs presetDirs
      ) toolRefs;
    in
    if scope.problem != null then
      throw scope.problem
    else
      [
        stdlibArgModule
        scope.categoryPolicy.optionsModule
        scope.categoryWarnings.optionsModule
        gitignore.optionsModule
        vcsWeave.optionsModule
        categoryCardinality.optionsModule
        categoryRegistry.optionsModule
        (modules.presetOptions decls)
        modules.execModule
        (modules.skillsOptionsModule discoveredSkills)
        # The mandate is always declared (default empty) so a consumer can
        # set it before adding any skill declaration.
        skillsMandate
      ]
      # One devenv module per discovered tool declaration.
      ++ map scope.toolLib.moduleOf discoveredTools
      ++ map (decl: modules.applyPreset scope decl discoveredTools) decls
      ++ [
        (import ./private/devenv-tasks.nix { inherit lib stdlib tasksLib; } {
          inherit decls discoveredTools;
        })
      ]
      ++ [
        (import ./private/devenv-task-warnings.nix { inherit lib tasksLib; } { inherit decls; })
      ]
      ++ map modules.enablePresetTools decls
      ++ map modules.enableIncludedPresets (lib.filter (decl: (decl.includes or [ ]) != [ ]) decls)
      ++ lib.optional (discoveredSkills != [ ]) (modules.skillsTasksModule discoveredSkills)
      ++ [
        (scope.categoryWarnings.moduleFor {
          inherit toolSpecs;
          presetDecls = decls;
        })
        gitignore.module
        vcsWeave.module
        (categoryCardinality.module {
          inherit (scope) categories categoryPolicy;
          inherit toolSpecs;
        })
        (categoryRegistry.module {
          inherit (scope) categories;
          inherit toolSpecs;
        })
        modules.generatedTasksModule
        modules.configAssertsModule
        (modules.reportModule {
          inherit (scope) categoryWarnings;
          inherit toolSpecs;
          presetDecls = decls;
        })
        (import ./nix-unit.nix { inherit lib; }).module
      ];

  # The framework catalog's own directories. A caller never passes them.
  frameworkDirs = [
    ../presets
    ../tools
  ];
  inFramework =
    dir:
    lib.any (
      own: toString dir == toString own || lib.hasPrefix "${toString own}/" (toString dir)
    ) frameworkDirs;
  # What is wrong with the arguments of `load`, as the message to throw, or
  # null. Catches the 1.x call forms before they fail somewhere less clear.
  loadProblem =
    args:
    let
      unknown = leafLib.unknownFieldHints [
        "presets"
        "tools"
        "skills"
        "categories"
        "devenvModules"
        "obligations"
      ] (builtins.attrNames args);
      presets = args.presets or [ ];
      tools = args.tools or [ ];
      skills = args.skills or [ ];
      obligationEntries = args.obligations or [ ];
      catalogDirs = lib.filter inFramework (presets ++ tools);
      dirProblems = lib.filter (problem: problem != null) (map discovery.presetDirProblem presets);
      # Extra obligation declarations: a list, each checked by
      # stdlib/obligations.nix. Duplicates render as MSG-LOAD-OBLIG.
      extraProblems =
        if !(builtins.isList obligationEntries) then
          [
            {
              kind = "shape";
              message = "stdlib.devenv.load: obligations is a list of declarations, for example obligations = [ { id = \"acme.license\"; } ];";
            }
          ]
        else
          obligations.extraProblems {
            what = "obligation";
            file = "load.obligations";
          } obligationEntries;
      renderExtraProblem =
        problem:
        if problem.kind == "duplicate" then
          stdlib."assert".messages."MSG-LOAD-OBLIG".format { inherit (problem) id; }
        else
          problem.message;
    in
    if !(builtins.isAttrs args) then
      ''
        stdlib.devenv.load takes { presets = [ ./presets ]; tools = [ ./tools ]; obligations = [ … ]; } and returns one module, got a ${builtins.typeOf args}.
        The framework catalog is built in: pass only your own directories, and import the result as a single module.''
    else if unknown != [ ] then
      "stdlib.devenv.load: unknown argument(s): ${lib.concatStringsSep ", " unknown}. It takes presets, tools, skills, categories, devenvModules and obligations."
    else if !(builtins.isList presets && builtins.isList tools && builtins.isList skills) then
      "stdlib.devenv.load: presets, tools and skills are lists of directories, for example presets = [ ./presets ];"
    else if extraProblems != [ ] then
      renderExtraProblem (builtins.head extraProblems)
    else if catalogDirs != [ ] then
      ''
        stdlib.devenv.load already includes the framework catalog. Remove from the call: ${
          lib.concatMapStringsSep ", " toString catalogDirs
        }
        Pass only your own directories: { presets = [ ./presets ]; tools = [ ./tools ]; }''
    else if dirProblems != [ ] then
      builtins.head dirProblems
    else
      null;
in
{
  inherit
    defaultRoots
    modulesFor
    loadProblem
    ;
  inherit (discovery)
    declsOf
    refsOf
    refsOfTools
    presetFields
    ;

  # One devenv module: the framework catalog plus the caller's own
  # directories. `presets` directories hold category directories; `tools`
  # directories hold tool files at any depth. `categories` is an optional
  # Form A / Form B overlay on the pin category tree
  # (stdlib/category-overlay.nix). `devenvModules` (for example
  # inputs.devenv) adds the language/service ids devenv ships to the
  # snapshot (stdlib/category-discovery.nix). `obligations` appends consumer
  # obligation declarations to the pin table (#309); their ids are valid in
  # `provides` and get `stdlib.policy.<family>.<capability>` options. The
  # linter catalog, debtmap policy and fail-closed policy are on this path
  # only — not on modulesFor, which mock / unit fixtures call without a full
  # host (#225 / decision 12–13).
  load =
    args:
    let
      problem = loadProblem args;
      categories = args.categories or null;
      devenvModules = args.devenvModules or null;
      # Pin ids plus the caller's. loadProblem already rejected duplicates and
      # shape errors; onProblem keeps a direct call failing the same way.
      obligationTable = obligations.withExtra {
        what = "obligation";
        file = "load.obligations";
        onProblem =
          extraProblem:
          if extraProblem.kind == "duplicate" then
            throw (stdlib."assert".messages."MSG-LOAD-OBLIG".format { inherit (extraProblem) id; })
          else
            throw extraProblem.message;
      } (args.obligations or [ ]);
      scope = scopeFor { inherit categories devenvModules obligationTable; };
      categoryRoots = defaultRoots ../presets;
      presetDirs = args.presets or [ ];
      tools = [ ../tools ] ++ (args.tools or [ ]);
      skills = args.skills or [ ];
      discoveredSkills = skillsCatalog.merge (skillsLib.specs (loadLib.discover skills));
      skillRefs = skillsLib.refsFromSpecs discoveredSkills;
      discoveredTools = scope.toolLib.specsWith { skills = skillRefs; } (loadLib.discover tools);
      toolRefs = scope.toolLib.refsFromSpecs discoveredTools;
      decls = scope.discovery.declsFromEntries (
        scope.discovery.entriesOf categoryRoots ++ scope.discovery.entriesOfDirs presetDirs
      ) toolRefs;
    in
    if problem != null then
      throw problem
    else if scope.problem != null then
      throw scope.problem
    else
      {
        imports =
          (modulesFor {
            frameworkSkills = true;
            inherit
              categoryRoots
              presetDirs
              tools
              skills
              categories
              devenvModules
              obligationTable
              ;
          })
          ++ [
            ./vcs/init.nix
            ../modules/linters
            ../modules/hooks/common.nix
            ../modules/hooks/gitignore.nix
            # Language-scoped consumer options the framework presets read
            # (pythonTypeChecker, typescript.bundler, python.extensionToolchain).
            ../modules/languages
            ../modules/debtmap
            (policy.module {
              presetDecls = decls;
              toolSpecs = map (found: found.spec) discoveredTools;
              linterCatalog = stdlib.linters.catalog;
              inherit obligationTable;
            })
          ];
      };
}
