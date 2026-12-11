#!/usr/bin/env bash
# Build this devenv as a Docker image and (optionally) push it.
#
# The image is pkgs.dockerTools.buildLayeredImage over the dev-shell profile
# (modules/container/image.nix): layers are shared across rebuilds, so Nix
# substitutes unchanged store paths and Docker reuses their layers - the Nix
# cache and the Docker layer cache agree. The image label
# org.opencontainers.image.revision is the current commit, so pushing refuses
# to run when the working tree is dirty, when local overrides are baked into
# the profile, or when the profile predates HEAD.
#
# Sourced by tests/container.bats; run as `container.sh build|push` by the
# container:build / container:push tasks, which bake the environment below:
#   CONTAINER_PKGS        nixpkgs to import (pkgs.path)
#   CONTAINER_IMAGE_NAME  image repository name
#   CONTAINER_REGISTRY    registry prefix for push (empty = disabled)
#   DEVENV_ROOT           repository root
#   DEVENV_DOTFILE        devenv state dir (profile revision record)
#   DEVENV_PROFILE        dev-shell profile to put in the image

container_root() {
  printf '%s' "${DEVENV_ROOT:-$(pwd)}"
}

container_dotfile() {
  printf '%s' "${DEVENV_DOTFILE:-$(container_root)/.devenv}"
}

container_revision() {
  git -C "$(container_root)" rev-parse HEAD
}

# True when tracked or untracked changes exist: the commit label would lie.
# --untracked-files=normal ignores a user's status.showUntrackedFiles=no.
container_is_dirty() {
  [[ -n "$(git -C "$(container_root)" status --porcelain --untracked-files=normal)" ]]
}

# Ignored files that devenv evaluates into the profile. git status hides
# them, so a clean tree can still produce an image with local overrides
# (devenv.local.nix is loaded by devenv, catalog.local.toml by stdlib/catalog).
container_local_overrides() {
  git -C "$(container_root)" status --porcelain --ignored --untracked-files=normal -- \
    devenv.local.nix \
    devenv.local.yaml \
    modules/non-nix/catalog.local.toml
}

# The commit this shell's profile was built from, recorded at shell entry
# (modules/container/default.nix enterShell). Empty when nothing is recorded.
container_profile_revision() {
  cat "$(container_dotfile)/container-profile-revision" 2>/dev/null || true
}

# A commit or pull inside a running shell leaves DEVENV_PROFILE stale while
# HEAD moves on: the image would carry the old profile under the new label.
container_profile_is_stale() {
  local profile_revision
  profile_revision=$(container_profile_revision)
  [[ -n $profile_revision && $profile_revision != "$(container_revision)" ]]
}

# The CLI alone is not availability: docker load needs a reachable daemon.
container_docker_available() {
  command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1
}

# Print the store path of the layered image tarball for one revision.
container_build_image() {
  local revision=$1
  local profile
  # Follow the profile symlink: the target is the store path the image holds.
  profile=$(readlink -f "${DEVENV_PROFILE:?DEVENV_PROFILE is not set}")
  nix-build --no-out-link \
    --argstr pkgsPath "${CONTAINER_PKGS:?CONTAINER_PKGS is not set}" \
    --argstr profile "$profile" \
    --argstr revision "$revision" \
    --argstr imageName "${CONTAINER_IMAGE_NAME:?CONTAINER_IMAGE_NAME is not set}" \
    "$(container_root)/modules/container/image.nix"
}

container_build() {
  local revision image overrides
  revision=$(container_revision)
  if container_is_dirty; then
    echo "container:build: working tree is dirty; the image is still labeled $revision (push will refuse)" >&2
  fi
  overrides=$(container_local_overrides)
  if [[ -n $overrides ]]; then
    echo "container:build: local overrides are baked into the image (push will refuse):" >&2
    printf '%s\n' "$overrides" >&2
  fi
  if container_profile_is_stale; then
    echo "container:build: the shell profile was built at $(container_profile_revision), not at $revision; re-enter the shell to refresh it (push will refuse)" >&2
  fi
  image=$(container_build_image "$revision")
  echo "container:build: image at $image"
  echo "container:build: tag $CONTAINER_IMAGE_NAME:$revision"
  if container_docker_available; then
    docker load --input "$image"
  else
    echo "container:build: docker is not available (no CLI or no daemon); load it later with: docker load --input $image" >&2
  fi
}

container_push() {
  local registry=${CONTAINER_REGISTRY:-}
  local revision image dest overrides profile_revision
  if [[ -z $registry ]]; then
    echo "container:push: container.registry is empty; set it (for example ghcr.io/owner) to enable pushing" >&2
    return 1
  fi
  if container_is_dirty; then
    echo "container:push: refusing to push: the working tree is dirty and the image label claims a commit" >&2
    git -C "$(container_root)" status --porcelain --untracked-files=normal >&2
    return 1
  fi
  overrides=$(container_local_overrides)
  if [[ -n $overrides ]]; then
    echo "container:push: refusing to push: local overrides are baked into the image:" >&2
    printf '%s\n' "$overrides" >&2
    return 1
  fi
  revision=$(container_revision)
  profile_revision=$(container_profile_revision)
  if [[ -n $profile_revision && $profile_revision != "$revision" ]]; then
    echo "container:push: refusing to push: the shell profile was built at $profile_revision, not at $revision; re-enter the shell after committing" >&2
    return 1
  fi
  if [[ -z $profile_revision ]]; then
    echo "container:push: warning: no profile revision recorded; cannot prove the image matches $revision (enter the shell once to record it)" >&2
  fi
  registry=${registry%/}
  dest="docker://$registry/${CONTAINER_IMAGE_NAME}:$revision"
  image=$(container_build_image "$revision")
  # --insecure-policy: no containers policy.json is installed in this devenv
  # (nixpkgs' dockerTools.pullImage uses it for the same reason).
  skopeo --insecure-policy copy "docker-archive:$image" "$dest"
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
  set -euo pipefail
  case "${1:-}" in
  build)
    shift
    container_build "$@"
    ;;
  push)
    shift
    container_push "$@"
    ;;
  *)
    echo "usage: $(basename "$0") {build|push}" >&2
    exit 2
    ;;
  esac
fi
