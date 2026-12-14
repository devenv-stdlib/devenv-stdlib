# stdlib.assert.ci: step effect (#298), runner OS (#300) and CPU/memory
# floors (#301), and the MatrixPlan check the language-matrix preset runs
# before rendering. Messages are the locked MSG-CI-* catalog templates.
{
  lib,
  stdlib,
  ci,
  versions,
  contains,
  ...
}:
let
  assertCi = stdlib."assert".ci;
  msgs = stdlib."assert".messages;
  inherit (ci) matrix runners;
  gha = ci.backends.github_actions;

  stepMsg =
    id: job: step:
    msgs.${id}.format { inherit job step; };

  osMsg =
    job: expected: actual:
    msgs."MSG-CI-OS".format { inherit job expected actual; };

  sizeMsg =
    job: cpu: memoryGiB: actualCpu: actualMemoryGiB:
    msgs."MSG-CI-SIZE".format {
      inherit
        job
        cpu
        memoryGiB
        actualCpu
        actualMemoryGiB
        ;
    };

  stepProblems =
    steps:
    assertCi.stepProblems {
      job = "python";
      inherit steps;
    };

  runnerProblems =
    args:
    assertCi.runnerProblems (
      {
        job = "python";
      }
      // args
    );

  # A plan whose cells all use catalog entries and whose command is real.
  basePlan = matrix.plan {
    runnerProfiles = runners.profilesFor [
      "ubuntu-2404-x86_64"
      "ubuntu-2604-x86_64"
    ];
    jobs.python = {
      command = "devenv test";
      dimensions.runner = [
        "ubuntu-2404-x86_64"
        "ubuntu-2604-x86_64"
      ];
      seeds = [ { version = "3.12"; } ];
    };
  };

  fails = expr: !(builtins.tryEval (builtins.deepSeq expr true)).success;
