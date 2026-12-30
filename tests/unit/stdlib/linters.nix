# First-class linters catalog (treefmt vs prek backends).
{
  lib,
  ...
}:
let
  stdlib = import ../../../stdlib { inherit lib; };
  inherit (stdlib) linters;
in
{
  # Every catalog entry names the nixpkgs attribute it runs (null for the
  # hygiene hooks). modules/linters/packages.nix installs these in the shell.
  testLintersCatalogPackages = {
    expr = lib.mapAttrs (_: meta: meta.package) linters.catalog;
    expected = {
      actionlint = "actionlint";
      check-added-large-files = null;
      check-case-conflicts = null;
      check-json = null;
      check-merge-conflicts = null;
      check-toml = null;
      commitlint = "commitlint";
      deadnix = "deadnix";
      end-of-file-fixer = null;
      gitleaks = "gitleaks";
      harper = "harper";
      lychee = "lychee";
      nixf-diagnose = "nixf-diagnose";
      nixfmt = "nixfmt";
      proselint = "proselint";
      shellcheck = "shellcheck";
      shfmt = "shfmt";
      statix = "statix";
      taplo = "taplo";
      taplo-lint = "taplo";
      trim-trailing-whitespace = null;
      trivy = "trivy";
      typos = "typos";
      vale = "vale";
      yamlfmt = "yamlfmt";
    };
  };

  testLintersCatalogBackends = {
    expr = {
      nixfmt = linters.catalog.nixfmt.backend;
      commitlint = linters.catalog.commitlint.backend;
      gitleaks = linters.catalog.gitleaks.backend;
      lycheeDefault = linters.catalog.lychee.defaultEnable;
    };
    expected = {
      nixfmt = "treefmt";
      commitlint = "prek";
      gitleaks = "prek";
      lycheeDefault = false;
    };
  };

  # shfmt formats shell scripts through treefmt once a project turns it on.
  testShfmtIsAnOptInTreefmtFormatter = {
    expr = {
      inherit (linters.catalog.shfmt) backend program defaultEnable;
      alwaysOn = lib.elem "shfmt" linters.alwaysOn;
    };
    expected = {
      backend = "treefmt";
      program = "shfmt";
      defaultEnable = false;
      alwaysOn = false;
    };
  };

  # vale is a prose linter (a prek hook, not a treefmt formatter): it covers
  # text.prose, stays off by default, and lints Markdown. .mdx is left out:
  # vale needs mdx2vast for it and pkgs.vale ships neither.
  testValeIsAnOptInProseLinter = {
    expr = {
      inherit (linters.catalog.vale)
        backend
        program
        files
        provides
        defaultEnable
        ;
      alwaysOn = lib.elem "vale" linters.alwaysOn;
    };
    expected = {
      backend = "prek";
      program = null;
      files = "\\.md$";
      provides = [ "text.prose" ];
      defaultEnable = false;
      alwaysOn = false;
    };
  };

  # harper is a prose linter (a prek hook, not a treefmt formatter): it
  # covers text.prose, stays off by default, and lints Markdown and MDX
  # (harper parses MDX as text).
  testHarperIsAnOptInProseLinter = {
    expr = {
      inherit (linters.catalog.harper)
        backend
        program
        files
        provides
        defaultEnable
        ;
      alwaysOn = lib.elem "harper" linters.alwaysOn;
    };
    expected = {
      backend = "prek";
      program = null;
      files = "\\.(md|mdx)$";
      provides = [ "text.prose" ];
      defaultEnable = false;
      alwaysOn = false;
    };
  };

  # trivy is a prek-backed scanner: it covers secrets.scan and stays off by
  # default.
  testTrivyIsAnOptInSecretScanner = {
    expr = {
      inherit (linters.catalog.trivy)
        backend
        program
        provides
        defaultEnable
        ;
      alwaysOn = lib.elem "trivy" linters.alwaysOn;
    };
    expected = {
      backend = "prek";
      program = null;
      provides = [ "secrets.scan" ];
      defaultEnable = false;
      alwaysOn = false;
    };
  };

  testTrimTrailingWhitespaceExcludesDevenvLock = {
    expr = linters.catalog.trim-trailing-whitespace.excludes;
    expected = [ "^devenv\\.lock$" ];
  };

  testEndOfFileFixerExcludesDevenvLock = {
    expr = linters.catalog.end-of-file-fixer.excludes;
    expected = [ "^devenv\\.lock$" ];
  };

  testHygieneHookWiringPassesCatalogExcludes = {
    expr =
      let
        text = builtins.readFile ../../../modules/hooks/common.nix;
      in
      {
        trim = lib.hasInfix "trim-trailing-whitespace.excludes" text;
        eof = lib.hasInfix "end-of-file-fixer.excludes" text;
      };
    expected = {
      trim = true;
      eof = true;
    };
  };

  # Nothing auto-enables (decision 12): the catalog lists providers, but none
  # are on until a project (or its bundle) sets linters.<name>.enable.
  testLintersAlwaysOnSplit = {
    expr = {
      treefmtEmpty = linters.alwaysOnTreefmt == [ ];
      prekEmpty = linters.alwaysOnPrek == [ ];
      alwaysOnEmpty = linters.alwaysOn == [ ];
      gitHooksOnlyTreefmt = linters.alwaysOnGitHooks;
      nixfmtDefault = linters.catalog.nixfmt.defaultEnable;
      commitlintDefault = linters.catalog.commitlint.defaultEnable;
    };
    expected = {
      treefmtEmpty = true;
      prekEmpty = true;
      alwaysOnEmpty = true;
      gitHooksOnlyTreefmt = [ "treefmt" ];
      nixfmtDefault = false;
      commitlintDefault = false;
    };
  };

  testReportEnabledTreefmtPrograms = {
    expr = stdlib.report.enabledTreefmtPrograms {
      nixfmt.enable = true;
      rustfmt.enable = false;
      ruff-check.enable = true;
    };
    expected = [
      "nixfmt"
      "ruff-check"
    ];
  };

  # The inventory lists what treefmt runs: the enabled programs and any
  # formatter entry a leaf defines itself, each once.
  testReportInventoryListsTreefmtFormatterEntries = {
    expr =
      (stdlib.report.inventory {
        treefmtPrograms = {
          nixfmt.enable = true;
          prettier.enable = false;
        };
        treefmtFormatters = {
          nixfmt = { };
          biome-lint = { };
        };
      }).treefmt.enabled;
    expected = [
      "biome-lint"
      "nixfmt"
    ];
  };

  # treefmt-nix still exposes programs.ruff as a renamed alias of ruff-check.
  # Scanning it would builtins.trace an obsolete-option warning on every eval.
  testReportEnabledTreefmtProgramsSkipsRuffAlias = {
    expr = stdlib.report.enabledTreefmtPrograms {
      ruff.enable = true;
      ruff-check.enable = true;
      ruff-format.enable = false;
    };
    expected = [ "ruff-check" ];
  };
}
