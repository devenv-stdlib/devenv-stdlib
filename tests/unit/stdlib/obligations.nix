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
      "cache.tuist-mr-boxington-exclusive"
      "go.format"
      "go.lint"
      "javascript.format"
      "javascript.lint"
      "typescript.format"
      "typescript.lint"
      "typescript.types"
      "supply.advisories"
      "scanners.opengrep"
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
      "linters.trivy" = [ "secrets.scan" ];
      "linters.typos" = [ "text.typos" ];
      "linters.vale" = [ "text.prose" ];
      "linters.yamlfmt" = [ "data.yaml" ];
      "presets.ci.github_actions.advisories" = [ "supply.advisories" ];
      "presets.scanners.opengrep" = [ "scanners.opengrep" ];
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
      "tools.apfmt" = [ "rust.format" ];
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

  # Obligations without a framework provider must be listed here (conflicts
  # cleared by waiver or config, not by a leaf `provides`).
  testObligationsWithoutAFrameworkProvider = {
    expr = lib.filter (id: providersOf id == [ ]) obligations.ids;
    expected = [ "cache.tuist-mr-boxington-exclusive" ];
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

  # Consumer extra ids append to the pin table for one load call, with their
  # own applies rule. The pin table itself stays unchanged.
  testExtraObligationIdsAppend = {
    expr =
      let
        table = obligations.withExtra { } [
          {
            id = "acme.license";
            description = "license headers are checked";
          }
          {
            id = "acme.scoped";
            applies = cfg: cfg ? acme;
          }
        ];
        applicableIds = cfg: map (entry: entry.id) (table.applicable cfg);
      in
      {
        pinHasNeither = {
          license = lib.elem "acme.license" obligations.ids;
          scoped = lib.elem "acme.scoped" obligations.ids;
        };
        extendedHasBoth = {
          license = lib.elem "acme.license" table.ids;
          scoped = lib.elem "acme.scoped" table.ids;
        };
        pinIdsKept = lib.all (id: lib.elem id table.ids) obligations.ids;
        alwaysApplies = lib.elem "acme.license" (applicableIds { });
        scopedOff = lib.elem "acme.scoped" (applicableIds { });
        scopedOn = lib.elem "acme.scoped" (applicableIds {
          acme = true;
        });
        inherit ((lib.findFirst (entry: entry.id == "acme.license") { } table.all)) description;
      };
    expected = {
      pinHasNeither = {
        license = false;
        scoped = false;
      };
      extendedHasBoth = {
        license = true;
        scoped = true;
      };
      pinIdsKept = true;
      alwaysApplies = true;
      scopedOff = false;
      scopedOn = true;
      description = "license headers are checked";
    };
  };

  # provides accepts an extra id only in the table that registered it.
  testExtraObligationProvides = {
    expr =
      let
        table = obligations.withExtra { } [ { id = "acme.license"; } ];
        accepts =
          t:
          (builtins.tryEval (
            t.checkProvides {
              what = "tool";
              file = "inline";
            } [ "acme.license" ]
          )).success;
      in
      {
        pin = accepts obligations;
        extended = accepts table;
      };
    expected = {
      pin = false;
      extended = true;
    };
  };

  # A declaration must name an existing <family>.<capability>, not repeat a
  # pin id or another extra, and carry only known fields.
  testExtraObligationProblems = {
    expr =
      let
        kinds =
          entries:
          map (problem: problem.kind) (
            obligations.extraProblems {
              what = "obligation";
              file = "load.obligations";
            } entries
          );
        pinProblem = builtins.head (obligations.extraProblems { } [ { id = "nix.format"; } ]);
      in
      {
        fine = kinds [ { id = "acme.license"; } ];
        pin = pinProblem;
        repeated = kinds [
          { id = "acme.x"; }
          { id = "acme.x"; }
        ];
        noDot = kinds [ { id = "acme"; } ];
        twoDots = kinds [ { id = "acme.a.b"; } ];
        emptyPart = kinds [ { id = "acme."; } ];
        familyKnob = kinds [ { id = "acme.mode"; } ];
        globalOption = kinds [ { id = "strict.x"; } ];
        unknownField = kinds [
          {
            id = "acme.x";
            nope = 1;
          }
        ];
        badApplies = kinds [
          {
            id = "acme.x";
            applies = true;
          }
        ];
        badDescription = kinds [
          {
            id = "acme.x";
            description = 1;
          }
        ];
        notAttrs = kinds [ "acme.x" ];
      };
    expected = {
      fine = [ ];
      pin = {
        kind = "duplicate";
        id = "nix.format";
      };
      repeated = [ "shape" ];
      noDot = [ "shape" ];
      twoDots = [ "shape" ];
      emptyPart = [ "shape" ];
      familyKnob = [ "shape" ];
      globalOption = [ "shape" ];
      unknownField = [ "shape" ];
      badApplies = [ "shape" ];
      badDescription = [ "shape" ];
      notAttrs = [ "shape" ];
    };
  };

  # withExtra refuses a table it cannot build instead of dropping the entry.
  testWithExtraRejectsBadDeclarations = {
    expr = {
      pinClash = (builtins.tryEval (obligations.withExtra { } [ { id = "nix.format"; } ]).ids).success;
      malformed = (builtins.tryEval (obligations.withExtra { } [ { id = "nodot"; } ]).ids).success;
      valid = (builtins.tryEval (obligations.withExtra { } [ { id = "acme.x"; } ]).ids).success;
    };
    expected = {
      pinClash = false;
      malformed = false;
      valid = true;
    };
  };
}
