# Snapshot of the stdlib export, split by stability tier. Additive: existing
# suites keep their imports.
{
  lib,
  ...
}:
let
  stdlib = import ../../../stdlib { inherit lib; };
  cardinalityViolation = import ../../../stdlib/private/cardinality-violation.nix;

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
    ++ names "categories.policy" stdlib.categories.policy
    ++ names "categories.warnings" stdlib.categories.warnings
    ++ names "gitignore" stdlib.gitignore
    ++ names "harness" stdlib.harness
    ++ names "linters" stdlib.linters
    ++ names "log" stdlib.log
    ++ names "report" stdlib.report
    ++ names "generate" stdlib.generate
    ++ names "tasks" stdlib.tasks
    ++ names "skills" stdlib.skills
    ++ names "skills.taskIds" stdlib.skills.taskIds
    ++ names "nixUnit" stdlib.nixUnit
    ++ names "mkTool" stdlib.mkTool
    ++ names "tool.version" stdlib.tool.version
    ++ names "devenv" stdlib.devenv
    ++ names "policy" stdlib.policy
    ++ names "ci" stdlib.ci
    ++ names "ci.runners" stdlib.ci.runners
    ++ names "ci.matrix" stdlib.ci.matrix
    ++ names "ci.attachments" stdlib.ci.attachments
    ++ names "ci.backends" stdlib.ci.backends
    ++ names "ci.backends.github_actions" stdlib.ci.backends.github_actions
    ++ names "versions" (stdlib.versions { })
    ++ names "binary" stdlib.binary
    ++ names "devenvSupported" stdlib.devenvSupported
    ++ names "assert" stdlib."assert"
    ++ names "assert.ci" stdlib."assert".ci
    ++ names "assert.messages" stdlib."assert".messages
    ++ names "assert.parse" stdlib."assert".parse
    ++ names "assert.augeas" stdlib."assert".augeas
    ++ names "assert.config" stdlib."assert".config
  );

  # A path with listed children is a namespace. Tiers apply to the rest.
  isNamespace = path: lib.any (other: lib.hasPrefix "${path}." other) apiPaths;
  leafPaths = lib.filter (path: !(isNamespace path)) apiPaths;

  under = path: name: path == name || lib.hasPrefix "${name}." path;

  # PRD 213, "Stability tiers": the names it puts in the stable tier.
  # `generate.*` is every helper the namespace exports.
  prdStable = sort (
    [
      "apiVersion"
      "binary.fromGithubRelease"
      "binary.fromZipRelease"
      "devenv.load"
      "version"
    ]
    ++ map (name: "log.${name}") [
      "debug"
      "debug'"
      "info"
      "info'"
      "trace"
      "trace'"
      "warn"
      "warn'"
      "warnIf"
    ]
    ++ map (name: "generate.${name}") (builtins.attrNames stdlib.generate)
  );

  # Stable today although PRD 213 does not name them. Kept so no consumer
  # breaks, and recorded as an OPEN question in specs/017-public-surface.
  keptOpen = sort (map (name: "policy.${name}") (builtins.attrNames stdlib.policy));

  # PRD 213, "Stability tiers": what it leaves experimental until a concept
  # PRD promotes it. Most are namespaces; `discover` is a leaf. The PRD names
  # `categoryPolicy` and `categoryWarnings`, which 2.0 moved under
  # `categories.policy` / `categories.warnings` (#215).
  prdExperimentalNamespaces = [
    "catalog"
    "categories"
    "categories.policy"
    "categories.warnings"
    "ci"
    "debtmap"
    "devenvSupported"
    "discover"
    "harness"
    "linters"
    "nixUnit"
    "project"
    "report"
    "tasks"
    "versions"
  ];

  # Names PRD 213 keeps off the attrset (decisions 7 and 8).
  privateNames = [
    "defaultRoots"
    "ideExt"
    "mkRef"
    "realize"
    "refsFromPaths"
    "nix-log"
    "mkTool.mkRef"
    "mkTool.refsFromPaths"
    "devenv.defaultRoots"
  ];

  # Kept through the major version. Changing one needs a major bump.
  # PRD 213 names the stable set; a path is experimental until a PRD
  # promotes it. `mkTool.*` waits for #216 and `policy.*` is kept stable
  # although the PRD is silent about it (see the spec's OPEN items).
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
    "policy.coveringLeaves"
    "policy.families"
    "policy.graceActive"
    "policy.module"
    "policy.openMessage"
    "policy.policyOf"
    "policy.resolve"
    "policy.statusOf"
    "policy.suggestProviders"
    "policy.todayOf"
    "version"
  ];

  # Exported and snapshotted. May change in a minor version, with a line in
  # the migration notes. A path moves to stablePaths when its PRD promotes it.
  experimentalPaths = [
    "assert.augeas.commands"
    "assert.augeas.lensIncludeDirs"
    "assert.augeas.lensIsStock"
    "assert.augeas.normalizeLenses"
    "assert.augeas.parseTree"
    "assert.augeas.quote"
    "assert.augeas.script"
    "assert.augeas.transform"
    "assert.ci.checkPlan"
    "assert.ci.checkRunner"
    "assert.ci.checkSteps"
    "assert.ci.planProblems"
    "assert.ci.planSteps"
    "assert.ci.runnerProblems"
    "assert.ci.stepProblems"
    "assert.config.check"
    "assert.config.checkAll"
    "assert.config.keyAt"
    "assert.config.knownFormats"
    "assert.configFile"
    "assert.messages.MSG-CATALOG-DUP"
    "assert.messages.MSG-CFG-AUGEAS-ROOT"
    "assert.messages.MSG-CFG-EXPECT"
    "assert.messages.MSG-CFG-FORMAT"
    "assert.messages.MSG-CFG-LENS"
    "assert.messages.MSG-CFG-MISSING"
    "assert.messages.MSG-CFG-PARSE"
    "assert.messages.MSG-CFG-PRED"
    "assert.messages.MSG-CI-MATRIX-EMPTY"
    "assert.messages.MSG-CI-OS"
    "assert.messages.MSG-CI-SIZE"
    "assert.messages.MSG-CI-STEP-EMPTY"
    "assert.messages.MSG-CI-STEP-INERT"
    "assert.messages.MSG-DEP"
    "assert.messages.MSG-EXEC-ARGV"
    "assert.messages.MSG-EXEC-DISABLED"
    "assert.messages.MSG-EXEC-FAIL"
    "assert.messages.MSG-IMPORT-GUARD"
    "assert.messages.MSG-LOAD-DUP"
    "assert.messages.MSG-LOAD-INCLUDES"
    "assert.messages.MSG-LOAD-OBLIG"
    "assert.messages.MSG-LOAD-OVERLAY"
    "assert.messages.MSG-MINVER"
    "assert.messages.MSG-OBLIG-OPEN"
    "assert.messages.MSG-PKGS"
    "assert.messages.MSG-REQ"
    "assert.messages.MSG-SKILL-MISSING"
    "assert.messages.MSG-SKILL-PACK-MISSING"
    "assert.messages.MSG-SKILLS-LOCK"
    "assert.messages.MSG-SUPPORTED"
    "assert.messages.catalog"
    "assert.messages.docsUrlExec"
    "assert.parse.convert"
    "assert.parse.detect"
    "assert.parse.hcl"
    "assert.parse.json"
    "assert.parse.toml"
    "assert.parse.yaml"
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
    "catalog.nixPackages"
    "catalog.resolve"
    "catalog.resolveOne"
    "catalog.resolvedByName"
    "catalog.shipped"
    "categories.cardinalities"
    "categories.paths"
    "categories.policy.anyOfLanguageGroups"
    "categories.policy.bindPreset"
    "categories.policy.effectiveAvailable"
    "categories.policy.forCategoryNode"
    "categories.policy.forId"
    "categories.policy.forPresetPath"
    "categories.policy.forToolCategory"
    "categories.policy.inheritedWhen"
    "categories.policy.languageAvailable"
    "categories.policy.mkAnyLanguagePolicy"
    "categories.policy.mkLanguagePolicy"
    "categories.policy.mkOverlayPolicy"
    "categories.policy.mkPolicy"
    "categories.policy.mkServicePolicy"
    "categories.policy.optionsModule"
    "categories.policy.policies"
    "categories.policy.policyIds"
    "categories.policy.requiresOf"
    "categories.policy.serviceAvailable"
    "categories.policy.supported"
    "categories.policy.toolAssertions"
    "categories.resolve"
    "categories.supported"
    "categories.tree"
    "categories.warnings.categoryUsed"
    "categories.warnings.checks"
    "categories.warnings.mkWarning"
    "categories.warnings.module"
    "categories.warnings.optionsModule"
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
    "ci.matrix.fixtureProvisioning"
    "ci.matrix.forProfile"
    "ci.matrix.matchesPartial"
    "ci.matrix.plan"
    "ci.matrix.preferredRunnerOrder"
    "ci.matrix.profileRunsOn"
    "ci.matrix.profilesForArches"
    "ci.matrix.report"
    "ci.matrix.requireProviderBag"
    "ci.matrix.runnerIds"
    "ci.runners.entries"
    "ci.runners.get"
    "ci.runners.ids"
    "ci.runners.problems"
    "ci.runners.problemsFor"
    "ci.runners.profile"
    "ci.runners.profilesFor"
    "ci.runners.select"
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
    "gitignore.beginMarker"
    "gitignore.catalog"
    "gitignore.defaults"
    "gitignore.endMarker"
    "gitignore.entries"
    "gitignore.module"
    "gitignore.optionsModule"
    "gitignore.renderBlock"
    "gitignore.templateLines"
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
    "mkTool.installKinds"
    "mkTool.meta"
    "mkTool.normalizePath"
    "mkTool.pathFromCategory"
    "mkTool.pathString"
    "mkTool.policyArgOf"
    "mkTool.refsFromSpecs"
    "mkTool.specs"
    "mkTool.specsWith"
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
    "skills.byName"
    "skills.checkLock"
    "skills.declarationFields"
    "skills.fromDeclaration"
    "skills.installScript"
    "skills.isEscaped"
    "skills.meta"
    "skills.missingPacks"
    "skills.missingSkills"
    "skills.namespacesOf"
    "skills.normalizePath"
    "skills.packPath"
    "skills.readLock"
    "skills.refsFromSpecs"
    "skills.reservedNames"
    "skills.sanitize"
    "skills.skillHashSnippet"
    "skills.sourceOf"
    "skills.sourcesOf"
    "skills.specs"
    "skills.taskIds.install"
    "skills.taskIds.update"
    "skills.updateScript"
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
    "tool.version.assertMin"
    "tool.version.disabledWarning"
    "tool.version.gate"
    "tool.version.parse"
    "tool.version.programOf"
    "tool.version.satisfies"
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
    "versions.rustCompilers"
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

  expectedLangPaths = lib.concatMap (
    lang:
    [
      "lang.${lang}"
      "lang.${lang}.linters"
    ]
    ++ lib.optional (lang == "rust") "lang.rust.linters.formatter"
  ) supported.languages;

  expectedServicePaths = map (svc: "services.${svc}") supported.services;

  # Non-lang/services category paths (stable scaffold outside devenv ids).
  expectedOtherPaths = [
    "ai-gateways"
    "cache"
    "containers"
    "data"
    "debuggers"
    "docs"
    "durability"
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
            "durability"
            "http"
            "infra"
            "infra.cloud"
            "infra.kubernetes"
            "lang"
            "linters"
            "mcp"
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
      "lang.rust.linters.formatter" = "zero-or-one";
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

  # I3: apiVersion is the major of version, as a string with no dot.
  testApiVersionIsTheMajorOfVersion = {
    expr = {
      type = builtins.typeOf stdlib.apiVersion;
      dot = lib.hasInfix "." stdlib.apiVersion;
      major = stdlib.apiVersion == builtins.head (builtins.split "\\." stdlib.version);
    };
    expected = {
      type = "string";
      dot = false;
      major = true;
    };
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

  # I4: the stable tier is the PRD's list plus the paths kept for
  # compatibility, and every path the PRD names is stable (the tool
  # constructor is the #216 exception: it is a namespace, not a leaf here).
  testStableTierIsNamedByThePrd = {
    expr = lib.subtractLists (prdStable ++ keptOpen) stablePaths;
    expected = [ ];
  };

  testPrdStableIsStable = {
    expr = lib.subtractLists stablePaths prdStable;
    expected = [ ];
  };

  # I4: every namespace the PRD calls experimental is represented.
  testPrdExperimentalNamespacesAreExported = {
    expr = map (name: lib.any (path: under path name) experimentalPaths) prdExperimentalNamespaces;
    expected = map (_: true) prdExperimentalNamespaces;
  };

  # Decisions 7 and 8: loader helpers and ideExt are not on the attrset.
  testPrivateTierIsNotExported = {
    expr = lib.filter (name: lib.any (path: under path name) apiPaths) privateNames;
    expected = [ ];
  };

  # Decision 7 applies by name: the tool constructor exports meta/specs but
  # not the loader's mkRef / refsFromPaths.
  testToolConstructorHidesLoaderHelpers = {
    expr = {
      mkRef = stdlib.mkTool ? mkRef;
      refsFromPaths = stdlib.mkTool ? refsFromPaths;
      refsFromSpecs = stdlib.mkTool ? refsFromSpecs;
      specs = stdlib.mkTool ? specs;
    };
    expected = {
      mkRef = false;
      refsFromPaths = false;
      refsFromSpecs = true;
      specs = true;
    };
  };

  # I7: nix-log is a private implementation detail of stdlib.log.
  testNixLogIsNotOnThePublishedSurface = {
    expr = {
      input = stdlib ? "nix-log";
      camel = stdlib ? nixLog;
      mkLog = stdlib.log ? mkLog;
    };
    expected = {
      input = false;
      camel = false;
      mkLog = false;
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

  testStdlibVcsRegistersVcsTools = {
    expr = (stdlib.categories.resolve "vcs").tools;
    expected = [
      "entire"
      "jj"
      "lane"
    ];
  };

  testStdlibUnknownCategoryThrows = {
    expr = (builtins.tryEval (stdlib.categories.resolve "profilers.disk")).success;
    expected = false;
  };

  # Flat categoryPolicy / categoryWarnings are gone; private helpers stay off lib.
  testStdlibCategoriesNestSurface = {
    expr = {
      hasPolicy = stdlib.categories ? policy;
      hasWarnings = stdlib.categories ? warnings;
      flatPolicy = stdlib ? categoryPolicy;
      flatWarnings = stdlib ? categoryWarnings;
      publicCardinality = stdlib.categories ? cardinalityViolation;
      publicUnusedPaths = stdlib.categories.warnings ? unusedPaths;
      publicUnusedWarnings = stdlib.categories.warnings ? unusedWarnings;
      publicWalkHelpers = lib.any (name: stdlib.categories.warnings ? ${name}) [
        "categoryHasPrefix"
        "pathHasPrefix"
        "siblingsOf"
      ];
      publicLoaderWiring =
        lib.any (name: stdlib.categories.warnings ? ${name}) [
          "usageTools"
          "moduleFor"
        ]
        || stdlib.categories.policy ? toolPolicies;
    };
    expected = {
      hasPolicy = true;
      hasWarnings = true;
      flatPolicy = false;
      flatWarnings = false;
      publicCardinality = false;
      publicUnusedPaths = false;
      publicUnusedWarnings = false;
      publicWalkHelpers = false;
      publicLoaderWiring = false;
    };
  };

  # exactly-one allows zero (vacuous) unless must-pick; more than one fails.
  # A node's multi cardinality relaxes the upper bound (harness: any-of).
  testStdlibExactlyOneViolation = {
    expr =
      let
        node = stdlib.categories.resolve "terminal";
        multi = {
          cardinality = "exactly-one";
          multiCardinality = "any-of";
        };
      in
      {
        vacuous = cardinalityViolation {
          inherit node;
          enabled = [ ];
        };
        mustPick = cardinalityViolation {
          inherit node;
          enabled = [ ];
          mustPick = true;
        };
        two = cardinalityViolation {
          inherit node;
          enabled = [
            "wezterm"
            "kitty"
          ];
        };
        multiTwo = cardinalityViolation {
          node = multi;
          enabled = [
            "wezterm"
            "kitty"
          ];
        };
        multiMustPick = cardinalityViolation {
          node = multi;
          enabled = [ ];
          mustPick = true;
        };
        # multiCardinality = null means absent, not "no cardinality".
        multiNull = cardinalityViolation {
          node = {
            cardinality = "exactly-one";
            multiCardinality = null;
          };
          enabled = [ ];
          mustPick = true;
        };
      };
    expected = {
      vacuous = null;
      mustPick = "exactly-one node requires one enabled tool (must-pick; got 0)";
      two = "exactly-one node allows at most one enabled tool (got 2: kitty, wezterm)";
      multiTwo = null;
      # multiCardinality only relaxes the upper bound; must-pick stays on the
      # declared exactly-one.
      multiMustPick = "exactly-one node requires one enabled tool (must-pick; got 0)";
      multiNull = "exactly-one node requires one enabled tool (must-pick; got 0)";
    };
  };

  testStdlibBundleAllowsEmpty = {
    expr = cardinalityViolation {
      node = stdlib.categories.resolve "profilers";
      enabled = [ ];
      mustPick = true;
    };
    expected = null;
  };

  testStdlibZeroOrOneViolation = {
    expr = {
      two = cardinalityViolation {
        node = stdlib.categories.resolve "shell.prompt";
        enabled = [
          "starship"
          "other"
        ];
      };
      mustPickZero = cardinalityViolation {
        node = stdlib.categories.resolve "shell.prompt";
        enabled = [ ];
        mustPick = true;
      };
    };
    expected = {
      two = "zero-or-one node allows at most one enabled tool (got 2: other, starship)";
      mustPickZero = null;
    };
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

  testStdlibHarnessInstallKindsAcceptedByTools = {
    expr = map (
      kind:
      let
        install =
          {
            nix = {
              kind = "nix";
              attr = "hello";
            };
            catalog = {
              kind = "catalog";
              name = "demo";
            };
          }
          .${kind};
      in
      (stdlib.mkTool.meta {
        name = "demo-harness";
        category = stdlib.harness.category;
        inherit install;
        upgrade = "self";
      }).install.kind
    ) stdlib.harness.installKinds;
    expected = stdlib.harness.installKinds;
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
}
