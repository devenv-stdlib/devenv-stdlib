# Prebuilt release artifacts for debtmap (see upgrade/README.md).
# Built from the thedrow fork of iepathos/debtmap; only x86_64-linux has been
# published so far, so the other platforms are omitted until they are.
{ pkgs }:
let
  package = (pkgs.callPackage ../lib/prebuilt.nix { }) {
    pname = "debtmap";
    version = "1.0.0";
    assets = {
      x86_64-linux = {
        url = "https://github.com/thedrow/debtmap/releases/download/v1.0.0/debtmap-x86_64-unknown-linux-gnu.tar.gz";
        hash = "sha256-sBo9Wa0fGi9cE4JWv1Shfv5mx0w1x6UHbnwzwaAbg/8=";
      };
    };
    unpack = true;
    binary = "./debtmap";
    homepage = "https://github.com/thedrow/debtmap";
  };
in
package.overrideAttrs (old: {
  # The archive unpacks its files at the top level, not into one directory.
  sourceRoot = ".";
  # The release binary links against zlib, which prebuilt.nix does not add.
  buildInputs = (old.buildInputs or [ ]) ++ [ pkgs.zlib ];
})
