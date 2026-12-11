#!/usr/bin/env bash
# Build this devenv as a Docker image and (optionally) push it.
#
# The image is pkgs.dockerTools.buildLayeredImage over the dev-shell profile
# (modules/container/image.nix): layers are shared across rebuilds, so Nix
# substitutes unchanged store paths and Docker reuses their layers - the Nix
# cache and the Docker layer cache agree. The image label
# org.opencontainers.image.revision is the current commit, so pushing refuses
# to run when the working tree is dirty.
#
# Sourced by tests/container.bats; run as `container.sh build|push` by the
# container:build / container:push tasks, which bake the environment below:
#   CONTAINER_PKGS        nixpkgs to import (pkgs.path)
#   CONTAINER_IMAGE_NAME  image repository name
#   CONTAINER_REGISTRY    registry prefix for push (empty = disabled)
#   DEVENV_ROOT           repository root
#   DEVENV_PROFILE        dev-shell profile to put in the image

container_root() {
  printf '%s' "${DEVENV_ROOT:-$(pwd)}"
}

container_revision() {
  git -C "$(container_root)" rev-parse HEAD
}

# True when tracked or untracked changes exist: the commit label would lie.
# --untracked-files=normal ignores a user's status.showUntrackedFiles=no.
container_is_dirty() {
  [[ -n "$(git -C "$(container_root)" status --porcelain --untracked-files=normal)" ]]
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
  local revision image
  revision=$(container_revision)
  if container_is_dirty; then
    echo "container:build: working tree is dirty; the image is still labeled $revision (push will refuse)" >&2
  fi
  image=$(container_build_image "$revision")
  echo "container:build: image at $image"
  if command -v docker >/dev/null 2>&1; then
    docker load --input "$image"
  else
    echo "container:build: docker not found; load it later with: docker load --input $image" >&2
  fi
}

container_push() {
  local registry=${CONTAINER_REGISTRY:-}
  local revision image dest
  if [[ -z $registry ]]; then
    echo "container:push: container.registry is empty; set it (for example ghcr.io/owner) to enable pushing" >&2
    return 1
  fi
  if container_is_dirty; then
    echo "container:push: refusing to push: the working tree is dirty and the image label claims a commit" >&2
    git -C "$(container_root)" status --porcelain --untracked-files=normal >&2
    return 1
  fi
  revision=$(container_revision)
  registry=${registry%/}
  dest="docker://$registry/${CONTAINER_IMAGE_NAME}:$revision"
  image=$(container_build_image "$revision")
  # --insecure-policy: no containers policy.json is installed in this devenv
  # (nixpkgs' dockerTools.pullImage uses it for the same reason).
  skopeo --insecure-policy copy "docker-archive:$image" "$dest"
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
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
