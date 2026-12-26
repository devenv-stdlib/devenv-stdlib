_:
let
  setup = ''
    set -euo pipefail
    cd "$DEVENV_ROOT"
    # shellcheck disable=SC1091
    . "$DEVENV_ROOT/includes/shell/nix-path.sh"
    ensure_nixpkgs_on_nix_path

    # devenv tasks and act have no TTY; tput/pretty-bats SIGPIPE without TERM.
    export TERM="''${TERM:-dumb}"
    export PYTHONUNBUFFERED=1

    junit_dir="$DEVENV_ROOT/junit"
    report="$DEVENV_ROOT/tests/junit-report.py"
    mkdir -p "$junit_dir"
    status=0
  '';

  batsRunner = ''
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
    # loose objects). Turn it off for every git the tests spawn.
    git_cfg_n="''${GIT_CONFIG_COUNT:-0}"
    export "GIT_CONFIG_KEY_$git_cfg_n=maintenance.auto" \
      "GIT_CONFIG_VALUE_$git_cfg_n=false" GIT_CONFIG_COUNT=$((git_cfg_n + 1))
    # Serial: the suite is not verified under bats --jobs >1.
    bats_log="$junit_dir/bats.log"
    # tap + report-formatter: pretty writes to a pipe and bats-format-junit
    # exits 141 (SIGPIPE) when stdout is not a TTY (CI, act, devenv tasks).
    # Capture TAP (noisy on success); keep --print-output-on-failure in the log.
    if bats --jobs 1 --formatter tap --report-formatter junit --output "$junit_dir" \
      --print-output-on-failure --recursive "$DEVENV_ROOT/tests" >"$bats_log" 2>&1; then
      ok_count="$(grep -c '^ok ' "$bats_log" || true)"
      echo "==> bats: ok ($ok_count tests)"
    else
      status=1
      echo "==> bats: FAILED"
      cat "$bats_log"
    fi
    if [ ! -s "$junit_dir/report.xml" ]; then
      fallback_log="$junit_dir/bats-junit-fallback.log"
      if bats --jobs 1 --formatter junit --recursive "$DEVENV_ROOT/tests" \
        >"$junit_dir/report.xml" 2>"$fallback_log"; then
        :
      else
        status=1
        echo "==> bats junit fallback: FAILED"
        python3 "$report" bats-fallback \
          --input "$junit_dir/report.xml" \
          --log "$fallback_log" || cat "$fallback_log"
      fi
    fi
    python3 "$report" enrich-bats \
      --input "$junit_dir/report.xml" \
      --output "$junit_dir/bats.xml" \
      --root "$DEVENV_ROOT" || true
    rm -f "$junit_dir/report.xml"
  '';
in
{
  scripts.test-devenv-unit.exec =
    setup
    + ''
      # nix-unit suites (main + tools/** + presets/**) via the public task.
      # Private JUnit reporter lives under stdlib/private — do not call it here.
      nix-unit-test || status=1

      echo "==> bats"
    ''
    + batsRunner
    + ''
      echo "==> unit junit reports in $junit_dir"
      exit "$status"
    '';

  # BATS-only (CI runs nix-unit:test separately for dogfood).
  scripts.test-devenv-bats.exec =
    setup
    + batsRunner
    + ''
      exit "$status"
    '';

  tasks."devenv:test-devenv-unit" = {
    exec = "test-devenv-unit";
    # devenv tasks capture stdout by default; stream summaries / failures live.
    showOutput = true;
  };

  tasks."devenv:test-devenv-bats" = {
    exec = "test-devenv-bats";
    showOutput = true;
  };
}
