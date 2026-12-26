#!/usr/bin/env bats
# Exercises stdlib/private/gitignore-block.sh: the writer behind the
# stdlib:update-gitignore task. It rewrites only the managed section and
# preserves everything outside it.

setup() {
  REPO_DIR="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  HELPER="$REPO_DIR/stdlib/private/gitignore-block.sh"
  ROOT="$BATS_TEST_TMPDIR/project"
  mkdir -p "$ROOT"
  BLOCK="$BATS_TEST_TMPDIR/block"
}

# block <line>...: write a full block (markers included) to $BLOCK.
block() {
  {
    echo "# >>> devenv-stdlib >>>"
    for line in "$@"; do echo "$line"; done
    echo "# <<< devenv-stdlib <<<"
  } >"$BLOCK"
}

# run_helper [--dry-run]: run the helper against $ROOT/.gitignore.
run_helper() {
  run bash "$HELPER" --root "$ROOT" --path .gitignore --block "$BLOCK" "$@"
}

@test "appends the block and keeps existing content" {
  printf 'mine\ntmp/\n' >"$ROOT/.gitignore"
  block "__pycache__/" "*.log"
  run_helper
  [ "$status" -eq 0 ]
  [ "$output" = "wrote .gitignore" ]
  run cat "$ROOT/.gitignore"
  [ "$output" = "mine
tmp/
# >>> devenv-stdlib >>>
__pycache__/
*.log
# <<< devenv-stdlib <<<" ]
}

@test "adds a trailing newline before appending" {
  printf 'mine' >"$ROOT/.gitignore"
  block "a/"
  run_helper
  [ "$status" -eq 0 ]
  [ "$(cat "$ROOT/.gitignore")" = "mine
# >>> devenv-stdlib >>>
a/
# <<< devenv-stdlib <<<" ]
}

@test "rewrites only the managed section" {
  printf 'before\n# >>> devenv-stdlib >>>\nold/\n# <<< devenv-stdlib <<<\nafter\n' >"$ROOT/.gitignore"
  block "new/"
  run_helper
  [ "$status" -eq 0 ]
  [ "$(cat "$ROOT/.gitignore")" = "before
# >>> devenv-stdlib >>>
new/
# <<< devenv-stdlib <<<
after" ]
}

@test "is idempotent" {
  printf 'mine\n' >"$ROOT/.gitignore"
  block "a/"
  run_helper
  cp "$ROOT/.gitignore" "$BATS_TEST_TMPDIR/first"
  run_helper
  [ "$status" -eq 0 ]
  [ "$output" = "up to date: .gitignore" ]
  run cmp "$BATS_TEST_TMPDIR/first" "$ROOT/.gitignore"
  [ "$status" -eq 0 ]
}

@test "--dry-run reports stale without writing" {
  printf 'mine\n' >"$ROOT/.gitignore"
  block "a/"
  run_helper --dry-run
  [ "$status" -eq 1 ]
  [ "$output" = "stale: .gitignore" ]
  [ "$(cat "$ROOT/.gitignore")" = "mine" ]
}

@test "--dry-run is quiet when current" {
  printf 'mine\n' >"$ROOT/.gitignore"
  block "a/"
  run_helper
  run_helper --dry-run
  [ "$status" -eq 0 ]
  [ "$output" = "up to date: .gitignore" ]
}

@test "creates the file for a non-empty block" {
  block "a/"
  run_helper
  [ "$status" -eq 0 ]
  [ "$(cat "$ROOT/.gitignore")" = "# >>> devenv-stdlib >>>
a/
# <<< devenv-stdlib <<<" ]
}

@test "creates no file for an empty block" {
  block
  run_helper
  [ "$status" -eq 0 ]
  [ ! -e "$ROOT/.gitignore" ]
}

@test "leaves a file without a section alone when the block is empty" {
  printf 'mine\n' >"$ROOT/.gitignore"
  block
  run_helper
  [ "$status" -eq 0 ]
  [ "$(cat "$ROOT/.gitignore")" = "mine" ]
}

@test "honors DEVENV_STDLIB_DRY_RUN" {
  printf 'mine\n' >"$ROOT/.gitignore"
  block "a/"
  DEVENV_STDLIB_DRY_RUN=1 run bash "$HELPER" --root "$ROOT" --path .gitignore --block "$BLOCK"
  [ "$status" -eq 1 ]
  [ "$(cat "$ROOT/.gitignore")" = "mine" ]
}

@test "fails on a malformed section" {
  printf 'mine\n# >>> devenv-stdlib >>>\n' >"$ROOT/.gitignore"
  block "a/"
  run_helper
  [ "$status" -eq 2 ]
  [[ $output == *"malformed managed section"* ]]
  [ "$(cat "$ROOT/.gitignore")" = "mine
# >>> devenv-stdlib >>>" ]
}

@test "fails on a reversed marker pair without touching the file" {
  printf 'user-before\n# <<< devenv-stdlib <<<\nmid\n# >>> devenv-stdlib >>>\nuser-after\n' >"$ROOT/.gitignore"
  cp "$ROOT/.gitignore" "$BATS_TEST_TMPDIR/before"
  block "a/"
  run_helper
  [ "$status" -eq 2 ]
  [[ $output == *"malformed managed section"* ]]
  run cmp "$BATS_TEST_TMPDIR/before" "$ROOT/.gitignore"
  [ "$status" -eq 0 ]
}

@test "rejects an absolute --path" {
  block "a/"
  run bash "$HELPER" --root "$ROOT" --path /etc/.gitignore --block "$BLOCK"
  [ "$status" -eq 2 ]
  [[ $output == *"relative to --root"* ]]
}

@test "rejects a --path with .." {
  block "a/"
  run bash "$HELPER" --root "$ROOT" --path ../escape/.gitignore --block "$BLOCK"
  [ "$status" -eq 2 ]
  [[ $output == *"must not contain '..'"* ]]
  [ ! -e "$BATS_TEST_TMPDIR/escape" ]
}

@test "round-trips shell metacharacters and negations" {
  # shellcheck disable=SC2016 # the point: these must not expand
  block '$RECYCLE.BIN/' '`backtick`' "it's \"quoted\"" 'back\slash' '!keep.me'
  run_helper
  [ "$status" -eq 0 ]
  run cat "$ROOT/.gitignore"
  # shellcheck disable=SC2016
  [ "$output" = '# >>> devenv-stdlib >>>
$RECYCLE.BIN/
`backtick`
it'"'"'s "quoted"
back\slash
!keep.me
# <<< devenv-stdlib <<<' ]
}

@test "keeps CRLF line endings outside the section" {
  printf 'mine\r\n' >"$ROOT/.gitignore"
  block "a/"
  run_helper
  [ "$status" -eq 0 ]
  # The user's line is byte-preserved; the appended section uses LF.
  [ "$(head -c 6 "$ROOT/.gitignore")" = "$(printf 'mine\r\n')" ]
}

@test "writes to a nested path" {
  block "a/"
  run bash "$HELPER" --root "$ROOT" --path sub/dir/.gitignore --block "$BLOCK"
  [ "$status" -eq 0 ]
  [ -f "$ROOT/sub/dir/.gitignore" ]
}

@test "keeps the file mode" {
  printf 'mine\n' >"$ROOT/.gitignore"
  chmod 640 "$ROOT/.gitignore"
  block "a/"
  run_helper
  [ "$status" -eq 0 ]
  mode="$(stat -c %a "$ROOT/.gitignore" 2>/dev/null || stat -f %Lp "$ROOT/.gitignore")"
  [ "$mode" = "640" ]
}

@test "ignores generated pre-commit configuration and preserves consumer content" {
  git -C "$ROOT" init -q
  printf 'mine\n' >"$ROOT/.gitignore"
  block ".pre-commit-config.yaml"
  run_helper --pre-commit-config .pre-commit-config.yaml
  [ "$status" -eq 0 ]
  ln -s /nix/store/generated-pre-commit-config "$ROOT/.pre-commit-config.yaml"
  git -C "$ROOT" check-ignore -q .pre-commit-config.yaml
  [ "$(head -n 1 "$ROOT/.gitignore")" = mine ]
  run_helper --pre-commit-config .pre-commit-config.yaml
  [ "$status" -eq 0 ]
  [ "$output" = "up to date: .gitignore" ]
}

@test "preserves tracked consumer-maintained pre-commit configuration" {
  git -C "$ROOT" init -q
  printf 'repos: []\n' >"$ROOT/.pre-commit-config.yaml"
  git -C "$ROOT" add .pre-commit-config.yaml
  block ".lycheecache" ".pre-commit-config.yaml" "" "!.pre-commit-config.yaml" "" ".pre-commit-config.yaml"
  run_helper --pre-commit-config .pre-commit-config.yaml
  [ "$status" -eq 0 ]
  [ "$(cat "$ROOT/.gitignore")" = "# >>> devenv-stdlib >>>
.lycheecache

!.pre-commit-config.yaml

.pre-commit-config.yaml
# <<< devenv-stdlib <<<" ]
  [ "$(cat "$ROOT/.pre-commit-config.yaml")" = "repos: []" ]
  git -C "$ROOT" ls-files --error-unmatch .pre-commit-config.yaml

  # The index still identifies a tracked configuration if the working file is missing.
  rm "$ROOT/.pre-commit-config.yaml"
  run_helper --pre-commit-config .pre-commit-config.yaml --dry-run
  [ "$status" -eq 0 ]
  [ "$output" = "up to date: .gitignore" ]
}

@test "preserves untracked consumer-maintained pre-commit configuration" {
  git -C "$ROOT" init -q
  printf 'repos: []\n' >"$ROOT/.pre-commit-config.yaml"
  block ".pre-commit-config.yaml" "" "!keep"
  run_helper --pre-commit-config .pre-commit-config.yaml
  [ "$status" -eq 0 ]
  [ "$(cat "$ROOT/.gitignore")" = "# >>> devenv-stdlib >>>
!keep
# <<< devenv-stdlib <<<" ]

  rm "$ROOT/.gitignore" "$ROOT/.pre-commit-config.yaml"
  ln -s shared-hooks.yaml "$ROOT/.pre-commit-config.yaml"
  block ".pre-commit-config.yaml"
  run_helper --pre-commit-config .pre-commit-config.yaml
  [ "$status" -eq 0 ]
  [ ! -e "$ROOT/.gitignore" ]
}

@test "adds ignore entry for a previously committed generated pre-commit symlink" {
  git -C "$ROOT" init -q
  ln -s /nix/store/generated-pre-commit-config "$ROOT/.pre-commit-config.yaml"
  git -C "$ROOT" add .pre-commit-config.yaml
  block ".pre-commit-config.yaml"
  run_helper --pre-commit-config .pre-commit-config.yaml
  [ "$status" -eq 0 ]
  git -C "$ROOT" ls-files --error-unmatch .pre-commit-config.yaml
  git -C "$ROOT" rm -q --cached .pre-commit-config.yaml
  git -C "$ROOT" check-ignore -q .pre-commit-config.yaml
  [ -L "$ROOT/.pre-commit-config.yaml" ]
}

@test "handles pre-commit configuration generated in copy mode" {
  git -C "$ROOT" init -q
  printf 'repos: []\n' >"$ROOT/.pre-commit-config.yaml"
  block ".pre-commit-config.yaml"
  run_helper --pre-commit-copy .pre-commit-config.yaml
  [ "$status" -eq 0 ]
  git -C "$ROOT" check-ignore -q .pre-commit-config.yaml
  git -C "$ROOT" add -f .pre-commit-config.yaml
  run_helper --pre-commit-copy .pre-commit-config.yaml
  [ "$status" -eq 0 ]
  ! grep -qxF '.pre-commit-config.yaml' "$ROOT/.gitignore"
  git -C "$ROOT" ls-files --error-unmatch .pre-commit-config.yaml
}
