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
  # snapshot). `problem` is the overlay error to throw, or null.
  scopeFor =
    {
      categories ? null,
      devenvModules ? null,
    }:
    let
      scope = categoryOverlay.scopeWith devenvModules categories leafArgs;
      toolLib = import ./tool.nix {
        inherit lib stdlib;
        inherit (scope) categories categoryPolicy;
      };
    in
    scope
    // {
      inherit toolLib;
      presetLib = import ./preset.nix { inherit lib toolLib; };
      categoryWarnings = import ./category-warnings.nix {
        inherit lib;
        inherit (scope) categoryPolicy;
      };
    };
  pinScope = scopeFor { };

  inherit (pinScope) toolLib presetLib;
  versionLib = toolLib.version;
  tasksLib = import ./tasks.nix { inherit lib; };
  loadLib = import ./load.nix { inherit lib; };
  inherit (stdlib) log report;

  generatedFileType = lib.types.submodule {
    options = {
      path = lib.mkOption {
        type = lib.types.str;
        description = "Path relative to DEVENV_ROOT of a generated tracked file.";
      };
      task = lib.mkOption {
        type = lib.types.str;
        description = "devenv task that writes this file.";
      };
      script = lib.mkOption {
        type = lib.types.str;
        description = "PATH command that writes this file (honors --dry-run).";
      };
      source = lib.mkOption {
        type = lib.types.anything;
        default = "";
        description = "Nix store path of the desired contents (mode = copy).";
      };
      mode = lib.mkOption {
        type = lib.types.enum [
          "copy"
          "ensure-newline"
        ];
        default = "copy";
        description = ''
          copy: replace the file with source bytes.
          ensure-newline: leave contents in place; only add a trailing newline.
        '';
      };
    };
  };

  # Collect .nix files with path segments relative to `root`, prefixed by the
  # root directory basename (presets/python/lint/ruff.nix → python.lint.ruff).
  collect =
    root: prefix:
    let
      entries = builtins.readDir root;
      names = lib.sort (a: b: a < b) (builtins.attrNames entries);
      files = lib.filter (
        name: entries.${name} == "regular" && lib.hasSuffix ".nix" name && !(lib.hasPrefix "_" name)
      ) names;
      # Skip colocated tests/ suites (tools|presets/**/tests/{unit,integration}).
      dirs = lib.filter (
        name: entries.${name} == "directory" && !(lib.hasPrefix "_" name) && name != "tests"
      ) names;
    in
    # default.nix is the directory attrpath (presets/<dir>/default.nix → <dir>).
    # Any other file adds its stem (presets/<dir>/<name>.nix → <dir>.<name>).
    map (
      name:
      let
        segment = lib.removeSuffix ".nix" name;
      in
      {
        file = root + "/${name}";
        path = if segment == "default" then prefix else prefix ++ [ segment ];
      }
    ) files
    ++ lib.concatMap (name: collect (root + "/${name}") (prefix ++ [ name ])) dirs;

  # Fields a preset file may declare. Anything else is an error.
  presetFields = [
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
  ];

  # A preset file is a declaration: an attrset, or a function that returns
  # one. A function always receives `lib` and `tools` (tool refs); it may also
  # name `presets` (preset refs, for includes) and `stdlib`.
  loadEntry =
    entry: tools: presets:
    let
      raw = import entry.file;
      decl =
        if builtins.isFunction raw then
          leafLib.call raw { inherit lib tools; } (leafArgs // { inherit presets; })
        else
          raw;
      # The file location is the preset's identity, so `path` is optional. A
      # declared path must match it.
      declared = presetLib.normalizePath decl.path;
      # Obligation ids this preset covers while it is applied.
      provides = obligations.checkProvides {
        what = "preset";
        inherit (entry) file;
      } (decl.provides or [ ]);
    in
    if !(builtins.isAttrs decl) then
      throw "stdlib.devenv.load: ${toString entry.file} must return a preset declaration (an attrset), got ${builtins.typeOf decl}"
    else if decl ? path && declared != entry.path then
      throw (
        "stdlib.devenv.load: ${toString entry.file} path ${presetLib.pathString declared} does not match file location ${presetLib.pathString entry.path}"
        # One category directory passed where a presets directory belongs
        # shows up as a declared path that only ends with the file location.
        + lib.optionalString (lib.hasSuffix ".${presetLib.pathString entry.path}" (presetLib.pathString declared)) "\nPass the directory that holds your category directories (./presets), not one category (./presets/${builtins.head declared})."
      )
    else
      # seq: an unknown obligation id fails when the preset is read.
      builtins.seq provides (
        leafLib.checkFields {
          what = "preset";
          inherit (entry) file;
          known = presetFields;
        } decl
        // {
          inherit (entry) path;
          inherit provides;
          name = presetLib.pathString entry.path;
        }
      );

  refsOfTools = toolRoots: toolLib.refsFromSpecs (toolLib.specs (loadLib.discover toolRoots));

  # A category root contributes its own directory name as the first segment
  # (presets/python → python.*).
  entriesOf =
    roots:
    lib.concatMap (
      root:
      let
        base = baseNameOf (toString root);
      in
      collect root [ base ]
    ) roots;

  # Attrpaths a preset includes. `includes` takes preset refs only.
  includePathsOf =
    decl:
    map (
      ref:
      if builtins.isAttrs ref && (ref._type or null) == "preset-ref" then
        presetLib.normalizePath ref.path
      else
        throw "stdlib.devenv.load: preset ${decl.name}: includes takes preset refs (for example presets.python.lint.ruff), not a ${builtins.typeOf ref}"
    ) (decl.includes or [ ]);

  includeIdsOf = decl: map presetLib.pathString (includePathsOf decl);

  # The first cycle among preset includes, as a list of ids, or null. Found
  # here because the module system would report it as infinite recursion.
  includeCycle =
    decls:
    let
      includedBy = lib.listToAttrs (map (decl: lib.nameValuePair decl.name (includeIdsOf decl)) decls);
      visit =
        seen: id:
        if lib.elem id seen then
          seen ++ [ id ]
        else
          lib.findFirst (found: found != null) null (map (visit (seen ++ [ id ])) (includedBy.${id} or [ ]));
    in
    lib.findFirst (found: found != null) null (map (visit [ ]) (builtins.attrNames includedBy));

  # What is wrong with one presets directory, as the message to throw, or
  # null. A presets directory holds category directories
  # (./presets/acme/baseline.nix → acme.baseline), so a preset file directly
  # inside it has no category. One category directory passed where the presets
  # directory belongs looks the same, and would load under names that lack
  # the category.
  presetDirProblem =
    dir:
    let
      direct = lib.filter (entry: toString (dirOf entry.file) == toString dir) (collect dir [ ]);
    in
    if direct == [ ] then
      null
    else
      ''
        stdlib.devenv.load: ${toString dir} holds preset files directly: ${
          lib.concatMapStringsSep ", " (entry: baseNameOf (toString entry.file)) direct
        }
        A presets directory holds one directory per category. Pass the directory that holds your category directories (./presets), not one category, or move the files into a category directory.'';

  entriesOfDirs =
    dirs:
    lib.concatMap (
      dir:
      let
        problem = presetDirProblem dir;
      in
      if problem != null then throw problem else collect dir [ ]
    ) dirs;

  declsOf = roots: declsFromEntries (entriesOf roots);

  declsFromEntries =
    entries: tools:
    let
      presets = presetLib.refsFromPaths (map (entry: entry.path) entries);
      decls = map (entry: loadEntry entry tools presets) entries;
      ids = map (decl: decl.name) decls;
      dupes = lib.filter (id: lib.count (x: x == id) ids > 1) (lib.unique ids);
      unknownIncludes = lib.concatMap (
        decl:
        map (id: "${decl.name} includes ${id}") (lib.filter (id: !(lib.elem id ids)) (includeIdsOf decl))
      ) decls;
      cycle = includeCycle decls;
    in
    if dupes != [ ] then
      throw "stdlib.devenv.load: duplicate preset attrpaths: ${toString dupes}"
    else if unknownIncludes != [ ] then
      throw "stdlib.devenv.load: includes name presets that are not loaded: ${lib.concatStringsSep "; " unknownIncludes}"
    else if cycle != null then
      throw "stdlib.devenv.load: preset includes form a cycle: ${lib.concatStringsSep " → " cycle}"
    else
      decls;

  # Nested preset refs from directory layout (no import — thin presets need tools).
  # loadEntry rejects declared paths that diverge from this filesystem identity.
  refsOf = roots: presetLib.refsFromPaths (map (entry: entry.path) (entriesOf roots));

  langType = lib.types.submodule {
    options = {
      debtmap = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "debtmap languages.enabled ids this preset adds.";
      };
      ciMatrix = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Include this language in the generated test.yml matrix.";
      };
    };
  };

  leafOptions =
    config: decl:
    let
      id = decl.name;
    in
    {
      enable = lib.mkOption {
        type = lib.types.bool;
        # Nothing auto-enables (decision 12): default off unless a declaration
        # still sets defaultEnable (fixtures / migration). The field goes once
        # callers enable explicitly.
        default = decl.defaultEnable or false;
        description =
          "Apply the ${id} preset when its when condition holds."
          + lib.optionalString (decl ? description) " ${lib.trim decl.description}";
      };
      strict = lib.mkOption {
        type = lib.types.bool;
        default = config.presets.strict;
        description = "Unmet requires throw. Set false to warn and skip ${id}.";
      };
      result = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        default = {
          applied = false;
          triggered = false;
          inert = true;
        };
        internal = true;
        description = "Realize decision for ${id} (stdlib.report).";
      };
    }
    # Declarations may add options beside enable/strict/result
    # (presets.<name>.provider). Tool selection reads them during realize.
    // (decl.extraOptions or { });

  presetOptions =
    decls:
    { config, ... }:
    {
      options = lib.foldl' lib.recursiveUpdate {
        # Exec asserts are opt-in (#216, #306): running a CLI at evaluation
        # time is off by default for security on a tempered codebase. The env
        # escape hatch STDLIB_ASSERT_EXEC_ENABLE=1 is read impurely at the
        # gate; there is deliberately no enableInCI.
        "assert".exec.enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = ''
            Allow asserts that execute a CLI during evaluation (tool
            minVersion probes). Off by default; STDLIB_ASSERT_EXEC_ENABLE=1
            also enables in impure evaluation, and devenv.local.nix may set
            this option.
          '';
        };

        presets.strict = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = ''
            When true, unmet preset requires fail evaluation.
            When false, devenv warns and leaves the preset inert.
            presets.<attrpath>.strict overrides this per preset.
          '';
        };

        stdlib = {
          lang = lib.mkOption {
            type = lib.types.attrsOf langType;
            default = { };
            description = ''
              Per-tool language-scoped preset contributions. stdlib.devenv.load
              lowers these into debtmap and CI matrix flags.
            '';
          };

          markers = lib.mkOption {
            type = lib.types.attrsOf lib.types.anything;
            default = { };
            internal = true;
            description = "Exemplar markers for fixture presets. Not a public API.";
          };

          report = {
            enable = lib.mkOption {
              type = lib.types.bool;
              default = true;
              description = "Emit the stdlib status summary via warnings / enterShell.";
            };
            enterShell = lib.mkOption {
              type = lib.types.bool;
              default = true;
              description = "Print the status summary on devenv enterShell.";
            };
          };

          generated = lib.mkOption {
            type = lib.types.listOf generatedFileType;
            default = [ ];
            description = ''
              Git-tracked files produced by stdlib generators. enterShell dry-runs
              these (no writes) and the status report names the update task when
              a file is stale. `devenv tasks run stdlib:update-generated` writes
              all of them.
            '';
          };
        };
      } (map (decl: lib.setAttrByPath ([ "presets" ] ++ decl.path) (leafOptions config decl)) decls);
    };

  hasProjectPayload =
    decl:
    let
      raw = decl.project or null;
    in
    raw != null && raw != { };

  applyPreset =
    { categoryPolicy, presetLib, ... }:
    decl: discoveredTools:
    {
      config,
      lib,
      pkgs ? { },
      options,
      ...
    }@moduleArgs:
    let
      enable = presetLib.getPresetAttr config decl.path "enable";
      strict = presetLib.getPresetAttr config decl.path "strict";
      # Category policy: omit `when` to inherit category availability; category
      # requires are always appended (fail closed if when is forced true).
      bound = categoryPolicy.bindPreset {
        inherit (decl) path;
        when = decl.when or null;
        requires = decl.requires or [ ];
        # Optional override: string policy id, or false to skip category binding.
        policy = decl.categoryPolicy or null;
      };
      # realize throws when strict requirements fail. Non-strict failures
      # come back as warnings and applied = false.
      decision = presetLib.realize {
        inherit (decl) name;
        inherit (bound) when;
        inherit (bound) requires;
        tools = decl.tools or [ ];
        cfg = config;
        enable = if enable == null then true else enable;
        strict = if strict == null then true else strict;
        globalStrict = config.presets.strict;
      };
      logged =
        if decision.applied then
          log.info' "preset applied" { inherit (decl) name; } decision
        else if decision.triggered then
          log.debug' "preset inert" { inherit (decl) name; } decision
        else
          log.debug' "preset not triggered" { inherit (decl) name; } decision;
      result = {
        inherit (logged)
          applied
          triggered
          inert
          warnings
          ;
        includeTools = logged.includeTools or [ ];
      };
      projectConfig =
        if !(hasProjectPayload decl) then
          { }
        else if lib.isFunction decl.project then
          leafLib.call decl.project {
            inherit
              config
              lib
              pkgs
              options
              ;
          } leafArgs
        else
          decl.project;
      # Presets export tool-declared tasks and/or compose workflow edges.
      # Only when the host declares options.tasks (devenv); fixtures may omit it.
      #
      # Do NOT gate on `logged.applied` inside this let: the value is wrapped in
      # `mkIf logged.applied` below, and pushDownProperties forces `content`.
      # Re-checking `logged.applied` here re-enters realize → config → cycle
      # (infinite recursion / Failed to get attribute 'config.cachix.enable').
      # exportTasks / workflows must be static lists (or not read `config`);
      # scope-gated exports belong in the preset `module` mkIf, like packages.
      taskConfig =
        if !(tasksLib.hostHasTasks moduleArgs) then
          { }
        else
          let
            exported = tasksLib.export {
              items = decl.exportTasks or [ ];
              discovered = discoveredTools;
              inherit moduleArgs;
            };
            composed = tasksLib.workflows (decl.workflows or [ ]);
            # Concatenate before/after; do not drop exported edges under composed ones.
            merged = tasksLib.mergeEdges [
              exported
              composed
            ];
          in
          # Static key (see tool.applyLocal): a non-applied preset must not
          # evaluate its exports.
          {
            tasks = merged;
          };
    in
    {
      imports = lib.optional (decl ? module && decl.module != null) decl.module;
      config = lib.mkMerge [
        {
          inherit (logged) assertions warnings;
        }
        (lib.setAttrByPath ([ "presets" ] ++ decl.path ++ [ "result" ]) result)
        # Project payload only. Tool enables are lowered in enablePresetTools
        # so tools.* merges do not re-enter realize via mkIf logged.applied.
        (lib.mkIf logged.applied projectConfig)
        (lib.mkIf logged.applied taskConfig)
      ];
    };

  # After applyPreset writes presets.<path>.result, enable the tools that
  # result.includeTools lists. Reading result.applied (not re-running realize)
  # keeps this out of the tools↔presets fixed-point cycle.
  enablePresetTools =
    decl:
    {
      config,
      options,
      lib,
      ...
    }:
    let
      presets = config.presets or { };
      applied = lib.attrByPath (
        decl.path
        ++ [
          "result"
          "applied"
        ]
      ) false presets;
      includeTools = lib.attrByPath (
        decl.path
        ++ [
          "result"
          "includeTools"
        ]
      ) [ ] presets;
      # A preset may list a tool whose root was not loaded; only wire
      # declared tools.
      names = lib.filter (name: options ? tools && options.tools ? ${name}) includeTools;
    in
    {
      config = lib.mkIf (applied && names != [ ]) {
        tools = lib.genAttrs names (_: {
          enable = lib.mkDefault true;
        });
      };
    };

  # A preset that applies turns on the presets it includes. The included
  # attrpaths come from the declaration, so the attribute names under `presets`
  # are known without reading config; only the mkIf condition reads it.
  enableIncludedPresets =
    decl:
    { config, lib, ... }:
    let
      applied = lib.attrByPath (
        decl.path
        ++ [
          "result"
          "applied"
        ]
      ) false (config.presets or { });
    in
    {
      # Priority 900: above an opt-in preset's own default, below a plain
      # definition, so a project can still turn an included preset off.
      config = lib.mkMerge (
        map (
          path:
          lib.setAttrByPath ([ "presets" ] ++ path ++ [ "enable" ]) (
            lib.mkIf applied (lib.mkOverride 900 true)
          )
        ) (includePathsOf decl)
      );
    };

  # Sequential writer for every stdlib.generated entry (PATH scripts, in order).
  generatedTasksModule =
    {
      config,
      lib,
      options,
      ...
    }:
    let
      files = config.stdlib.generated or [ ];
      body =
        if files == [ ] then
          "true"
        else
          ''
            set -euo pipefail
            status=0
            ${lib.concatMapStringsSep "\n" (g: ''
              echo "==> ${g.task} (${g.path})"
              if ! ${g.script} "$@"; then
                status=1
              fi
            '') files}
            exit "$status"
          '';
    in
    {
      # mkIf false still defines `tasks`; omit the attr when the option is absent.
      config = lib.optionalAttrs (options ? tasks) {
        tasks."stdlib:update-generated".exec = body;
      };
    };

  # Forced summary after all presets realize. warnings = end of eval;
  # enterShell = Nix-built echo (not a wrapper script) plus generated-file dry-run.
  reportModule =
    { categoryWarnings, toolSpecs }:
    {
      config,
      lib,
      options,
      ...
    }:
    let
      toolsCfg = if options ? tools then config.tools else { };
      toolSpecsByName = lib.listToAttrs (map (s: lib.nameValuePair s.name s) toolSpecs);
      unusedCategories =
        if config.stdlib.categories.warnings.enable or true then
          categoryWarnings.unusedPaths {
            inherit config;
            tools = categoryWarnings.usageTools config toolSpecs;
            presets = config.presets or { };
          }
        else
          [ ];
      treefmtCfg = (config.treefmt or { }).config or { };
      inv =
        let
          raw = report.logInventory (
            report.inventory {
              presets = config.presets or { };
              tools = toolsCfg;
              gitHooks = (config.git-hooks or { }).hooks or { };
              treefmtPrograms = treefmtCfg.programs or { };
              treefmtFormatters = (treefmtCfg.settings or { }).formatter or { };
              matrix = config.stdlib.markers.ciMatrix or null;
              generated = config.stdlib.generated or [ ];
              inherit unusedCategories;
            }
          );
        in
        # Force stdlib.log warn when available categories are unused.
        if unusedCategories == [ ] then
          raw
        else
          log.warn' "unused available categories" {
            count = builtins.length unusedCategories;
            paths = unusedCategories;
          } raw;
      summary = report.mkEvalWarning inv;
      # One warning for every gated tool, never one per tool (#216): exec
      # asserts are off, so minVersion gates will not run their CLI.
      gated = lib.sort (a: b: a < b) (
        lib.filter (n: (toolSpecsByName.${n}.minVersion or null) != null) (
          lib.attrNames (lib.filterAttrs (_: t: t.enable) toolsCfg)
        )
      );
      execEnabled =
        (config.stdlib."assert".exec.enable or false) || builtins.getEnv "STDLIB_ASSERT_EXEC_ENABLE" == "1";
      execWarning = versionLib.disabledWarning { inherit gated execEnabled; };
    in
    {
      config = lib.mkIf config.stdlib.report.enable {
        warnings = [ summary ] ++ lib.optional (execWarning != null) execWarning;
        enterShell = lib.mkIf config.stdlib.report.enterShell (report.mkEnterShellSnippet inv);
      };
    };

  # One root per devenv language dir under presets/, plus services/, ci/,
  # fixtures/, cache/, and vcs/ (version-control CLIs such as sem / weave).
  # Missing dirs are skipped so scaffolds can land before leaves exist.
  defaultRoots =
    root:
    let
      supported = import ./devenv-supported.nix;
      existing = path: if builtins.pathExists path then [ path ] else [ ];
    in
    lib.concatMap (lang: existing (root + "/${lang}")) supported.languages
    ++ existing (root + "/services")
    ++ existing (root + "/ci")
    ++ existing (root + "/fixtures")
    ++ existing (root + "/vcs")
    ++ existing (root + "/scanners")
    ++ existing (root + "/cache")
    ++ existing (root + "/durability");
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
      categories ? null,
      devenvModules ? null,
    }:
    let
      scope = scopeFor { inherit categories devenvModules; };
      discoveredTools = scope.toolLib.specs (loadLib.discover tools);
      toolSpecs = map (found: found.spec) discoveredTools;
      toolRefs = scope.toolLib.refsFromSpecs discoveredTools;
      decls = declsFromEntries (entriesOf categoryRoots ++ entriesOfDirs presetDirs) toolRefs;
    in
    if scope.problem != null then
      throw scope.problem
    else
      [
        stdlibArgModule
        scope.categoryPolicy.optionsModule
        scope.categoryWarnings.optionsModule
        categoryCardinality.optionsModule
        categoryRegistry.optionsModule
        (presetOptions decls)
      ]
      # One devenv module per discovered tool declaration.
      ++ map scope.toolLib.moduleOf discoveredTools
      ++ map (decl: applyPreset scope decl discoveredTools) decls
      ++ map enablePresetTools decls
      ++ map enableIncludedPresets (lib.filter (decl: (decl.includes or [ ]) != [ ]) decls)
      ++ [
        (scope.categoryWarnings.moduleFor {
          inherit toolSpecs;
          presetDecls = decls;
        })
        (categoryCardinality.module {
          inherit (scope) categories categoryPolicy;
          inherit toolSpecs;
        })
        (categoryRegistry.module {
          inherit (scope) categories;
          inherit toolSpecs;
        })
        generatedTasksModule
        (reportModule {
          inherit (scope) categoryWarnings;
          inherit toolSpecs;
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
        "categories"
        "devenvModules"
      ] (builtins.attrNames args);
      presets = args.presets or [ ];
      tools = args.tools or [ ];
      catalogDirs = lib.filter inFramework (presets ++ tools);
      dirProblems = lib.filter (problem: problem != null) (map presetDirProblem presets);
    in
    if !(builtins.isAttrs args) then
      ''
        stdlib.devenv.load takes { presets = [ ./presets ]; tools = [ ./tools ]; } and returns one module, got a ${builtins.typeOf args}.
        The framework catalog is built in: pass only your own directories, and import the result as a single module.''
    else if unknown != [ ] then
      "stdlib.devenv.load: unknown argument(s): ${lib.concatStringsSep ", " unknown}. It takes presets, tools, categories and devenvModules."
    else if !(builtins.isList presets && builtins.isList tools) then
      "stdlib.devenv.load: presets and tools are lists of directories, for example presets = [ ./presets ];"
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
    declsOf
    refsOf
    refsOfTools
    defaultRoots
    presetFields
    modulesFor
    loadProblem
    ;

  # One devenv module: the framework catalog plus the caller's own
  # directories. `presets` directories hold category directories; `tools`
  # directories hold tool files at any depth. `categories` is an optional
  # Form A / Form B overlay on the pin category tree
  # (stdlib/category-overlay.nix). `devenvModules` (for example
  # inputs.devenv) adds the language/service ids devenv ships to the
  # snapshot (stdlib/category-discovery.nix). The linter catalog and
  # fail-closed policy are on this path only — not on modulesFor, which
  # mock / unit fixtures call without a full host (#225 / decision 12–13).
  load =
    args:
    let
      problem = loadProblem args;
      categories = args.categories or null;
      devenvModules = args.devenvModules or null;
      scope = scopeFor { inherit categories devenvModules; };
      categoryRoots = defaultRoots ../presets;
      presetDirs = args.presets or [ ];
      tools = [ ../tools ] ++ (args.tools or [ ]);
      discoveredTools = scope.toolLib.specs (loadLib.discover tools);
      toolRefs = scope.toolLib.refsFromSpecs discoveredTools;
      decls = declsFromEntries (entriesOf categoryRoots ++ entriesOfDirs presetDirs) toolRefs;
    in
    if problem != null then
      throw problem
    else if scope.problem != null then
      throw scope.problem
    else
      {
        imports =
          (modulesFor {
            inherit
              categoryRoots
              presetDirs
              tools
              categories
              devenvModules
              ;
          })
          ++ [
            ../modules/linters
            ../modules/hooks/common.nix
            (policy.module {
              presetDecls = decls;
              toolSpecs = map (found: found.spec) discoveredTools;
              linterCatalog = stdlib.linters.catalog;
            })
          ];
      };
}
