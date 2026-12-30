# First-class linter catalog — parallel to devenv languages.* modeling.
#
# Cross-cutting / always-on checks live under options.linters.<name>.enable
# (see modules/linters). Each entry declares a backend:
#   - treefmt: wired through devenv's treefmt integration (treefmt-nix)
#   - prek:    stays on git-hooks / prek (commit-msg, secrets, hygiene, …)
#
# `package` is the nixpkgs attribute providing the CLI (null for hooks that
# need no package). modules/linters/packages.nix installs it in the devenv
# shell when the entry is enabled, so `command -v <tool>` works beside the
# treefmt wrapper or prek hook instead of relying on every consumer (dogfood
# included) to add a duplicate package by hand.
#
# Language-gated formatters (rustfmt, ruff, prettier, gofmt, …) remain mkTool
# leaves under tools/lang/*/linters and enable treefmt programs from their
# project payload when applied. They are not duplicated in this catalog.
{ lib }:
let
  mkTreefmt = program: defaultEnable: description: {
    backend = "treefmt";
    provides = [ ];
    # Every treefmt catalog program comes from the same-named nixpkgs package.
    package = program;
    inherit
      program
      defaultEnable
      description
      ;
  };

  mkPrek =
    defaultEnable: description: extra:
    {
      backend = "prek";
      program = null;
      # Set by entries whose hook needs a package; the rest need only prek.
      package = null;
      provides = [ ];
      inherit defaultEnable description;
    }
    // extra;

  # The obligation ids an entry covers while it is enabled
  # (stdlib/obligations.nix).
  covers = ids: { provides = ids; };

  catalog = {
    # --- treefmt-backed (formatters / file linters) ---
    nixfmt = mkTreefmt "nixfmt" false "Format Nix with nixfmt (RFC style)." // covers [ "nix.format" ];
    statix = mkTreefmt "statix" false "Lint Nix with statix." // covers [ "nix.lint" ];
    deadnix =
      mkTreefmt "deadnix" false "Find unused Nix bindings with deadnix." // covers [ "nix.lint" ];
    nixf-diagnose =
      mkTreefmt "nixf-diagnose" false "Diagnose Nix with nixf-diagnose (nixd's nixf-tidy)."
      // covers [ "nix.lint" ];
    shellcheck =
      mkTreefmt "shellcheck" false "Lint shell scripts with ShellCheck." // covers [ "shell.lint" ];
    shfmt =
      mkTreefmt "shfmt" false "Format shell scripts with shfmt (off by default)."
      // covers [ "shell.format" ];
    yamlfmt = mkTreefmt "yamlfmt" false "Format YAML with yamlfmt." // covers [ "data.yaml" ];
    typos = mkTreefmt "typos" false "Spell-check source with typos." // covers [ "text.typos" ];
    # .mdx is included because it is mostly prose; harper parses it as text.
    harper = mkPrek false "Grammar and style in Markdown with harper (docs projects)." {
      files = "\\.(md|mdx)$";
      provides = [ "text.prose" ];
      package = "harper";
    };
    vale = mkPrek false "Lint prose in Markdown with vale." {
      # .md only: vale needs mdx2vast for .mdx and pkgs.vale ships neither.
      files = "\\.md$";
      provides = [ "text.prose" ];
      package = "vale";
    };
    actionlint =
      mkTreefmt "actionlint" false "Lint GitHub Actions workflows with actionlint."
      // covers [ "actions.lint" ];
    taplo = mkTreefmt "taplo" false "Format TOML with taplo." // covers [ "data.toml" ];

    # --- prek / git-hooks only (poor fit for treefmt) ---
    commitlint = mkPrek false "Lint commit messages as Conventional Commits." {
      stages = [ "commit-msg" ];
      provides = [ "commit.message" ];
      package = "commitlint";
    };
    gitleaks = mkPrek false "Detect hardcoded secrets in the staged diff." (
      covers [ "secrets.scan" ] // { package = "gitleaks"; }
    );
    trivy = mkPrek false "Scan the tree for secrets and misconfigurations." (
      covers [ "secrets.scan" ] // { package = "trivy"; }
    );
    proselint = mkPrek false "Lint prose in Markdown / rst / txt." {
      files = "\\.(md|rst|txt)$";
      provides = [ "text.prose" ];
      package = "proselint";
    };
    lychee = mkPrek false "Check Markdown / HTML links (off by default)." {
      files = "\\.(md|html)$";
      provides = [ "docs.link-check" ];
      package = "lychee";
    };
    check-json = mkPrek false "Reject invalid JSON." (covers [ "data.json" ]);
    check-toml = mkPrek false "Reject invalid TOML (syntax)." (covers [ "data.toml" ]);
    taplo-lint = mkPrek false "Lint TOML with taplo lint." (
      covers [ "data.toml" ] // { package = "taplo"; }
    );
    trim-trailing-whitespace = mkPrek false "Strip trailing whitespace." {
      excludes = [ "^devenv\\.lock$" ];
      provides = [ "hygiene.trailing-whitespace" ];
    };
    end-of-file-fixer = mkPrek false "Ensure a trailing newline at EOF." {
      excludes = [ "^devenv\\.lock$" ];
      provides = [ "hygiene.eof-newline" ];
    };
    check-added-large-files = mkPrek false "Block unexpectedly large added files." (covers [
      "hygiene.large-files"
    ]);
    check-case-conflicts = mkPrek false "Detect filename case conflicts." (covers [
      "hygiene.case-conflicts"
    ]);
    check-merge-conflicts = mkPrek false "Detect merge conflict markers." (covers [
      "hygiene.merge-conflicts"
    ]);
  };

  treefmt = lib.filterAttrs (_: v: v.backend == "treefmt") catalog;
  prek = lib.filterAttrs (_: v: v.backend == "prek") catalog;

  namesWhere =
    pred: lib.sort (a: b: a < b) (lib.filter (name: pred catalog.${name}) (builtins.attrNames catalog));

  alwaysOnTreefmt = namesWhere (v: v.backend == "treefmt" && v.defaultEnable);
  alwaysOnPrek = namesWhere (v: v.backend == "prek" && v.defaultEnable);

  # Logical always-on check names (treefmt programs + residual prek hooks).
  # git-hooks itself exposes a single `treefmt` hook plus the prek residual set.
  alwaysOn = alwaysOnTreefmt ++ alwaysOnPrek;
in
{
  inherit
    catalog
    treefmt
    prek
    alwaysOnTreefmt
    alwaysOnPrek
    alwaysOn
    ;

  # Names actually enabled on git-hooks when catalog defaults apply.
  alwaysOnGitHooks = [ "treefmt" ] ++ alwaysOnPrek;
}
