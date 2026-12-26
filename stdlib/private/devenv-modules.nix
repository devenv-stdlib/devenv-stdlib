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
  skillsLib = import ../skills.nix { inherit lib stdlib; };
  # Pure config-assert checker behind stdlib.assert.configFile.
  configLib = import ../assert/config.nix { inherit lib; };
  execLib = import ../assert/exec.nix { inherit lib; };

  generatedFileType = lib.types.submodule {
    options = {
      path = lib.mkOption {
        type = lib.types.addCheck lib.types.str (
          p: p != "" && !(lib.hasPrefix "/" p) && !(lib.elem ".." (lib.splitString "/" p))
        );
        description = ''
          Path relative to DEVENV_ROOT of a generated tracked file. No
          absolute path and no `..` segment: the writers join it to
          $DEVENV_ROOT.
        '';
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
        # Config asserts (#305) are opt-in by listing: the list is empty by
        # default and nothing runs until a consumer names a file. They fail
        # closed: a parse error, missing file, unknown format or Augeas lens
        # problem fails the load instead of skipping the check. Lives under
        # stdlib.* like the spec's `stdlib.assert.config` (exec's option is
        # still declared at the root, #306).
        stdlib."assert".config = lib.mkOption {
          type = lib.types.listOf (
            lib.types.submodule {
              options = {
                path = lib.mkOption {
                  type = lib.types.str;
                  description = ''
                    Config file to check, relative to the project root
                    (DEVENV_ROOT) or absolute for non-Augeas formats.
                  '';
                };
                format = lib.mkOption {
                  type = lib.types.enum [
                    "auto"
                    "json"
                    "toml"
                    "yaml"
                    "hcl"
                    "augeas"
                  ];
                  default = "auto";
                  description = ''
                    Parser for the file. auto detects JSON/TOML/YAML/HCL from
                    the extension; Augeas always needs an explicit format.
                  '';
                };
                expect = lib.mkOption {
                  type = lib.types.attrsOf lib.types.anything;
                  default = { };
                  description = ''
                    Dotted key paths (or lists for literal dots) mapped to the
                    value they must hold, e.g. { "server.port" = 8080; }.
                  '';
                };
                pred = lib.mkOption {
                  type = lib.types.nullOr (lib.types.functionTo lib.types.bool);
                  default = null;
                  description = "Parsed value -> bool. Set expect or pred, not both.";
                };
                message = lib.mkOption {
                  type = lib.types.str;
                  default = "";
                  description = "Consumer suffix on a failed pred, in parentheses.";
                };
                lens = lib.mkOption {
                  type = lib.types.nullOr lib.types.str;
                  default = null;
                  description = ''
                    Augeas lens module name for format = "augeas" (e.g.
                    Nginx.lns). A lens from `lenses` uses its module name too.
                  '';
                };
                lenses = lib.mkOption {
                  type = lib.types.listOf lib.types.path;
                  default = [ ];
                  description = ''
                    Extra Augeas lens files or directories, searched after
                    the stock lenses. Opt-in: empty (the default) is stock
                    lenses only. Each `.aug` / `.lns` file is read as module
                    `<lowercase stem>.aug`.
                  '';
                };
              };
            }
          );
          default = [ ];
          description = ''
            Fail-loud config-file asserts evaluated during load: each entry
            parses a project file and checks expect/pred. Empty by default;
            entries are the opt-in.
          '';
        };

        presets.strict = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = ''
            When true, unmet preset requires fail evaluation.
            When false, devenv warns and leaves the preset inert.
            This is the global veto: a per-preset
            presets.<attrpath>.strict can only make it stricter while this
            is true, and false downgrades every preset to a warning.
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
              all of them; add `-- --dry-run` (or set DEVENV_STDLIB_DRY_RUN=1) to
              compare only. One entry per path; mode = copy needs a source (the
              writer fails without one).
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
        # The registry in preset.nix only knows the framework tools; the
        # caller's own tools (consumer dirs) are discovered here.
        registeredTools = map (found: {
          inherit (found.spec) name category;
        }) discoveredTools;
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
            # Merge edges before defaulting: a workflow edge on a task the
            # export already defines must union with it, not replace it.
            merged = tasksLib.mergeEdges [
              exported
              composed
            ];
            # #180: an enabled tool lowers its own body at normal priority, so
            # exported bodies are defaults. Edges composed around a task the
            # preset does not export keep normal priority (they may target
            # devenv tasks, whose own definition would drop a default edge).
            # A field that is already a module property (mkIf, mkOverride, …)
            # keeps its own priority; wrapping it in mkDefault would make the
            # property attrset itself the value.
            defaultField =
              value: if builtins.isAttrs value && value ? _type then value else lib.mkDefault value;
            defaults = lib.mapAttrs (
              id: body: if builtins.hasAttr id exported then lib.mapAttrs (_: defaultField) body else body
            ) merged;
          in
          # Static key (see tool.applyLocal): a non-applied preset must not
          # evaluate its exports.
          {
            tasks = defaults;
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
      missing = lib.subtractLists names includeTools;
    in
    {
      config = lib.mkMerge [
        # Omit the attr entirely when the host has no `tools` option: mkIf
        # still pushes the attr name, which would fail a stub host.
        (lib.optionalAttrs (options ? tools) {
          tools = lib.mkIf (applied && names != [ ]) (
            lib.genAttrs names (_: {
              enable = lib.mkDefault true;
            })
          );
        })
        # Name what was dropped instead of silently skipping it. Fixture
        # hosts without devenv's builtin `warnings` option skip this.
        (lib.optionalAttrs (options ? warnings) {
          warnings =
            lib.optional (applied && missing != [ ])
              "preset ${decl.name}: tool(s) not loaded, so not enabled: ${lib.concatStringsSep ", " missing}; add their directory to stdlib.devenv.load tools = [ ... ]";
        })
      ];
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
      paths = map (g: g.path) files;
      duplicates = lib.unique (lib.filter (p: lib.count (q: q == p) paths > 1) paths);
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
      # Both keys stay static (mkIf false still defines them); the values read
      # config only inside the task body / assertion messages.
      config = lib.mkMerge [
        (lib.optionalAttrs (options ? assertions) {
          assertions = map (p: {
            assertion = false;
            message = "stdlib.generated: duplicate path ${p}: one entry per file";
          }) duplicates;
        })
        # mkIf false still defines `tasks`; omit the attr when the option is absent.
        (lib.optionalAttrs (options ? tasks) {
          tasks."stdlib:update-generated".exec = body;
        })
      ];
    };

  # Config-file asserts (#305): stdlib.assert.config entries become failed
  # assertion rows with locked MSG-CFG-* text. The list is empty by default,
  # so nothing is read or parsed until a consumer lists a file. Augeas is
  # rooted at the project root only; the module never adds a host module.
  configAssertsModule =
    {
      config,
      lib,
      options,
      pkgs ? { },
      ...
    }:
    let
      cfg = config.stdlib."assert".config or [ ];
      projectRoot =
        let
          fromConfig = (config.devenv or { }).root or null;
          fromEnv = builtins.getEnv "DEVENV_ROOT";
        in
        if fromConfig != null && fromConfig != "" then
          fromConfig
        else if fromEnv != "" then
          fromEnv
        else
          null;
      rows = map (configLib.check {
        root = projectRoot;
        inherit pkgs;
      }) cfg;
      failed = lib.filter (r: !r.assertion) rows;
    in
    {
      config = lib.optionalAttrs (options ? assertions) {
        assertions = map (r: {
          assertion = false;
          inherit (r) message;
        }) failed;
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
            inherit config options;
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
      # Exec asserts are opt-in (#216, #306). One MSG-EXEC-DISABLED warning
      # covers every configured-but-off name: exec commands and enabled
      # tools gated on minVersion.
      execCfg =
        if options ? stdlib && options.stdlib ? "assert" && options.stdlib."assert" ? exec then
          config.stdlib."assert".exec
        else
          null;
      execEnabled = execCfg != null && execLib.effectiveEnable { enable = execCfg.enable or false; };
      gatedNames = lib.sort (a: b: a < b) (
        lib.filter (n: (toolSpecsByName.${n}.minVersion or null) != null) (
          lib.attrNames (lib.filterAttrs (_: t: t.enable or false) toolsCfg)
        )
      );
      commandNames = if execCfg == null then [ ] else execLib.commandNames (execCfg.commands or [ ]);
      execWarning = execLib.disabledWarning {
        names = commandNames ++ gatedNames;
        inherit execEnabled;
      };
    in
    {
      config = lib.mkIf config.stdlib.report.enable {
        warnings = [ summary ] ++ lib.optional (execWarning != null) execWarning;
        enterShell = lib.mkIf config.stdlib.report.enterShell (report.mkEnterShellSnippet inv);
      };
    };

  # skills.<name>.enable options for a skills directory, plus the install
  # root and lock path. The paths are declared even with no skills so
  # consumers can set them before adding declarations.
  skillsOptionsModule = discoveredSkills: { config, ... }: {
    options = {
      stdlib.skills = {
        recommended.enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = ''
            Install the recommended agent skills shipped by devenv-stdlib.
            Individual skills can still be disabled with skills.<name>.enable = false.
          '';
        };
        plugins = lib.mapAttrs (plugin: data: {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Install the ${plugin} skill plugin. ${data.description}";
          };
        }) (import ../skills/pm-plugins.nix);
        root = lib.mkOption {
          type = lib.types.str;
          default = ".agents/skills";
          description = ''
            Install root for skills, relative to DEVENV_ROOT. A skill lands at
            <root>/<namespace>/<name>.
          '';
        };
        lockFile = lib.mkOption {
          type = lib.types.str;
          default = "skills.lock.json";
          description = ''
            Skill lock path, relative to DEVENV_ROOT. The skills:update task
            writes pinned sources and content hashes there; skills:install
            reads it.
          '';
        };
      };
    }
    # Declaring a skill is what creates its options; an empty directory must
    # not claim the generic `skills` namespace in a consumer. A consumer that
    # already has its own `skills` option shares the namespace: leaf names
    # must not collide (reservedNames only guards stdlib.skills).
    // lib.optionalAttrs (discoveredSkills != [ ]) {
      skills = lib.listToAttrs (
        map (
          d:
          lib.nameValuePair d.spec.name {
            enable = lib.mkOption {
              type = lib.types.bool;
              default =
                if (d.framework or null) == "recommended" then
                  config.stdlib.skills.recommended.enable
                else if d ? framework then
                  config.stdlib.skills.plugins.${d.framework}.enable
                else
                  d.spec.defaultEnable;
              description = "Install the ${d.spec.name} skill (${d.spec.id}) from ${d.spec.source}.";
            };
          }
        ) discoveredSkills
      );
    };
  };

  # skills:install materializes enabled skills from their pinned sources;
  # skills:update re-pins them at upstream HEAD and refreshes the lock.
  skillsTasksModule =
    discoveredSkills:
    {
      config,
      lib,
      options,
      pkgs,
      ...
    }:
    let
      cfg = config.stdlib.skills;
      enabled = lib.filter (d: config.skills.${d.spec.name}.enable) discoveredSkills;
      specs = map (d: d.spec);
      inherit (skillsLib) taskIds;
      framework = lib.filter (d: d ? framework) discoveredSkills;
      frameworkNames = map (d: d.spec.name) framework;
      hasFramework = framework != [ ];
      projectRoot = (config.devenv or { }).root or null;
      # Keep the tasks available after disabling every framework skill, so
      # skills:install can remove the skills recorded in the project lock.
      previouslyLocked =
        let
          file = /. + "${toString projectRoot}/${cfg.lockFile}";
          read = builtins.tryEval (
            if projectRoot != null && builtins.pathExists file then
              builtins.fromJSON (builtins.readFile file)
            else
              { }
          );
        in
        read.success
        && builtins.isAttrs read.value
        && lib.any (name: (read.value.skills or { }) ? ${name}) frameworkNames;
      active =
        !hasFramework
        || lib.any (d: !(d ? framework)) discoveredSkills
        || enabled != [ ]
        || previouslyLocked;
      install = skillsLib.installScript (
        {
          skills = specs enabled;
          inherit (cfg) root lockFile;
        }
        // lib.optionalAttrs hasFramework {
          framework = {
            lockFile = ../skills/lock.json;
            skills = frameworkNames;
          };
        }
      );
      update = skillsLib.updateScript (
        {
          skills = specs discoveredSkills;
          inherit (cfg) lockFile;
        }
        // lib.optionalAttrs hasFramework {
          framework = {
            skills = frameworkNames;
            enabled = map (d: d.spec.name) (lib.filter (d: d ? framework) enabled);
          };
        }
      );
    in
    {
      config = lib.mkMerge (
        lib.optionals (options ? packages) [
          # The generated tasks shell out to git, jq and nix; a consumer that
          # only imports lib.devenv.load gets them here.
          (lib.mkIf active {
            packages = [
              pkgs.git
              pkgs.jq
              pkgs.nix
            ];
          })
        ]
        ++ lib.optionals (options ? tasks) [
          (lib.mkIf active {
            tasks.${taskIds.update} = {
              exec = update;
              showOutput = true;
            };
            # Install also prunes managed skills that are no longer enabled,
            # so it exists whenever skills are declared.
            tasks.${taskIds.install} = {
              exec = install;
              showOutput = true;
            };
          })
        ]
      );
    };

in
{
  inherit
    presetOptions
    applyPreset
    enablePresetTools
    enableIncludedPresets
    generatedTasksModule
    configAssertsModule
    reportModule
    skillsOptionsModule
    skillsTasksModule
    ;
  # stdlib.assert.exec options + argv / run assertions (#306).
  execModule = execLib.module;
}
