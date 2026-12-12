# Runner catalog (stdlib.ci.runners) and the fail-loud matrix rules it feeds.
{
  lib,
  ci,
  versions,
  contains,
  ...
}:
let
  inherit (ci) matrix runners;
  gha = ci.backends.github_actions;
in
{
  testRunnersCatalogShape = {
    expr = {
      inherit (runners) ids;
      inherit (runners) problems;
      sorted = runners.ids == lib.sort (a: b: a < b) runners.ids;
      allHaveRunsOn = lib.all (
        id: builtins.isList runners.entries.${id}.runsOn && runners.entries.${id}.runsOn != [ ]
      ) runners.ids;
      allHaveFacts = lib.all (
        id:
        lib.all (k: runners.entries.${id} ? ${k}) [
          "os"
          "arch"
          "provider"
        ]
      ) runners.ids;
      advisoryInts = lib.all (
        id:
        let
          e = runners.entries.${id};
        in
        (!(e ? cpu) || builtins.isInt e.cpu) && (!(e ? memory) || builtins.isInt e.memory)
      ) runners.ids;
    };
    expected = {
      ids = [
        "depot-ubuntu-2404-x86_64"
        "runs-on-ubuntu-2404-aarch64"
        "ubuntu-2404-aarch64"
        "ubuntu-2404-x86_64"
        "ubuntu-2604-aarch64"
        "ubuntu-2604-x86_64"
      ];
      problems = [ ];
      sorted = true;
      allHaveRunsOn = true;
      allHaveFacts = true;
      advisoryInts = true;
    };
  };

  # Users select the OSes, architectures and cpu/memory floors that participate.
  testRunnersSelectByDimensions = {
    expr = {
      all = lib.length (runners.select { });
      x86 = runners.select { arch = "x86_64"; };
      arm = runners.select { arch = "aarch64"; };
      curr = runners.select { release = "26.04"; };
      big = runners.select { cpu = 8; };
      bigMem = runners.select { memory = 32; };
      gha = runners.select { provider = "github_actions"; };
      linuxUbuntu = lib.length (
        runners.select {
          os = "linux";
          distro = "ubuntu";
        }
      );
    };
    expected = {
      all = 6;
      x86 = [
        "depot-ubuntu-2404-x86_64"
        "ubuntu-2404-x86_64"
        "ubuntu-2604-x86_64"
      ];
      arm = [
        "runs-on-ubuntu-2404-aarch64"
        "ubuntu-2404-aarch64"
        "ubuntu-2604-aarch64"
      ];
      curr = [
        "ubuntu-2604-aarch64"
        "ubuntu-2604-x86_64"
      ];
      big = [
        "depot-ubuntu-2404-x86_64"
        "runs-on-ubuntu-2404-aarch64"
      ];
      bigMem = [
        "depot-ubuntu-2404-x86_64"
        "runs-on-ubuntu-2404-aarch64"
      ];
      gha = [
        "ubuntu-2404-aarch64"
        "ubuntu-2404-x86_64"
        "ubuntu-2604-aarch64"
        "ubuntu-2604-x86_64"
      ];
      linuxUbuntu = 6;
    };
  };

  testRunnersUnknownIdThrows = {
    expr = (builtins.tryEval (runners.get "no-such-runner")).success;
    expected = false;
  };

  # External providers (Depot, RunsOn) are catalog entries only: their labels
  # live in the entry, and the GHA backend renders them like any other runner.
  testRunnersExternalProvidersAreEntries = {
    expr =
      let
        depot = runners.entries.depot-ubuntu-2404-x86_64;
        runson = runners.entries.runs-on-ubuntu-2404-aarch64;
        plan = matrix.plan {
          runnerProfiles = runners.profilesFor [ "depot-ubuntu-2404-x86_64" ];
          jobs.x = {
            command = "true";
            dimensions.runner = [ "depot-ubuntu-2404-x86_64" ];
          };
        };
      in
      {
        depotProvider = depot.provider;
        depotRunsOn = depot.runsOn;
        runsonProvider = runson.provider;
        runsonRunsOn = runson.runsOn;
        profileBag = (runners.profile "depot-ubuntu-2404-x86_64").providers.github_actions.runs-on;
        rendered = contains "os: \"depot-ubuntu-24.04\"" (gha.render plan);
      };
    expected = {
      depotProvider = "depot";
      depotRunsOn = [ "depot-ubuntu-24.04" ];
      runsonProvider = "runs-on";
      runsonRunsOn = [
        "runs-on"
        "ubuntu-24.04-arm"
      ];
      profileBag = [ "depot-ubuntu-24.04" ];
      rendered = true;
    };
  };

  # MatrixPlan profiles are catalog entries; no label is declared twice.
  testMatrixProfilesComeFromCatalog = {
    expr = {
      default = matrix.defaultRunnerProfiles;
      all = matrix.allRunnerProfiles;
      aarch64 = matrix.aarch64RunnerProfiles;
      preferred = matrix.preferredRunnerOrder;
    };
    expected = {
      default = runners.profilesFor [
        "ubuntu-2404-x86_64"
        "ubuntu-2604-x86_64"
      ];
      all = runners.profilesFor [
        "ubuntu-2404-x86_64"
        "ubuntu-2604-x86_64"
        "ubuntu-2404-aarch64"
        "ubuntu-2604-aarch64"
      ];
      aarch64 = runners.profilesFor [
        "ubuntu-2404-aarch64"
        "ubuntu-2604-aarch64"
      ];
      preferred = [
        "ubuntu-2404-x86_64"
        "ubuntu-2604-x86_64"
        "ubuntu-2404-aarch64"
        "ubuntu-2604-aarch64"
      ];
    };
  };

  # Every rendered runner label is a catalog label (no ad-hoc strings in the
  # renderer or the empty workflow).
  testDefaultRunnerLabelsAreCatalogEntries = {
    expr =
      let
        catalogLabels = lib.unique (lib.concatMap (id: runners.entries.${id}.runsOn) runners.ids);
        planLabels =
          id:
          let
            runs = (matrix.defaultRunnerProfiles.${id}.providers.github_actions or { }).runs-on or [ ];
          in
          if builtins.isList runs then runs else [ runs ];
        emptyYaml = gha.render (matrix.plan { jobs = { }; });
      in
      {
        defaultInCatalog = lib.all (id: lib.all (l: lib.elem l catalogLabels) (planLabels id)) (
          lib.attrNames matrix.defaultRunnerProfiles
        );
        emptyHasBoth = contains ''os: ["ubuntu-24.04", "ubuntu-26.04"]'' emptyYaml;
        # The empty workflow reads the plan, not a hard-coded preferred list.
        emptyNoLatest = !(contains "ubuntu-latest" emptyYaml);
      };
    expected = {
      defaultInCatalog = true;
      emptyHasBoth = true;
      emptyNoLatest = true;
    };
  };

  # The report lists runner labels in the stable runner order (not id spelling).
  testMatrixReportRunnerOrder = {
    expr = (matrix.report (matrix.plan { jobs = { }; })).runners;
    expected = [
      "ubuntu-24.04"
      "ubuntu-26.04"
    ];
  };

  # Host policy is read from the catalog, not a second copy of the releases.
  testRunnerReleaseFeedsHostPolicy = {
    expr = {
      inherit (versions) ubuntuLts;
      prev = (runners.get "ubuntu-2404-x86_64").release;
      curr = (runners.get "ubuntu-2604-x86_64").release;
      defaultIds = versions.defaultRunnerIds;
    };
    expected = {
      ubuntuLts = {
        previous = "24.04";
        current = "26.04";
      };
      prev = "24.04";
      curr = "26.04";
      defaultIds = [
        "ubuntu-2404-x86_64"
        "ubuntu-2604-x86_64"
      ];
    };
  };

  # The validator advertises malformed entries; test it with a candidate set.
  testRunnersProblemsForReportsMalformedEntries = {
    expr = lib.sort (a: b: a < b) (
      runners.problemsFor {
        broken = {
          os = "linux";
        };
        badLabels = {
          os = "linux";
          arch = "x86_64";
          provider = "github_actions";
          runsOn = [ 42 ];
          cpu = -1;
        };
        ok = {
          os = "linux";
          arch = "x86_64";
          provider = "github_actions";
          runsOn = [ "x" ];
        };
      }
    );
    expected = [
      "ci.runners: runner 'badLabels' cpu must be a non-negative int (cores)"
      "ci.runners: runner 'badLabels' runsOn must be a non-empty list of string labels"
      "ci.runners: runner 'broken' is missing arch"
      "ci.runners: runner 'broken' is missing provider"
      "ci.runners: runner 'broken' is missing runsOn"
    ];
  };

  # The empty workflow follows the runner profile order (no separate label list).
  testGhaEmptyWorkflowFollowsRunnerOrder = {
    expr = contains ''os: ["ubuntu-26.04", "ubuntu-24.04"]'' (
      gha.emptyWorkflow (
        matrix.plan {
          runnerProfiles = {
            zz = {
              os = "linux";
              arch = "x86_64";
              providers.github_actions.runs-on = [ "ubuntu-24.04" ];
            };
            aa = {
              os = "linux";
              arch = "x86_64";
              providers.github_actions.runs-on = [ "ubuntu-26.04" ];
            };
          };
          jobs = { };
        }
      )
    );
    expected = true;
  };

  # No resolvable label is a loud error, not an empty matrix.
  testGhaEmptyWorkflowWithoutLabelsThrows = {
    expr =
      (builtins.tryEval (
        gha.emptyWorkflow (
          matrix.plan {
            runnerProfiles = { };
            jobs = { };
          }
        )
      )).success;
    expected = false;
  };

  # Fail-loud empty matrix (CI-05/CI-06).
  testMatrixDeclaredJobWithZeroCellsThrows = {
    expr =
      (builtins.tryEval (
        builtins.deepSeq (matrix.plan {
          jobs.empty = {
            command = "true";
            dimensions.runner = [ ];
          };
        }) true
      )).success;
    expected = false;
  };

  testMatrixExplicitAllowEmptyThrows = {
    expr =
      (builtins.tryEval (
        builtins.deepSeq (matrix.plan {
          jobs.empty = {
            command = "true";
            expansion = "explicit";
            allow = [ ];
          };
        }) true
      )).success;
    expected = false;
  };

  # All languages disabled is a legitimate empty matrix: explicit skip job.
  testLanguagePlanAllDisabledIsSkipWorkflow = {
    expr =
      let
        yaml = gha.render (versions.languageMatrixPlan { });
      in
      {
        skip = contains "no-language-matrix:" yaml;
        matrixOs = contains ''os: ["ubuntu-24.04", "ubuntu-26.04"]'' yaml;
      };
    expected = {
      skip = true;
      matrixOs = true;
    };
  };

  # An enabled language with zero rows fails loudly instead of rendering green.
  testLanguagePlanEnabledEmptyCellsThrows = {
    expr =
      (builtins.tryEval (
        builtins.deepSeq (versions.languageMatrixPlan {
          pythonOn = true;
          # max older than min steps to no versions (enumerateRange yields []).
          python = versions.emptyPython // {
            min = "3.13";
            max = "3.12";
          };
        }) true
      )).success;
    expected = false;
  };

  # Fixture/process values are consumed: unknown values fail, known ones
  # resolve to provisioning (services / processes).
  testFixtureProcessValuesAreProvisioned = {
    expr =
      let
        postgres = matrix.fixtureProvisioning { } { fixture = "postgres"; };
        none = matrix.fixtureProvisioning { } { fixture = "none"; };
        proc = matrix.fixtureProvisioning { } { process = "default"; };
        unknownFixture =
          (builtins.tryEval (builtins.deepSeq (matrix.fixtureProvisioning { } { fixture = "mysql"; }) true))
          .success;
        unknownProcess =
          (builtins.tryEval (builtins.deepSeq (matrix.fixtureProvisioning { } { process = "worker"; }) true))
          .success;
      in
      {
        postgresServices = postgres.services;
        noneServices = none.services;
        procProcesses = proc.processes;
        inherit unknownFixture unknownProcess;
      };
    expected = {
      postgresServices.postgres.enable = true;
      noneServices = { };
      procProcesses = { };
      unknownFixture = false;
      unknownProcess = false;
    };
  };

  testLanguagePlanUnknownFixtureThrows = {
    expr =
      (builtins.tryEval (
        builtins.deepSeq (versions.languageMatrixPlan {
          pythonOn = true;
          python = versions.emptyPython // {
            min = "3.12";
          };
          fixtures = [ "mysql" ];
        }) true
      )).success;
    expected = false;
  };

  # Reserved cell keys cannot be overwritten by a dimension value.
  testMatrixReservedCellKeyThrows = {
    expr =
      (builtins.tryEval (
        builtins.deepSeq (matrix.expand {
          dimensions = {
            runner = [ "ubuntu-2604-x86_64" ];
            fixture = [
              {
                command = "rm -rf /";
              }
            ];
          };
        }) true
      )).success;
    expected = false;
  };

  # The zero-cell check is eager: reading any job of the plan fails.
  testMatrixPlanZeroCellCheckIsEager = {
    expr =
      (builtins.tryEval (
        let
          plan = matrix.plan {
            jobs = {
              good = {
                command = "true";
                dimensions.runner = [ "ubuntu-2604-x86_64" ];
              };
              bad = {
                command = "true";
                dimensions.runner = [ ];
              };
            };
          };
        in
        plan.jobs.good.cells
      )).success;
    expected = false;
  };

  # Fixture services are provisioned on the test command per cell: each cell
  # carries its own fixture's flags as `fixture_args`, so a mixed job cannot
  # apply one fixture's options to another.
  testLanguagePlanFixtureProvisionsService = {
    expr =
      let
        args = {
          pythonOn = true;
          python = versions.emptyPython // {
            min = "3.12";
          };
          fixtures = [
            "none"
            "postgres"
          ];
        };
        plan = versions.languageMatrixPlan args;
        cells = plan.jobs.python.cells;
        argsFor = f: (lib.findFirst (c: (c.fixture or null) == f) null cells).fixture_args or null;
        mixed = gha.render plan;
        single = gha.render (versions.languageMatrixPlan (args // { fixtures = [ "postgres" ]; }));
      in
      {
        mixedUsesCellArgs = contains "devenv\${{ matrix.fixture_args }}" mixed;
        noneArgs = argsFor "none";
        postgresArgs = argsFor "postgres";
        singlePostgres = contains ''fixture_args: " --option services.postgres.enable:bool true"'' single;
        noneHasNoService =
          !(contains "services.postgres" (
            gha.render (versions.languageMatrixPlan (args // { fixtures = [ "none" ]; }))
          ));
      };
    expected = {
      mixedUsesCellArgs = true;
      noneArgs = "";
      postgresArgs = " --option services.postgres.enable:bool true";
      singlePostgres = true;
      noneHasNoService = true;
    };
  };

  # Non-boolean service options are typed and scoped to their fixture: two
  # fixtures setting the same service option never duplicate or leak a value.
  testLanguagePlanFixtureNonBooleanOption = {
    expr =
      let
        fixtureProfiles = {
          none.services = { };
          pg15.services.postgres.version = "15";
          pg16.services = {
            postgres.enable = true;
            postgres.version = "16";
          };
        };
        plan = versions.languageMatrixPlan {
          pythonOn = true;
          python = versions.emptyPython // {
            min = "3.12";
          };
          fixtures = [
            "none"
            "pg15"
            "pg16"
          ];
          inherit fixtureProfiles;
        };
        cells = plan.jobs.python.cells;
        argsFor = f: (lib.findFirst (c: (c.fixture or null) == f) null cells).fixture_args or null;
      in
      {
        noneArgs = argsFor "none";
        pg15Args = argsFor "pg15";
        pg16Args = argsFor "pg16";
      };
    expected = {
      noneArgs = "";
      pg15Args = " --option services.postgres.version:string 15";
      pg16Args = " --option services.postgres.enable:bool true --option services.postgres.version:string 16";
    };
  };

  # A zero-cell job inside an otherwise healthy plan still fails (not omitted).
  testMatrixZeroCellJobAmongHealthyJobsThrows = {
    expr =
      (builtins.tryEval (
        builtins.deepSeq (matrix.plan {
          jobs = {
            good = {
              command = "true";
              dimensions.runner = [ "ubuntu-2604-x86_64" ];
            };
            bad = {
              command = "true";
              dimensions.runner = [ ];
            };
          };
        }) true
      )).success;
    expected = false;
  };
}
