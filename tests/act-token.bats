#!/usr/bin/env bats
# Unit tests for modules/test/act-github-env.sh (nested act → mise GitHub auth).

setup() {
  REPO_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  # shellcheck disable=SC1091
  source "$REPO_DIR/modules/test/act-github-env.sh"
  unset GITHUB_TOKEN GH_TOKEN MISE_GITHUB_TOKEN
  FIXTURE="$(mktemp -d)"
  cd "$FIXTURE"
  export TMPDIR="$FIXTURE"
  ACT_GITHUB_TOKEN_OPTS=
  ACT_GITHUB_TOKEN_ARGS=()
}

teardown() {
  act_github_token_cleanup
  cd "$REPO_DIR"
  rm -rf "$FIXTURE"
}

@test "act_github_token_prepare is a no-op without tokens" {
  act_github_token_prepare
  [ -z "$ACT_GITHUB_TOKEN_OPTS" ]
  [ "${#ACT_GITHUB_TOKEN_ARGS[@]}" -eq 0 ]
  [ -z "$(ls -A "$FIXTURE")" ]
}

@test "act_github_token_prepare writes explicit values to protected files" {
  GITHUB_TOKEN=ghs_testvalue act_github_token_prepare
  [ "${#ACT_GITHUB_TOKEN_ARGS[@]}" -eq 4 ]
  [ "${ACT_GITHUB_TOKEN_ARGS[0]}" = "--secret-file" ]
  [ "${ACT_GITHUB_TOKEN_ARGS[1]}" = "$ACT_GITHUB_TOKEN_DIR/secrets" ]
  [ "${ACT_GITHUB_TOKEN_ARGS[2]}" = "--env-file" ]
  [ "${ACT_GITHUB_TOKEN_ARGS[3]}" = "$ACT_GITHUB_TOKEN_DIR/env" ]
  [ "$ACT_GITHUB_TOKEN_OPTS" = "--env-file $ACT_GITHUB_TOKEN_DIR/container-env" ]

  [ "$(cat "${ACT_GITHUB_TOKEN_ARGS[1]}")" = "GITHUB_TOKEN=ghs_testvalue" ]
  expected=$'GITHUB_TOKEN=ghs_testvalue\nMISE_GITHUB_TOKEN=ghs_testvalue\nGH_TOKEN=ghs_testvalue'
  [ "$(cat "${ACT_GITHUB_TOKEN_ARGS[3]}")" = "$expected" ]
  [ "$(cat "$ACT_GITHUB_TOKEN_DIR/container-env")" = "$expected" ]

  [[ "$ACT_GITHUB_TOKEN_OPTS ${ACT_GITHUB_TOKEN_ARGS[*]}" != *ghs_testvalue* ]]
  run python3 -c '
import os, stat, sys
d = sys.argv[1]
print(oct(stat.S_IMODE(os.stat(d).st_mode)))
for name in sorted(os.listdir(d)):
    print(name, oct(stat.S_IMODE(os.stat(os.path.join(d, name)).st_mode)))
' "$ACT_GITHUB_TOKEN_DIR"
  [ "$status" -eq 0 ]
  [ "$output" = $'0o700\ncontainer-env 0o600\nenv 0o600\nsecrets 0o600' ]
}

@test "act_github_token_prepare falls back to GH_TOKEN then MISE_GITHUB_TOKEN" {
  GH_TOKEN=gh_fallback act_github_token_prepare
  [ "$(cat "$ACT_GITHUB_TOKEN_DIR/secrets")" = "GITHUB_TOKEN=gh_fallback" ]
  previous="$ACT_GITHUB_TOKEN_DIR"

  unset GH_TOKEN
  MISE_GITHUB_TOKEN=mise_fallback act_github_token_prepare
  [ ! -e "$previous" ]
  [ "$(cat "$ACT_GITHUB_TOKEN_DIR/secrets")" = "GITHUB_TOKEN=mise_fallback" ]
  grep -qx 'GITHUB_TOKEN=mise_fallback' "$ACT_GITHUB_TOKEN_DIR/container-env"
}

@test "act_github_token_prepare prefers GITHUB_TOKEN over fallback tokens" {
  GITHUB_TOKEN=primary GH_TOKEN=secondary MISE_GITHUB_TOKEN=tertiary act_github_token_prepare
  [ "$(cat "$ACT_GITHUB_TOKEN_DIR/secrets")" = "GITHUB_TOKEN=primary" ]
}

@test "act_github_token_prepare preserves default act files" {
  printf 'OTHER_SECRET=other' >.secrets
  printf 'OTHER_ENV=value\nGITHUB_TOKEN=old\n' >.env
  GITHUB_TOKEN=selected act_github_token_prepare

  [ "$(cat "$ACT_GITHUB_TOKEN_DIR/secrets")" = $'OTHER_SECRET=other\nGITHUB_TOKEN=selected' ]
  [ "$(cat "$ACT_GITHUB_TOKEN_DIR/env")" = $'OTHER_ENV=value\nGITHUB_TOKEN=old\nGITHUB_TOKEN=selected\nMISE_GITHUB_TOKEN=selected\nGH_TOKEN=selected' ]
  [ "$(cat .secrets)" = 'OTHER_SECRET=other' ]
}

@test "act_github_token_prepare ignores default files linked outside the project" {
  mkdir project
  printf 'OUTSIDE=value\n' >outside
  ln -s "$FIXTURE/outside" project/.env
  cd project
  GITHUB_TOKEN=selected act_github_token_prepare 2>warning
  ! grep -q OUTSIDE "$ACT_GITHUB_TOKEN_DIR/env"
  grep -q 'Ignoring' warning
}

@test "act_github_token_cleanup removes token files" {
  GITHUB_TOKEN=selected act_github_token_prepare
  directory="$ACT_GITHUB_TOKEN_DIR"
  [ -d "$directory" ]
  act_github_token_cleanup
  [ ! -e "$directory" ]
  [ -z "$ACT_GITHUB_TOKEN_OPTS" ]
  [ "${#ACT_GITHUB_TOKEN_ARGS[@]}" -eq 0 ]
}
