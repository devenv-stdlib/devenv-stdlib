# stdlib.ci.matrix IR + GHA backend.
{
  lib,
  ci,
  versions,
  contains,
  stdlib,
  ...
}:
let
  inherit (ci) matrix;
  gha = ci.backends.github_actions;
in
{
  testMatrixCartesian = {
    expr = matrix.expand {
      dimensions = {
        runner = [
          "ubuntu-2404-x86_64"
          "ubuntu-2604-x86_64"
        ];
        toolchain = [
          "3.12"
          "3.13"
        ];
      };
    };
    # attrNames sorted: runner then toolchain.
    expected = [
      {
        runner = "ubuntu-2404-x86_64";
        toolchain = "3.12";
        optional = false;
      }
      {
        runner = "ubuntu-2404-x86_64";
        toolchain = "3.13";
        optional = false;
      }
      {
        runner = "ubuntu-2604-x86_64";
        toolchain = "3.12";
        optional = false;
      }
      {
        runner = "ubuntu-2604-x86_64";
        toolchain = "3.13";
        optional = false;
      }
    ];
  };

  testMatrixExcludePartial = {
    expr = matrix.expand {
      dimensions = {
        runner = [
          "a"
          "b"
        ];
        impl = [
          "cpython"
          "pypy"
        ];
      };
      exclude = [
        {
          impl = "pypy";
          runner = "b";
        }
      ];
    };
    # attrNames are sorted: impl then runner → cpython×{a,b}, pypy×{a,b}; drop pypy+b.
    expected = [
      {
        impl = "cpython";
        runner = "a";
        optional = false;
      }
      {
        impl = "cpython";
        runner = "b";
        optional = false;
      }
      {
        impl = "pypy";
        runner = "a";
        optional = false;
      }
    ];
  };

  testMatrixExplicitAllow = {
    expr = matrix.expand {
      expansion = "explicit";
      allow = [
        {
          runner = "ubuntu-2404-x86_64";
          toolchain = "3.12";
        }
        {
          runner = "ubuntu-2604-x86_64";
          toolchain = "3.13";
        }
      ];
    };
    expected = [
      {
        runner = "ubuntu-2404-x86_64";
        toolchain = "3.12";
        optional = false;
      }
      {
        runner = "ubuntu-2604-x86_64";
        toolchain = "3.13";
        optional = false;
      }
    ];
  };

  testMatrixIncludeAppends = {
    expr = matrix.expand {
      dimensions = {
        runner = [ "ubuntu-2404-x86_64" ];
        toolchain = [ "3.12" ];
      };
      include = [
        {
          runner = "gpu-self-hosted";
          toolchain = "3.13";
          optional = true;
        }
      ];
    };
    expected = [
      {
        runner = "ubuntu-2404-x86_64";
        toolchain = "3.12";
        optional = false;
      }
      {
        runner = "gpu-self-hosted";
        toolchain = "3.13";
        optional = true;
      }
    ];
  };

  testMatrixSeedsCrossRunners = {
    expr = matrix.expand {
      seeds = [
        {
          implementation = "cpython";
          version = "3.12";
        }
      ];
      dimensions = {
        runner = [
          "ubuntu-2404-x86_64"
          "ubuntu-2604-x86_64"
        ];
      };
    };
    expected = [
      {
        implementation = "cpython";
        version = "3.12";
        runner = "ubuntu-2404-x86_64";
        optional = false;
      }
      {
        implementation = "cpython";
        version = "3.12";
        runner = "ubuntu-2604-x86_64";
        optional = false;
      }
    ];
  };

  testMatrixMissingProviderBagThrows = {
    expr = builtins.tryEval (
      matrix.requireProviderBag {
        strict = true;
        runnerProfiles = {
          bare = {
            os = "linux";
            providers = { };
          };
        };
        provider = "github_actions";
        profileId = "bare";
      }
    );
    expected = {
      success = false;
      value = false;
    };
  };

  testMatrixDefaultProfilesHaveGha = {
    expr =
      let
        p = matrix.defaultRunnerProfiles;
      in
      {
        prevGha = p.ubuntu-2404-x86_64.providers.github_actions.runs-on;
        currGha = p.ubuntu-2604-x86_64.providers.github_actions.runs-on;
        prevProviders = lib.attrNames p.ubuntu-2404-x86_64.providers;
        arch = p.ubuntu-2604-x86_64.arch;
      };
    expected = {
      prevGha = [ "ubuntu-24.04" ];
      currGha = [ "ubuntu-26.04" ];
      prevProviders = [ "github_actions" ];
      arch = "x86_64";
    };
  };

  testLanguagePlanRendersViaGha = {
    expr =
      let
        args = {
          pythonOn = true;
          python = versions.emptyPython // {
            min = "3.12";
          };
        };
        plan = versions.languageMatrixPlan args;
        yaml = gha.render plan;
      in
      {
        hasPython = contains "python:" yaml;
        hasOs = contains "ubuntu-24.04" yaml;
        cellCount = lib.length plan.jobs.python.cells;
      };
    expected = {
      hasPython = true;
      hasOs = true;
      cellCount = 2; # two LTS runners × one python version
    };
  };

  testGhaOptionalIsPerCell = {
    expr =
      let
        plan = matrix.plan {
          runnerProfiles = matrix.defaultRunnerProfiles;
          jobs.mixed = {
            command = "true";
            dimensions = {
              runner = [ "ubuntu-2404-x86_64" ];
            };
            seeds = [ { toolchain = "3.12"; } ];
            include = [
              {
                runner = "ubuntu-2604-x86_64";
                toolchain = "3.13";
                optional = true;
              }
            ];
          };
        };
        yaml = gha.render plan;
      in
      {
        # Required cells must not make the whole job continue-on-error: true.
        jobLevelTrue = contains "continue-on-error: true\n" yaml;
        perCell = contains "continue-on-error: \${{ matrix.optional }}" yaml;
        optionalTrueRow = contains "optional: true" yaml;
        optionalFalseRow = contains "optional: false" yaml;
        # Default language matrix stays free of optional keys.
        pythonClean =
          !(contains "optional:" (
            gha.render (
              versions.languageMatrixPlan {
                pythonOn = true;
                python = versions.emptyPython // {
                  min = "3.12";
                };
              }
            )
          ));
      };
    expected = {
      jobLevelTrue = false;
      perCell = true;
      optionalTrueRow = true;
      optionalFalseRow = true;
      pythonClean = true;
    };
  };

  testGhaPreservesMultiLabelRunsOn = {
    expr =
      let
        plan = matrix.plan {
          runnerProfiles.gpu = {
            os = "linux";
            arch = "x86_64";
            providers.github_actions.runs-on = [
              "self-hosted"
              "linux"
              "x64"
              "gpu"
            ];
          };
          jobs.gpu = {
            command = "true";
            dimensions.runner = [ "gpu" ];
            seeds = [ { version = "1"; } ];
          };
        };
        yaml = gha.render plan;
        pythonYaml = gha.render (
          versions.languageMatrixPlan {
            pythonOn = true;
            python = versions.emptyPython // {
              min = "3.12";
            };
          }
        );
      in
      {
        multiLabel = contains ''os: ["self-hosted", "linux", "x64", "gpu"]'' yaml;
        # Single-label default profiles stay scalars (actionlint-typed as string).
        singleLabelScalar = contains ''os: "ubuntu-24.04"'' pythonYaml;
        notOneElemList = !(contains ''os: ["ubuntu-24.04"]'' pythonYaml);
        notHeadOnly = !(contains ''os: "self-hosted"'' yaml);
      };
    expected = {
      multiLabel = true;
      singleLabelScalar = true;
      notOneElemList = true;
      notHeadOnly = true;
    };
  };

  testGhaMultiLabelRunnersHaveDistinctScalarNamesAndCaches = {
    expr =
      let
        multi = {
          os = "linux";
          arch = "x86_64";
          providers.github_actions.runs-on = [
            "self-hosted"
            "linux"
          ];
        };
        runnerProfiles = {
          gpu-a = multi;
          gpu-b = multi;
          inherit (matrix.defaultRunnerProfiles) ubuntu-2404-x86_64;
        };
        plan = matrix.plan {
          inherit runnerProfiles;
          jobs.custom = {
            command = "echo test";
            dimensions.runner = [
              "gpu-a"
              "gpu-b"
              "ubuntu-2404-x86_64"
            ];
          };
        };
        yaml = gha.render plan;
        empty = gha.emptyWorkflow (plan // { jobs = { }; });
        rows = map (c: gha.rowAttrs plan c { }) plan.jobs.custom.cells;
      in
      {
        names = map (r: r.runner_name) rows;
        os = map (r: r.os) rows;
        jobName = contains "name: custom (\${{ matrix.runner_name }})" yaml;
        runsOn = contains "runs-on: \${{ matrix.os }}" yaml;
        primary = contains "primary-key: nix-\${{ matrix.runner_name }}-\${{ github.job }}-" yaml;
        restore = contains "restore-prefixes-first-match: nix-\${{ matrix.runner_name }}-\${{ github.job }}-" yaml;
        renderedRows = lib.all (r: contains (gha.padJob (gha.matrixRow r)) yaml) rows;
        emptyName = contains "name: No language matrix (\${{ matrix.runner_name }})" empty;
        emptyRows = lib.all (r: contains "runner_name: ${builtins.toJSON r.runner_name}" empty) rows;
        legacySingle = (gha.rowAttrs plan { os = "ubuntu-24.04"; } { }).runner_name;
        legacyMulti =
          (gha.rowAttrs plan {
            os = [
              "self-hosted"
              "arm64"
            ];
          } { }).runner_name;
      };
    expected = {
      names = [
        "gpu-a"
        "gpu-b"
        "ubuntu-24.04"
      ];
      os = [
        [
          "self-hosted"
          "linux"
        ]
        [
          "self-hosted"
          "linux"
        ]
        "ubuntu-24.04"
      ];
      jobName = true;
      runsOn = true;
      primary = true;
      restore = true;
      renderedRows = true;
      emptyName = true;
      emptyRows = true;
      legacySingle = "ubuntu-24.04";
      legacyMulti = "self-hosted-arm64";
    };
  };

  # CodeRabbit: scalars must use toJSON so embedded quotes stay YAML-safe.
  testGhaMatrixScalarsUseToJson = {
    expr =
      let
        plan = matrix.plan {
          runnerProfiles = matrix.defaultRunnerProfiles;
          jobs.quoted = {
            command = "true";
            dimensions.runner = [ "ubuntu-2404-x86_64" ];
            seeds = [ { version = ''3.12"beta''; } ];
          };
        };
        yaml = gha.render plan;
        row = gha.matrixRow {
          os = "ubuntu-24.04";
          version = ''3.12"beta'';
          optional = true;
        };
      in
      {
        # JSON/YAML escape: 3.12\"beta, not the broken "3.12"beta" form.
        escapedInRender = contains ''version: "3.12\"beta"'' yaml;
        brokenForm = contains ''version: "3.12"beta"'' yaml;
        rowEscaped = contains ''version: "3.12\"beta"'' row;
        boolUnquoted = contains "optional: true" row;
      };
    expected = {
      escapedInRender = true;
      brokenForm = false;
      rowEscaped = true;
      boolUnquoted = true;
    };
  };

  # CodeRabbit: multiline → block scalar; keep | prefix; always JSON-quote singles.
  testGhaMultilineCommandIsBlockScalar = {
    expr =
      let
        mk =
          command:
          gha.render (
            matrix.plan {
              runnerProfiles = matrix.defaultRunnerProfiles;
              jobs.cmd = {
                inherit command;
                dimensions.runner = [ "ubuntu-2404-x86_64" ];
                seeds = [ { version = "1"; } ];
              };
            }
          );
        multi = mk "echo one\necho two";
        already = mk "|\n              echo already";
        single = mk "true";
        colonSpace = mk "echo foo: bar";
        hashComment = mk "printf '%s\\n' 'hello # world'";
        # Match the Test step specifically (workflow also has other run: | steps).
        testStep = "name: Test\n        run: ";
      in
      {
        multiHasBlock = contains "${testStep}|\n                echo one\n                echo two" multi;
        multiNotInline = !(contains "${testStep}echo one\necho two" multi);
        alreadyKeepsPrefix = contains "${testStep}|\n                echo already" already;
        singleQuoted = contains ''${testStep}"true"'' single;
        singleNotPlain = !(contains "${testStep}true\n" single);
        colonSpaceQuoted = contains ''${testStep}"echo foo: bar"'' colonSpace;
        colonSpaceNotPlain = !(contains "${testStep}echo foo: bar" colonSpace);
        hashQuoted = contains ''${testStep}"printf '%s\\n' 'hello # world'"'' hashComment;
        hashNotPlain = !(contains "${testStep}printf '%s\\n' 'hello # world'" hashComment);
      };
    expected = {
      multiHasBlock = true;
      multiNotInline = true;
      alreadyKeepsPrefix = true;
      singleQuoted = true;
      singleNotPlain = true;
      colonSpaceQuoted = true;
      colonSpaceNotPlain = true;
      hashQuoted = true;
      hashNotPlain = true;
    };
  };

  # CodeRabbit (outside diff): emptyWorkflow must not flatten multi-label runs-on.
  testGhaEmptyWorkflowKeepsMultiLabelProfiles = {
    expr =
      let
        multiPlan = matrix.plan {
          runnerProfiles = {
            gpu = {
              os = "linux";
              arch = "x86_64";
              providers.github_actions.runs-on = [
                "self-hosted"
                "linux"
                "gpu"
              ];
            };
            inherit (matrix.defaultRunnerProfiles) ubuntu-2404-x86_64;
          };
          jobs = { };
        };
        yaml = gha.emptyWorkflow multiPlan;
        defaultEmpty = gha.render (versions.languageMatrixPlan { });
      in
      {
        # Full label list is one matrix.os value (include form).
        includeForm = contains "include:" yaml;
        fullList = contains ''os: ["self-hosted", "linux", "gpu"]'' yaml;
        # Must not flatten into separate single-label os entries.
        flatSelfHosted = contains ''os: "self-hosted"'' yaml;
        flatGpuOnly = contains "os: [self-hosted, linux, gpu]" yaml;
        # Default empty matrix stays the compact preferred LTS form.
        defaultCompact = contains ''os: ["ubuntu-24.04", "ubuntu-26.04"]'' defaultEmpty;
      };
    expected = {
      includeForm = true;
      fullList = true;
      flatSelfHosted = false;
      flatGpuOnly = false;
      defaultCompact = true;
    };
  };

  testMatrixMaxCellsThrows = {
    expr = builtins.tryEval (
      matrix.expand {
        dimensions = {
          a = [
            "1"
            "2"
          ];
          b = [
            "x"
            "y"
          ];
        };
        strategy.maxCells = 3;
      }
    );
    expected = {
      success = false;
      value = false;
    };
  };

  # M3: arch-filtered profiles + fixture/process dimensions (opt-in).
  testMatrixProfilesForArches = {
    expr =
      let
        x86 = matrix.profilesForArches matrix.allRunnerProfiles [ "x86_64" ];
        arm = matrix.profilesForArches matrix.allRunnerProfiles [ "aarch64" ];
        both = matrix.profilesForArches matrix.allRunnerProfiles [
          "x86_64"
          "aarch64"
        ];
      in
      {
        x86Ids = matrix.runnerIds x86;
        armIds = matrix.runnerIds arm;
        bothCount = lib.length (lib.attrNames both);
        armRunsOn = arm.ubuntu-2404-aarch64.providers.github_actions.runs-on;
      };
    expected = {
      x86Ids = [
        "ubuntu-2404-x86_64"
        "ubuntu-2604-x86_64"
      ];
      armIds = [
        "ubuntu-2404-aarch64"
        "ubuntu-2604-aarch64"
      ];
      bothCount = 4;
      armRunsOn = [ "ubuntu-24.04-arm" ];
    };
  };

  testMatrixFixtureProcessCartesian = {
    expr = matrix.expand {
      dimensions = {
        runner = [ "ubuntu-2604-x86_64" ];
        fixture = [
          "none"
          "postgres"
        ];
        process = [ "default" ];
      };
      seeds = [ { version = "3.12"; } ];
    };
    expected = [
      {
        version = "3.12";
        fixture = "none";
        process = "default";
        runner = "ubuntu-2604-x86_64";
        optional = false;
      }
      {
        version = "3.12";
        fixture = "postgres";
        process = "default";
        runner = "ubuntu-2604-x86_64";
        optional = false;
      }
    ];
  };

  testLanguagePlanFixtureArchOptIn = {
    expr =
      let
        baseArgs = {
          pythonOn = true;
          python = versions.emptyPython // {
            min = "3.12";
          };
        };
        defaultPlan = versions.languageMatrixPlan baseArgs;
        richPlan = versions.languageMatrixPlan (
          baseArgs
          // {
            fixtures = [
              "none"
              "postgres"
            ];
            processes = [ "default" ];
            arches = [
              "x86_64"
              "aarch64"
            ];
          }
        );
        yaml = gha.render richPlan;
        rep = matrix.report richPlan;
      in
      {
        defaultCells = lib.length defaultPlan.jobs.python.cells;
        # 1 python × 4 runners × 2 fixtures × 1 process
        richCells = lib.length richPlan.jobs.python.cells;
        hasFixture = contains "fixture: \"postgres\"" yaml;
        hasArmOs = contains "ubuntu-24.04-arm" yaml;
        reportArches = rep.arches;
        reportFixtures = rep.fixtures;
      };
    expected = {
      defaultCells = 2;
      richCells = 8;
      hasFixture = true;
      hasArmOs = true;
      reportArches = [
        "aarch64"
        "x86_64"
      ];
      reportFixtures = [
        "none"
        "postgres"
      ];
    };
  };

  testDefaultFixtureProcessCatalogs = {
    expr = {
      fixtures = lib.attrNames matrix.defaultFixtureProfiles;
      processes = lib.attrNames matrix.defaultProcessProfiles;
      postgresSvc = matrix.defaultFixtureProfiles.postgres.services.postgres.enable;
    };
    expected = {
      fixtures = [
        "none"
        "postgres"
      ];
      processes = [ "default" ];
      postgresSvc = true;
    };
  };

  # Empty arches filter must not green-pass via no-language workflow.
  testLanguagePlanEmptyRunnersThrows = {
    expr = builtins.tryEval (
      versions.languageMatrixPlan {
        pythonOn = true;
        python = versions.emptyPython // {
          min = "3.12";
        };
        arches = [ "arm64" ]; # typo — catalog uses aarch64
      }
    );
    expected = {
      success = false;
      value = false;
    };
  };

  # M5: schedule / PR expansion profiles (slim PR vs full schedule).
  testExpansionProfilePrSlimesRunners = {
    expr =
      let
        full = matrix.plan {
          runnerProfiles = matrix.defaultRunnerProfiles;
          jobs.python = {
            command = "true";
            dimensions.runner = [
              "ubuntu-2404-x86_64"
              "ubuntu-2604-x86_64"
            ];
            seeds = [
              { version = "3.12"; }
              { version = "3.13"; }
            ];
          };
        };
        pr = matrix.forProfile full "pr";
        schedule = matrix.forProfile full "schedule";
      in
      {
        fullCount = lib.length full.jobs.python.cells;
        prCount = lib.length pr.jobs.python.cells;
        prRunners = lib.unique (map (c: c.runner) pr.jobs.python.cells);
        scheduleCount = lib.length schedule.jobs.python.cells;
        active = pr.activeProfile;
      };
    expected = {
      fullCount = 4;
      prCount = 2;
      prRunners = [ "ubuntu-2604-x86_64" ];
      scheduleCount = 4;
      active = "pr";
    };
  };

  testLanguagePlanExpansionProfile = {
    expr =
      let
        args = {
          pythonOn = true;
          python = versions.emptyPython // {
            min = "3.12";
          };
        };
        full = versions.languageMatrixPlan args;
        pr = versions.languageMatrixPlan (args // { expansionProfile = "pr"; });
      in
      {
        fullCells = lib.length full.jobs.python.cells;
        prCells = lib.length pr.jobs.python.cells;
        inherit ((lib.head pr.jobs.python.cells)) runner;
      };
    expected = {
      fullCells = 2;
      prCells = 1;
      runner = "ubuntu-2604-x86_64";
    };
  };

  testExpansionProfileJobOverlay = {
    expr =
      let
        full = matrix.plan {
          runnerProfiles = matrix.defaultRunnerProfiles;
          jobs.python = {
            command = "true";
            dimensions.runner = [
              "ubuntu-2404-x86_64"
              "ubuntu-2604-x86_64"
            ];
            seeds = [ { version = "3.12"; } ];
            expansionProfiles.pr = {
              match = {
                runner = "ubuntu-2404-x86_64";
              };
            };
          };
        };
        pr = matrix.forProfile full "pr";
      in
      {
        # Job overlay replaces default pr matchAny with match on prev.
        inherit ((lib.head pr.jobs.python.cells)) runner;
        count = lib.length pr.jobs.python.cells;
      };
    expected = {
      runner = "ubuntu-2404-x86_64";
      count = 1;
    };
  };

  testExpansionProfileJobOverlayMatchAny = {
    expr =
      let
        full = matrix.plan {
          runnerProfiles = matrix.defaultRunnerProfiles;
          jobs.python = {
            command = "true";
            dimensions.runner = [
              "ubuntu-2404-x86_64"
              "ubuntu-2604-x86_64"
            ];
            seeds = [ { version = "3.12"; } ];
            expansionProfiles.pr.matchAny = [ { runner = "ubuntu-2404-x86_64"; } ];
          };
        };
      in
      map (cell: cell.runner) (matrix.forProfile full "pr").jobs.python.cells;
    expected = [ "ubuntu-2404-x86_64" ];
  };

  testExpansionProfileEmptyMatchAnyKeepsCurrentLts = {
    expr =
      let
        full = matrix.plan {
          runnerProfiles = matrix.defaultRunnerProfiles;
          jobs.python = {
            command = "true";
            dimensions.runner = [
              "ubuntu-2404-x86_64"
              "ubuntu-2604-x86_64"
            ];
            seeds = [ { version = "3.12"; } ];
            expansionProfiles.pr.matchAny = [ ];
          };
        };
      in
      map (cell: cell.runner) (matrix.forProfile full "pr").jobs.python.cells;
    expected = [ "ubuntu-2604-x86_64" ];
  };

  # Unmatched pr overlay must throw (not return a zero-cell plan / green empty workflow).
  testExpansionProfileUnmatchedOverlayThrows = {
    expr = builtins.tryEval (
      matrix.forProfile (matrix.plan {
        runnerProfiles = matrix.defaultRunnerProfiles;
        jobs.python = {
          command = "true";
          dimensions.runner = [
            "ubuntu-2404-x86_64"
            "ubuntu-2604-x86_64"
          ];
          seeds = [ { version = "3.12"; } ];
          expansionProfiles.pr = {
            match = {
              runner = "does-not-exist";
            };
          };
        };
      }) "pr"
    );
    expected = {
      success = false;
      value = false;
    };
  };

  # Named profile with match (no selectCurrentLts) must still throw when empty.
  testExpansionProfileNamedMatchEmptyThrows = {
    expr = builtins.tryEval (
      matrix.forProfile (matrix.plan {
        runnerProfiles = matrix.defaultRunnerProfiles;
        expansionProfiles.pr = {
          match = {
            runner = "does-not-exist";
          };
        };
        jobs.python = {
          command = "true";
          dimensions.runner = [
            "ubuntu-2404-x86_64"
            "ubuntu-2604-x86_64"
          ];
          seeds = [ { version = "3.12"; } ];
        };
      }) "pr"
    );
    expected = {
      success = false;
      value = false;
    };
  };

  # Job overlay can set selectCurrentLts; resolve after merge (not ignore the key).
  testExpansionProfileOverlaySelectCurrentLts = {
    expr =
      let
        full = matrix.plan {
          runnerProfiles = matrix.defaultRunnerProfiles;
          expansionProfiles.schedule = { };
          jobs.python = {
            command = "true";
            dimensions.runner = [
              "ubuntu-2404-x86_64"
              "ubuntu-2604-x86_64"
            ];
            seeds = [ { version = "3.12"; } ];
            expansionProfiles.schedule = {
              selectCurrentLts = true;
            };
          };
        };
        narrowed = matrix.forProfile full "schedule";
      in
      {
        fullCount = lib.length full.jobs.python.cells;
        count = lib.length narrowed.jobs.python.cells;
        inherit ((lib.head narrowed.jobs.python.cells)) runner;
      };
    expected = {
      fullCount = 2;
      count = 1;
      runner = "ubuntu-2604-x86_64";
    };
  };

  # Custom runner ids: pr selects by release metadata, not fixed ubuntu-2604-x86_64.
  testExpansionProfilePrUsesRunnerMetadata = {
    expr =
      let
        full = matrix.plan {
          runnerProfiles = {
            corp-prev = {
              os = "linux";
              distro = "ubuntu";
              release = "24.04";
              arch = "x86_64";
              providers.github_actions.runs-on = [ "ubuntu-24.04" ];
            };
            corp-curr = {
              os = "linux";
              distro = "ubuntu";
              release = "26.04";
              arch = "x86_64";
              providers.github_actions.runs-on = [ "ubuntu-26.04" ];
            };
          };
          jobs.python = {
            command = "true";
            dimensions.runner = [
              "corp-prev"
              "corp-curr"
            ];
            seeds = [ { version = "3.12"; } ];
          };
        };
        pr = matrix.forProfile full "pr";
      in
      {
        prCount = lib.length pr.jobs.python.cells;
        inherit ((lib.head pr.jobs.python.cells)) runner;
        resolved = matrix.currentLtsRunnerIds full.runnerProfiles;
      };
    expected = {
      prCount = 1;
      runner = "corp-curr";
      resolved = [ "corp-curr" ];
    };
  };

  testExpansionProfilePrEmptyWithoutLtsMetaThrows = {
    expr = builtins.tryEval (
      matrix.forProfile (matrix.plan {
        runnerProfiles = {
          bare = {
            os = "linux";
            arch = "x86_64";
            providers.github_actions.runs-on = [ "ubuntu-26.04" ];
          };
        };
        jobs.python = {
          command = "true";
          dimensions.runner = [ "bare" ];
          seeds = [ { version = "3.12"; } ];
        };
      }) "pr"
    );
    expected = {
      success = false;
      value = false;
    };
  };

  # CodeRabbit: reject when a profile empties one job while siblings keep cells
  # (render would omit the empty job and silently skip its command).
  testExpansionProfileRejectsEmptiedJobWhileSiblingKeepsCells = {
    expr = builtins.tryEval (
      matrix.forProfile (matrix.plan {
        jobs = {
          python = {
            command = "true";
            # Only previous LTS — pr (selectCurrentLts) empties this job.
            dimensions.runner = [ "ubuntu-2404-x86_64" ];
            seeds = [ { version = "3.12"; } ];
          };
          rust = {
            command = "true";
            dimensions.runner = [
              "ubuntu-2404-x86_64"
              "ubuntu-2604-x86_64"
            ];
            seeds = [ { version = "stable"; } ];
          };
        };
      }) "pr"
    );
    expected = {
      success = false;
      value = false;
    };
  };

  testLanguagePlanArchesFilterRunnerProfilesOverride = {
    expr =
      let
        plan = versions.languageMatrixPlan {
          pythonOn = true;
          python = versions.emptyPython // {
            min = "3.12";
          };
          arches = [ "aarch64" ];
          runnerProfiles = matrix.allRunnerProfiles;
        };
      in
      lib.unique (map (c: matrix.allRunnerProfiles.${c.runner}.arch) plan.jobs.python.cells);
    expected = [ "aarch64" ];
  };
  testMatrixReportUsesFilteredCells = {
    expr =
      let
        base = {
          pythonOn = true;
          python = versions.emptyPython // {
            min = "3.12";
          };
        };
        arm = base // {
          arches = [
            "x86_64"
            "aarch64"
          ];
          fixtures = [
            "none"
            "postgres"
          ];
          processes = [ "default" ];
          expansionProfile = "pr";
        };
        armOnly = matrix.report (
          versions.languageMatrixPlan (
            base
            // {
              arches = [ "aarch64" ];
            }
          )
        );
        filtered = versions.languageMatrixReport arm;
        inv = stdlib.report.matrixInventory filtered;
        text = stdlib.report.formatReport { matrix = inv; };
        custom = matrix.plan {
          runnerProfiles = ci.runners.profilesFor [
            "ubuntu-2404-x86_64"
            "runs-on-ubuntu-2404-aarch64"
          ];
          jobs.custom = {
            expansion = "explicit";
            allow = [
              { runner = "runs-on-ubuntu-2404-aarch64"; }
              { os = "ubuntu-26.04-arm"; }
            ];
          };
        };
        customReport = matrix.report custom;
        defaultInv = stdlib.report.matrixInventory (versions.languageMatrixReport base);
      in
      {
        armRunners = armOnly.runners;
        armArches = armOnly.arches;
        filteredRunners = filtered.runners;
        filteredArches = filtered.plan.arches;
        inventoryArches = inv.arches;
        fixtures = inv.fixtures;
        processes = inv.processes;
        cells = inv.languages.python.cells;
        formatted = contains "  fixtures: none, postgres" text && contains "  processes: default" text;
        customRunners = customReport.runners;
        customArches = customReport.arches;
        defaultHasFixtures = defaultInv ? fixtures || defaultInv ? processes;
      };
    expected = {
      armRunners = [
        "ubuntu-24.04-arm"
        "ubuntu-26.04-arm"
      ];
      armArches = [ "aarch64" ];
      filteredRunners = [
        "ubuntu-26.04"
        "ubuntu-26.04-arm"
      ];
      filteredArches = [
        "aarch64"
        "x86_64"
      ];
      inventoryArches = [
        "aarch64"
        "x86_64"
      ];
      fixtures = [
        "none"
        "postgres"
      ];
      processes = [ "default" ];
      cells = [
        "ubuntu-26.04/cpython/3.12/3.12/fixture=none/process=default"
        "ubuntu-26.04-arm/cpython/3.12/3.12/fixture=none/process=default"
        "ubuntu-26.04/cpython/3.12/3.12/fixture=postgres/process=default"
        "ubuntu-26.04-arm/cpython/3.12/3.12/fixture=postgres/process=default"
      ];
      formatted = true;
      customRunners = [
        "runs-on"
        "ubuntu-24.04-arm"
        "ubuntu-26.04-arm"
      ];
      customArches = [ "aarch64" ];
      defaultHasFixtures = false;
    };
  };

}
