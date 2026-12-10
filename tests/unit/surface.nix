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
  };

  # Public option paths: no host options, no internal options, and none of
  # the module system's own entries under submodules.
  optionPaths = sort (
    map (option: option.name) (
      lib.filter (
        option:
        !(option.internal or false)
        && !(lib.hasInfix "._module." option.name)
        && !(lib.elem (lib.head (lib.splitString "." option.name)) hostRoots)
      ) (lib.optionAttrSetToDocList base.options)
    )
  );

  # Task names the catalog owns. `devenv:*` names are devenv's; a leaf may add
  # an edge to one, which does not make the name ours.
  taskNames =
    evaluated:
    lib.filter (name: !(lib.hasPrefix "devenv:" name)) (builtins.attrNames evaluated.config.tasks);
in
{
  testSurfaceOptionPaths = {
    expr = optionPaths;
    expected = [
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
      "presets.fixtures.postgres.enable"
      "presets.fixtures.postgres.strict"
      "presets.fixtures.processes.enable"
      "presets.fixtures.processes.strict"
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
      "presets.rust.debtmap.enable"
      "presets.rust.debtmap.strict"
      "presets.rust.lint.clippy.enable"
      "presets.rust.lint.clippy.strict"
      "presets.rust.lint.rustfmt.enable"
      "presets.rust.lint.rustfmt.strict"
      "presets.rust.supported.enable"
      "presets.rust.supported.strict"
      "presets.strict"
      "presets.typescript.bundler.enable"
      "presets.typescript.bundler.strict"
      "presets.typescript.ci-matrix.enable"
      "presets.typescript.ci-matrix.strict"
      "presets.typescript.debtmap.enable"
      "presets.typescript.debtmap.strict"
      "presets.typescript.type.tsc.enable"
      "presets.typescript.type.tsc.strict"
      "stdlib.categoryPolicies"
      "stdlib.categoryPolicies.<name>.available"
      "stdlib.categoryWarnings.enable"
      "stdlib.categoryWarnings.toolIndex"
      "stdlib.categoryWarnings.toolIndex.*.category"
      "stdlib.categoryWarnings.toolIndex.*.enable"
      "stdlib.categoryWarnings.toolIndex.*.name"
      "stdlib.generated"
      "stdlib.generated.*.mode"
      "stdlib.generated.*.path"
      "stdlib.generated.*.script"
      "stdlib.generated.*.source"
      "stdlib.generated.*.task"
      "stdlib.lang"
      "stdlib.lang.<name>.ciMatrix"
      "stdlib.lang.<name>.debtmap"
      "stdlib.nixUnit.enable"
      "stdlib.nixUnit.includeMain"
      "stdlib.nixUnit.nixPathRootName"
      "stdlib.report.enable"
      "stdlib.report.enterShell"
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
      "supported.rust.edition"
      "supported.rust.max"
      "supported.rust.min"
      "supported.rust.unsupported"
      "supported.rust.versions"
      "tools.aletheore.enable"
      "tools.biome.enable"
      "tools.build-cleaner.enable"
      "tools.cargo-flamegraph.enable"
      "tools.cargo-valgrind.enable"
      "tools.check-python.enable"
      "tools.clippy.enable"
      "tools.debug-statements.enable"
      "tools.gofmt.enable"
      "tools.golangci-lint.enable"
      "tools.mr-boxington.enable"
      "tools.osv-scanner.enable"
      "tools.pprof.enable"
      "tools.prettier.enable"
      "tools.py-spy.enable"
      "tools.pyright.enable"
      "tools.ruff.enable"
      "tools.rustfmt.enable"
      "tools.samply.enable"
      "tools.sort-requirements-txt.enable"
      "tools.tsc.enable"
      "tools.ty.enable"
      "tools.valgrind.enable"
    ];
  };

  testSurfaceTaskNames = {
    expr = taskNames base;
    expected = [
      "ci:update-language-matrix"
      "nix-unit:test"
      "stdlib:update-generated"
    ];
  };

  testSurfaceScriptNames = {
    expr = builtins.attrNames base.config.scripts;
    expected = [
      "nix-unit-test"
      "sync-language-versions-workflow"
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
      "mr-boxington:doctor"
      "mr-boxington:gc"
      "mr-boxington:setup"
      "mr-boxington:stats"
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
      "sync-pr-metrics-workflow"
    ];
  };
}
