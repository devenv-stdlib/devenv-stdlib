{ lib, config, ... }:
let
  # Évariste's useful parsers cover Python, TypeScript/JavaScript, C#, Java and
  # Dart. On Nix or Rust sources it maps almost nothing (a Rust repo scanned to
  # 9 nodes / 11 edges, all noise), so install and run it only when a language
  # it understands is enabled.
  evaristeEnabled = config.languages.python.enable || config.languages.typescript.enable;

  # Évariste is a monorepo whose evariste-core package is not on PyPI (PyPI's
  # `evariste` is an unrelated project and evariste-core there is 0.3.1), so
  # the git+https install documented upstream cannot resolve dependencies.
  # Clone and install core before the app into one shared venv instead.
  evaristeInstall = ''
    evariste_home="$HOME/.local/share/evariste"
    if [ ! -x "$evariste_home/venv/bin/evariste-mcp" ]; then
      mkdir -p "$evariste_home" "$HOME/.local/bin"
      if [ -d "$evariste_home/src/.git" ]; then
        git -C "$evariste_home/src" pull --ff-only
      else
        git clone --depth 1 https://github.com/evariste-graph/evariste.git "$evariste_home/src"
      fi
      uv venv "$evariste_home/venv" --allow-existing
      uv pip install --python "$evariste_home/venv/bin/python" "$evariste_home/src/packages/evariste-core"
      uv pip install --python "$evariste_home/venv/bin/python" "$evariste_home/src"
      for b in evariste evariste-mcp evariste-server; do
        ln -sf "$evariste_home/venv/bin/$b" "$HOME/.local/bin/$b"
      done
    fi
  '';
