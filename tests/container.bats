#!/usr/bin/env bats
# modules/container/container.sh: image build / registry push. Stubs git,
# nix-build, skopeo and docker - no daemon, registry or network.

bats_require_minimum_version 1.5.0

setup() {
  REPO_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  CONTAINER_SH="$REPO_DIR/modules/container/container.sh"
  FIXTURE=$(mktemp -d)
  BIN=$(mktemp -d)
  ORIG_PATH=$PATH
  export DEVENV_ROOT="$FIXTURE"
  export DEVENV_DOTFILE="$FIXTURE/.devenv"
  export CONTAINER_PKGS="$FIXTURE/nixpkgs"
  export CONTAINER_IMAGE_NAME="devenv4monorepo"
  export CONTAINER_REGISTRY=""
  export DEVENV_PROFILE="$FIXTURE/profile"
  mkdir -p "$DEVENV_DOTFILE"
}

teardown() {
  PATH=$ORIG_PATH
  rm -rf "$FIXTURE" "$BIN"
}

# stub <name> <exit-code> <body>: a PATH command logging its argv to $STUB_LOG.
stub() {
  local name=$1 code=$2 body=${3:-}
  cat >"$BIN/$name" <<EOF
#!/usr/bin/env bash
printf '%s:%s\n' "$name" "\$*" >>"\$STUB_LOG"
${body}
exit ${code}
EOF
  chmod +x "$BIN/$name"
}

# git stub: rev-parse prints the revision; status prints $GIT_STATUS, or
# $GIT_IGNORED for the --ignored query over local override paths.
write_git_stub() {
  stub git 0 "[[ \$1 == -C ]] && shift 2
case \"\$1\" in
  rev-parse) printf '%s\n' '0123456789abcdef0123456789abcdef01234567' ;;
  status)
    case \"\$*\" in
      *--ignored*) printf '%s' \"\${GIT_IGNORED:-}\" ;;
      *) printf '%s' \"\${GIT_STATUS:-}\" ;;
    esac
    ;;
esac"
}

# The revision recorded at shell entry (modules/container/default.nix).
write_profile_revision() {
  printf '%s\n' "$1" >"$DEVENV_DOTFILE/container-profile-revision"
}

source_container() {
  # shellcheck disable=SC1090,SC1091
  source "$CONTAINER_SH"
}

@test "container_revision is git rev-parse HEAD at DEVENV_ROOT" {
  export STUB_LOG="$FIXTURE/log"
  write_git_stub
  PATH="$BIN:$PATH"
  source_container
  run container_revision
  [ "$status" -eq 0 ]
  [ "$output" = "0123456789abcdef0123456789abcdef01234567" ]
  grep -qx "git:-C $FIXTURE rev-parse HEAD" "$STUB_LOG"
}

@test "container_is_dirty follows git status --porcelain" {
  export STUB_LOG="$FIXTURE/log"
  write_git_stub
  PATH="$BIN:$PATH"
  source_container
  run container_is_dirty
  [ "$status" -eq 1 ]
  GIT_STATUS=" M modules/container/default.nix
" run container_is_dirty
  [ "$status" -eq 0 ]
  grep -q "git:-C $FIXTURE status --porcelain --untracked-files=normal" "$STUB_LOG"
}

@test "container_local_overrides only asks git about ignored profile inputs" {
  export STUB_LOG="$FIXTURE/log"
  export GIT_IGNORED="!! devenv.local.nix
"
  write_git_stub
  PATH="$BIN:$PATH"
  source_container
  run container_local_overrides
  [ "$status" -eq 0 ]
  [ "$output" = "!! devenv.local.nix" ]
  grep -q "git:-C $FIXTURE status --porcelain --ignored --untracked-files=normal -- devenv.local.nix devenv.local.yaml modules/non-nix/catalog.local.toml" "$STUB_LOG"
}

@test "container_profile_is_stale compares the recorded revision with HEAD" {
  export STUB_LOG="$FIXTURE/log"
  write_git_stub
  PATH="$BIN:$PATH"
  source_container
  run container_profile_is_stale
  [ "$status" -eq 1 ]
  write_profile_revision 0123456789abcdef0123456789abcdef01234567
  run container_profile_is_stale
  [ "$status" -eq 1 ]
  write_profile_revision deadbeef
  run container_profile_is_stale
  [ "$status" -eq 0 ]
}

