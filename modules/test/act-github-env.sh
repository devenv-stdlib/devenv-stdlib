#!/usr/bin/env bash
# Build act CLI / docker env fragments so nested mise can call api.github.com.
# Sourced by test-devenv and tests/act-token.bats.
#
# Name-only `act --env GITHUB_TOKEN` / docker `--env GITHUB_TOKEN` is not enough:
# act may inject an empty/dummy secret (401 Bad credentials for mise), and mise
# also honors MISE_GITHUB_TOKEN / GH_TOKEN. Write explicit values to protected
# files for act secrets, act environment, and the Docker container environment.

act_github_token_cleanup() {
  if [[ -n ${ACT_GITHUB_TOKEN_DIR:-} ]]; then
    rm -rf -- "$ACT_GITHUB_TOKEN_DIR"
  fi
  # shellcheck disable=SC2034 # set for callers (test-devenv) after source
  ACT_GITHUB_TOKEN_DIR=
  # shellcheck disable=SC2034
  ACT_GITHUB_TOKEN_OPTS=
  # shellcheck disable=SC2034
  ACT_GITHUB_TOKEN_ARGS=()
}

act_github_token_prepare() {
  act_github_token_cleanup
  local token=${GITHUB_TOKEN:-${GH_TOKEN:-${MISE_GITHUB_TOKEN:-}}}
  if [[ -z $token ]]; then
    return 0
  fi

  ACT_GITHUB_TOKEN_DIR=$(mktemp -d "${TMPDIR:-/tmp}/devenv-act-token.XXXXXX") || return 1
  # Pass the token to Python through stdin so it does not appear in argv.
  if ! printf '%s' "$token" | python3 -c '
import os
import sys

directory = sys.argv[1]
token = sys.stdin.buffer.read().decode()
root = os.path.realpath(os.getcwd())
os.chmod(directory, 0o700)

def read_default(name):
    path = os.path.join(os.getcwd(), name)
    if not os.path.exists(path):
        return b""
    resolved = os.path.realpath(path)
    if os.path.commonpath([root, resolved]) != root:
        print(f"Ignoring {path}: it links to a file outside {root}", file=sys.stderr)
        return b""
    with open(path, "rb") as f:
        data = f.read()
    return data + b"\n" if data and not data.endswith(b"\n") else data

env = "".join(
    f"{name}={token}\n" for name in ("GITHUB_TOKEN", "MISE_GITHUB_TOKEN", "GH_TOKEN")
).encode()
files = {
    "secrets": read_default(".secrets") + f"GITHUB_TOKEN={token}\n".encode(),
    "env": read_default(".env") + env,
    "container-env": env,
}
for name, data in files.items():
    fd = os.open(os.path.join(directory, name), os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(fd, "wb") as f:
        f.write(data)
' "$ACT_GITHUB_TOKEN_DIR"; then
    act_github_token_cleanup
    return 1
  fi

  # shellcheck disable=SC2034
  ACT_GITHUB_TOKEN_OPTS="--env-file $ACT_GITHUB_TOKEN_DIR/container-env"
  # shellcheck disable=SC2034
  ACT_GITHUB_TOKEN_ARGS=(
    --secret-file "$ACT_GITHUB_TOKEN_DIR/secrets"
    --env-file "$ACT_GITHUB_TOKEN_DIR/env"
  )
}