in
{
  name = "devenv4monorepo";

  # cachix/devenv v2.4.0 tagged modules still ship latest-version=2.3.1; align
  # with the release CLI so require_version: true (and the enterShell notice) match.
  devenv.latestVersion = "2.4.0";

  # devenv.cachix.org is already in nix.conf (setup.sh: cachix use devenv;
  # CI: cachix-action). devenv's own pull would add it again and Nix warns.
  cachix.enable = false;

  # Language-matrix CI cells enable languages.javascript via --option without
  # being able to pass list-typed supported.javascript.runtimes on the CLI.
  supported.javascript.runtimes = [ "nodejs" ];
  supported.javascript.nodejs.min = "22";

  # Codespaces / VS Code Dev Containers: writes .devcontainer/devcontainer.json
  # (committed). See https://devenv.sh/integrations/codespaces-devcontainer/
  # Upstream default updateContentCommand is `devenv test`; here that is the
  # full enterTest suite (bats / act), so create only materializes the shell.
  devcontainer.enable = true;
  devcontainer.settings.image = "ghcr.io/cachix/devenv/devcontainer:latest@sha256:124212f0c64aecdfd57acf10c959ae17708afeaf9bd1f7c823f39c5ade20b981";
  devcontainer.settings.updateContentCommand = "devenv shell -- true";

  # Dogfood CI presets (pr-metrics, anti-slop, aletheore, language-matrix,
  # advisories) and catalog / language providers come from bundle/ via
  # modules/devenv.nix → stdlib.devenv.load { presets = [ ../bundle ]; }.
  # Nothing auto-enables (decision 12): turn the composition root on here.
  presets.project.baseline.enable = true;
  stdlib.skills.recommended.enable = true;

  # Dogfood: analyze this repository's own Nix sources with debtmap.
  languages.nix.enable = true;
  stdlib.lang.nix.debtmap = [ "nix" ];

  # docs.link-check: lychee stays off (network flake rate). Waive until a
  # scheduled provider lands.
  stdlib.policy.docs.link-check.waiver =
    "lychee off: network flake rate in CI; revisit with a scheduled provider";

  # Évariste code-graph engine + MCP server. opencode.json runs
  # `evariste mcp --path .` (local scan, no API key); the process below runs
  # the local workbench/API. The zero-arg `evariste-mcp` shim instead talks to
  # the hosted gateway and needs `evariste login --key ...` once.
  tasks."evariste:install" = lib.mkIf evaristeEnabled {
    exec = ''
      set -euo pipefail
      ${evaristeInstall}
    '';
  };

  processes.evariste = lib.mkIf evaristeEnabled {
    exec = ''
      export PATH="$HOME/.local/bin''${PATH:+:$PATH}"
      ${evaristeInstall}
      exec evariste up --no-open --no-wire "''${DEVENV_ROOT:-$PWD}"
    '';
  };

  enterShell = ''
    echo "devenv4monorepo ready: ''${USER:-unknown}@$(uname -n)"

    # Repo-local navi cheats take precedence over any NAVI_PATH already set.
    if [ -d "$DEVENV_ROOT/cheats" ]; then
      export NAVI_PATH="$DEVENV_ROOT/cheats''${NAVI_PATH:+:$NAVI_PATH}"
    fi

    # Rootless Docker is the default for act. CI keeps the runner daemon.
    # shellcheck disable=SC1091
    . "$DEVENV_ROOT/includes/shell/docker-rootless.sh"
    docker_rootless_env

    # Remember merge resolutions and auto-stage them on later conflicts.
    # shellcheck disable=SC1091
    . "$DEVENV_ROOT/includes/shell/ensure-git-rerere.sh"
    ensure_git_rerere

    # Git has no pre-tag hook, so the tag guard lives in reference-transaction,
    # which prek does not manage. Refresh it on every shell entry.
    hooks_dir=$(git rev-parse --git-path hooks 2>/dev/null || true)
    if [ -n "$hooks_dir" ] && [ -f "$DEVENV_ROOT/hooks/reference-transaction" ]; then
      mkdir -p "$hooks_dir"
      install -m 755 "$DEVENV_ROOT/hooks/reference-transaction" "$hooks_dir/reference-transaction"
    fi
  '';

  enterTest = ''
    set -euo pipefail
    command -v git
    command -v gh
    command -v jq
    command -v rg
    command -v fd
    command -v direnv
    command -v nixfmt
    command -v treefmt
    command -v bats
    command -v parallel
    command -v shellcheck
    command -v copier
    command -v debtmap
    # Dogfood-default catalog CLIs (PATH wrappers; pins resolve to Nix packages).
    command -v openspec
    command -v specify
    # Vendored agent skills (namespaced by source owner; Cursor reads the
    # tree, OpenCode scans it recursively).
    test -f "$DEVENV_ROOT/.agents/skills/fission-ai/openspec/SKILL.md"
    test -f "$DEVENV_ROOT/.agents/skills/.openspec-target"
    grep -qx cursor "$DEVENV_ROOT/.agents/skills/.openspec-target"
    grep -qx opencode "$DEVENV_ROOT/.agents/skills/.openspec-target"
    test -f "$DEVENV_ROOT/.agents/skills/github/speckit-specify/SKILL.md"
    test -f "$DEVENV_ROOT/.cursor/skills/speckit-specify/SKILL.md"
    test -f "$DEVENV_ROOT/.opencode/commands/speckit.specify.md"
    git --version
    jq --version
    mkdir -p "''${HOME}/.parallel"
    touch "''${HOME}/.parallel/will-cite"
    # GNU parallel 20260722 (bats --jobs >1 backend) sanitises $XDG_CACHE_HOME and, on
    # its first run on a machine (no ~/.parallel/tmp yet: every CI runner), exports
    # it as "" to the jobs when it was unset. Nix then resolves its cache dir to
    # the relative "nix": stray ./nix tree, `not an absolute path: "nix"` on the
    # first real tarball fetch.
    export XDG_CACHE_HOME="''${XDG_CACHE_HOME:-$HOME/.cache}"
    # git >= 2.55 runs geometric auto-maintenance detached after `git commit`
    # (maintenance.geometric-repack.auto = 100: two loose objects under
    # objects/17 are enough). Dense git commits in throwaway test trees can
    # race geometric auto-maintenance (clone / rmtree while repack deletes
    # loose objects: `failed to copy file …: No such file`,
    # `Directory not empty: '…/.git/objects'`). Turn it off for every git the
    # tests spawn, appending to any GIT_CONFIG_* the caller already set.
    git_cfg_n="''${GIT_CONFIG_COUNT:-0}"
    export "GIT_CONFIG_KEY_$git_cfg_n=maintenance.auto" \
      "GIT_CONFIG_VALUE_$git_cfg_n=false" GIT_CONFIG_COUNT=$((git_cfg_n + 1))
    # Serial: the suite is not verified under bats --jobs >1.
    bats --jobs 1 --print-output-on-failure --recursive "$DEVENV_ROOT/tests"
  '';
}
