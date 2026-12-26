# shellcheck shell=bash
# Initialize DEVENV_ROOT as a SHA-256 Git repository when it is outside any
# version-controlled tree. Existing repositories and their history are preserved.
(
  [ -n "${DEVENV_ROOT:-}" ] && [ -d "$DEVENV_ROOT" ] || exit 0
  if [ -n "${GIT_DIR:-}" ] || [ -n "${GIT_WORK_TREE:-}" ] || [ -n "${GIT_COMMON_DIR:-}" ] ||
    [ -n "${GIT_OBJECT_DIRECTORY:-}" ]; then
    exit 0
  fi
  cd -- "$DEVENV_ROOT" 2>/dev/null || exit 0

  check_parents() {
    dir=$1
    while true; do
      prefix=${dir%/}
      for marker in .git .jj .hg .svn; do
        if [ -e "$prefix/$marker" ] || [ -L "$prefix/$marker" ]; then
          exit 0
        fi
      done
      if [ -f "$prefix/HEAD" ] && [ -d "$prefix/objects" ] && [ -d "$prefix/refs" ]; then
        exit 0
      fi
      [ "$dir" != / ] || break
      dir=${dir%/*}
      [ -n "$dir" ] || dir=/
    done
  }

  project=$(pwd -P) || exit 0
  case "$project" in
    / | /nix/store | /nix/store/*) exit 0 ;;
  esac
  check_parents "$project"
  check_parents "$(pwd -L)"

  if ! command -v git >/dev/null 2>&1; then
    echo "devenv-stdlib: git is missing; initialize this project with git init --object-format=sha256" >&2
    exit 0
  fi
  if git rev-parse --git-dir >/dev/null 2>&1; then
    exit 0
  fi
  if ! git init -q --object-format=sha256; then
    echo "devenv-stdlib: could not initialize a SHA-256 Git repository in $project" >&2
  fi
  exit 0
)
