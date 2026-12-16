# Negative fixture for nix-fetch-without-hash: the content is pinned.
{ pkgs }:
pkgs.fetchurl {
  url = "https://example.com/archive.tar.gz";
  hash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
}