in
{
  # ---- #298: every step does something -------------------------------------

  # Missing uses+run is the locked MSG-CI-STEP-EMPTY, with the step label.
  testStepMissingUsesAndRun = {
    expr = stepProblems [ { name = "noop"; } ];
    expected = [ (stepMsg "MSG-CI-STEP-EMPTY" "python" "noop") ];
  };

  # Blank strings count as missing; an unnamed step is labeled by index.
  testStepBlankUsesAndRunIsEmpty = {
    expr = stepProblems [
      {
        uses = " ";
        run = "\n\t";
      }
    ];
    expected = [ (stepMsg "MSG-CI-STEP-EMPTY" "python" "steps[0]") ];
  };

  testStepUsesOrRunPasses = {
    expr = {
      uses = stepProblems [ { uses = "actions/checkout@v4"; } ];
      run = stepProblems [ { run = "devenv test"; } ];
      both = stepProblems [
        {
          uses = "actions/checkout@v4";
          run = "true";
        }
      ];
    };
    expected = {
      uses = [ ];
      run = [ ];
      both = [ ];
    };
  };

  # A run script that cannot have an effect is inert: no-op commands,
  # comment-only text, or nothing but blanks.
  testStepNoopRunIsInert = {
    expr = map (run: stepProblems [ { inherit run; } ]) [
      "true"
      ":"
      "exit 0"
      "# nothing here"
      "  \n# only a comment\n\n"
      "true\n# trailing comment"
    ];
    expected = map (_: [ (stepMsg "MSG-CI-STEP-INERT" "python" "steps[0]") ]) (lib.range 1 6);
  };

  # A real script is not inert even when it contains a no-op line.
  testStepRealRunPasses = {
    expr = stepProblems [
      { run = "set -euo pipefail\ntrue\ndevenv test"; }
      { run = "echo checking"; }
    ];
    expected = [ ];
  };

  # Locked always-skipped rule: a literal falsy `if` (wrapped or not).
  testStepIfFalseIsInert = {
    expr =
      map
        (
          cond:
          stepProblems [
            {
              run = "devenv test";
              "if" = cond;
            }
          ]
        )
        [
          "false"
          "\${{ false }}"
          " 0 "
          ""
        ];
    expected = map (_: [ (stepMsg "MSG-CI-STEP-INERT" "python" "steps[0]") ]) (lib.range 1 4);
  };

  # Undecidable conditions are not inert: they may run.
  testStepDynamicIfPasses = {
    expr =
      map
        (
          cond:
          stepProblems [
            {
              run = "devenv test";
              "if" = cond;
            }
          ]
        )
        [
          "always()"
          "\${{ env.ACT }}"
          "github.event_name == 'push'"
        ];
    expected = [
      [ ]
      [ ]
      [ ]
    ];
  };

  testCheckStepsThrowsOnProblem = {
    expr = {
      bad = fails (
        assertCi.checkSteps {
          job = "python";
          steps = [ { name = "noop"; } ];
        }
      );
      good = assertCi.checkSteps {
        job = "python";
        steps = [ { run = "devenv test"; } ];
      };
    };
    expected = {
      bad = true;
      good = true;
    };
  };

  # The dynamic steps a GHA job renders: attachment slots around Test.
  testPlanStepsFollowRenderOrder = {
    expr =
      let
        plan = basePlan // {
          attachments = ci.attachments.plan {
            caches = [
              {
                id = "cache";
                providers.github_actions = {
                  uses = "example/cache@v1";
                  slot = "pre-command";
                };
              }
            ];
            reporting = [
              {
                id = "report";
                providers.github_actions = {
                  name = "Upload report";
                  run = "upload.sh";
                  slot = "always";
                  "if" = "always()";
                };
              }
            ];
          };
        };
      in
      map (s: s.name or null) (assertCi.planSteps plan plan.jobs.python);
    expected = [
      "cache"
      "Test"
      "Upload report"
    ];
  };

  # ---- #300: the job's OS / runs-on is under test ---------------------------

  # A catalog runner satisfies its own profile facts.
  testRunnerCatalogEntryPasses = {
    expr = runnerProblems {
      runnerId = "ubuntu-2404-x86_64";
      profile = runners.profile "ubuntu-2404-x86_64";
    };
    expected = [ ];
  };

  # runs-on must be a runner id from the catalog (fail closed otherwise).
  testRunnerUnknownIdFails = {
    expr = {
      unknown = runnerProblems { runnerId = "gpu-self-hosted"; };
      none = runnerProblems { };
    };
    expected = {
      unknown = [ (osMsg "python" "a runner id from the runner catalog" "'gpu-self-hosted'") ];
      none = [ (osMsg "python" "a runner id from the runner catalog" "none") ];
    };
  };

  # The catalog entry is the OS under test: declared facts must fit it.
  testRunnerOsFloorMismatch = {
    expr = runnerProblems {
      runnerId = "ubuntu-2404-x86_64";
      requires = {
        os = "darwin";
        arch = "aarch64";
      };
    };
    expected = [
      (osMsg "python" "arch=aarch64 os=darwin" "arch=x86_64 os=linux")
    ];
  };

  # release is a minimum: 24.04 is satisfied by 26.04, not the reverse.
  testRunnerReleaseFloor = {
    expr = {
      ok = runnerProblems {
        runnerId = "ubuntu-2604-x86_64";
        requires.release = "24.04";
      };
      tooOld = runnerProblems {
        runnerId = "ubuntu-2404-x86_64";
        requires.release = "26.04";
      };
      wrongDistro = runnerProblems {
        runnerId = "ubuntu-2404-x86_64";
        requires.distro = "debian";
      };
    };
    expected = {
      ok = [ ];
      tooOld = [ (osMsg "python" "release=26.04" "release=24.04") ];
      wrongDistro = [ (osMsg "python" "distro=debian" "distro=ubuntu") ];
    };
  };

  # Profile metadata is checked against the catalog: a profile that claims a
  # different release than the entry it names is a mismatch, not silently used.
  testRunnerProfileFactsCheckedAgainstCatalog = {
    expr = runnerProblems {
      runnerId = "ubuntu-2404-x86_64";
      profile = (runners.profile "ubuntu-2404-x86_64") // {
        release = "26.04";
      };
    };
    expected = [ (osMsg "python" "release=26.04" "release=24.04") ];
  };

  # External providers are catalog entries too (Depot, RunsOn).
  testRunnerExternalProvidersPass = {
    expr = {
      depot = runnerProblems {
        runnerId = "depot-ubuntu-2404-x86_64";
        profile = runners.profile "depot-ubuntu-2404-x86_64";
      };
      runson = runnerProblems {
        runnerId = "runs-on-ubuntu-2404-aarch64";
        profile = runners.profile "runs-on-ubuntu-2404-aarch64";
      };
    };
    expected = {
      depot = [ ];
      runson = [ ];
    };
  };

  # The catalog is an argument: a project catalog works without the shipped ids.
  testRunnerCustomCatalog = {
    expr = {
      custom = runnerProblems {
        runnerId = "custom-1";
        catalog = {
          custom-1 = {
            os = "linux";
            arch = "x86_64";
            provider = "github_actions";
            runsOn = [ "custom" ];
            cpu = 2;
            memory = 8;
          };
        };
      };
      shippedIdNotInCustom = runnerProblems {
        runnerId = "ubuntu-2404-x86_64";
        catalog = { };
      };
    };
    expected = {
      custom = [ ];
      shippedIdNotInCustom = [
        (osMsg "python" "a runner id from the runner catalog" "'ubuntu-2404-x86_64'")
      ];
    };
  };

  # ---- #301: CPU / memory floors against the runner catalog ----------------

  testRunnerCpuFloorFails = {
    expr = runnerProblems {
      runnerId = "ubuntu-2404-x86_64";
      requires.cpu = 8;
    };
    expected = [ (sizeMsg "python" 8 0 4 16) ];
  };

  testRunnerMemoryFloorFails = {
    expr = runnerProblems {
      runnerId = "runs-on-ubuntu-2404-aarch64";
      requires.memory = 64;
    };
    expected = [ (sizeMsg "python" 0 64 8 32) ];
  };

  # Larger / external catalog entries satisfy bigger floors.
  testRunnerLargerExternalRunnersPass = {
    expr = {
      depot = runnerProblems {
        runnerId = "depot-ubuntu-2404-x86_64";
        requires = {
          cpu = 16;
          memory = 64;
        };
      };
      runson = runnerProblems {
        runnerId = "runs-on-ubuntu-2404-aarch64";
        requires = {
          cpu = 8;
          memory = 32;
        };
      };
    };
    expected = {
      depot = [ ];
      runson = [ ];
    };
  };

  # Missing cpu/memory metadata is zero: a floor above it fails closed.
  testRunnerMissingSizeMetadataFails = {
    expr = runnerProblems {
      runnerId = "bare";
      catalog = {
        bare = {
          os = "linux";
          arch = "x86_64";
          provider = "github_actions";
          runsOn = [ "bare" ];
        };
      };
      requires.cpu = 1;
    };
    expected = [ (sizeMsg "python" 1 0 0 0) ];
  };

  testCheckRunnerThrowsOnProblem = {
    expr = {
      bad = fails (
        assertCi.checkRunner {
          job = "python";
          runnerId = "ubuntu-2404-x86_64";
          requires.cpu = 8;
        }
      );
      good = assertCi.checkRunner {
        job = "python";
        runnerId = "ubuntu-2404-x86_64";
      };
    };
    expected = {
      bad = true;
      good = true;
    };
  };

  # ---- MatrixPlan: every job / step / runner under test ---------------------

  testPlanProblemsAcceptsLanguagePlan = {
    expr = assertCi.planProblems {
      plan = versions.languageMatrixPlan {
        pythonOn = true;
        python = versions.emptyPython // {
          min = "3.12";
        };
      };
    };
    expected = [ ];
  };

  # checkPlan returns the plan unchanged, so a caller can render the result.
  testCheckPlanReturnsPlan = {
    expr =
      let
        checked = assertCi.checkPlan { plan = basePlan; };
        yaml = gha.render checked;
      in
      {
        job = checked.jobs.python.name;
        cells = lib.length checked.jobs.python.cells;
        rendered = contains "devenv test" yaml;
      };
    expected = {
      job = "python";
      cells = 2;
      rendered = true;
    };
  };

  testCheckPlanRejectsEmptyCommand = {
    expr = fails (
      assertCi.checkPlan {
        plan = basePlan // {
          jobs.python = basePlan.jobs.python // {
            command = "";
          };
        };
      }
    );
    expected = true;
  };

  testCheckPlanRejectsInertAttachmentStep = {
    expr = fails (
      assertCi.checkPlan {
        plan = basePlan // {
          attachments = ci.attachments.plan {
            reporting = [
              {
                id = "inert";
                providers.github_actions = {
                  run = "true";
                  slot = "post-command";
                };
              }
            ];
          };
        };
      }
    );
    expected = true;
  };

  # A runner id outside the catalog fails the plan check even when the plan
  # carries its own profile for it (the catalog is the source of truth).
  testCheckPlanRejectsNonCatalogRunner = {
    expr = fails (
      assertCi.checkPlan {
        plan = matrix.plan {
          runnerProfiles.gpu = {
            os = "linux";
            arch = "x86_64";
            providers.github_actions.runs-on = [ "self-hosted" ];
          };
          jobs.gpu = {
            command = "devenv test";
            dimensions.runner = [ "gpu" ];
          };
        };
      }
    );
    expected = true;
  };

  testCheckPlanRejectsOversizedRequirement = {
    expr = fails (
      assertCi.checkPlan {
        plan = basePlan // {
          jobs.python = basePlan.jobs.python // {
            requires.memory = 64;
          };
        };
      }
    );
    expected = true;
  };

  # A declared job with no cells does nothing: locked MSG-CI-MATRIX-EMPTY.
  testCheckPlanRejectsEmptyJob = {
    expr = fails (
      assertCi.checkPlan {
        plan = {
          runnerProfiles = { };
          jobs.empty = {
            name = "empty";
            cells = [ ];
          };
        };
      }
    );
    expected = true;
  };

  # checkPlan accepts a larger external runner when the job asks within it.
  testCheckPlanAcceptsExternalRunner = {
    expr =
      let
        plan = matrix.plan {
          runnerProfiles = runners.profilesFor [ "depot-ubuntu-2404-x86_64" ];
          jobs.big = {
            command = "devenv test";
            dimensions.runner = [ "depot-ubuntu-2404-x86_64" ];
            requires = {
              cpu = 16;
              memory = 64;
            };
          };
        };
      in
      {
        problems = assertCi.planProblems { inherit plan; };
        rendered = contains "os: \"depot-ubuntu-24.04\"" (
          gha.render (assertCi.checkPlan { inherit plan; })
        );
      };
    expected = {
      problems = [ ];
      rendered = true;
    };
  };
}