@test "container_build_image nix-builds image.nix with the revision" {
  export STUB_LOG="$FIXTURE/log"
  stub nix-build 0 "printf '%s\n' '$FIXTURE/image.tar.gz'"
  PATH="$BIN:$PATH"
  source_container
  run container_build_image abc123
  [ "$status" -eq 0 ]
  [ "$output" = "$FIXTURE/image.tar.gz" ]
  grep -q "nix-build:--no-out-link" "$STUB_LOG"
  grep -q -- "--argstr pkgsPath $FIXTURE/nixpkgs" "$STUB_LOG"
  grep -q -- "--argstr profile $FIXTURE/profile" "$STUB_LOG"
  grep -q -- "--argstr revision abc123" "$STUB_LOG"
  grep -q -- "--argstr imageName devenv4monorepo" "$STUB_LOG"
  grep -q "$FIXTURE/modules/container/image.nix" "$STUB_LOG"
}

@test "container_build_image follows a symlinked profile" {
  export STUB_LOG="$FIXTURE/log"
  mkdir -p "$FIXTURE/real-profile"
  ln -s "$FIXTURE/real-profile" "$FIXTURE/profile"
  stub nix-build 0 "printf '%s\n' '$FIXTURE/image.tar.gz'"
  PATH="$BIN:$PATH"
  source_container
  run container_build_image abc123
  [ "$status" -eq 0 ]
  grep -q -- "--argstr profile $FIXTURE/real-profile" "$STUB_LOG"
}

@test "container_build warns on a dirty tree, builds, loads and prints the tag" {
  export STUB_LOG="$FIXTURE/log"
  write_git_stub
  stub nix-build 0 "printf '%s\n' '$FIXTURE/image.tar.gz'"
  stub docker 0
  PATH="$BIN:$PATH"
  source_container
  GIT_STATUS=" M devenv.nix
" run container_build
  [ "$status" -eq 0 ]
  [[ $output == *"working tree is dirty"* ]]
  [[ $output == *"image at $FIXTURE/image.tar.gz"* ]]
  [[ $output == *"tag devenv4monorepo:0123456789abcdef0123456789abcdef01234567"* ]]
  grep -qx "docker:load --input $FIXTURE/image.tar.gz" "$STUB_LOG"
}

@test "container_build warns about local overrides and a stale profile" {
  export STUB_LOG="$FIXTURE/log"
  export GIT_IGNORED="!! devenv.local.nix
"
  write_git_stub
  stub nix-build 0 "printf '%s\n' '$FIXTURE/image.tar.gz'"
  stub docker 0
  PATH="$BIN:$PATH"
  source_container
  write_profile_revision deadbeef
  run container_build
  [ "$status" -eq 0 ]
  [[ $output == *"local overrides are baked into the image"* ]]
  [[ $output == *"!! devenv.local.nix"* ]]
  [[ $output == *"the shell profile was built at deadbeef"* ]]
}

@test "container_build skips docker load when docker is absent" {
  export STUB_LOG="$FIXTURE/log"
  write_git_stub
  stub nix-build 0 "printf '%s\n' '$FIXTURE/image.tar.gz'"
  stub readlink 0 "printf '%s\n' '$FIXTURE/profile'"
  # No docker and no host commands: the absence must not depend on the machine.
  # The stubs need bash themselves, so put only bash in the restricted PATH.
  ln -s "$(command -v bash)" "$BIN/bash"
  PATH="$BIN"
  source_container
  run container_build
  [ "$status" -eq 0 ]
  [[ $output == *"image at $FIXTURE/image.tar.gz"* ]]
  [[ $output == *"docker is not available"* ]]
}

@test "container_build skips docker load when the daemon is unreachable" {
  export STUB_LOG="$FIXTURE/log"
  write_git_stub
  stub nix-build 0 "printf '%s\n' '$FIXTURE/image.tar.gz'"
  stub docker 0 '[[ $1 == info ]] && exit 1'
  PATH="$BIN:$PATH"
  source_container
  run container_build
  [ "$status" -eq 0 ]
  [[ $output == *"docker is not available"* ]]
  grep -qx "docker:info" "$STUB_LOG"
  ! grep -q "^docker:load" "$STUB_LOG"
}

@test "container_push refuses an empty registry" {
  export STUB_LOG="$FIXTURE/log"
  write_git_stub
  PATH="$BIN:$PATH"
  source_container
  run container_push
  [ "$status" -eq 1 ]
  [[ $output == *"container.registry is empty"* ]]
}

