# Goldens for what a consumer types beyond the attrset: module option paths,
# task names and script names. Read through the published loader, which
# builds in the production catalog, the way modules/devenv.nix loads it.
#
# A change here is a change to the public surface. Removing or renaming an
# entry is a breaking change.
{ lib, ... }:
let
  stdlib = import ../../stdlib { inherit lib; };
  pkgs = throw "surface goldens must not force pkgs";

  sort = lib.sort (a: b: a < b);

  # The devenv options the loader's modules write to. They belong to devenv,
  # so the option golden leaves them out.
  host = import ../lib/devenv-host.nix { inherit lib stdlib; };
  hostRoots = builtins.attrNames host.options ++ [ "_module" ];

  evalWith =
    extra:
    lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        host
        extra
        (stdlib.devenv.load { })
      ];
    };

  # The same host with a skills directory loaded, for the skills surface.
  skillsEval = lib.evalModules {
    modules = [
      { _module.args.pkgs = pkgs; }
      host
      { skills.single.enable = true; }
      (stdlib.devenv.load { skills = [ ../fixtures/skill-shapes/single ]; })
    ];
  };

  # Nothing set beyond what the catalog does by default.
  base = evalWith { };

  # Every opt-in preset that registers tasks, turned on.
  optIn = evalWith {
    presets.ci.github_actions = {
      advisories.enable = true;
      aletheore.enable = true;
      anti-slop.enable = true;
      pr-metrics.enable = true;
    };
    presets.cache = {
      build-cleaner.enable = true;
      mr-boxington.enable = true;
    };
    presets.vcs.entire.enable = true;
    presets.vcs = {
      inspect.enable = true;
      sem.enable = true;
      weave.enable = true;
    };
    presets.durability.dura.enable = true;
    presets.scanners.opengrep.enable = true;
    stdlib.gitignore.enable = true;
  };

  # Public option paths: no host options, no internal options, and none of
  # the module system's own entries under submodules.
  optionPathsOf =
    evaluated:
    sort (
      map (option: option.name) (
        lib.filter (
          option:
          !(option.internal or false)
          && !(lib.hasInfix "._module." option.name)
          && !(lib.elem (lib.head (lib.splitString "." option.name)) hostRoots)
        ) (lib.optionAttrSetToDocList evaluated.options)
      )
    );

  optionPaths = optionPathsOf base;

  # Task names the catalog owns. `devenv:*` names are devenv's; a leaf may add
  # an edge to one, which does not make the name ours.
  taskNames =
    evaluated:
    lib.filter (name: !(lib.hasPrefix "devenv:" name)) (builtins.attrNames evaluated.config.tasks);

  skillsOptionPaths = lib.filter (path: lib.hasPrefix "skills." path) (optionPathsOf skillsEval);
  skillsTaskNames = lib.filter (name: lib.hasPrefix "skills:" name) (taskNames skillsEval);
