# Exported tasks are defined once across tools and presets (#180).
{ lib, ... }:
let
  devenvLoad = import ../../../stdlib/devenv.nix { inherit lib; };
  fixture = ../../fixtures/task-dedupe;
  taskPackage = derivation {
    name = "task-package";
    system = builtins.currentSystem;
    builder = "/bin/sh";
  };
  freeform = lib.types.submodule {
    freeformType = lib.types.lazyAttrsOf lib.types.anything;
  };
  taskType = lib.types.submodule {
    options = {
      exec = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
      };
      showOutput = lib.mkOption {
        type = lib.types.bool;
        default = false;
      };
      description = lib.mkOption {
        type = lib.types.str;
        default = "";
      };
      package = lib.mkOption {
        type = lib.types.package;
        default = taskPackage;
      };
      before = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
      };
      after = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
      };
    };
  };

  evaluate =
    extra:
    lib.evalModules {
      modules = [
        { _module.args.pkgs = { inherit taskPackage; }; }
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
            tasks = lib.mkOption {
              type = lib.types.attrsOf taskType;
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
              stdlib.report.enable = false;
              tasks."devenv:enterShell".after = [ "demo:base" ];
            }
            extra
          ];
        }
      ]
      ++ devenvLoad.modulesFor {
        presetDirs = [ (fixture + "/presets") ];
        tools = [ (fixture + "/tools") ];
      };
    };

  presets = names: {
    presets.demo = lib.genAttrs names (_: {
      enable = true;
    });
  };

  summary =
    extra:
    let
      task = (evaluate extra).config.tasks."dedupe:run";
    in
    {
      inherit (task) exec before after;
      package = task.package.name;
    };

  # Number of active definitions of one field, read from the host's task option.
  definitionCount =
    extra: id: field:
    let
      ev = evaluate extra;
      active =
        value:
        if builtins.isAttrs value && (value._type or "") == "if" then
          lib.optionals value.condition (value.content)
        else if builtins.isAttrs value && (value._type or "") == "merge" then
          lib.concatMap active value.contents
        else
          [ value ];
      taskDefs = lib.concatMap (
        d: lib.concatMap (tasks: lib.optional (tasks ? ${id}) tasks.${id}) (active d.value)
      ) ev.options.tasks.definitionsWithLocations;
      bodyDefs = lib.concatMap active taskDefs;
    in
    builtins.length (
      lib.concatMap (body: lib.optionals (body ? ${field}) (active body.${field})) bodyDefs
    );
in
{
  testTaskDedupeTwoPresets = {
    expr = summary (presets [
      "first"
      "second"
    ]);
    expected = {
      exec = "echo run";
      before = [ "demo:build" ];
      after = [
        "demo:prepare"
        "demo:first"
        "demo:second"
      ];
      package = "task-package";
    };
  };

  testTaskDedupeToolAndPresets = {
    expr =
      let
        extra = presets [
          "enable"
          "first"
          "second"
          "workflow"
        ];
      in
      {
        task = summary extra;
        definitions = lib.genAttrs [
          "exec"
          "package"
          "before"
          "after"
        ] (field: definitionCount extra "dedupe:run" field);
        enterShell = (evaluate extra).config.tasks."devenv:enterShell".after;
      };
    expected = {
      task = {
        exec = "echo run";
        before = [ "demo:build" ];
        after = [
          "demo:prepare"
          "demo:first"
          "demo:second"
          "demo:extra"
        ];
        package = "task-package";
      };
      definitions = {
        exec = 1;
        package = 1;
        before = 1;
        after = 2;
      };
      enterShell = [
        "demo:base"
        "demo:extra"
      ];
    };
  };

  testTaskDedupeSecondPresetOnly = {
    expr =
      let
        extra = presets [ "second" ];
      in
      {
        task = summary extra;
        execDefinitions = definitionCount extra "dedupe:run" "exec";
        enabled = (evaluate extra).config.tools.dedupe.enable;
      };
    expected = {
      task = {
        exec = "echo run";
        before = [ "demo:build" ];
        after = [
          "demo:prepare"
          "demo:first"
          "demo:second"
        ];
        package = "task-package";
      };
      execDefinitions = 1;
      enabled = false;
    };
  };

  testTaskDedupeConsumerOverrides = {
    expr =
      let
        disabledTool = summary (
          lib.mkMerge [
            (presets [
              "first"
              "second"
            ])
            {
              tasks."dedupe:run" = {
                exec = "echo consumer";
                after = lib.mkForce [ "demo:consumer" ];
              };
            }
          ]
        );
        enabledTool = summary (
          lib.mkMerge [
            (presets [
              "enable"
              "first"
            ])
            {
              tasks."dedupe:run" = {
                exec = lib.mkForce "echo consumer";
                after = lib.mkForce [ ];
              };
            }
          ]
        );
      in
      {
        disabledExec = disabledTool.exec;
        disabledAfter = disabledTool.after;
        enabledExec = enabledTool.exec;
        enabledAfter = enabledTool.after;
      };
    expected = {
      disabledExec = "echo consumer";
      disabledAfter = [ "demo:consumer" ];
      enabledExec = "echo consumer";
      enabledAfter = [ ];
    };
  };

  testTaskDedupeConflictsAndConditionalFields = {
    expr =
      let
        conflict = presets [
          "first"
          "conflict"
        ];
        conditionalOnly = (evaluate (presets [ "conditional" ])).config.tasks;
      in
      {
        conflict = (builtins.tryEval (summary conflict).exec).success;
        toolWins =
          (summary (
            lib.mkMerge [
              conflict
              { tools.dedupe.enable = true; }
            ]
          )).exec;
        conditional = conditionalOnly."dedupe:conditional".exec;
        description = conditionalOnly."dedupe:conditional".description;
        forced = conditionalOnly."dedupe:forced".exec;
        none = lib.filter (lib.hasPrefix "dedupe:") (builtins.attrNames (evaluate { }).config.tasks);
      };
    expected = {
      conflict = false;
      toolWins = "echo run";
      conditional = "echo conditional";
      description = "";
      forced = "echo forced";
      none = [ ];
    };
  };
}
