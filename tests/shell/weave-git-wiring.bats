#!/usr/bin/env bats
# Shell-level checks for stdlib.vcs.weave: render enterShell with nix and run
# it against stub weave/weave-driver binaries.

setup() {
  REPO_DIR="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  command -v nix >/dev/null || skip "nix not installed"
  # shellcheck disable=SC1091
  . "$REPO_DIR/includes/shell/nix-path.sh"
  ensure_nixpkgs_on_nix_path

  TMP="$BATS_TEST_TMPDIR"
  DEVENV_ROOT="$TMP/root"
  STUB_DIR="$TMP/bin"
  WEAVE_LOG="$TMP/weave.log"
  export DEVENV_ROOT WEAVE_LOG
  export PATH="$STUB_DIR:$PATH"

  mkdir -p "$DEVENV_ROOT/.git" "$STUB_DIR"
  : >"$WEAVE_LOG"

  cat >"$STUB_DIR/weave" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$WEAVE_LOG"
case "$*" in
  "setup"|"setup --local") exit 0 ;;
  *) exit 1 ;;
esac
EOF
  cat >"$STUB_DIR/weave-driver" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
  chmod +x "$STUB_DIR/weave" "$STUB_DIR/weave-driver"
}

snippet() {
  (
    cd "$REPO_DIR" || exit 1
    nix eval --impure --raw -I devenv4monorepo="$REPO_DIR" --expr "import ./tests/shell/weave-git-snippet.nix { }"
  )
}

@test "git repo: weave setup runs and success notice prints" {
  : >"$WEAVE_LOG"
  run bash -c "$(snippet)" 2>&1
  [ "$status" -eq 0 ]
  grep -qx setup "$WEAVE_LOG"
  [[ "$output" == *"git merge driver configured"* ]]
}

@test "new project: SHA-256 repository is initialized before weave setup" {
  unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
  : >"$WEAVE_LOG"
  rm -rf "$DEVENV_ROOT/.git"
  run bash -c "$(snippet)"
  [ "$status" -eq 0 ]
  [ "$(git -C "$DEVENV_ROOT" rev-parse --show-object-format)" = sha256 ]
  grep -qx setup "$WEAVE_LOG"
}

@test "no .git: weave is not invoked" {
  : >"$WEAVE_LOG"
  rm -rf "$DEVENV_ROOT/.git"
  export GIT_DIR="$TMP/external.git"
  run bash -c "$(snippet)"
  [ "$status" -eq 0 ]
  [ ! -e "$DEVENV_ROOT/.git" ]
  [ ! -s "$WEAVE_LOG" ]
}

@test "missing weave binary: PATH notice and no setup" {
  : >"$WEAVE_LOG"
  rm -f "$STUB_DIR/weave"
  run env PATH="$STUB_DIR:/usr/bin:/bin" bash -c "$(snippet)" 2>&1
  [ "$status" -eq 0 ]
  [ ! -s "$WEAVE_LOG" ]
  [[ "$output" == *"must be on PATH"* ]]
}
