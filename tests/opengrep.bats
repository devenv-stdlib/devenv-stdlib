#!/usr/bin/env bats
# Proves each local Opengrep rule flags its positive fixture and leaves its
# negative fixture alone. Needs the opengrep binary, which the opt-in scanner
# preset (presets.scanners.opengrep) puts in PATH.

bats_require_minimum_version 1.5.0

setup() {
  REPO_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  RULES="$REPO_DIR/tools/scanners/opengrep/rules"
  FIXTURES="$RULES/tests"
  command -v opengrep >/dev/null || skip "opengrep not in PATH (enable presets.scanners.opengrep)"
  command -v jq >/dev/null || skip "jq not in PATH"
}

# Every rule id the local ruleset declares.
rule_ids() {
  grep -rhoE '^[[:space:]]*- id: [a-z0-9-]+' "$RULES"/*.yml | sed 's/.*id: //'
}

# Check ids Opengrep reports for one fixture file.
findings() {
  opengrep scan --config "$RULES" --json --quiet "$1" 2>/dev/null |
    jq -r '.results[]?.check_id'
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
