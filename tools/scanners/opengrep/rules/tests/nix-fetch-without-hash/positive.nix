# Positive fixture for nix-fetch-without-hash: an unpinned fixed-output fetch.
{ pkgs }:
pkgs.fetchurl {
  url = "https://example.com/archive.tar.gz";
  meta = {
    description = "nested attributes are allowed";
  };
}
