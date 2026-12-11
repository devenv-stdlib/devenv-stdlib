# Preset, task and report modules the devenv loader builds (see stdlib/devenv.nix).
{
  lib,
  stdlib,
  leafLib,
  tasksLib,
  discovery,
  log,
  report,
}:
let
  leafArgs = { inherit stdlib; };
  inherit (discovery) includePathsOf;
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
          "block"
        ];
        default = "copy";
        description = ''
          copy: replace the file with source bytes.
          ensure-newline: leave contents in place; only add a trailing newline.
          block: source is a managed section the writer splices into the file
          (everything outside it is preserved). Staleness is the writer's own
          --dry-run, not a cmp against source.
        '';
      };
    };
  };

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
      # An applied preset contributes its gitignore lines to the managed
      # section (stdlib/gitignore.nix). Only when the host declares the option.
      gitignoreConfig =
        if (moduleArgs.options.stdlib or { }) ? gitignore && (decl.gitignore or [ ]) != [ ] then
          {
            stdlib.gitignore.declarations = [
              {
                inherit (decl) name;
                entries = decl.gitignore;
              }
            ];
          }
        else
          { };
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
        (lib.mkIf logged.applied gitignoreConfig)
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
    in
    {
      config = lib.mkIf config.stdlib.report.enable {
        warnings = [ summary ];
        enterShell = lib.mkIf config.stdlib.report.enterShell (report.mkEnterShellSnippet inv);
      };
    };

in
{
  inherit
    presetOptions
    applyPreset
    enablePresetTools
    enableIncludedPresets
    generatedTasksModule
    reportModule
    ;
}
