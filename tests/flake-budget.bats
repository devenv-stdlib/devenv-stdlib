#!/usr/bin/env bats

bats_require_minimum_version 1.5.0

@test "CI flake budget measures reruns and gates pull requests" {
  run python3 "$BATS_TEST_DIRNAME/flake-budget.py"
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
}
