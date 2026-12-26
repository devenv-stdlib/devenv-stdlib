#!/usr/bin/env bats
# Behavioral checks for the generated-file writers (stdlib/generate.nix).
# Renders each writer with nix-instantiate and runs it against a scratch root:
# parse, write, idempotence, dry-run, mode preservation, argument rejection.

bats_require_minimum_version 1.5.0

setup() {
  REPO_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  command -v nix-instantiate >/dev/null || skip "nix-instantiate not installed"
  # The writers only need lib; resolve it from NIXPKGS_LIB or the search path.
  # Inside a consumer shell <nixpkgs> may be absent, so skip instead of failing.
  if [ -z "${NIXPKGS_LIB:-}" ] && nix-instantiate --eval -E '<nixpkgs/lib>' >/dev/null 2>&1; then
    NIXPKGS_LIB="<nixpkgs/lib>"
  fi
  [ -n "${NIXPKGS_LIB:-}" ] || skip "nixpkgs lib not available (set NIXPKGS_LIB or NIX_PATH)"
  export NIXPKGS_LIB
  ROOT="$BATS_TEST_TMPDIR/root"
  mkdir -p "$ROOT"
  export DEVENV_ROOT="$ROOT"
  unset DEVENV_STDLIB_DRY_RUN || true
  SRC="$BATS_TEST_TMPDIR/src.txt"
  printf 'hello\n' >"$SRC"
  render "$SRC" "out.txt" >"$BATS_TEST_TMPDIR/sync.sh"
  renderNewline "out.txt" >"$BATS_TEST_TMPDIR/newline.sh"
  bash -n "$BATS_TEST_TMPDIR/sync.sh"
  bash -n "$BATS_TEST_TMPDIR/newline.sh"
}

# render <storePath> <relPath>: the copy writer, as shell.
render() {
  nix-instantiate --eval --json -E "
    let
      lib = import ${NIXPKGS_LIB};
      generate = import \"${REPO_DIR}/stdlib/generate.nix\" { inherit lib; };
    in
    generate.mkSyncFileExec { storePath = \"$1\"; relPath = \"$2\"; }
  " | python3 -c 'import json,sys; print(json.load(sys.stdin), end="")'
}

# renderNewline <relPath>: the ensure-newline writer, as shell.
renderNewline() {
  nix-instantiate --eval --json -E "
    let
      lib = import ${NIXPKGS_LIB};
      generate = import \"${REPO_DIR}/stdlib/generate.nix\" { inherit lib; };
    in
    generate.mkEnsureTrailingNewlineExec { relPath = \"$1\"; }
  " | python3 -c 'import json,sys; print(json.load(sys.stdin), end="")'
}

@test "copy writer writes, then is idempotent" {
  run bash "$BATS_TEST_TMPDIR/sync.sh"
  [ "$status" -eq 0 ]
  [ "$output" = "wrote out.txt" ]
  [ "$(cat "$ROOT/out.txt")" = "hello" ]
  run bash "$BATS_TEST_TMPDIR/sync.sh"
  [ "$status" -eq 0 ]
  [ "$output" = "up to date: out.txt" ]
}

@test "copy writer creates a readable file (umask mode, not mktemp 600)" {
  run bash "$BATS_TEST_TMPDIR/sync.sh"
  [ "$status" -eq 0 ]
  [ -r "$ROOT/out.txt" ]
  # 0666 minus the umask has the read bits for group/other under a 022 umask.
  mode="$(stat -c '%a' "$ROOT/out.txt")"
  [ "${mode: -1}" != "0" ] || [ "${mode: -2:1}" != "0" ]
}

@test "copy writer keeps an existing target's mode" {
  touch "$ROOT/out.txt"
  chmod 755 "$ROOT/out.txt"
  run bash "$BATS_TEST_TMPDIR/sync.sh"
  [ "$status" -eq 0 ]
  [ "$(stat -c '%a' "$ROOT/out.txt")" = "755" ]
}

@test "copy writer --dry-run reports stale, exits 1 and does not write" {
  printf 'old\n' >"$ROOT/out.txt"
  run bash "$BATS_TEST_TMPDIR/sync.sh" --dry-run
  [ "$status" -eq 1 ]
  [ "$output" = "$(printf 'stale: out.txt\n--- out.txt (current)\n+++ out.txt (generated)\n@@ -1 +1 @@\n-old\n+hello')" ]
  [ "$(cat "$ROOT/out.txt")" = "old" ]
}

@test "copy writer DEVENV_STDLIB_DRY_RUN=1 is the same as --dry-run" {
  printf 'old\n' >"$ROOT/out.txt"
  DEVENV_STDLIB_DRY_RUN=1 run bash "$BATS_TEST_TMPDIR/sync.sh"
  [ "$status" -eq 1 ]
  [ "$output" = "$(printf 'stale: out.txt\n--- out.txt (current)\n+++ out.txt (generated)\n@@ -1 +1 @@\n-old\n+hello')" ]
}

@test "copy writer rejects an unknown option and a positional argument" {
  run bash "$BATS_TEST_TMPDIR/sync.sh" --bogus
  [ "$status" -eq 2 ]
  [[ $output == *"unknown option: --bogus"* ]]
  run bash "$BATS_TEST_TMPDIR/sync.sh" positional
  [ "$status" -eq 2 ]
  [[ $output == *"unexpected argument: positional"* ]]
}

@test "ensure-newline writer appends the missing newline, then is idempotent" {
  printf 'no newline' >"$ROOT/out.txt"
  run bash "$BATS_TEST_TMPDIR/newline.sh"
  [ "$status" -eq 0 ]
  [ "$output" = "wrote out.txt" ]
  [ "$(od -An -c "$ROOT/out.txt" | tr -d ' \n')" = "nonewline\n" ]
  run bash "$BATS_TEST_TMPDIR/newline.sh"
  [ "$status" -eq 0 ]
  [ "$output" = "up to date: out.txt" ]
}

@test "ensure-newline writer treats an empty file as up to date" {
  : >"$ROOT/out.txt"
  run bash "$BATS_TEST_TMPDIR/newline.sh"
  [ "$status" -eq 0 ]
  [ "$output" = "up to date: out.txt" ]
  [ ! -s "$ROOT/out.txt" ]
}

@test "ensure-newline writer fails on a missing file (write mode) and dry-run" {
  run bash "$BATS_TEST_TMPDIR/newline.sh"
  [ "$status" -eq 1 ]
  [[ $output == *"missing: out.txt"* ]]
  run bash "$BATS_TEST_TMPDIR/newline.sh" --dry-run
  [ "$status" -eq 1 ]
  [ "$output" = "stale: out.txt" ]
}

@test "ensure-newline writer keeps an existing target's mode" {
  printf 'x' >"$ROOT/out.txt"
  chmod 640 "$ROOT/out.txt"
  run bash "$BATS_TEST_TMPDIR/newline.sh"
  [ "$status" -eq 0 ]
  [ "$(stat -c '%a' "$ROOT/out.txt")" = "640" ]
}

@test "copy writer without a source fails instead of reporting stale forever" {
  render "" "out.txt" >"$BATS_TEST_TMPDIR/sync-nosrc.sh"
  run bash "$BATS_TEST_TMPDIR/sync-nosrc.sh"
  [ "$status" -eq 1 ]
  [[ $output == *"no source for out.txt"* ]]
}
