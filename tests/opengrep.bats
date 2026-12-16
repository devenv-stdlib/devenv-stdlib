#!/usr/bin/env bats
# The opengrep exit contract the hook relies on, with the same flags the hook
# passes (--quiet --severity=ERROR --config): a finding is an error only with
# --error, which tools.opengrep.failOnFindings controls. Skips where the
# scanner is not in the shell (it is opt-in, presets.scanners.opengrep).

setup() {
  command -v opengrep >/dev/null || skip "opengrep not installed"
  WORK="$BATS_TEST_TMPDIR/scan"
  RULE="$BATS_TEST_TMPDIR/rule.yml"
  mkdir -p "$WORK"
  cat >"$RULE" <<'EOF'
rules:
  - id: test-command-new
    languages: [rust]
    severity: ERROR
    message: test finding
    pattern: std::process::Command::new(...)
EOF
  printf 'fn spawn() { std::process::Command::new("true"); }\n' >"$WORK/bad.rs"
  printf 'fn add(a: i32, b: i32) -> i32 { a + b }\n' >"$WORK/good.rs"
}

# The hook's flags, minus the pinned ruleset and the --error switch.
scan() {
  opengrep scan --quiet --severity=ERROR --config "$RULE" "$@"
}

@test "a finding fails the scan" {
  run scan --error "$WORK/bad.rs"
  [ "$status" -ne 0 ]
}

@test "a clean scan passes" {
  run scan --error "$WORK/good.rs"
  [ "$status" -eq 0 ]
}

@test "the opt-out reports the finding without failing" {
  run scan "$WORK/bad.rs"
  [ "$status" -eq 0 ]
  [[ $output == *"test-command-new"* ]]
}