@test "container_push refuses a dirty tree and lists the changes" {
  export STUB_LOG="$FIXTURE/log"
  export CONTAINER_REGISTRY="ghcr.io/devenv-stdlib"
  write_git_stub
  stub skopeo 0
  PATH="$BIN:$PATH"
  source_container
  GIT_STATUS=" M devenv.nix
" run container_push
  [ "$status" -eq 1 ]
  [[ $output == *"refusing to push"* ]]
  [[ $output == *"M devenv.nix"* ]]
  ! grep -q "^skopeo:" "$STUB_LOG"
}

@test "container_push refuses local overrides" {
  export STUB_LOG="$FIXTURE/log"
  export CONTAINER_REGISTRY="ghcr.io/devenv-stdlib"
  export GIT_IGNORED="!! devenv.local.nix
"
  write_git_stub
  stub skopeo 0
  PATH="$BIN:$PATH"
  source_container
  run container_push
  [ "$status" -eq 1 ]
  [[ $output == *"local overrides are baked into the image"* ]]
  [[ $output == *"devenv.local.nix"* ]]
  ! grep -q "^skopeo:" "$STUB_LOG"
}

@test "container_push refuses a profile that predates HEAD" {
  export STUB_LOG="$FIXTURE/log"
  export CONTAINER_REGISTRY="ghcr.io/devenv-stdlib"
  write_git_stub
  stub skopeo 0
  PATH="$BIN:$PATH"
  source_container
  write_profile_revision deadbeef
  run container_push
  [ "$status" -eq 1 ]
  [[ $output == *"the shell profile was built at deadbeef"* ]]
  [[ $output == *"re-enter the shell after committing"* ]]
  ! grep -q "^skopeo:" "$STUB_LOG"
}

@test "container_push copies the image to registry/name:commit when clean" {
  export STUB_LOG="$FIXTURE/log"
  export CONTAINER_REGISTRY="ghcr.io/devenv-stdlib/"
  write_git_stub
  stub nix-build 0 "printf '%s\n' '$FIXTURE/image.tar.gz'"
  stub skopeo 0
  PATH="$BIN:$PATH"
  source_container
  write_profile_revision 0123456789abcdef0123456789abcdef01234567
  run container_push
  [ "$status" -eq 0 ]
  [[ $output != *"warning"* ]]
  grep -qx "skopeo:--insecure-policy copy docker-archive:$FIXTURE/image.tar.gz docker://ghcr.io/devenv-stdlib/devenv4monorepo:0123456789abcdef0123456789abcdef01234567" "$STUB_LOG"
}

@test "container_push warns when no profile revision was recorded" {
  export STUB_LOG="$FIXTURE/log"
  export CONTAINER_REGISTRY="ghcr.io/devenv-stdlib"
  write_git_stub
  stub nix-build 0 "printf '%s\n' '$FIXTURE/image.tar.gz'"
  stub skopeo 0
  PATH="$BIN:$PATH"
  source_container
  run container_push
  [ "$status" -eq 0 ]
  [[ $output == *"no profile revision recorded"* ]]
  grep -q "^skopeo:" "$STUB_LOG"
}

@test "image-config labels the revision, defaults the tag and sets the environment" {
  command -v nix-instantiate >/dev/null || skip "nix-instantiate not installed"
  run nix-instantiate --eval --strict --json \
    "$REPO_DIR/modules/container/image-config.nix" \
    --argstr revision abc123 \
    --argstr profile /nix/store/p-profile
  [ "$status" -eq 0 ]
  [ "$output" = '{"config":{"Cmd":["/bin/bash","-l"],"Env":["PATH=/nix/store/p-profile/bin:/usr/local/bin:/usr/bin:/bin","LANG=C.UTF-8"],"Labels":{"org.opencontainers.image.revision":"abc123"},"WorkingDir":"/workspace"},"tag":"abc123"}' ]
}

@test "image-config honors an explicit tag" {
  command -v nix-instantiate >/dev/null || skip "nix-instantiate not installed"
  run nix-instantiate --eval --strict --json \
    "$REPO_DIR/modules/container/image-config.nix" \
    --argstr revision abc123 \
    --argstr profile /nix/store/p-profile \
    --argstr tag latest
  [ "$status" -eq 0 ]
  [[ $output == *'"tag":"latest"'* ]]
}

@test "the command dispatches build and rejects unknown verbs" {
  export STUB_LOG="$FIXTURE/log"
  write_git_stub
  stub nix-build 0 "printf '%s\n' '$FIXTURE/image.tar.gz'"
  stub docker 0
  PATH="$BIN:$PATH"
  run bash "$CONTAINER_SH" build
  [ "$status" -eq 0 ]
  run bash "$CONTAINER_SH"
  [ "$status" -eq 2 ]
  [[ $output == *"usage:"* ]]
}
