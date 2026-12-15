{
  pkgs,
  lib,
  ...
}:
let
  # Require the latest upstream mise, not whatever nixpkgs trails at. The
  # cached rust preset's mr-boxington setup needs mise >= 2026.8.16 for
  # `[wrappers]`, and nixpkgs-unstable can lag upstream by releases. Pin the
  # published static release per platform; unknown platforms keep nixpkgs'
  # mise. Bump tag, asset names and hashes together (hashes are the release
  # assets' sha256, as SRI).
  miseRelease = {
    tag = "v2026.12.9";
    version = "2026.12.9";
    assets = {
      x86_64-linux = {
        name = "mise-v2026.12.9-linux-x64";
        hash = "sha256-NuRZdWtLvTBZf4IY2HrM1nWhzkH8NJTZ57t1GWbPDQM=";
      };
      aarch64-linux = {
        name = "mise-v2026.12.9-linux-arm64";
        hash = "sha256-+sNSmIut/k8V+G5+HoZnkYIApFnhtHILEG/svrwO/1E=";
      };
      x86_64-darwin = {
        name = "mise-v2026.12.9-macos-x64";
        hash = "sha256-V97MJZBagWlTxHROzFz4n++uKoM55NK8SYkaTqHHrCM=";
      };
      aarch64-darwin = {
        name = "mise-v2026.12.9-macos-arm64";
        hash = "sha256-OcymbhTES9tmEdrTK0SujI39HDUwKZivlpwyURjQis0=";
      };
    };
  };

  miseOverlay =
    _final: prev:
    let
      asset = miseRelease.assets.${prev.stdenv.hostPlatform.system} or null;
    in
    {
      mise =
        if asset == null then
          prev.mise
        else
          prev.stdenv.mkDerivation {
            pname = "mise";
            inherit (miseRelease) version;
            src = prev.fetchurl {
              url = "https://github.com/jdx/mise/releases/download/${miseRelease.tag}/${asset.name}";
              inherit (asset) hash;
            };
            # The release asset is a prebuilt binary, not a source tree.
            dontUnpack = true;
            nativeBuildInputs = lib.optionals prev.stdenv.isLinux [ prev.autoPatchelfHook ];
            buildInputs = lib.optionals prev.stdenv.isLinux [
              prev.glibc
              prev.stdenv.cc.cc.lib
            ];
            installPhase = ''
              install -Dm755 $src $out/bin/mise
            '';
            meta.mainProgram = "mise";
          };
    };

in
{
  overlays = [ miseOverlay ];

  # Build-system support only: catalog CLIs install from Nix (upgrade/ +
  # modules/non-nix). mise stays for tasks and mr-boxington's [wrappers].
  packages = [ pkgs.mise ];
}
