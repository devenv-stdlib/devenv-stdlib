#!/usr/bin/env bash
# Build this devenv as a Docker image.
#
# The image is pkgs.dockerTools.buildLayeredImage over the dev-shell profile
# (modules/container/image.nix): layers are ordered by store-path popularity,
# so Nix substitutes unchanged store paths and Docker reuses their layers -
# the Nix cache and the Docker layer cache agree. The image label
# org.opencontainers.image.revision is the current commit.
#
# Sourced by tests/container.bats; run as `container.sh build` by the
# container:build task, which bakes the environment below:
#   CONTAINER_PKGS        nixpkgs to import (pkgs.path)
#   CONTAINER_IMAGE_NAME  image repository name
#   CONTAINER_IMAGE_TAG   optional tag override (default: the commit)
#   DEVENV_ROOT           repository root
#   DEVENV_PROFILE        dev-shell profile to put in the image

container_root() {
  printf '%s' "${DEVENV_ROOT:-$(pwd)}"
}

container_revision() {
  git -C "$(container_root)" rev-parse HEAD
}

# True when tracked or untracked changes exist: the commit label would lie.
container_is_dirty() {
  [[ -n "$(git -C "$(container_root)" status --porcelain)" ]]
}

# Print the store path of the layered image tarball for one revision.
container_build_image() {
  local revision=$1
  local profile
  # Follow the profile symlink: --arg profile is a Nix path input, so the
  # whole profile closure is mounted in the build sandbox.
  profile=$(readlink -f "${DEVENV_PROFILE:?DEVENV_PROFILE is not set}")
  nix-build --no-out-link \
    --argstr pkgsPath "${CONTAINER_PKGS:?CONTAINER_PKGS is not set}" \
    --arg profile "$profile" \
    --argstr revision "$revision" \
    --argstr imageName "${CONTAINER_IMAGE_NAME:?CONTAINER_IMAGE_NAME is not set}" \
    --argstr tag "${CONTAINER_IMAGE_TAG:-$revision}" \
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

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  set -euo pipefail
  case "${1:-}" in
  build)
    shift
    container_build "$@"
    ;;
  *)
    echo "usage: $(basename "$0") build" >&2
    exit 2
    ;;
  esac
fi
