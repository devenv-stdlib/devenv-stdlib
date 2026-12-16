#!/usr/bin/env bats
# Two contracts for the opengrep hook: the exit contract it relies on (same
# flags the hook passes: --quiet --severity=ERROR --config; a finding is an
# error only with --error, which tools.opengrep.failOnFindings controls), and
# the local rules (each one flags its positive fixture and leaves its negative
# fixture alone). Skips where the scanner is not in the shell: it is opt-in
# (presets.scanners.opengrep).

bats_require_minimum_version 1.5.0

setup() {
  command -v opengrep >/dev/null || skip "opengrep not installed (enable presets.scanners.opengrep)"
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
  REPO_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  RULES="$REPO_DIR/tools/scanners/opengrep/rules"
  FIXTURES="$RULES/tests"
}

# The hook's flags, minus the pinned ruleset and the --error switch.
scan() {
  opengrep scan --quiet --severity=ERROR --config "$RULE" "$@"
}

# Every rule id the local ruleset declares.
rule_ids() {
  grep -rhoE '^[[:space:]]*- id: [a-z0-9-]+' "$RULES"/*.yml | sed 's/.*id: //'
}

# Check ids Opengrep reports for one fixture file.
findings() {
  command -v jq >/dev/null || skip "jq not in PATH"
  opengrep scan --config "$RULES" --json --quiet "$1" 2>/dev/null |
    jq -r '.results[]?.check_id'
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

@test "every local rule has a positive and a negative fixture" {
  missing=()
  for id in $(rule_ids); do
    [ -n "$(find "$FIXTURES/$id" -maxdepth 1 -name 'positive.*' ! -name '*.txt' 2>/dev/null)" ] ||
      missing+=("$id:positive")
    [ -n "$(find "$FIXTURES/$id" -maxdepth 1 -name 'negative.*' ! -name '*.txt' 2>/dev/null)" ] ||
      missing+=("$id:negative")
  done
  [ "${#missing[@]}" -eq 0 ] || fail "missing fixtures: ${missing[*]}"
}

@test "positive fixtures are flagged and negative fixtures are not" {
  failed=()
  for dir in "$FIXTURES"/*/; do
    id="$(basename "$dir")"
    for kind in positive negative; do
      file="$(find "$dir" -maxdepth 1 -name "$kind.*" ! -name '*.txt' | head -n 1)"
      [ -n "$file" ] || continue
      hits="$(findings "$file" | grep -cE "(^|\\.)${id}$" || true)"
      if [ "$kind" = positive ] && [ "$hits" -eq 0 ]; then
        failed+=("$id: positive fixture not flagged")
      elif [ "$kind" = negative ] && [ "$hits" -ne 0 ]; then
        failed+=("$id: negative fixture flagged")
      fi
    done
  done
  [ "${#failed[@]}" -eq 0 ] || fail "${failed[*]}"
}
