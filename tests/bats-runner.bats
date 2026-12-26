#!/usr/bin/env bats
# Runs both generated BATS runner scripts against a stubbed BATS command.

setup() {
  command -v nix-instantiate >/dev/null || skip "nix-instantiate not installed"
  REPO_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  FIXTURE="$BATS_TEST_TMPDIR/project"
  BIN="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$FIXTURE/includes/shell" "$FIXTURE/tests" "$FIXTURE/stdlib/private" "$BIN" "$BATS_TEST_TMPDIR/home"
  cp "$REPO_DIR/includes/shell/nix-path.sh" "$FIXTURE/includes/shell/"
  cp "$REPO_DIR/tests/junit-report.py" "$FIXTURE/tests/"
  export DEVENV_ROOT="$FIXTURE"
  export HOME="$BATS_TEST_TMPDIR/home"
  export CALLS="$BATS_TEST_TMPDIR/calls"
  export MODE=success
  export NIX_PATH="nixpkgs=$FIXTURE"
  : >"$CALLS"

  cat >"$BIN/bats" <<'EOF'
#!/usr/bin/env bash
set -eu
xml='<testsuites><testsuite><testcase classname="sample.bats" name="sample"/></testsuite></testsuites>'
if [[ " $* " == *" --formatter tap "* ]]; then
  echo initial >>"$CALLS"
  case "$MODE" in
    success)
      echo 'ok 1 sample'
      printf '%s\n' "$xml" >"$DEVENV_ROOT/junit/report.xml"
      ;;
    failure)
      echo 'not ok 1 sample'
      echo 'initial assertion failure'
      printf '%s\n' "$xml" >"$DEVENV_ROOT/junit/report.xml"
      exit 1
      ;;
    *)
      echo 'initial output without a report'
      if [[ "$MODE" == *initial-failure* ]]; then exit 1; fi
      ;;
  esac
else
  echo fallback >>"$CALLS"
  case "$MODE" in
    missing-success)
      printf '%s\n' "$xml"
      ;;
    long*)
      for ((i = 1; i <= 500; i++)); do
        if ((i == 250)); then
          echo 'Assertion failed: middle diagnostic' >&2
        else
          echo "fallback diagnostic line $i" >&2
        fi
      done
      cat <<'XML'
<testsuites><testsuite><testcase classname="sample.bats" name="sample"><failure type="failure">Assertion failed: expected 3, got 4</failure></testcase></testsuite></testsuites>
XML
      exit 1
      ;;
    *)
      echo 'short fallback failure' >&2
      exit 1
      ;;
  esac
fi
EOF
  cat >"$BIN/nix-unit-test" <<'EOF'
#!/usr/bin/env bash
echo nix-unit >>"$CALLS"
exit "${NIX_UNIT_STATUS:-0}"
EOF
  chmod +x "$BIN/bats" "$BIN/nix-unit-test"
  export PATH="$BIN:$PATH"

  for runner in test-devenv-unit test-devenv-bats; do
    nix-instantiate --eval --strict --json \
      -E "(import $REPO_DIR/modules/test/unit.nix {}).scripts.$runner.exec" \
      | python3 -c 'import json,sys; sys.stdout.write(json.load(sys.stdin))' \
      >"$BATS_TEST_TMPDIR/$runner.sh"
  done
}

run_runner() {
  run bash "$BATS_TEST_TMPDIR/$1.sh"
}

@test "both BATS runners use the initial JUnit report on success" {
  for runner in test-devenv-unit test-devenv-bats; do
    : >"$CALLS"
    run_runner "$runner"
    [ "$status" -eq 0 ]
    [[ "$output" == *"==> bats: ok (1 tests)"* ]]
    [ -s "$FIXTURE/junit/bats.xml" ]
    [ ! -e "$FIXTURE/junit/report.xml" ]
    if [ "$runner" = test-devenv-unit ]; then
      [ "$(cat "$CALLS")" = $'nix-unit\ninitial' ]
    else
      [ "$(cat "$CALLS")" = initial ]
    fi
  done
}

@test "both BATS runners preserve failures when the initial report exists" {
  export MODE=failure
  for runner in test-devenv-unit test-devenv-bats; do
    : >"$CALLS"
    run_runner "$runner"
    [ "$status" -eq 1 ]
    [[ "$output" == *"initial assertion failure"* ]]
    ! grep -q fallback "$CALLS"
  done
}

@test "both BATS runners generate a fallback report and preserve nix-unit failures" {
  export MODE=missing-success
  run_runner test-devenv-bats
  [ "$status" -eq 0 ]
  [ "$(cat "$CALLS")" = $'initial\nfallback' ]
  [ -s "$FIXTURE/junit/bats.xml" ]

  export NIX_UNIT_STATUS=1
  run_runner test-devenv-unit
  [ "$status" -eq 1 ]
  [ -s "$FIXTURE/junit/bats.xml" ]
}

@test "both BATS runners fail when the fallback fails" {
  export MODE=missing-failure
  for runner in test-devenv-unit test-devenv-bats; do
    run_runner "$runner"
    [ "$status" -eq 1 ]
    [[ "$output" == *"==> bats junit fallback: FAILED"* ]]
    [[ "$output" == *"short fallback failure"* ]]
  done
}

@test "both BATS runners bound fallback output and preserve assertion failures" {
  for mode in long long-initial-failure; do
    export MODE="$mode"
    for runner in test-devenv-unit test-devenv-bats; do
      run_runner "$runner"
      [ "$status" -eq 1 ]
      [[ "$output" == *"fallback diagnostic line 1"* ]]
      [[ "$output" == *"Assertion failed: middle diagnostic"* ]]
      [[ "$output" == *"fallback diagnostic line 500"* ]]
      [[ "$output" == *"Assertion failed: expected 3, got 4"* ]]
      [[ "$output" == *"lines omitted"* ]]
      [ "$(wc -l <"$FIXTURE/junit/bats-junit-fallback.log")" -eq 500 ]
      [ "$(cat "$FIXTURE/junit/bats.log")" = 'initial output without a report' ]
      [ "$(printf '%s\n' "$output" | wc -l)" -lt 200 ]
      grep -q 'Assertion failed: expected 3, got 4' "$FIXTURE/junit/bats.xml"
    done
  done
}

@test "BATS fallback output handles very long lines" {
  python3 - "$FIXTURE/junit" <<'PY'
import sys
from pathlib import Path
d = Path(sys.argv[1])
d.mkdir(parents=True, exist_ok=True)
(d / "long.log").write_text("x" * 30000 + "\n")
PY
  run python3 "$REPO_DIR/tests/junit-report.py" bats-fallback \
    --input "$FIXTURE/junit/missing.xml" --log "$FIXTURE/junit/long.log"
  [ "$status" -eq 0 ]
  [[ "$output" == *"output truncated"* ]]
  [ "${#output}" -lt 13000 ]
}
