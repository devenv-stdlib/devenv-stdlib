# Warnings for dangling workflow anchors and task cycles (217-Q7).
{ lib, ... }:
let
  devenvLoad = import ../../../stdlib/devenv.nix { inherit lib; };
  fixture = ../../fixtures/task-warnings;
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
            processes = lib.mkOption {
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
            }
            extra
          ];
        }
      ]
      ++ devenvLoad.modulesFor {
        presetDirs = [ (fixture + "/presets") ];

      };
    };

  warnings =
    extra:
    lib.filter (
      w: lib.hasInfix "workflow anchor" w || lib.hasInfix "before/after cycle" w
    ) (evaluate extra).config.warnings;

  enabled = {
    presets.demo.workflow.enable = true;
  };
  defined = {
    tasks = {
      "demo:prepare".exec = "true";
      "demo:build".exec = "true";
      "demo:report".exec = "true";
    };
  };
in
{
  testTaskWarningsValidWorkflow = {
    expr = warnings (
      lib.mkMerge [
        enabled
        defined
      ]
    );
    expected = [ ];
  };

  testTaskWarningsDanglingAnchor = {
    expr = {
      enabled = warnings enabled;
      disabled = warnings { };
      failed = lib.filter (a: !a.assertion) (evaluate enabled).config.assertions;
    };
    expected = {
      enabled = [
        "preset demo.workflow: workflow anchor demo:build is not a defined task; define tasks.\"demo:build\" or change the workflow"
      ];
      disabled = [ ];
      failed = [ ];
    };
  };

  testTaskWarningsSuffixedAndProcessAnchors = {
    expr = {
      missing = builtins.length (warnings {
        presets.demo.suffixed.enable = true;
      });
      present = warnings {
        presets.demo.suffixed.enable = true;
        tasks."demo:server".exec = "true";
        processes.web.exec = "true";
      };
    };
    expected = {
      missing = 2;
      present = [ ];
    };
  };

  testTaskWarningsCycles = {
    expr = warnings (
      lib.mkMerge [
        enabled
        defined
        {
          tasks = {
            "demo:build".before = [ "demo:prepare@completed" ];
            "demo:self".after = [ "demo:self" ];
            "demo:x".before = [ "demo:y" ];
            "demo:y".before = [ "demo:x" ];
            "demo:downstream".after = [ "demo:x" ];
          };
        }
      ]
    );
    expected = [
      "stdlib tasks: before/after cycle: demo:build -> demo:prepare -> demo:build"
      "stdlib tasks: before/after cycle: demo:self -> demo:self"
      "stdlib tasks: before/after cycle: demo:x -> demo:y -> demo:x"
    ];
  };

  testTaskWarningsHostWithoutTasks = {
    expr =
      let
        cfg =
          (lib.evalModules {
            modules = [
              {
                options.warnings = lib.mkOption {
                  type = lib.types.listOf lib.types.str;
                  default = [ ];
                };
              }
              (import ../../../stdlib/private/devenv-task-warnings.nix {
                inherit lib;
                tasksLib = import ../../../stdlib/tasks.nix { inherit lib; };
              } { decls = [ ]; })
            ];
          }).config;
      in
      cfg.warnings;
    expected = [ ];
  };
}
