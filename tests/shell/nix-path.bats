#!/usr/bin/env bats
# Exercises includes/shell/nix-path.sh.

setup() {
  REPO_DIR="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  # shellcheck disable=SC1091
  source "$REPO_DIR/includes/shell/nix-path.sh"
}

@test "ensure_nixpkgs_on_nix_path sets nixpkgs when NIX_PATH is empty" {
  unset NIX_PATH
  ensure_nixpkgs_on_nix_path
  [ "$NIX_PATH" = "nixpkgs=flake:nixpkgs" ]
}

@test "ensure_nixpkgs_on_nix_path prepends nixpkgs when NIX_PATH lacks it" {
  NIX_PATH='nixos-config=/etc/nixos'
  ensure_nixpkgs_on_nix_path
  [ "$NIX_PATH" = "nixpkgs=flake:nixpkgs:nixos-config=/etc/nixos" ]
}

@test "ensure_nixpkgs_on_nix_path keeps an existing nixpkgs entry" {
  NIX_PATH='nixpkgs=/custom/nixpkgs:foo=bar'
  ensure_nixpkgs_on_nix_path
  [ "$NIX_PATH" = "nixpkgs=/custom/nixpkgs:foo=bar" ]
}

@test "ensure_nixpkgs_on_nix_path drops directories that do not exist" {
  mkdir -p "$BATS_TEST_TMPDIR/channels"
  NIX_PATH="$BATS_TEST_TMPDIR/missing:$BATS_TEST_TMPDIR/channels:foo=/missing"
  ensure_nixpkgs_on_nix_path
  [ "$NIX_PATH" = "nixpkgs=flake:nixpkgs:$BATS_TEST_TMPDIR/channels:foo=/missing" ]
}