in
{
  testSurfaceOptionPaths = {
    expr = optionPaths;
    expected = [
      "debtmap.constructors.maxCognitive"
      "debtmap.constructors.maxCyclomatic"
      "debtmap.constructors.maxLength"
      "debtmap.constructors.maxNesting"
      "debtmap.constructors.patterns"
      "debtmap.enable"
      "debtmap.entropy.enable"
      "debtmap.entropy.minTokens"
      "debtmap.entropy.patternThreshold"
      "debtmap.entropy.weight"
      "debtmap.extra"
      "debtmap.godObjectDetection.enable"
      "debtmap.godObjectDetection.go"
      "debtmap.godObjectDetection.go.maxFields"
      "debtmap.godObjectDetection.go.maxMethods"
      "debtmap.godObjectDetection.javascript"
      "debtmap.godObjectDetection.javascript.maxFields"
      "debtmap.godObjectDetection.javascript.maxMethods"
      "debtmap.godObjectDetection.python"
      "debtmap.godObjectDetection.python.maxFields"
      "debtmap.godObjectDetection.python.maxMethods"
      "debtmap.godObjectDetection.rust"
      "debtmap.godObjectDetection.rust.maxFields"
      "debtmap.godObjectDetection.rust.maxMethods"
      "debtmap.ignore.patterns"
      "debtmap.output.defaultFormat"
      "debtmap.scoring.complexity"
      "debtmap.scoring.coverage"
      "debtmap.scoring.dependency"
      "debtmap.thresholds.complexity"
      "debtmap.thresholds.duplication"
      "debtmap.thresholds.maxFileLength"
      "debtmap.thresholds.maxFunctionLength"
      "debtmap.thresholds.minimumCognitiveComplexity"
      "debtmap.thresholds.minimumCyclomaticComplexity"
      "debtmap.thresholds.minimumDebtScore"
      "debtmap.thresholds.minimumRiskScore"
      "debtmap.thresholds.validation.maxAverageComplexity"
      "debtmap.thresholds.validation.maxCodebaseRiskScore"
      "debtmap.thresholds.validation.maxDebtDensity"
      "debtmap.thresholds.validation.maxTotalDebtScore"
      "debtmap.thresholds.validation.minCoveragePercentage"
      "linters.actionlint.enable"
      "linters.actionlint.settings"
      "linters.check-added-large-files.enable"
      "linters.check-case-conflicts.enable"
      "linters.check-json.enable"
      "linters.check-merge-conflicts.enable"
      "linters.check-toml.enable"
      "linters.commitlint.enable"
      "linters.deadnix.enable"
      "linters.deadnix.settings"
      "linters.end-of-file-fixer.enable"
      "linters.gitleaks.enable"
      "linters.harper.enable"
      "linters.lychee.enable"
      "linters.nixf-diagnose.enable"
      "linters.nixf-diagnose.settings"
      "linters.nixfmt.enable"
      "linters.nixfmt.settings"
      "linters.proselint.enable"
      "linters.shellcheck.enable"
      "linters.shellcheck.settings"
      "linters.shfmt.enable"
      "linters.shfmt.settings"
      "linters.statix.enable"
      "linters.statix.settings"
      "linters.taplo-lint.enable"
      "linters.taplo.enable"
      "linters.taplo.settings"
      "linters.trim-trailing-whitespace.enable"
      "linters.typos.enable"
      "linters.typos.settings"
      "linters.vale.enable"
      "linters.yamlfmt.enable"
      "linters.yamlfmt.settings"
      "presets.cache.build-cleaner.enable"
      "presets.cache.build-cleaner.strict"
      "presets.cache.mr-boxington.enable"
      "presets.cache.mr-boxington.strict"
      "presets.ci.github_actions.advisories.enable"
      "presets.ci.github_actions.advisories.excludes"
      "presets.ci.github_actions.advisories.schedule"
      "presets.ci.github_actions.advisories.strict"
      "presets.ci.github_actions.aletheore.action"
      "presets.ci.github_actions.aletheore.actionComment"
      "presets.ci.github_actions.aletheore.enable"
      "presets.ci.github_actions.aletheore.extraWith"
      "presets.ci.github_actions.aletheore.failOnNewLayerViolations"
      "presets.ci.github_actions.aletheore.failOnNewSecrets"
      "presets.ci.github_actions.aletheore.failOnNewVulnerabilities"
      "presets.ci.github_actions.aletheore.full"
      "presets.ci.github_actions.aletheore.postPrComment"
      "presets.ci.github_actions.aletheore.strict"
      "presets.ci.github_actions.anti-slop.action"
      "presets.ci.github_actions.anti-slop.actionComment"
      "presets.ci.github_actions.anti-slop.closePr"
      "presets.ci.github_actions.anti-slop.enable"
      "presets.ci.github_actions.anti-slop.exemptAuthorAssociation"
      "presets.ci.github_actions.anti-slop.exemptDraftPrs"
      "presets.ci.github_actions.anti-slop.extraWith"
      "presets.ci.github_actions.anti-slop.maxFailures"
      "presets.ci.github_actions.anti-slop.requireCommitAuthorMatch"
      "presets.ci.github_actions.anti-slop.requireMaintainerCanModify"
      "presets.ci.github_actions.anti-slop.strict"
      "presets.ci.github_actions.language-matrix.enable"
      "presets.ci.github_actions.language-matrix.strict"
      "presets.ci.github_actions.pr-metrics.action"
      "presets.ci.github_actions.pr-metrics.actionComment"
      "presets.ci.github_actions.pr-metrics.baseSize"
      "presets.ci.github_actions.pr-metrics.checkoutAction"
      "presets.ci.github_actions.pr-metrics.checkoutComment"
      "presets.ci.github_actions.pr-metrics.codeFileExtensions"
      "presets.ci.github_actions.pr-metrics.continueOnError"
      "presets.ci.github_actions.pr-metrics.enable"
      "presets.ci.github_actions.pr-metrics.exemptDraftPrs"
      "presets.ci.github_actions.pr-metrics.extraWith"
      "presets.ci.github_actions.pr-metrics.fetchDepth"
      "presets.ci.github_actions.pr-metrics.fileMatchingPatterns"
      "presets.ci.github_actions.pr-metrics.growthRate"
      "presets.ci.github_actions.pr-metrics.rejectAboveMedium"
      "presets.ci.github_actions.pr-metrics.strict"
      "presets.ci.github_actions.pr-metrics.testFactor"
      "presets.ci.github_actions.pr-metrics.testMatchingPatterns"
      "presets.docs.lint.enable"
      "presets.docs.lint.strict"
      "presets.durability.dura.enable"
      "presets.durability.dura.strict"
      "presets.go.debtmap.enable"
      "presets.go.debtmap.strict"
      "presets.go.lint.gofmt.enable"
      "presets.go.lint.gofmt.strict"
      "presets.go.lint.golangci-lint.enable"
      "presets.go.lint.golangci-lint.strict"
      "presets.go.supported.enable"
      "presets.go.supported.strict"
      "presets.javascript.debtmap.enable"
      "presets.javascript.debtmap.strict"
      "presets.javascript.lint.biome.enable"
      "presets.javascript.lint.biome.strict"
      "presets.javascript.lint.prettier.enable"
      "presets.javascript.lint.prettier.strict"
      "presets.javascript.supported.enable"
      "presets.javascript.supported.strict"
      "presets.python.debtmap.enable"
      "presets.python.debtmap.strict"
      "presets.python.hooks.check-python.enable"
      "presets.python.hooks.check-python.strict"
      "presets.python.hooks.debug-statements.enable"
      "presets.python.hooks.debug-statements.strict"
      "presets.python.hooks.sort-requirements-txt.enable"
      "presets.python.hooks.sort-requirements-txt.strict"
      "presets.python.lint.ruff.enable"
      "presets.python.lint.ruff.strict"
      "presets.python.supported.enable"
      "presets.python.supported.strict"
      "presets.python.type.pyright.enable"
      "presets.python.type.pyright.strict"
      "presets.python.type.ty.enable"
      "presets.python.type.ty.strict"
      "presets.rust.cargo-binstall.enable"
      "presets.rust.cargo-binstall.strict"
      "presets.rust.cargo-expand.enable"
      "presets.rust.cargo-expand.strict"
      "presets.rust.cargo-insta.enable"
      "presets.rust.cargo-insta.strict"
      "presets.rust.cargo-make.enable"
      "presets.rust.cargo-make.strict"
      "presets.rust.cargo-nextest.enable"
      "presets.rust.cargo-nextest.strict"
      "presets.rust.debtmap.enable"
      "presets.rust.debtmap.strict"
      "presets.rust.forge.enable"
      "presets.rust.forge.strict"
      "presets.rust.lint.clippy.enable"
      "presets.rust.lint.clippy.strict"
      "presets.rust.lint.rustfmt.enable"
      "presets.rust.lint.rustfmt.strict"
      "presets.rust.mold.enable"
      "presets.rust.mold.strict"
      "presets.rust.supported.enable"
      "presets.rust.supported.strict"
      "presets.scanners.opengrep.enable"
      "presets.scanners.opengrep.strict"
      "presets.strict"
      "presets.typescript.bundler.enable"
      "presets.typescript.bundler.strict"
      "presets.typescript.ci-matrix.enable"
      "presets.typescript.ci-matrix.strict"
      "presets.typescript.debtmap.enable"
      "presets.typescript.debtmap.strict"
      "presets.typescript.type.tsc.enable"
      "presets.typescript.type.tsc.strict"
      "presets.vcs.entire.enable"
      "presets.vcs.entire.strict"
      "presets.vcs.inspect.enable"
      "presets.vcs.inspect.strict"
      "presets.vcs.jj-weave.enable"
      "presets.vcs.jj-weave.strict"
      "presets.vcs.jj.enable"
      "presets.vcs.jj.strict"
      "presets.vcs.lane.enable"
      "presets.vcs.lane.strict"
      "presets.vcs.sem.enable"
      "presets.vcs.sem.strict"
      "presets.vcs.weave.enable"
      "presets.vcs.weave.strict"
      "python.extensionToolchain"
      "pythonTypeChecker"
      "stdlib.\"assert\".config"
      "stdlib.\"assert\".config.*.expect"
      "stdlib.\"assert\".config.*.format"
      "stdlib.\"assert\".config.*.lens"
      "stdlib.\"assert\".config.*.lenses"
      "stdlib.\"assert\".config.*.message"
      "stdlib.\"assert\".config.*.path"
      "stdlib.\"assert\".config.*.pred"
      "stdlib.\"assert\".exec.commands"
      "stdlib.\"assert\".exec.enable"
      "stdlib.categories.categoryRegistry.autofill"
      "stdlib.categories.categoryRegistry.nodes"
      "stdlib.categories.categoryRegistry.requireCensus"
      "stdlib.categories.mustPick.fixtures"
      "stdlib.categories.mustPick.languages"
      "stdlib.categories.policies"
      "stdlib.categories.policies.<name>.available"
      "stdlib.categories.policies.<name>.mode"
      "stdlib.categories.policies.<name>.unrelatedParticipation.warn"
      "stdlib.categories.warnings.enable"
      "stdlib.categories.warnings.strict"
      "stdlib.categories.warnings.toolIndex"
      "stdlib.categories.warnings.toolIndex.*.category"
      "stdlib.categories.warnings.toolIndex.*.enable"
      "stdlib.categories.warnings.toolIndex.*.name"
      "stdlib.categories.warnings.unrelatedParticipation.enable"
      "stdlib.generated"
      "stdlib.generated.*.mode"
      "stdlib.generated.*.path"
      "stdlib.generated.*.script"
      "stdlib.generated.*.source"
      "stdlib.generated.*.task"
      "stdlib.gitignore.enable"
      "stdlib.gitignore.extra"
      "stdlib.gitignore.languages"
      "stdlib.gitignore.path"
      "stdlib.gitignore.services"
      "stdlib.lang"
      "stdlib.lang.<name>.ciMatrix"
      "stdlib.lang.<name>.debtmap"
      "stdlib.nixUnit.enable"
      "stdlib.nixUnit.includeMain"
      "stdlib.nixUnit.nixPathRootName"
      "stdlib.policy"
      "stdlib.policy.actions"
      "stdlib.policy.actions.lint"
      "stdlib.policy.actions.lint.graceUntil"
      "stdlib.policy.actions.lint.providedBy"
      "stdlib.policy.actions.lint.waiver"
      "stdlib.policy.actions.mode"
      "stdlib.policy.actions.strict"
      "stdlib.policy.ci"
      "stdlib.policy.ci.mode"
      "stdlib.policy.ci.pipeline"
      "stdlib.policy.ci.pipeline.graceUntil"
      "stdlib.policy.ci.pipeline.providedBy"
      "stdlib.policy.ci.pipeline.waiver"
      "stdlib.policy.ci.strict"
      "stdlib.policy.ci.tests"
      "stdlib.policy.ci.tests.graceUntil"
      "stdlib.policy.ci.tests.providedBy"
      "stdlib.policy.ci.tests.waiver"
      "stdlib.policy.commit"
      "stdlib.policy.commit.message"
      "stdlib.policy.commit.message.graceUntil"
      "stdlib.policy.commit.message.providedBy"
      "stdlib.policy.commit.message.waiver"
      "stdlib.policy.commit.mode"
      "stdlib.policy.commit.strict"
      "stdlib.policy.data"
      "stdlib.policy.data.json"
      "stdlib.policy.data.json.graceUntil"
      "stdlib.policy.data.json.providedBy"
      "stdlib.policy.data.json.waiver"
      "stdlib.policy.data.mode"
      "stdlib.policy.data.strict"
      "stdlib.policy.data.toml"
      "stdlib.policy.data.toml.graceUntil"
      "stdlib.policy.data.toml.providedBy"
      "stdlib.policy.data.toml.waiver"
      "stdlib.policy.data.yaml"
      "stdlib.policy.data.yaml.graceUntil"
      "stdlib.policy.data.yaml.providedBy"
      "stdlib.policy.data.yaml.waiver"
      "stdlib.policy.docs"
      "stdlib.policy.docs.link-check"
      "stdlib.policy.docs.link-check.graceUntil"
      "stdlib.policy.docs.link-check.providedBy"
      "stdlib.policy.docs.link-check.waiver"
      "stdlib.policy.docs.mode"
      "stdlib.policy.docs.strict"
      "stdlib.policy.go"
      "stdlib.policy.go.format"
      "stdlib.policy.go.format.graceUntil"
      "stdlib.policy.go.format.providedBy"
      "stdlib.policy.go.format.waiver"
      "stdlib.policy.go.lint"
      "stdlib.policy.go.lint.graceUntil"
      "stdlib.policy.go.lint.providedBy"
      "stdlib.policy.go.lint.waiver"
      "stdlib.policy.go.mode"
      "stdlib.policy.go.strict"
      "stdlib.policy.graceUntil"
      "stdlib.policy.hygiene"
      "stdlib.policy.hygiene.case-conflicts"
      "stdlib.policy.hygiene.case-conflicts.graceUntil"
      "stdlib.policy.hygiene.case-conflicts.providedBy"
      "stdlib.policy.hygiene.case-conflicts.waiver"
      "stdlib.policy.hygiene.eof-newline"
      "stdlib.policy.hygiene.eof-newline.graceUntil"
      "stdlib.policy.hygiene.eof-newline.providedBy"
      "stdlib.policy.hygiene.eof-newline.waiver"
      "stdlib.policy.hygiene.large-files"
      "stdlib.policy.hygiene.large-files.graceUntil"
      "stdlib.policy.hygiene.large-files.providedBy"
      "stdlib.policy.hygiene.large-files.waiver"
      "stdlib.policy.hygiene.merge-conflicts"
      "stdlib.policy.hygiene.merge-conflicts.graceUntil"
      "stdlib.policy.hygiene.merge-conflicts.providedBy"
      "stdlib.policy.hygiene.merge-conflicts.waiver"
      "stdlib.policy.hygiene.mode"
      "stdlib.policy.hygiene.strict"
      "stdlib.policy.hygiene.trailing-whitespace"
      "stdlib.policy.hygiene.trailing-whitespace.graceUntil"
      "stdlib.policy.hygiene.trailing-whitespace.providedBy"
      "stdlib.policy.hygiene.trailing-whitespace.waiver"
      "stdlib.policy.javascript"
      "stdlib.policy.javascript.format"
      "stdlib.policy.javascript.format.graceUntil"
      "stdlib.policy.javascript.format.providedBy"
      "stdlib.policy.javascript.format.waiver"
      "stdlib.policy.javascript.lint"
      "stdlib.policy.javascript.lint.graceUntil"
      "stdlib.policy.javascript.lint.providedBy"
      "stdlib.policy.javascript.lint.waiver"
      "stdlib.policy.javascript.mode"
      "stdlib.policy.javascript.strict"
      "stdlib.policy.nix"
      "stdlib.policy.nix.format"
      "stdlib.policy.nix.format.graceUntil"
      "stdlib.policy.nix.format.providedBy"
      "stdlib.policy.nix.format.waiver"
      "stdlib.policy.nix.lint"
      "stdlib.policy.nix.lint.graceUntil"
      "stdlib.policy.nix.lint.providedBy"
      "stdlib.policy.nix.lint.waiver"
      "stdlib.policy.nix.mode"
      "stdlib.policy.nix.strict"
      "stdlib.policy.python"
      "stdlib.policy.python.best-practices"
      "stdlib.policy.python.best-practices.graceUntil"
      "stdlib.policy.python.best-practices.providedBy"
      "stdlib.policy.python.best-practices.waiver"
      "stdlib.policy.python.format"
      "stdlib.policy.python.format.graceUntil"
      "stdlib.policy.python.format.providedBy"
      "stdlib.policy.python.format.waiver"
      "stdlib.policy.python.import-sort"
      "stdlib.policy.python.import-sort.graceUntil"
      "stdlib.policy.python.import-sort.providedBy"
      "stdlib.policy.python.import-sort.waiver"
      "stdlib.policy.python.mode"
      "stdlib.policy.python.strict"
      "stdlib.policy.python.types"
      "stdlib.policy.python.types.graceUntil"
      "stdlib.policy.python.types.providedBy"
      "stdlib.policy.python.types.waiver"
      "stdlib.policy.python.upgrade"
      "stdlib.policy.python.upgrade.graceUntil"
      "stdlib.policy.python.upgrade.providedBy"
      "stdlib.policy.python.upgrade.waiver"
      "stdlib.policy.rust"
      "stdlib.policy.rust.format"
      "stdlib.policy.rust.format.graceUntil"
      "stdlib.policy.rust.format.providedBy"
      "stdlib.policy.rust.format.waiver"
      "stdlib.policy.rust.lint"
      "stdlib.policy.rust.lint.graceUntil"
      "stdlib.policy.rust.lint.providedBy"
      "stdlib.policy.rust.lint.waiver"
      "stdlib.policy.rust.mode"
      "stdlib.policy.rust.strict"
      "stdlib.policy.secrets"
      "stdlib.policy.secrets.mode"
      "stdlib.policy.secrets.scan"
      "stdlib.policy.secrets.scan.graceUntil"
      "stdlib.policy.secrets.scan.providedBy"
      "stdlib.policy.secrets.scan.waiver"
      "stdlib.policy.secrets.strict"
      "stdlib.policy.shell"
      "stdlib.policy.shell.format"
      "stdlib.policy.shell.format.graceUntil"
      "stdlib.policy.shell.format.providedBy"
      "stdlib.policy.shell.format.waiver"
      "stdlib.policy.shell.lint"
      "stdlib.policy.shell.lint.graceUntil"
      "stdlib.policy.shell.lint.providedBy"
      "stdlib.policy.shell.lint.waiver"
      "stdlib.policy.shell.mode"
      "stdlib.policy.shell.strict"
      "stdlib.policy.strict"
      "stdlib.policy.supply"
      "stdlib.policy.supply.advisories"
      "stdlib.policy.supply.advisories.graceUntil"
      "stdlib.policy.supply.advisories.providedBy"
      "stdlib.policy.supply.advisories.waiver"
      "stdlib.policy.supply.mode"
      "stdlib.policy.supply.strict"
      "stdlib.policy.text"
      "stdlib.policy.text.mode"
      "stdlib.policy.text.prose"
      "stdlib.policy.text.prose.graceUntil"
      "stdlib.policy.text.prose.providedBy"
      "stdlib.policy.text.prose.waiver"
      "stdlib.policy.text.strict"
      "stdlib.policy.text.typos"
      "stdlib.policy.text.typos.graceUntil"
      "stdlib.policy.text.typos.providedBy"
      "stdlib.policy.text.typos.waiver"
      "stdlib.policy.today"
      "stdlib.policy.typescript"
      "stdlib.policy.typescript.format"
      "stdlib.policy.typescript.format.graceUntil"
      "stdlib.policy.typescript.format.providedBy"
      "stdlib.policy.typescript.format.waiver"
      "stdlib.policy.typescript.lint"
      "stdlib.policy.typescript.lint.graceUntil"
      "stdlib.policy.typescript.lint.providedBy"
      "stdlib.policy.typescript.lint.waiver"
      "stdlib.policy.typescript.mode"
      "stdlib.policy.typescript.strict"
      "stdlib.policy.typescript.types"
      "stdlib.policy.typescript.types.graceUntil"
      "stdlib.policy.typescript.types.providedBy"
      "stdlib.policy.typescript.types.waiver"
      "stdlib.report.enable"
      "stdlib.report.enterShell"
      "stdlib.skills.lockFile"
      "stdlib.skills.require"
      "stdlib.skills.requirePacks"
      "stdlib.skills.root"
      "supported.go"
      "supported.go.max"
      "supported.go.min"
      "supported.go.unsupported"
      "supported.go.versions"
      "supported.javascript"
      "supported.javascript.bun"
      "supported.javascript.bun.max"
      "supported.javascript.bun.min"
      "supported.javascript.bun.unsupported"
      "supported.javascript.bun.versions"
      "supported.javascript.deno"
      "supported.javascript.deno.max"
      "supported.javascript.deno.min"
      "supported.javascript.deno.unsupported"
      "supported.javascript.deno.versions"
      "supported.javascript.nodejs"
      "supported.javascript.nodejs.max"
      "supported.javascript.nodejs.min"
      "supported.javascript.nodejs.unsupported"
      "supported.javascript.nodejs.versions"
      "supported.javascript.runtimes"
      "supported.python"
      "supported.python.implementations"
      "supported.python.max"
      "supported.python.min"
      "supported.python.unsupported"
      "supported.python.versions"
      "supported.rust"
      "supported.rust.channels"
      "supported.rust.compilers"
      "supported.rust.edition"
      "supported.rust.max"
      "supported.rust.min"
      "supported.rust.unsupported"
      "supported.rust.versions"
      "tools.aletheore.enable"
      "tools.biome.enable"
      "tools.build-cleaner.enable"
      "tools.cargo-binstall.enable"
      "tools.cargo-expand.enable"
      "tools.cargo-flamegraph.enable"
      "tools.cargo-insta.enable"
      "tools.cargo-make.enable"
      "tools.cargo-nextest.enable"
      "tools.cargo-valgrind.enable"
      "tools.check-python.enable"
      "tools.clippy.enable"
      "tools.debug-statements.enable"
      "tools.dura.enable"
      "tools.entire.enable"
      "tools.forge.enable"
      "tools.gofmt.enable"
      "tools.golangci-lint.enable"
      "tools.inspect.enable"
      "tools.jj.enable"
      "tools.lane.enable"
      "tools.mr-boxington.enable"
      "tools.opengrep.enable"
      "tools.osv-scanner.enable"
      "tools.pprof.enable"
      "tools.prettier.enable"
      "tools.py-spy.enable"
      "tools.pyright.enable"
      "tools.ruff.enable"
      "tools.rustfmt.enable"
      "tools.samply.enable"
      "tools.sem.enable"
      "tools.sort-requirements-txt.enable"
      "tools.tsc.enable"
      "tools.ty.enable"
      "tools.valgrind.enable"
      "tools.weave.enable"
      "typescript.bundler"
    ];
  };

  testSurfaceTaskNames = {
    expr = taskNames base;
    expected = [
      "nix-unit:test"
      "stdlib:update-generated"
    ];
  };

  # A skills directory adds per-skill options and the install/update tasks.
  testSurfaceSkillOptionPaths = {
    expr = skillsOptionPaths;
    expected = [ "skills.single.enable" ];
  };

  testSurfaceSkillTaskNames = {
    expr = skillsTaskNames;
    expected = [
      "skills:install"
      "skills:update"
    ];
  };

  testSurfaceScriptNames = {
    expr = builtins.attrNames base.config.scripts;
    expected = [
      "nix-unit-test"
    ];
  };

  testSurfaceOptInTaskNames = {
    expr = lib.subtractLists (taskNames base) (taskNames optIn);
    expected = [
      "aletheore:install"
      "build-cleaner:dry-run"
      "ci:update-advisories"
      "ci:update-aletheore"
      "ci:update-anti-slop"
      "ci:update-pr-metrics"
      "dura:status"
      "mr-boxington:doctor"
      "mr-boxington:gc"
      "mr-boxington:setup"
      "mr-boxington:stats"
      "stdlib:update-gitignore"
    ];
  };

  testSurfaceOptInScriptNames = {
    expr = lib.subtractLists (builtins.attrNames base.config.scripts) (
      builtins.attrNames optIn.config.scripts
    );
    expected = [
      "scan-advisories"
      "sync-advisories-workflow"
      "sync-aletheore-workflow"
      "sync-anti-slop-workflow"
      "sync-gitignore"
      "sync-pr-metrics-workflow"
    ];
  };
}
