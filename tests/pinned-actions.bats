#!/usr/bin/env bats
# modules/hooks/pinned-actions.py: immutable references in GitHub workflows.

bats_require_minimum_version 1.5.0

setup() {
  PY="${PINNED_ACTIONS_PYTHON:-python3}"
  command -v "$PY" >/dev/null || skip "python3 not installed"
  "$PY" -c 'import yaml' 2>/dev/null || skip "PyYAML not installed"
  REPO_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  CHECK="$REPO_DIR/modules/hooks/pinned-actions.py"
  TREE=$(mktemp -d)
  mkdir -p "$TREE/.github/workflows"
}

teardown() {
  rm -rf "$TREE"
}

check_workflow() {
  printf '%s\n' "$1" >"$TREE/.github/workflows/test.yml"
  run bash -c 'cd "$1" && "$3" "$2" .github/workflows/test.yml' _ "$TREE" "$CHECK" "$PY"
}

@test "the repository workflows and generators are pinned" {
  cd "$REPO_DIR"
  run "$PY" "$CHECK"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "pinned actions, local workflows, and digest-pinned containers pass" {
  check_workflow "$(cat <<'EOF'
jobs:
  local:
    uses: ./.github/workflows/other.yml
  build:
    steps:
      - uses: actions/checkout@11d5960a326750d5838078e36cf38b85af677262 # v4
      - uses: ./
      - uses: docker://alpine@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
      - run: |
          echo "uses: actions/checkout@v4"
EOF
)"
  [ "$status" -eq 0 ]
}

@test "tag, branch, short SHA, and dynamic action references fail" {
  for ref in actions/checkout@v4 actions/checkout@main actions/checkout@11d5960 actions/checkout '${{ matrix.action }}' docker://alpine:latest; do
    check_workflow "jobs:
  build:
    steps:
      - uses: \"$ref\""
    [ "$status" -eq 1 ]
    [[ $output == *".github/workflows/test.yml:4: unpinned uses:"* ]]
  done
}

@test "unpinned reusable workflows and flow-style steps fail" {
  check_workflow 'jobs:
  call:
    uses: owner/repo/.github/workflows/test.yml@main
  build:
    steps: [{uses: actions/checkout@v4}]'
  [ "$status" -eq 1 ]
  [[ $output == *"owner/repo/.github/workflows/test.yml@main"* ]]
  [[ $output == *"actions/checkout@v4"* ]]
}

@test "duplicate keys and invalid YAML fail" {
  check_workflow 'jobs:
  build:
    steps:
      - uses: actions/checkout@v4
        uses: actions/checkout@11d5960a326750d5838078e36cf38b85af677262'
  [ "$status" -eq 1 ]
  [[ $output == *"duplicate key"* ]]
  check_workflow 'jobs: ['
  [ "$status" -eq 1 ]
  [[ $output == *"invalid YAML"* ]]
}

@test "composite actions and workflow generators are checked" {
  cd "$TREE"
  cat >action.yaml <<'EOF'
runs:
  using: composite
  steps:
    - uses: actions/checkout@v4
EOF
  run "$PY" "$CHECK" action.yaml
  [ "$status" -eq 1 ]
  [[ $output == *"action.yaml:4: unpinned uses:"* ]]

  mkdir -p stdlib/ci/backends
  printf '%s\n' '            - uses: actions/checkout@v4' >stdlib/ci/backends/github_actions.nix
  run "$PY" "$CHECK" stdlib/ci/backends/github_actions.nix
  [ "$status" -eq 1 ]
  [[ $output == *"github_actions.nix:1: unpinned uses:"* ]]
}
