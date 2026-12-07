# Snapshot of the stdlib export, split by stability tier. Additive: existing
# suites keep their imports.
{
  lib,
  ...
}:
let
  stdlib = import ../../../stdlib { inherit lib; };
  oldDebtmap = import ../../../modules/debtmap/lib.nix { inherit lib; };
  oldCatalog = import ../../../modules/non-nix/lib.nix { inherit lib; };

  sort = lib.sort (a: b: a < b);

  names =
    prefix: set:
    map (name: if prefix == "" then name else "${prefix}.${name}") (sort (builtins.attrNames set));

  apiPaths = sort (
    names "" stdlib
    ++ names "project" stdlib.project
    ++ names "debtmap" stdlib.debtmap
    ++ names "catalog" stdlib.catalog
    ++ names "categories" stdlib.categories
    ++ names "categoryPolicy" stdlib.categoryPolicy
    ++ names "categoryWarnings" stdlib.categoryWarnings
    ++ names "harness" stdlib.harness
    ++ names "linters" stdlib.linters
    ++ names "log" stdlib.log
    ++ names "report" stdlib.report
    ++ names "generate" stdlib.generate
    ++ names "tasks" stdlib.tasks
    ++ names "nixUnit" stdlib.nixUnit
    ++ names "mkTool" stdlib.mkTool
    ++ names "devenv" stdlib.devenv
    ++ names "ci" stdlib.ci
    ++ names "ci.matrix" stdlib.ci.matrix
    ++ names "ci.attachments" stdlib.ci.attachments
    ++ names "ci.backends" stdlib.ci.backends
    ++ names "ci.backends.github_actions" stdlib.ci.backends.github_actions
    ++ names "versions" (stdlib.versions { })
    ++ names "binary" stdlib.binary
    ++ names "devenvSupported" stdlib.devenvSupported
  );

  # A path with listed children is a namespace. Tiers apply to the rest.
  isNamespace = path: lib.any (other: lib.hasPrefix "${path}." other) apiPaths;
  leafPaths = lib.filter (path: !(isNamespace path)) apiPaths;

  # Kept through the major version. Changing one needs a major bump.
  stablePaths = [
    "apiVersion"
    "binary.fromGithubRelease"
    "binary.fromZipRelease"
    "devenv.load"
    "generate.ensureTrailingNewline"
    "generate.mkEnsureTrailingNewlineExec"
    "generate.mkSyncFileExec"
    "log.debug"
    "log.debug'"
    "log.info"
    "log.info'"
    "log.trace"
    "log.trace'"
    "log.warn"
    "log.warn'"
    "log.warnIf"
    "version"
  ];

  # Exported and snapshotted. May change in a minor version, with a line in
  # the migration notes. A path moves to stablePaths when its PRD promotes it.
  experimentalPaths = [
    "binary.githubStylePlatform"
    "catalog.binName"
    "catalog.catalog"
    "catalog.catalogFile"
    "catalog.dockerImages"
    "catalog.entryByName"
    "catalog.filterScope"
    "catalog.imageRef"
    "catalog.local"
    "catalog.localCatalogFile"
    "catalog.miseCli"
    "catalog.nixPackages"
    "catalog.resolve"
    "catalog.resolveOne"
    "catalog.resolvedByName"
    "catalog.shipped"
    "catalog.toMiseToml"
    "categories.cardinalities"
    "categories.cardinalityViolation"
    "categories.paths"
    "categories.resolve"
    "categories.supported"
    "categories.tree"
    "categoryPolicy.anyOfLanguageGroups"
    "categoryPolicy.bindPreset"
    "categoryPolicy.forCategoryNode"
    "categoryPolicy.forId"
    "categoryPolicy.forPresetPath"
    "categoryPolicy.forToolCategory"
    "categoryPolicy.inheritedWhen"
    "categoryPolicy.languageAvailable"
    "categoryPolicy.mkAnyLanguagePolicy"
    "categoryPolicy.mkLanguagePolicy"
    "categoryPolicy.mkServicePolicy"
    "categoryPolicy.optionsModule"
    "categoryPolicy.policies"
    "categoryPolicy.policyIds"
    "categoryPolicy.requiresOf"
    "categoryPolicy.serviceAvailable"
    "categoryPolicy.supported"
    "categoryPolicy.toolAssertions"
    "categoryWarnings.categoryHasPrefix"
    "categoryWarnings.categoryUsed"
    "categoryWarnings.checks"
    "categoryWarnings.mkWarning"
    "categoryWarnings.module"
    "categoryWarnings.optionsModule"
    "categoryWarnings.pathHasPrefix"
    "categoryWarnings.siblingsOf"
    "categoryWarnings.unusedPaths"
    "categoryWarnings.unusedWarnings"
    "ci.attachments.allAttachments"
    "ci.attachments.assertSlot"
    "ci.attachments.autoEnable"
    "ci.attachments.bySlot"
    "ci.attachments.emptyPlan"
    "ci.attachments.matchesLanguage"
    "ci.attachments.mergeLists"
    "ci.attachments.plan"
    "ci.attachments.report"
    "ci.attachments.resolve"
    "ci.attachments.select"
    "ci.attachments.slots"
    "ci.backends.github_actions.attachmentStepYaml"
    "ci.backends.github_actions.emptyWorkflow"
    "ci.backends.github_actions.ghaOs"
    "ci.backends.github_actions.jobYaml"
    "ci.backends.github_actions.jobsYaml"
    "ci.backends.github_actions.matrixRow"
    "ci.backends.github_actions.padJob"
    "ci.backends.github_actions.render"
    "ci.backends.github_actions.renderAttachments"
    "ci.backends.github_actions.rowAttrs"
    "ci.backends.github_actions.yamlScalar"
    "ci.matrix.aarch64RunnerProfiles"
    "ci.matrix.allRunnerProfiles"
    "ci.matrix.cartesian"
    "ci.matrix.currentLtsMatchAny"
    "ci.matrix.currentLtsRunnerIds"
    "ci.matrix.defaultExpansionProfiles"
    "ci.matrix.defaultFixtureProfiles"
    "ci.matrix.defaultProcessProfiles"
    "ci.matrix.defaultRunnerProfiles"
    "ci.matrix.defaultStrategy"
    "ci.matrix.expand"
    "ci.matrix.filterCells"
    "ci.matrix.forProfile"
    "ci.matrix.matchesPartial"
    "ci.matrix.plan"
    "ci.matrix.preferredRunnerOrder"
    "ci.matrix.profileRunsOn"
    "ci.matrix.profilesForArches"
    "ci.matrix.report"
    "ci.matrix.requireProviderBag"
    "ci.matrix.runnerIds"
    "debtmap.defaultGodObject"
    "debtmap.godLimitsToml"
    "debtmap.godObjectKey"
    "debtmap.ignoreFor"
    "debtmap.ignorePatterns"
    "debtmap.ignoreShared"
    "debtmap.languagesFromPresets"
    "debtmap.official"
    "debtmap.sample"
    "debtmap.toToml"
    "devenvSupported.languages"
    "devenvSupported.services"
    "discover"
    "harness.cardinality"
    "harness.category"
    "harness.configPath"
    "harness.installKinds"
    "harness.knownTools"
    "harness.multiCardinality"
    "harness.options"
    "harness.payloads"
    "harness.presetPath"
    "harness.toolPath"
    "linters.alwaysOn"
    "linters.alwaysOnGitHooks"
    "linters.alwaysOnPrek"
    "linters.alwaysOnTreefmt"
    "linters.catalog"
    "linters.prek"
    "linters.treefmt"
    "log.usingNixLog"
    "mkTool.applyLocal"
    "mkTool.binaryLeaf"
    "mkTool.installKinds"
    "mkTool.meta"
    "mkTool.mkRef"
    "mkTool.nixLeaf"
    "mkTool.normalizePath"
    "mkTool.pathFromCategory"
    "mkTool.pathString"
    "mkTool.policyArgOf"
    "mkTool.refsFromPaths"
    "mkTool.refsFromSpecs"
    "mkTool.specs"
    "mkTool.tasks"
    "mkTool.upgradeKinds"
    "nixUnit.module"
    "nixUnit.taskId"
    "project.alwaysOnGitHookNames"
    "project.alwaysOnHookNames"
    "project.alwaysOnPrekHooks"
    "project.alwaysOnTreefmtLinters"
    "project.debtmapFiles"
    "project.debtmapLanguages"
    "project.javascriptOn"
    "project.langOn"
    "project.languageHooks"
    "project.lintersCatalog"
    "project.serenaAlwaysLanguageServers"
    "project.serenaLanguageServers"
    "project.typescriptBundlerMissing"
    "project.typescriptBundlers"
    "project.vscodeAlwaysRecommend"
    "project.vscodeLanguageIds"
    "project.vscodeRecommendations"
    "project.vscodeUnwanted"
    "report.enabledHookNames"
    "report.enabledTreefmtPrograms"
    "report.flattenPresetLeaves"
    "report.flattenToolLeaves"
    "report.formatGenerated"
    "report.formatReport"
    "report.inventory"
    "report.logInventory"
    "report.matrixInventory"
    "report.mkEnterShellGeneratedCheck"
    "report.mkEnterShellSnippet"
    "report.mkEvalWarning"
    "report.toolsNaviHint"
    "tasks.compose"
    "tasks.export"
    "tasks.hostHasTasks"
    "tasks.lower"
    "tasks.mergeEdges"
    "tasks.mkTaskRef"
    "tasks.normalizeExport"
    "tasks.normalizeTaskId"
    "tasks.qualify"
    "tasks.refsFromSpecs"
    "tasks.resolve"
    "tasks.select"
    "tasks.specByName"
    "tasks.taskId"
    "tasks.workflows"
    "toolchainCatalog"
    "versions.boundProblems"
    "versions.catalogActive"
    "versions.cellToReportRow"
    "versions.crossOs"
    "versions.cycleLabel"
    "versions.defaultRunnerIds"
    "versions.emptyGo"
    "versions.emptyJavascript"
    "versions.emptyPolicy"
    "versions.emptyPython"
    "versions.emptyRust"
    "versions.enumerateRange"
    "versions.expandExplicit"
    "versions.findRelease"
    "versions.formatVersion"
    "versions.goRows"
    "versions.hasPatch"
    "versions.inRange"
    "versions.javascriptRows"
    "versions.jobYaml"
    "versions.jsRuntimes"
    "versions.languageJobs"
    "versions.languageMatrixPlan"
    "versions.languageMatrixReport"
    "versions.matchesCycle"
    "versions.matrixRow"
    "versions.nodePackage"
    "versions.omitsPatch"
    "versions.padJob"
    "versions.parseVersion"
    "versions.problems"
    "versions.pythonImpls"
    "versions.pythonRows"
    "versions.rangeStepOk"
    "versions.releaseUnsupported"
    "versions.resolveFromCatalog"
    "versions.resolvedVersions"
    "versions.resolvedVersionsFor"
    "versions.rustChannels"
    "versions.rustEditionBoundProblem"
    "versions.rustEditionSince"
    "versions.rustEditionTooOld"
    "versions.rustEditions"
    "versions.rustRows"
    "versions.rustfmtEditionArgs"
    "versions.ubuntuLts"
    "versions.ubuntuRunners"
    "versions.withPolicyMin"
  ];

  cardinalityOf = path: (stdlib.categories.resolve path).cardinality;

  supported = stdlib.devenvSupported;

  expectedLangPaths = lib.concatMap (lang: [
    "lang.${lang}"
    "lang.${lang}.linters"
  ]) supported.languages;

  expectedServicePaths = map (svc: "services.${svc}") supported.services;

  # Non-lang/services category paths (stable scaffold outside devenv ids).
  expectedOtherPaths = [
    "ai-gateways"
    "cache"
    "containers"
    "data"
    "debuggers"
    "docs"
    "harness"
    "http"
    "ide"
    "infra"
    "infra.cloud"
    "infra.iac"
    "infra.kubernetes"
    "infra.kubernetes.cluster"
    "lang"
    "linters"
    "mcp"
    "mcp.code"
    "mcp.docs"
    "mcp.git"
    "mcp.web"
    "monitor"
    "profilers"
    "profilers.cpu"
    "profilers.memory"
    "release"
    "release.changelog"
    "scanners"
    "secrets"
    "services"
    "shell"
    "shell.history"
    "shell.nav"
    "shell.prompt"
    "tasks"
    "terminal"
    "terminal.mux"
    "tui"
    "vcs"
  ];

  expectedPaths = sort (expectedOtherPaths ++ expectedLangPaths ++ expectedServicePaths);

  expectedCardinality =
    builtins.listToAttrs (
      map
        (path: {
          name = path;
          value = "bundle";
        })
        (
          expectedLangPaths
          ++ expectedServicePaths
          ++ [
            "cache"
            "containers"
            "data"
            "docs"
            "http"
            "infra"
            "infra.cloud"
            "infra.kubernetes"
            "lang"
            "linters"
            "monitor"
            "profilers"
            "profilers.cpu"
            "profilers.memory"
            "release"
            "scanners"
            "secrets"
            "services"
            "shell"
            "shell.nav"
            "tasks"
            "tui"
            "vcs"
          ]
        )
    )
    // {
      "ai-gateways" = "zero-or-one";
      "debuggers" = "any-of";
      "harness" = "exactly-one";
      "ide" = "any-of";
      "infra.iac" = "exactly-one";
      "infra.kubernetes.cluster" = "zero-or-one";
      "mcp" = "any-of";
      "mcp.code" = "any-of";
      "mcp.docs" = "any-of";
      "mcp.git" = "any-of";
      "mcp.web" = "any-of";
      "release.changelog" = "zero-or-one";
      "shell.history" = "zero-or-one";
      "shell.prompt" = "zero-or-one";
      "terminal" = "exactly-one";
      "terminal.mux" = "zero-or-one";
    };
