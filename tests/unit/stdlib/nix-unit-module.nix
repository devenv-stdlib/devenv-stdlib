# stdlib/nix-unit.nix: the `nix-unit:test` task, its script, and the
# stdlib.nixUnit options. Evaluated against the devenv-host fixture.
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  host = import ../../lib/devenv-host.nix { inherit lib stdlib; };
  pkgs = {
    nix-unit = "/nix-unit";
    python3 = "/python3";
  };
  eval =
    extra:
    (lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        host
        extra
        stdlib.nixUnit.module
      ];
    }).config;
  base = eval { };
  script = base.scripts.nix-unit-test.exec;
  # The text after the first occurrence of `first`, for order assertions.
  after = first: text: lib.concatStringsSep first (lib.drop 1 (lib.splitString first text));
  # The sed rule, mirrored: the encoding `--` is pinned by testNixUnitReportNames.
  slugOf = path: lib.replaceStrings [ "/" ] [ "--" ] path;
  tasksOnly = {
    options.tasks = lib.mkOption {
      type = lib.types.lazyAttrsOf lib.types.anything;
      default = { };
    };
  };
  scriptsOnly = {
    options.scripts = lib.mkOption {
      type = lib.types.lazyAttrsOf lib.types.anything;
      default = { };
    };
  };
  evalHost =
    hostModule:
    (lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        hostModule
        stdlib.nixUnit.module
      ];
    }).config;
in
{
  testNixUnitOptionsDefault = {
    expr = {
      inherit (base.stdlib.nixUnit) enable includeMain nixPathRootName;
    };
    expected = {
      enable = true;
      includeMain = true;
      nixPathRootName = null;
    };
  };

  # With a scripts option the task calls the named script; the script holds
  # the run body.
  testNixUnitTaskWiring = {
    expr = {
      inherit (base.tasks."nix-unit:test") exec showOutput;
      scripts = builtins.attrNames base.scripts;
    };
    expected = {
      exec = "nix-unit-test";
      showOutput = true;
      scripts = [ "nix-unit-test" ];
    };
  };

  # A host without a scripts option gets the run body inline on the task.
  testNixUnitTaskWithoutScriptsOption = {
    expr = lib.hasInfix "set -euo pipefail" (evalHost tasksOnly).tasks."nix-unit:test".exec;
    expected = true;
  };

  testNixUnitDisabledRegistersNothing = {
    expr = {
      tasks = builtins.attrNames (eval { stdlib.nixUnit.enable = false; }).tasks;
      scripts = builtins.attrNames (eval { stdlib.nixUnit.enable = false; }).scripts;
    };
    expected = {
      tasks = [ ];
      scripts = [ ];
    };
  };

  # A host that declares neither option must not fail on a missing option.
  testNixUnitHostWithoutHostOptions = {
    expr = {
      emptyTasks = (evalHost { }) ? tasks;
      emptyScripts = (evalHost { }) ? scripts;
      scriptsOnlyTasks = (evalHost scriptsOnly) ? tasks;
      scriptsOnlyScripts = builtins.attrNames (evalHost scriptsOnly).scripts;
    };
    expected = {
      emptyTasks = false;
      emptyScripts = false;
      scriptsOnlyTasks = false;
      scriptsOnlyScripts = [ ];
    };
  };

  testNixUnitIncludeMain = {
    expr =
      let
        offScript = (eval { stdlib.nixUnit.includeMain = false; }).scripts.nix-unit-test.exec;
      in
      {
        on = lib.hasInfix "run_suite \"main\"" script;
        off = lib.hasInfix "run_suite \"main\"" offScript;
        ownersStillRun = lib.hasInfix "done < <(list_owner_unit_suites)" offScript;
      };
    expected = {
      on = true;
      off = false;
      ownersStillRun = true;
    };
  };

  # Owner suites run after the main suite, as separate nix-unit invocations.
  testNixUnitRunsMainThenOwnerSuites = {
    expr = {
      main = lib.hasInfix "run_suite \"main\"" script;
      owner = lib.hasInfix "done < <(list_owner_unit_suites)" script;
      mainFirst = lib.hasInfix "done < <(list_owner_unit_suites)" (after "run_suite \"main\"" script);
      pruneUnderscore = lib.hasInfix "-name '_*' -prune" script;
      pruneTests = lib.hasInfix "-type d -name tests -prune -print" script;
      root = lib.hasInfix "--root \"$DEVENV_ROOT\"" script;
      include = lib.hasInfix "\${root_name}=$DEVENV_ROOT" script;
    };
    expected = {
      main = true;
      owner = true;
      mainFirst = true;
      pruneUnderscore = true;
      pruneTests = true;
      root = true;
      include = true;
    };
  };

  # root_name is -I name for owner suites that import <name>/….
  testNixUnitRootName = {
    expr = {
      fromHostName = lib.hasInfix "root_name=\"host\"" script;
      explicit =
        lib.hasInfix "root_name=\"mono\""
          (eval { stdlib.nixUnit.nixPathRootName = "mono"; }).scripts.nix-unit-test.exec;
    };
    expected = {
      fromHostName = true;
      explicit = true;
    };
  };

  # One JUnit file per suite: nix-unit.xml for main, a slug-named file per
  # owner. `/` becomes `--`, so tools/a-b and tools/a/b get different names
  # (a component that itself contains `--` can still collide; see PRD Q2).
  testNixUnitReportNames = {
    expr = {
      main = lib.hasInfix "\"$junit_dir/nix-unit.xml\"" script;
      owner = lib.hasInfix "\"$junit_dir/nix-unit-$slug.xml\"" script;
      slug = lib.hasInfix "sed 's|/|--|g'" script;
      distinct = slugOf "tools/a-b" != slugOf "tools/a/b";
      stale = lib.hasInfix "rm -f \"$junit_dir\"/nix-unit.xml \"$junit_dir\"/nix-unit-*.xml" script;
    };
    expected = {
      main = true;
      owner = true;
      slug = true;
      distinct = true;
      stale = true;
    };
  };

  testNixUnitFindsToolAndPython = {
    expr = lib.hasInfix "/nix-unit/bin:/python3/bin" script;
    expected = true;
  };
}
