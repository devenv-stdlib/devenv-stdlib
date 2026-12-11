#!/usr/bin/env bats
# Shell-level checks for presets/vcs/jj-weave: render the enterShell snippet
# with nix and run it against a stub jj. The nix-unit golden pins the exact
# config text; this pins which branch writes it and which notice prints.

setup() {
  REPO_DIR="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  command -v nix >/dev/null || skip "nix not installed"

  TMP="$BATS_TEST_TMPDIR"
  DEVENV_ROOT="$TMP/root"
  STUB_DIR="$TMP/bin"
  JJ_LOG="$TMP/jj.log"
  JJ_CONFIG_FILE="$TMP/config/repo/config.toml"
  export DEVENV_ROOT JJ_LOG JJ_CONFIG_FILE
  export PATH="$STUB_DIR:$PATH"

  mkdir -p "$DEVENV_ROOT" "$STUB_DIR"
  : >"$JJ_LOG"

  # Stub jj: log every call. `config path --repo` prints the config file, or
  # fails when JJ_CONFIG_PATH_FAIL is set; `config set` succeeds silently.
  cat >"$STUB_DIR/jj" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$JJ_LOG"
if [ "$1 $2" = "config path" ]; then
  if [ -n "${JJ_CONFIG_PATH_FAIL:-}" ]; then
    exit 1
  fi
  printf '%s\n' "$JJ_CONFIG_FILE"
fi
EOF
  chmod +x "$STUB_DIR/jj"
}

# The enterShell snippet exactly as the preset renders it.
snippet() {
  nix eval --impure --raw --expr "((import \"$REPO_DIR/presets/vcs/jj-weave/default.nix\" {}).project {}).enterShell"
}

@test "no .jj: nothing is written and no notice is printed" {
  run bash -c "$(snippet)"
  [ "$status" -eq 0 ]
  [ ! -s "$JJ_LOG" ]
  [ -z "$output" ]
}

@test ".jj and a working repo config path: six writes and the success notice" {
  mkdir -p "$DEVENV_ROOT/.jj"
  run bash -c "$(snippet)"
  [ "$status" -eq 0 ]
  [ "$(grep -c '^config set --repo ' "$JJ_LOG")" -eq 6 ]
  grep -qx 'config set --repo ui.merge-editor weave' "$JJ_LOG"
  [ -d "$(dirname "$JJ_CONFIG_FILE")" ]
  [[ "$output" == *"weave is wired as the merge tool"* ]]
}

@test ".jj and a failing repo config path: no writes and the failure notice" {
  mkdir -p "$DEVENV_ROOT/.jj"
  export JJ_CONFIG_PATH_FAIL=1
  run bash -c "$(snippet)"
  [ "$status" -eq 0 ]
  ! grep -q '^config set ' "$JJ_LOG"
  [[ "$output" == *"could not locate the repo config"* ]]
}
