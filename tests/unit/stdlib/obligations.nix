# The obligation ids and what each framework leaf provides. Both are part of
# the public contract: a new id can fail a project that evaluated before, and
# a wider claim lets a leaf stand in for a check it does not run.
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  obligations = import ../../../stdlib/obligations.nix { inherit lib; };
  devenvLoad = import ../../../stdlib/devenv.nix { inherit lib; };
  toolLib = import ../../../stdlib/tool.nix { inherit lib; };

  sort = lib.sort (a: b: a < b);
  nonEmpty = lib.filterAttrs (_: ids: ids != [ ]);

  # What the framework catalog's leaves provide, by the name a project uses
  # to turn each one on.
  frameworkTools = toolLib.specs (stdlib.discover [ ../../../tools ]);
  frameworkPresets = devenvLoad.declsOf (devenvLoad.defaultRoots ../../../presets) (
    toolLib.refsFromSpecs frameworkTools
  );
  provided = nonEmpty (
    lib.listToAttrs (
      map (found: lib.nameValuePair "tools.${found.spec.name}" found.spec.provides) frameworkTools
      ++ map (decl: lib.nameValuePair "presets.${decl.name}" decl.provides) frameworkPresets
    )
    // lib.mapAttrs' (
      name: entry: lib.nameValuePair "linters.${name}" entry.provides
    ) stdlib.linters.catalog
  );
  providersOf = id: sort (builtins.attrNames (lib.filterAttrs (_: ids: lib.elem id ids) provided));

  applicableIds = cfg: map (entry: entry.id) (obligations.applicable cfg);
  on = languages: {
    languages = lib.genAttrs languages (_: {
      enable = true;
    });
  };
