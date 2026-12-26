# Residual git-hooks / prek checks — secret scanning, commit-msg, hygiene,
# and other tools that are a poor fit for treefmt. Formatters and file
# linters that treefmt-nix supports live under options.linters.* and lower
# into devenv's treefmt integration (modules/linters + git-hooks.hooks.treefmt).
#
# Package-backed hooks also require `pkgs.<name>` (or writeShellScriptBin for
# lychee's retry wrapper). Gate on both enable and package presence so the
# published `devenv.load` path stays evaluable in unit fixtures that stub pkgs;
# a real shell pulls those packages from modules/packages / nixpkgs.
{
  pkgs,
  lib,
  config,
  stdlib,
  ...
}:
let
  cfg = config.linters;
  lintersLib = stdlib.linters;
  hasPkg = name: pkgs ? ${name};
in
{
  # Vendored skills / agent integration / Spec Kit scaffold — not ours to lint or reflow.
  # .agents/skills: installed by the skills:install task (skills/ declarations + skills.lock.json)
  # .cursor/skills: Spec Kit cursor-agent skills
  # .opencode: Spec Kit OpenCode commands (kept for migrate)
  # .specify/{scripts,templates,workflows,integrations}: Spec Kit upstream scaffold
  # stdlib/gitignore/templates: github/gitignore data, copied verbatim
  git-hooks.excludes = [
    "^\\.agents/skills/"
    "^\\.cursor/skills/"
    "^\\.opencode/"
    "^\\.specify/(scripts|templates|workflows|integrations)/"
    "^stdlib/gitignore/templates/"
  ];

  assertions = lib.flatten [
    (lib.optional (cfg.commitlint.enable && !hasPkg "commitlint") {
      assertion = false;
      message = stdlib."assert".messages."MSG-PKGS".format {
        name = "commitlint";
        pkg = "commitlint";
      };
    })
    (lib.optional (cfg.proselint.enable && !hasPkg "proselint") {
      assertion = false;
      message = stdlib."assert".messages."MSG-PKGS".format {
        name = "proselint";
        pkg = "proselint";
      };
    })
    (lib.optional (cfg.vale.enable && !hasPkg "vale") {
      assertion = false;
      message = stdlib."assert".messages."MSG-PKGS".format {
        name = "vale";
        pkg = "vale";
      };
    })
    (lib.optional (cfg.harper.enable && !hasPkg "harper") {
      assertion = false;
      message = stdlib."assert".messages."MSG-PKGS".format {
        name = "harper";
        pkg = "harper";
      };
    })
    (lib.optional (cfg."taplo-lint".enable && !hasPkg "taplo") {
      assertion = false;
      message = stdlib."assert".messages."MSG-PKGS".format {
        name = "taplo-lint";
        pkg = "taplo";
      };
    })
    (lib.optional (cfg.gitleaks.enable && !hasPkg "gitleaks") {
      assertion = false;
      message = stdlib."assert".messages."MSG-PKGS".format {
        name = "gitleaks";
        pkg = "gitleaks";
      };
    })
    (lib.optional (cfg.trivy.enable && !hasPkg "trivy") {
      assertion = false;
      message = stdlib."assert".messages."MSG-PKGS".format {
        name = "trivy";
        pkg = "trivy";
      };
    })
    (lib.optional (cfg.lychee.enable && !(hasPkg "lychee" && pkgs ? writeShellScriptBin)) {
      assertion = false;
      message = stdlib."assert".messages."MSG-PKGS".format {
        name = "lychee";
        pkg = if hasPkg "lychee" then "writeShellScriptBin" else "lychee";
      };
    })
  ];

  git-hooks.hooks = {
    commitlint = lib.mkIf (cfg.commitlint.enable && hasPkg "commitlint") {
      enable = true;
      name = "commitlint";
      description = "Lint commit messages as Conventional Commits";
      package = pkgs.commitlint;
      entry = "${pkgs.commitlint}/bin/commitlint --edit";
      stages = [ "commit-msg" ];
    };

    proselint = lib.mkIf (cfg.proselint.enable && hasPkg "proselint") {
      enable = true;
      files = "\\.(md|rst|txt)$";
      # Lane-managed memory notes carry generated ids (ULIDs ending in "AM"
      # trip dates_times.am_pm), vale vocabulary files and the harper
      # dictionary are word lists - none is prose we author.
      excludes = [
        "^\\.lane/"
        "^\\.vale/"
        "^\\.harper-dictionary\\.txt$"
      ];
      # git-hooks.nix still calls `proselint FILE`; 0.16 needs `check`.
      entry = "${pkgs.proselint}/bin/proselint check";
    };

    # vale and harper are prose linters for docs projects. The docs.lint preset
    # enables them only when the user opts in and docs are present; vale also
    # needs a project .vale.ini. They are CLI linters that print findings per
    # file, not formatters, so they stay on prek like proselint. Vale reads
    # .vale.ini from the repo root; harper reads its user dictionary unless
    # args pass one.
    vale = lib.mkIf (cfg.vale.enable && hasPkg "vale") {
      enable = true;
      # .md only: vale needs mdx2vast for .mdx and pkgs.vale ships neither.
      files = "\\.md$";
      # Lane notes are generated, not prose we author.
      excludes = [ "^\\.lane/" ];
      # Vendored trees must not be passed to vale at all, hence --glob
      # (a TokenIgnores entry would only silence findings inside a file).
      entry = "${pkgs.vale}/bin/vale --glob='!{.agents/skills,.cursor/skills,.opencode,.specify}/**'";
    };

    harper = lib.mkIf (cfg.harper.enable && hasPkg "harper") {
      enable = true;
      files = "\\.(md|mdx)$";
      # Lane notes are generated, not prose we author.
      excludes = [ "^\\.lane/" ];
      # harper's mainProgram is the harper-ls language server, not the CLI:
      # name the linter binary explicitly. harper-cli does not read
      # .harper.toml (harper-ls config), so this runs harper's default rules.
      # Without --user-dict-path harper-cli reads the user dictionary at
      # ~/.config/harper-ls/dictionary.txt (or its built-in word list when
      # absent); a project dictionary goes through args.
      entry = "${pkgs.harper}/bin/harper-cli lint";
    };

    lychee = lib.mkIf (cfg.lychee.enable && hasPkg "lychee" && pkgs ? writeShellScriptBin) (
      let
        # lychee does not retry reqwest connect failures ("Connection failed" on
        # nixos.org/donate/ in CI). Retry the whole check without excluding hosts.
        flags = "--cache --max-cache-age 2d --exclude '^https://devenv4monorepo\\.github\\.io'";
        lycheeRetry = pkgs.writeShellScriptBin "lychee-ci-retry" ''
          set -eu
          max=4
          n=1
          while true; do
            # Capture in the else branch: after a failed `if` with no else,
            # $? is the if statement's status (0), not the command's.
            if ${lib.getExe pkgs.lychee} ${flags} "$@"; then
              exit 0
            else
              rc=$?
            fi
            if [ "$n" -ge "$max" ]; then
              exit "$rc"
            fi
            sleep $((n * 8))
            n=$((n + 1))
          done
        '';
      in
      {
        # Off by default (linters.lychee.enable). Keep this retry wrapper and lychee.toml.
        enable = true;
        files = "\\.(md|html)$";
        package = pkgs.lychee;
        entry = lib.getExe lycheeRetry;
      }
    );

    check-json = lib.mkIf cfg.check-json.enable {
      enable = true;
    };

    check-toml = lib.mkIf cfg.check-toml.enable {
      enable = true;
    };

    taplo-lint = lib.mkIf (cfg."taplo-lint".enable && hasPkg "taplo") {
      enable = true;
      name = "taplo-lint";
      description = "Lint TOML files with taplo";
      package = pkgs.taplo;
      entry = "${pkgs.taplo}/bin/taplo lint";
      types = [ "toml" ];
    };

    trim-trailing-whitespace = lib.mkIf cfg.trim-trailing-whitespace.enable {
      enable = true;
      excludes = lintersLib.catalog.trim-trailing-whitespace.excludes;
    };

    end-of-file-fixer = lib.mkIf cfg.end-of-file-fixer.enable {
      enable = true;
      excludes = lintersLib.catalog.end-of-file-fixer.excludes;
    };

    check-added-large-files = lib.mkIf cfg.check-added-large-files.enable {
      enable = true;
    };

    check-case-conflicts = lib.mkIf cfg.check-case-conflicts.enable {
      enable = true;
    };

    check-merge-conflicts = lib.mkIf cfg.check-merge-conflicts.enable {
      enable = true;
      args = [ "--assume-in-merge" ];
    };

    gitleaks = lib.mkIf (cfg.gitleaks.enable && hasPkg "gitleaks") {
      enable = true;
      name = "gitleaks";
      description = "Detect hardcoded secrets";
      package = pkgs.gitleaks;
      entry = "${pkgs.gitleaks}/bin/gitleaks protect --staged --redact";
      # git-hooks.nix ships default args for its own gitleaks entry
      # (git --pre-commit …); gitleaks 8 dropped --pre-commit. We replace the
      # entry, so drop the inherited args too.
      args = [ ];
      pass_filenames = false;
    };

    # trivy fs takes exactly one target, so the hook scans the tree instead of
    # the file list. Secret and misconfig scanning are local; the vuln scanner
    # needs the trivy-db and stays in CI. --skip-check-update keeps the
    # misconfig checks on the binary's embedded set, and HIGH/CRITICAL keeps
    # the commit gate free of best-practice noise (run trivy config for all).
    trivy = lib.mkIf (cfg.trivy.enable && hasPkg "trivy") {
      enable = true;
      name = "trivy";
      description = "Scan for secrets and misconfigurations";
      package = pkgs.trivy;
      entry = "${pkgs.trivy}/bin/trivy fs --scanners secret,misconfig --severity HIGH,CRITICAL --exit-code 1 --no-progress --disable-telemetry --skip-version-check --skip-check-update --skip-dirs .git --skip-dirs .devenv --skip-dirs .direnv --skip-dirs .lane --skip-dirs node_modules --skip-dirs target --skip-dirs result .";
      pass_filenames = false;
    };
  };
}
