#!/usr/bin/env bats
# Render the consumer shell and skills tasks and run them in fresh projects.

setup_file() {
  REPO_DIR="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  command -v nix >/dev/null || skip "nix not installed"
  GEN="$(mktemp -d)"
  export REPO_DIR GEN
  REPO_NIX="$(jq -Rn --arg p "$REPO_DIR" '$p')"
  mkdir -p "$GEN/declarations"
  cat >"$GEN/declarations/alpha.nix" <<EOF
{
  name = "alpha";
  source = "file://$GEN/src";
  path = "skills/alpha";
  namespace = "acme";
  defaultEnable = true;
}
EOF
  DECL_NIX="$(jq -Rn --arg p "$GEN/declarations" '$p')"

  mkdir -p "$GEN/src/skills/alpha"
  printf '# alpha\n' >"$GEN/src/skills/alpha/SKILL.md"
  git -C "$GEN/src" init -q --object-format=sha1
  git -C "$GEN/src" add -A
  git -C "$GEN/src" -c user.email=t@example.com -c user.name=t -c commit.gpgsign=false commit -qm init

  nix eval --impure --json --extra-experimental-features 'nix-command flakes' --expr "
    let
      root = builtins.toPath ${REPO_NIX};
      lib = (builtins.getFlake (toString root)).inputs.nixpkgs.lib;
      stdlib = import (root + \"/stdlib\") { inherit lib; };
      host = import (root + \"/tests/lib/devenv-host.nix\") { inherit lib stdlib; };
      plain = lib.evalModules {
        modules = [
          { _module.args.pkgs = { git = \"git\"; jq = \"jq\"; nix = \"nix\"; }; }
          host
          (stdlib.devenv.load { })
        ];
      };
      withSkills = lib.evalModules {
        modules = [
          { _module.args.pkgs = { git = \"git\"; jq = \"jq\"; nix = \"nix\"; }; }
          host
          (stdlib.devenv.load { skills = [ (builtins.toPath ${DECL_NIX}) ]; })
        ];
      };
    in {
      shell = plain.config.enterShell;
      install = withSkills.config.tasks.\"skills:install\".exec;
      update = withSkills.config.tasks.\"skills:update\".exec;
    }
  " >"$GEN/all.json" || return 1
  jq -r .shell "$GEN/all.json" >"$GEN/shell.sh"
  jq -r .install "$GEN/all.json" >"$GEN/install.sh"
  jq -r .update "$GEN/all.json" >"$GEN/update.sh"
}

teardown_file() {
  [ -z "${GEN:-}" ] || rm -rf "$GEN"
}

setup() {
  unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
  TMP="$BATS_TEST_TMPDIR"
  DEVENV_ROOT="$TMP/new project"
  mkdir -p "$DEVENV_ROOT"
  export DEVENV_ROOT
}

run_shell() {
  bash -eu "$GEN/shell.sh"
}

@test "consumer shell initializes a new project with SHA-256" {
  run run_shell
  [ "$status" -eq 0 ]
  [ "$(git -C "$DEVENV_ROOT" rev-parse --show-object-format)" = sha256 ]
  [ ! -e "$DEVENV_ROOT/.git/index" ]
  run run_shell
  [ "$status" -eq 0 ]
  [ "$(git -C "$DEVENV_ROOT" rev-parse --show-object-format)" = sha256 ]
}

@test "existing SHA-1 and SHA-256 repositories keep their history and index" {
  for format in sha1 sha256; do
    DEVENV_ROOT="$TMP/existing-$format"
    mkdir -p "$DEVENV_ROOT"
    git -C "$DEVENV_ROOT" init -q --object-format="$format"
    printf 'content\n' >"$DEVENV_ROOT/file"
    git -C "$DEVENV_ROOT" add file
    git -C "$DEVENV_ROOT" -c user.email=t@example.com -c user.name=t -c commit.gpgsign=false commit -qm init
    printf 'staged\n' >>"$DEVENV_ROOT/file"
    git -C "$DEVENV_ROOT" add file
    cp "$DEVENV_ROOT/.git/config" "$TMP/config"
    cp "$DEVENV_ROOT/.git/index" "$TMP/index"
    head="$(git -C "$DEVENV_ROOT" rev-parse HEAD)"

    run run_shell
    [ "$status" -eq 0 ]
    [ "$(git -C "$DEVENV_ROOT" rev-parse --show-object-format)" = "$format" ]
    [ "$(git -C "$DEVENV_ROOT" rev-parse HEAD)" = "$head" ]
    cmp "$DEVENV_ROOT/.git/config" "$TMP/config"
    cmp "$DEVENV_ROOT/.git/index" "$TMP/index"
    git -C "$DEVENV_ROOT" fsck --no-progress
  done
}

@test "projects inside existing repositories and worktrees remain part of them" {
  git -C "$TMP" init -q --object-format=sha1
  git -C "$TMP" -c user.email=t@example.com -c user.name=t -c commit.gpgsign=false commit -q --allow-empty -m init
  run run_shell
  [ "$status" -eq 0 ]
  [ ! -e "$DEVENV_ROOT/.git" ]
  [ "$(git -C "$DEVENV_ROOT" rev-parse --show-object-format)" = sha1 ]

  OTHER="$(mktemp -d)"
  git -C "$TMP" worktree add -q --detach "$OTHER/worktree"
  DEVENV_ROOT="$OTHER/worktree"
  run run_shell
  [ "$status" -eq 0 ]
  [ -f "$DEVENV_ROOT/.git" ]
  mkdir "$DEVENV_ROOT/sub"
  DEVENV_ROOT="$DEVENV_ROOT/sub"
  run run_shell
  [ "$status" -eq 0 ]
  [ ! -e "$DEVENV_ROOT/.git" ]
  rm -rf "$OTHER"
}

@test "other version control systems and explicit Git environments are preserved" {
  mkdir "$DEVENV_ROOT/.jj"
  run run_shell
  [ "$status" -eq 0 ]
  [ ! -e "$DEVENV_ROOT/.git" ]
  rmdir "$DEVENV_ROOT/.jj"

  git init -q --bare --object-format=sha1 "$TMP/bare.git"
  export GIT_DIR="$TMP/bare.git"
  run run_shell
  [ "$status" -eq 0 ]
  [ ! -e "$DEVENV_ROOT/.git" ]
  [ "$(git --git-dir="$GIT_DIR" rev-parse --show-object-format)" = sha1 ]
  unset GIT_DIR

  DEVENV_ROOT="$TMP/bare.git"
  run run_shell
  [ "$status" -eq 0 ]
  [ ! -e "$DEVENV_ROOT/.git" ]
}

@test "consumer shell skips initialization with an external Git object directory" {
  mkdir "$TMP/objects"
  export GIT_OBJECT_DIRECTORY="$TMP/objects"
  run run_shell
  [ "$status" -eq 0 ]
  [ ! -e "$DEVENV_ROOT/.git" ]
  [ -z "$(ls -A "$GIT_OBJECT_DIRECTORY")" ]

  unset GIT_OBJECT_DIRECTORY
  run run_shell
  [ "$status" -eq 0 ]
  [ -d "$DEVENV_ROOT/.git/objects" ]
  [ "$(git -C "$DEVENV_ROOT" rev-parse --show-object-format)" = sha256 ]
}

record_git() {
  mkdir -p "$TMP/bin"
  REAL_GIT="$(command -v git)"
  GIT_LOG="$TMP/git.log"
  export REAL_GIT GIT_LOG
  cat >"$TMP/bin/git" <<'EOF'
#!/usr/bin/env bash
"$REAL_GIT" "$@"
status=$?
if [ "$status" -eq 0 ]; then
  if [ "${1:-}" = -C ] && [ "${3:-}" = init ]; then
    printf '%s %s\n' "$2" "$("$REAL_GIT" -C "$2" rev-parse --show-object-format)" >>"$GIT_LOG"
  elif [ "${1:-}" = init ]; then
    printf '%s %s\n' "$PWD" "$("$REAL_GIT" rev-parse --show-object-format)" >>"$GIT_LOG"
  fi
fi
exit "$status"
EOF
  chmod +x "$TMP/bin/git"
  export PATH="$TMP/bin:$PATH"
}

@test "skills update and install create SHA-256 projects and fetch SHA-1 sources" {
  record_git
  run bash "$GEN/update.sh"
  [ "$status" -eq 0 ]
  [ "$(git -C "$DEVENV_ROOT" rev-parse --show-object-format)" = sha256 ]

  cp "$DEVENV_ROOT/skills.lock.json" "$TMP/lock.json"
  DEVENV_ROOT="$TMP/install project"
  mkdir -p "$DEVENV_ROOT"
  cp "$TMP/lock.json" "$DEVENV_ROOT/skills.lock.json"
  run bash "$GEN/install.sh"
  [ "$status" -eq 0 ]
  [ "$(git -C "$DEVENV_ROOT" rev-parse --show-object-format)" = sha256 ]
  [ -f "$DEVENV_ROOT/.agents/skills/acme/alpha/SKILL.md" ]

  [ "$(awk '$NF == "sha1"' "$GIT_LOG" | wc -l)" -eq 2 ]
  [ "$(awk '$NF == "sha256"' "$GIT_LOG" | wc -l)" -eq 2 ]
}

@test "skills tasks preserve existing repositories and failed installs create none" {
  run bash "$GEN/install.sh"
  [ "$status" -ne 0 ]
  [ ! -e "$DEVENV_ROOT/.git" ]

  for format in sha1 sha256; do
    DEVENV_ROOT="$TMP/skills-$format"
    mkdir -p "$DEVENV_ROOT"
    git -C "$DEVENV_ROOT" init -q --object-format="$format"
    cp "$DEVENV_ROOT/.git/config" "$TMP/config"
    run bash "$GEN/update.sh"
    [ "$status" -eq 0 ]
    run bash "$GEN/install.sh"
    [ "$status" -eq 0 ]
    [ "$(git -C "$DEVENV_ROOT" rev-parse --show-object-format)" = "$format" ]
    cmp "$DEVENV_ROOT/.git/config" "$TMP/config"
  done
}
