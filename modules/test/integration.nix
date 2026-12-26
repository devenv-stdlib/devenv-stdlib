{ pkgs, ... }: {

  scripts.test-devenv-integration.exec = ''
    set -euo pipefail
    cd "$DEVENV_ROOT"
    # shellcheck disable=SC1091
    . "$DEVENV_ROOT/includes/shell/nix-path.sh"
    case ":''${NIX_PATH:-}:" in
      *:nixpkgs=*:) ;;
      *) export NIX_PATH="nixpkgs=${pkgs.path}''${NIX_PATH:+:$NIX_PATH}" ;;
    esac
    ensure_nixpkgs_on_nix_path

    # devenv tasks and act have no TTY; tput/pretty-bats SIGPIPE without TERM.
    export TERM="''${TERM:-dumb}"
    export PYTHONUNBUFFERED=1

    junit_dir="$DEVENV_ROOT/junit"
    report="$DEVENV_ROOT/tests/junit-report.py"
    mkdir -p "$junit_dir"
    status=0

    echo "==> nixosTest"
    # Dedicated integration job (after the unit gate): parallelize dependency builds.
    nix_jobs="$(nproc 2>/dev/null || echo auto)"
    nixos_log="$junit_dir/nixos-test.log"
    if [ -n "''${ACT:-}" ]; then
      echo "skip nixosTest inside act (nested systemd containers require additional privileges)"
      python3 "$report" nixos-test \
        --skipped \
        --status 0 \
        --root "$DEVENV_ROOT" \
        --output "$junit_dir/nixos-test.xml" || true
    elif nix-build -j "$nix_jobs" --no-out-link "$DEVENV_ROOT/tests/integration/default.nix" \
      >"$nixos_log" 2>&1; then
      echo "==> nixosTest: ok"
      python3 "$report" nixos-test \
        --status 0 \
        --log "$nixos_log" \
        --root "$DEVENV_ROOT" \
        --output "$junit_dir/nixos-test.xml" || true
    else
      status=1
      echo "==> nixosTest: FAILED"
      cat "$nixos_log"
      python3 "$report" nixos-test \
        --status 1 \
        --log "$nixos_log" \
        --root "$DEVENV_ROOT" \
        --output "$junit_dir/nixos-test.xml" || true
    fi

    echo "==> generate test.yml"
    sync-language-versions-workflow

    echo "==> actionlint generated workflows"
    fixtures="$(nix-build -j "$nix_jobs" --no-out-link "$DEVENV_ROOT/tests/integration/workflows.nix")"
    mkdir -p "$junit_dir/workflows"
    cp -L "$fixtures"/*.yml "$junit_dir/workflows/"
    if [ -f "$DEVENV_ROOT/.github/workflows/test.yml" ]; then
      actionlint -config-file "$DEVENV_ROOT/.github/actionlint.yaml" \
        "$DEVENV_ROOT/.github/workflows/test.yml" || status=1
    fi
    actionlint -config-file "$DEVENV_ROOT/.github/actionlint.yaml" \
      "$junit_dir/workflows"/*.yml || status=1

    if [ -n "''${ACT:-}" ]; then
      echo "skip act (already inside act)"
    elif [ "$status" -ne 0 ]; then
      echo "skip act (suite already failed)"
    elif [ -n "''${GITHUB_ACTIONS:-}" ]; then
      # Hosted CI already runs the language matrix via reusable test.yml.
      # Nested act only re-validates Docker//nix quirks and races shared volumes.
      echo "skip nested act on GitHub-hosted CI (nixosTest + actionlint only)"
    else
      command -v docker >/dev/null
      echo "==> act image"
      build-act-image
      docker volume create devenv-act-nix >/dev/null
      docker volume create devenv-act-nix-cache >/dev/null
      # Fresh volumes are root-owned; install-nix single-user needs the act UID.
      docker run --rm --user 0 \
        -v devenv-act-nix:/nix \
        -v devenv-act-nix-cache:/home/runner/.cache/nix \
        devenv-act:24.04 \
        chown -R "$(id -u):$(id -g)" /nix /home/runner/.cache/nix
      # TMPDIR/RUNNER_TEMP: install-nix-action uses set -u and expands RUNNER_TEMP
      # when TMPDIR is unset (cachix/install-nix-action#197).
      # Explicit GitHub tokens: nested act + mise (debtmap) need a real value;
      # name-only --env lets act inject an empty/dummy secret → 401 / rate-limit 403.
      # shellcheck disable=SC1091
      . "$DEVENV_ROOT/modules/test/act-github-env.sh"
      trap act_github_token_cleanup EXIT
      trap 'exit 130' INT
      trap 'exit 143' TERM
      trap 'exit 129' HUP
      act_github_token_prepare
      act_opts="--user runner --env HOME=/home/runner --env TMPDIR=/tmp --env RUNNER_TEMP=/tmp --env RUNNER_TOOL_CACHE=/tmp/toolcache -v devenv-act-nix:/nix -v devenv-act-nix-cache:/home/runner/.cache/nix"
      if [ -n "$ACT_GITHUB_TOKEN_OPTS" ]; then
        act_opts="$act_opts $ACT_GITHUB_TOKEN_OPTS"
      fi
      # act --concurrent-jobs 1 only bounds whole jobs: every matrix cell of a job
      # still starts at once on the shared /nix volume (ENOSPC, `chown -R /nix`
      # racing another cell's install-nix). Enumerate cells from a dry run and
      # pin every matrix key so each act invocation runs exactly one cell.
      # Require a non-empty matrix object — a bare jobID line would re-expand
      # every cell in parallel.
      act_platforms=(
        -P ubuntu-24.04=devenv-act:24.04
        -P ubuntu-26.04=devenv-act:24.04
        -P ubuntu-24.04-arm=devenv-act:24.04
        -P ubuntu-26.04-arm=devenv-act:24.04
      )
      run_act_serial() {
        local workflow=$1
        local job filters
        local act_log
        local cells
        cells="$(
          act workflow_call -W "$workflow" -n --json --pull=false \
            "''${act_platforms[@]}" 2>/dev/null \
            | jq -r 'select(.jobID != null and ((.matrix // {}) | length) > 0)
                | [.jobID, (.matrix | to_entries | map("--matrix=\(.key):\(.value)") | join(" "))]
                | join(" ")' \
            | sort -u
        )"
        if [ -z "$cells" ]; then
          # Matrix-less jobs (e.g. no-language-matrix fixtures): one -j per id.
          cells="$(
            act -W "$workflow" -l --pull=false \
              "''${act_platforms[@]}" 2>/dev/null \
              | awk 'NR > 1 && $2 != "" && $2 != "ID" { print $2 }' | sort -u
          )"
        fi
        while read -r job filters; do
          [ -n "$job" ] || continue
          act_log="$junit_dir/act-$job.log"
          echo "==> act -j $job $filters ($workflow)"
          # shellcheck disable=SC2086
          if act workflow_call \
            --pull=false \
            --concurrent-jobs 1 \
            "''${ACT_GITHUB_TOKEN_ARGS[@]}" \
            --container-options "$act_opts" \
            -j "$job" $filters \
            -W "$workflow" \
            "''${act_platforms[@]}" \
            >"$act_log" 2>&1; then
            echo "==> act -j $job: ok"
          else
            echo "==> act -j $job: FAILED"
            cat "$act_log"
            return 1
          fi
        done <<< "$cells"
      }
      if [ -f "$DEVENV_ROOT/.github/workflows/test.yml" ]; then
        echo "==> act .github/workflows/test.yml"
        run_act_serial "$DEVENV_ROOT/.github/workflows/test.yml" || status=1
      fi
      echo "==> act generated python matrix"
      run_act_serial "$junit_dir/workflows/python.yml" || status=1
      act_github_token_cleanup
    fi

    # Additive per-tool / per-preset integration suites (nix-build each default.nix).
    # Main cross-cutting nixosTest above stays in tests/integration/.
    echo "==> owner integration suites"
    while IFS= read -r suite; do
      [ -n "$suite" ] || continue
      rel="''${suite#"$DEVENV_ROOT"/}"
      # `--` for `/`, the same slug as nix-unit.nix: tools/a-b and tools/a/b
      # must not share a log file.
      slug="$(printf '%s' "''${rel%/tests/integration/default.nix}" | sed 's|/|--|g')"
      echo "==> nix-build ($rel)"
      owner_log="$junit_dir/integration-$slug.log"
      if nix-build -j "$nix_jobs" --no-out-link "$suite" >"$owner_log" 2>&1; then
        echo "==> owner integration ($rel): ok"
      else
        status=1
        echo "==> owner integration ($rel): FAILED"
        cat "$owner_log"
      fi
    done < <(
      # Same rules as tests/lib/discover-suites.nix: stop at the first tests/
      # directory (do not run nested fixture integration suites under tests/).
      while IFS= read -r tests_dir; do
        [ -n "$tests_dir" ] || continue
        f="$tests_dir/integration/default.nix"
        [ -f "$f" ] && printf '%s\n' "$f"
      done < <(
        find "$DEVENV_ROOT/tools" "$DEVENV_ROOT/presets" \
          \( -name '_*' -prune \) -o \
          \( -type d -name tests -prune -print \) \
          | sort
      )
    )

    echo "==> integration junit reports in $junit_dir"
    exit "$status"
  '';

  tasks."devenv:test-devenv-integration" = {
    exec = "test-devenv-integration";
    showOutput = true;
  };
}
