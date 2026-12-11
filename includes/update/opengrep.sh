#!/usr/bin/env bash
# Bump the opengrep-rules pin in tools/scanners/opengrep.nix (rev + hash).
# The rules repo is archived; the pin tracks its default-branch tip until
# opengrep moves rules elsewhere. Hash uses nix-prefetch-url --unpack.
set -euo pipefail

# shellcheck disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

root=$(update_repo_root)
leaf="$root/tools/scanners/opengrep.nix"
owner=opengrep
repo=opengrep-rules

current=$(read_nix_string_assign "$leaf" rev)
latest=$(github_default_branch_sha "$owner" "$repo")
if [[ $current == "$latest" ]]; then
  echo "opengrep-rules: already at $current"
  exit 0
fi

url="https://github.com/$owner/$repo/archive/$latest.tar.gz"
if update_dry_run; then
  echo "dry-run: opengrep-rules $current -> $latest ($url)"
else
  raw=$(nix-prefetch-url --unpack "$url" 2>/dev/null | tail -n1)
  hash=$(nix hash convert --from nix32 --to sri --hash-algo sha256 "$raw")
  replace_nix_string_assign "$leaf" rev "$latest"
  replace_nix_string_assign "$leaf" hash "$hash"
  echo "opengrep-rules: $current -> $latest ($hash)"
fi