in
{
  # semantic-release rewrites stdlib/version.nix on main, so assert shape, not a value.
  testStdlibVersion = {
    expr = builtins.match "[0-9]+\\.[0-9]+\\.[0-9]+" stdlib.version != null;
    expected = true;
  };

  testStdlibApiVersion = {
    expr = stdlib.apiVersion;
    expected = builtins.head (builtins.match "([0-9]+)\\..*" stdlib.version);
  };

  testStdlibApiPaths = {
    expr = leafPaths;
    expected = sort (stablePaths ++ experimentalPaths);
  };

  testStdlibApiTiersAreDisjoint = {
    expr = lib.intersectLists stablePaths experimentalPaths;
    expected = [ ];
  };

  # Each tier list is itself sorted, so a diff shows one moved line.
  testStdlibApiTierListsAreSorted = {
    expr = {
      stable = stablePaths == sort stablePaths;
      experimental = experimentalPaths == sort experimentalPaths;
    };
    expected = {
      stable = true;
      experimental = true;
    };
  };

  testStdlibCategoryPaths = {
    expr = stdlib.categories.paths;
    expected = expectedPaths;
  };

  testStdlibDevenvSupportedScaffold = {
    expr = {
      nLangs = builtins.length supported.languages;
      nServices = builtins.length supported.services;
      python = (stdlib.categories.resolve "lang.python").categoryPolicy;
      zig = (stdlib.categories.resolve "lang.zig").categoryPolicy;
      postgres = (stdlib.categories.resolve "services.postgres").categoryPolicy;
      hasPythonLinters = lib.elem "lang.python.linters" stdlib.categories.paths;
      hasZigLinters = lib.elem "lang.zig.linters" stdlib.categories.paths;
    };
    expected = {
      nLangs = 58;
      nServices = 43;
      python = "python";
      zig = "zig";
      postgres = "services.postgres";
      hasPythonLinters = true;
      hasZigLinters = true;
    };
  };

  testStdlibCategoryCardinality = {
    expr = builtins.listToAttrs (
      map (path: {
        name = path;
        value = cardinalityOf path;
      }) stdlib.categories.paths
    );
    expected = expectedCardinality;
  };

  testStdlibProfilersAreSplit = {
    expr = {
      parent = (stdlib.categories.resolve "profilers").tools;
      children = builtins.attrNames (stdlib.categories.resolve "profilers").children;
      cpu = (stdlib.categories.resolve "profilers.cpu").tools;
      memory = (stdlib.categories.resolve "profilers.memory").tools;
    };
    expected = {
      parent = [ ];
      children = [
        "cpu"
        "memory"
      ];
      cpu = [
        "samply"
        "py-spy"
        "cargo-flamegraph"
        "pprof"
      ];
      memory = [
        "valgrind"
        "cargo-valgrind"
      ];
    };
  };

  testStdlibShellNodeRegistersNoTools = {
    expr = (stdlib.categories.resolve "shell").tools;
    expected = [ ];
  };

  testStdlibUnknownCategoryThrows = {
    expr = (builtins.tryEval (stdlib.categories.resolve "profilers.disk")).success;
    expected = false;
  };

  testStdlibExactlyOneViolation = {
    expr = stdlib.categories.cardinalityViolation (stdlib.categories.resolve "terminal") [ ];
    expected = "exactly-one node requires one enabled tool (got 0)";
  };

  testStdlibBundleAllowsEmpty = {
    expr = stdlib.categories.cardinalityViolation (stdlib.categories.resolve "profilers") [ ];
    expected = null;
  };

  testStdlibZeroOrOneViolation = {
    expr = stdlib.categories.cardinalityViolation (stdlib.categories.resolve "shell.prompt") [
      "starship"
      "other"
    ];
    expected = "zero-or-one node allows at most one enabled tool (got 2)";
  };

  testStdlibAiGatewaysShelved = {
    expr = {
      inherit (stdlib.categories.resolve "ai-gateways") tools shelved;
    };
    expected = {
      tools = [ ];
      shelved = [
        "9router"
        "litellm"
      ];
    };
  };

  testStdlibHarnessFoundations = {
    expr = {
      inherit (stdlib.harness) cardinality;
      multi = stdlib.harness.multiCardinality;
      tools = stdlib.harness.knownTools;
      install = stdlib.harness.installKinds;
      config = stdlib.harness.configPath "opencode" "config.json";
      tool = stdlib.harness.toolPath "opencode";
      preset = stdlib.harness.presetPath "opencode";
      secretDefault = (stdlib.harness.options "demo").secretEnv.default;
      payloads = stdlib.harness.payloads {
        name = "demo";
        secretEnv = [ "OPENAI_API_KEY" ];
      };
    };
    expected = {
      cardinality = "exactly-one";
      multi = "any-of";
      tools = [
        "opencode"
        "claude-code"
        "codex"
      ];
      install = [
        "nix"
        "catalog"
        "self"
      ];
      config = ".config/opencode/config.json";
      tool = "tools/harness/opencode.nix";
      preset = "presets/harness/opencode.nix";
      secretDefault = [ ];
      payloads.project = {
        name = "demo";
      };
    };
  };

  testStdlibHarnessRejectsSecretLiteral = {
    expr =
      (builtins.tryEval (
        stdlib.harness.payloads {
          name = "demo";
          secretEnv = [ "not-an-env" ];
        }
      )).success;
    expected = false;
  };

  # Empty preset/tool roots still inject always-on category-policy
  # (and later category-warnings) modules — not a fully empty list.
  testStdlibDevenvLoadEmptyRoots = {
    expr = (builtins.length (stdlib.devenv.load [ ])) >= 1;
    expected = true;
  };

  # The catalog is the shape `versions` reads: products with release cycles.
  testStdlibToolchainCatalogShape = {
    expr = {
      python = stdlib.toolchainCatalog ? python;
      releases = lib.all (product: product ? releases) (builtins.attrValues stdlib.toolchainCatalog);
      resolves = (stdlib.versions { catalog = stdlib.toolchainCatalog; }) ? languageMatrixPlan;
    };
    expected = {
      python = true;
      releases = true;
      resolves = true;
    };
  };

  testStdlibDiscoverSkipsUnderscore = {
    expr = map baseNameOf (stdlib.discover [ ../../fixtures/stdlib-discover ]);
    # fixtures/stdlib-discover/tests/not-a-tool.nix is skipped (tests/ dirs).
    expected = [ "leaf.nix" ];
  };

  testStdlibShimDebtmap = {
    expr = oldDebtmap.godObjectKey "typescript";
    expected = stdlib.debtmap.godObjectKey "typescript";
  };

  testStdlibShimCatalog = {
    expr = (oldCatalog.entryByName "debtmap").name;
    expected = (stdlib.catalog.entryByName "debtmap").name;
  };
}
