#!/usr/bin/env bats
# modules/hooks/import-guard.py: who may name stdlib/ by path, and leaves
# staying inside tools/ or presets/. Each case builds a small tree.

bats_require_minimum_version 1.5.0

setup() {
  command -v python3 >/dev/null || skip "python3 not installed"
  REPO_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  GUARD="$REPO_DIR/modules/hooks/import-guard.py"
  TREE=$(mktemp -d)
  ALLOW="$TREE/allow.txt"
  : >"$ALLOW"
}

teardown() {
  rm -rf "$TREE"
}

# put <path> <content>: write one file of the tree.
put() {
  mkdir -p "$TREE/$(dirname "$1")"
  printf '%s\n' "$2" >"$TREE/$1"
}

# guard <file>...: check the given files of the tree.
guard() {
  run python3 "$GUARD" --root "$TREE" --allow "$ALLOW" "$@"
}

@test "the repository itself passes" {
  run python3 "$GUARD" --root "$REPO_DIR" --allow "$REPO_DIR/modules/hooks/import-guard-tests.txt"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "a module that imports a file under stdlib/ is rejected" {
  put modules/a.nix '{ lib, ... }: import ../stdlib/tool.nix { inherit lib; }'
  guard modules/a.nix
  [ "$status" -eq 1 ]
  [[ $output == *"modules/a.nix:1: names stdlib/ by path (../stdlib/tool.nix)"* ]]
}

@test "importing the stdlib directory itself is rejected" {
  put modules/a.nix '{ lib, ... }: import ../stdlib { inherit lib; }'
  guard modules/a.nix
  [ "$status" -eq 1 ]
  [[ $output == *"(../stdlib)"* ]]
}

@test "the search-path form is rejected" {
  put modules/a.nix '{ lib, ... }: import <devenv4monorepo/stdlib> { inherit lib; }'
  put modules/b.nix '{ lib, ... }: import <devenv4monorepo/stdlib/devenv.nix> { inherit lib; }'
  guard modules/a.nix modules/b.nix
  [ "$status" -eq 1 ]
  [[ $output == *"modules/a.nix:1:"*"<devenv4monorepo/stdlib>"* ]]
  [[ $output == *"modules/b.nix:1:"*"<devenv4monorepo/stdlib/devenv.nix>"* ]]
}

@test "the directory named in a string is rejected" {
  put modules/a.nix '{ lib, root, ... }: import (root + "/stdlib") { inherit lib; }'
  put modules/b.nix '{ lib, root, ... }: import "${root}/stdlib/tool.nix" { inherit lib; }'
  guard modules/a.nix modules/b.nix
  [ "$status" -eq 1 ]
  [[ $output == *"modules/a.nix:1:"* ]]
  [[ $output == *"modules/b.nix:1:"* ]]
}

@test "stdlib/ and flake.nix may name stdlib/ by path" {
  put stdlib/default.nix '{ lib }: import ./tool.nix { inherit lib; }'
  put stdlib/ci/default.nix '{ lib }: import ../tool.nix { inherit lib; }'
  put flake.nix '{ outputs = inputs: { lib = import ./stdlib { inherit (inputs.nixpkgs) lib; }; }; }'
  guard stdlib/default.nix stdlib/ci/default.nix flake.nix
  [ "$status" -eq 0 ]
}

@test "a test may name stdlib/ only when it is listed" {
  put tests/unit/a.nix '{ lib, ... }: import ../../stdlib { inherit lib; }'
  guard tests/unit/a.nix
  [ "$status" -eq 1 ]
  [[ $output == *"tests/unit/a.nix:1:"*"allow.txt"* ]]

  echo tests/unit/a.nix >"$ALLOW"
  guard tests/unit/a.nix
  [ "$status" -eq 0 ]
}

@test "a path that only looks like stdlib is not a reference" {
  # ./stdlib from tests/unit/ is tests/unit/stdlib, and stdlib-discover is another name.
  put tests/unit/default.nix '[ ./. ./stdlib ../fixtures/stdlib-discover ]'
  put modules/a.nix '{ stdlib, ... }: { x = stdlib.version; url = "github:devenv-stdlib/devenv-stdlib"; }'
  guard tests/unit/default.nix modules/a.nix
  [ "$status" -eq 0 ]
}

@test "comments and string text are not code" {
  put modules/a.nix '# see ../stdlib/tool.nix
/* or import ../stdlib here */
{
  note = "read ../stdlib/tool.nix and <devenv4monorepo/stdlib>";
  script = '"''"'
    # renames are added<TAB>deleted<NUL>old
    cat ../stdlib/version.nix
  '"''"';
}'
  guard modules/a.nix
  [ "$status" -eq 0 ]
}

@test "code inside a string interpolation is still code" {
  put modules/a.nix '{
  script = '"''"'
    cat ${../stdlib/version.nix}
  '"''"';
}'
  guard modules/a.nix
  [ "$status" -eq 1 ]
  [[ $output == *"modules/a.nix:3:"*"(../stdlib/version.nix)"* ]]
}

