# First-class linter catalog — parallel to devenv languages.* modeling.
#
# Cross-cutting / always-on checks live under options.linters.<name>.enable
# (see modules/linters). Each entry declares a backend:
#   - treefmt: wired through devenv's treefmt integration (treefmt-nix)
#   - prek:    stays on git-hooks / prek (commit-msg, secrets, hygiene, …)
#
# Language-gated formatters (rustfmt, ruff, prettier, gofmt, …) remain mkTool
# leaves under tools/lang/*/linters and enable treefmt programs from their
# project payload when applied. They are not duplicated in this catalog.
{ lib }:
let
  mkTreefmt = program: defaultEnable: description: {
    backend = "treefmt";
    provides = [ ];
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
      provides = [ ];
      inherit defaultEnable description;
    }
    // extra;

  # The obligation ids an entry covers while it is enabled
  # (stdlib/obligations.nix).
  covers = ids: { provides = ids; };

  catalog = {
    # --- treefmt-backed (formatters / file linters) ---
    nixfmt = mkTreefmt "nixfmt" true "Format Nix with nixfmt (RFC style)." // covers [ "nix.format" ];
    statix = mkTreefmt "statix" true "Lint Nix with statix." // covers [ "nix.lint" ];
    deadnix =
      mkTreefmt "deadnix" true "Find unused Nix bindings with deadnix." // covers [ "nix.lint" ];
    nixf-diagnose =
      mkTreefmt "nixf-diagnose" true "Diagnose Nix with nixf-diagnose (nixd's nixf-tidy)."
      // covers [ "nix.lint" ];
    shellcheck =
      mkTreefmt "shellcheck" true "Lint shell scripts with ShellCheck." // covers [ "shell.lint" ];
    shfmt =
      mkTreefmt "shfmt" false "Format shell scripts with shfmt (off by default)."
      // covers [ "shell.format" ];
    yamlfmt = mkTreefmt "yamlfmt" true "Format YAML with yamlfmt." // covers [ "data.yaml" ];
    typos = mkTreefmt "typos" true "Spell-check source with typos." // covers [ "text.typos" ];
    actionlint =
      mkTreefmt "actionlint" true "Lint GitHub Actions workflows with actionlint."
      // covers [ "actions.lint" ];
    taplo = mkTreefmt "taplo" true "Format TOML with taplo." // covers [ "data.toml" ];

    # --- prek / git-hooks only (poor fit for treefmt) ---
    commitlint = mkPrek true "Lint commit messages as Conventional Commits." {
      stages = [ "commit-msg" ];
      provides = [ "commit.message" ];
    };
    gitleaks = mkPrek true "Detect hardcoded secrets in the staged diff." (covers [ "secrets.scan" ]);
    proselint = mkPrek true "Lint prose in Markdown / rst / txt." {
      files = "\\.(md|rst|txt)$";
      provides = [ "text.prose" ];
    };
    lychee = mkPrek false "Check Markdown / HTML links (off by default)." {
      files = "\\.(md|html)$";
      provides = [ "docs.link-check" ];
    };
    check-json = mkPrek true "Reject invalid JSON." (covers [ "data.json" ]);
    check-toml = mkPrek true "Reject invalid TOML (syntax)." (covers [ "data.toml" ]);
    taplo-lint = mkPrek true "Lint TOML with taplo lint." (covers [ "data.toml" ]);
    trim-trailing-whitespace = mkPrek true "Strip trailing whitespace." {
      excludes = [ "^devenv\\.lock$" ];
      provides = [ "hygiene.trailing-whitespace" ];
    };
    end-of-file-fixer = mkPrek true "Ensure a trailing newline at EOF." {
      excludes = [ "^devenv\\.lock$" ];
      provides = [ "hygiene.eof-newline" ];
    };
    check-added-large-files = mkPrek true "Block unexpectedly large added files." (covers [
      "hygiene.large-files"
    ]);
    check-case-conflicts = mkPrek true "Detect filename case conflicts." (covers [
      "hygiene.case-conflicts"
    ]);
    check-merge-conflicts = mkPrek true "Detect merge conflict markers." (covers [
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