in
{
  testObligationIds = {
    expr = obligations.ids;
    expected = [
      "ci.pipeline"
      "ci.tests"
      "nix.format"
      "nix.lint"
      "commit.message"
      "secrets.scan"
      "shell.lint"
      "shell.format"
      "data.yaml"
      "data.toml"
      "data.json"
      "actions.lint"
      "text.typos"
      "text.prose"
      "hygiene.trailing-whitespace"
      "hygiene.eof-newline"
      "hygiene.large-files"
      "hygiene.case-conflicts"
      "hygiene.merge-conflicts"
      "docs.link-check"
      "python.format"
      "python.import-sort"
      "python.upgrade"
      "python.best-practices"
      "python.types"
      "rust.format"
      "rust.lint"
      "go.format"
      "go.lint"
      "javascript.format"
      "javascript.lint"
      "typescript.format"
      "typescript.lint"
      "typescript.types"
      "supply.advisories"
    ];
  };

  testObligationIdsAreUniqueAndDescribed = {
    expr = {
      unique = lib.unique obligations.ids == obligations.ids;
      described = lib.all (entry: entry.description != "") obligations.all;
    };
    expected = {
      unique = true;
      described = true;
    };
  };

  # 20 obligations always apply. A language adds its family and the advisory
  # check.
  testObligationsThatApply = {
    expr = {
      nothingOn = builtins.length (applicableIds { });
      python = lib.subtractLists (applicableIds { }) (applicableIds (on [ "python" ]));
      rust = lib.subtractLists (applicableIds { }) (applicableIds (on [ "rust" ]));
      go = lib.subtractLists (applicableIds { }) (applicableIds (on [ "go" ]));
      javascript = lib.subtractLists (applicableIds { }) (applicableIds (on [ "javascript" ]));
      typescript = lib.subtractLists (applicableIds { }) (applicableIds (on [ "typescript" ]));
      everyLanguage = builtins.length (
        applicableIds (on [
          "python"
          "rust"
          "go"
          "javascript"
          "typescript"
        ])
      );
      # A language with no family yet adds nothing.
      ruby = lib.subtractLists (applicableIds { }) (applicableIds (on [ "ruby" ]));
    };
    expected = {
      nothingOn = 20;
      python = [
        "python.format"
        "python.import-sort"
        "python.upgrade"
        "python.best-practices"
        "python.types"
        "supply.advisories"
      ];
      rust = [
        "rust.format"
        "rust.lint"
        "supply.advisories"
      ];
      go = [
        "go.format"
        "go.lint"
        "supply.advisories"
      ];
      javascript = [
        "javascript.format"
        "javascript.lint"
        "supply.advisories"
      ];
      typescript = [
        "typescript.format"
        "typescript.lint"
        "typescript.types"
        "supply.advisories"
      ];
      everyLanguage = 35;
      ruby = [ ];
    };
  };

  # What each framework leaf provides. A leaf lists only what it does.
  testFrameworkLeafProvides = {
    expr = provided;
    expected = {
      "linters.actionlint" = [ "actions.lint" ];
      "linters.check-added-large-files" = [ "hygiene.large-files" ];
      "linters.check-case-conflicts" = [ "hygiene.case-conflicts" ];
      "linters.check-json" = [ "data.json" ];
      "linters.check-merge-conflicts" = [ "hygiene.merge-conflicts" ];
      "linters.check-toml" = [ "data.toml" ];
      "linters.commitlint" = [ "commit.message" ];
      "linters.deadnix" = [ "nix.lint" ];
      "linters.end-of-file-fixer" = [ "hygiene.eof-newline" ];
      "linters.gitleaks" = [ "secrets.scan" ];
      "linters.harper" = [ "text.prose" ];
      "linters.lychee" = [ "docs.link-check" ];
      "linters.nixf-diagnose" = [ "nix.lint" ];
      "linters.nixfmt" = [ "nix.format" ];
      "linters.proselint" = [ "text.prose" ];
      "linters.shellcheck" = [ "shell.lint" ];
      "linters.shfmt" = [ "shell.format" ];
      "linters.statix" = [ "nix.lint" ];
      "linters.taplo" = [ "data.toml" ];
      "linters.taplo-lint" = [ "data.toml" ];
      "linters.trim-trailing-whitespace" = [ "hygiene.trailing-whitespace" ];
      "linters.typos" = [ "text.typos" ];
      "linters.vale" = [ "text.prose" ];
      "linters.yamlfmt" = [ "data.yaml" ];
      "presets.ci.github_actions.advisories" = [ "supply.advisories" ];
      "presets.ci.github_actions.language-matrix" = [
        "ci.pipeline"
        "ci.tests"
      ];
      "tools.biome" = [
        "javascript.lint"
        "typescript.lint"
      ];
      "tools.clippy" = [ "rust.lint" ];
      "tools.gofmt" = [ "go.format" ];
      "tools.golangci-lint" = [ "go.lint" ];
      "tools.prettier" = [
        "javascript.format"
        "typescript.format"
      ];
      "tools.pyright" = [ "python.types" ];
      "tools.ruff" = [
        "python.format"
        "python.import-sort"
        "python.upgrade"
        "python.best-practices"
      ];
      "tools.rustfmt" = [ "rust.format" ];
      "tools.tsc" = [ "typescript.types" ];
      "tools.ty" = [ "python.types" ];
    };
  };

  # Claims that must not widen: Ruff is no type checker, Prettier is no
  # linter and Biome, run as a linter only, is no formatter.
  testFrameworkLeafClaimRules = {
    expr = {
      ruffTypes = lib.elem "python.types" provided."tools.ruff";
      prettierLint = lib.filter (lib.hasSuffix ".lint") provided."tools.prettier";
      biomeFormat = lib.filter (lib.hasSuffix ".format") provided."tools.biome";
    };
    expected = {
      ruffTypes = false;
      prettierLint = [ ];
      biomeFormat = [ ];
    };
  };

  # Every obligation has a framework leaf that covers it.
  testObligationsWithoutAFrameworkProvider = {
    expr = lib.filter (id: providersOf id == [ ]) obligations.ids;
    expected = [ ];
  };

  # provides takes obligation ids. Anything else fails when the leaf loads.
  testProvidesRejectsUnknownIds = {
    expr = {
      tool =
        (builtins.tryEval
          (toolLib.fromDeclaration "inline" {
            name = "demo";
            category = "cache";
            install.kind = "project";
            provides = [ "python.typing" ];
          }).spec.name
        ).success;
      preset =
        (builtins.tryEval (
          map (decl: decl.name) (
            devenvLoad.declsOf [ ../../fixtures/preset-shapes/unknown-provides/shapes ] { }
          )
        )).success;
      known =
        (toolLib.fromDeclaration "inline" {
          name = "demo";
          category = "cache";
          install.kind = "project";
          provides = [ "python.types" ];
        }).spec.provides;
    };
    expected = {
      tool = false;
      preset = false;
      known = [ "python.types" ];
    };
  };
}