@test "a leaf may not leave its tree" {
  put tools/lang/python/ruff.nix '{ helper = import ../../../modules/helper.nix; }'
  put presets/ci/matrix.nix '{ catalog = ../../modules/languages/catalog.json; }'
  put tools/scan.nix '{ pkgs = import <nixpkgs> { }; }'
  guard tools/lang/python/ruff.nix presets/ci/matrix.nix tools/scan.nix
  [ "$status" -eq 1 ]
  [[ $output == *"tools/lang/python/ruff.nix:1: leaves tools/ (../../../modules/helper.nix is modules/helper.nix)"* ]]
  [[ $output == *"presets/ci/matrix.nix:1: leaves presets/ (../../modules/languages/catalog.json is modules/languages/catalog.json)"* ]]
  [[ $output == *"tools/scan.nix:1: leaves tools/ (<nixpkgs> is a search path)"* ]]
}

@test "a leaf may name paths inside its own tree" {
  put presets/python/supported.nix '{ lib, ... }: import ../_shared/unique-list.nix { inherit lib; }'
  put presets/ci/github_actions/pr-metrics.nix '{ lib, ... }: import ./pr-metrics/_workflow-text.nix { inherit lib; }'
  put tools/lang/python/ruff.nix '{ config = ../../shared/ruff.toml; }'
  guard presets/python/supported.nix presets/ci/github_actions/pr-metrics.nix tools/lang/python/ruff.nix
  [ "$status" -eq 0 ]
}

@test "a test beside a leaf is not a leaf" {
  put tools/cache/demo/tests/unit/default.nix 'import <devenv4monorepo/tests/lib/suite.nix> { }'
  guard tools/cache/demo/tests/unit/default.nix
  [ "$status" -eq 0 ]
}

@test "the list of tests is kept honest" {
  put tests/unit/a.nix '{ lib, ... }: import ../../stdlib { inherit lib; }'
  put tests/unit/b.nix '{ lib, ... }: lib'
  put modules/c.nix '{ lib, ... }: import ../stdlib { inherit lib; }'

  # An entry whose file is gone.
  printf '%s\n' tests/unit/a.nix tests/unit/gone.nix >"$ALLOW"
  guard tests/unit/a.nix
  [ "$status" -eq 1 ]
  [[ $output == *"tests/unit/gone.nix does not exist"* ]]

  # An entry that no longer names stdlib/.
  printf '%s\n' tests/unit/a.nix tests/unit/b.nix >"$ALLOW"
  guard tests/unit/a.nix
  [ "$status" -eq 1 ]
  [[ $output == *"tests/unit/b.nix no longer names stdlib/ by path"* ]]

  # An entry that is not a test does not buy an exception.
  printf '%s\n' modules/c.nix tests/unit/a.nix >"$ALLOW"
  guard modules/c.nix
  [ "$status" -eq 1 ]
  [[ $output == *"modules/c.nix is not a test"* ]]
  [[ $output == *"modules/c.nix:1: names stdlib/ by path"* ]]

  # Unsorted.
  put tests/unit/z.nix '{ lib, ... }: import ../../stdlib { inherit lib; }'
  printf '%s\n' tests/unit/z.nix tests/unit/a.nix >"$ALLOW"
  guard tests/unit/a.nix
  [ "$status" -eq 1 ]
  [[ $output == *"keep the entries sorted"* ]]
}

@test "with no file arguments every tracked nix file is checked" {
  put modules/a.nix '{ lib, ... }: import ../stdlib { inherit lib; }'
  put modules/untracked.nix '{ lib, ... }: import ../stdlib { inherit lib; }'
  git -C "$TREE" init -q
  git -C "$TREE" add modules/a.nix
  run python3 "$GUARD" --root "$TREE" --allow "$ALLOW"
  [ "$status" -eq 1 ]
  [[ $output == *"modules/a.nix:1:"* ]]
  [[ $output != *"untracked.nix"* ]]
}
