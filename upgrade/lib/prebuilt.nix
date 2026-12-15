# Wrap an upstream prebuilt release artifact as a Nix package: fetch the
# pinned asset, install the binary, patchelf it on Linux. No compilation.
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  glibc,
}:
{
  pname,
  version,
  # system -> { url, hash }; SRI hashes, one pinned asset per platform.
  assets,
  # Installed command name (defaults to pname).
  bin ? pname,
  # Set for archive assets (tar.gz, zip); then `binary` is the path inside.
  unpack ? false,
  binary ? null,
  # Used by stdlib.catalog's homepageContains identity check.
  homepage ? null,
}:
let
  asset =
    assets.${stdenv.hostPlatform.system}
      or (throw "${pname} ${version}: no prebuilt release asset for ${stdenv.hostPlatform.system}");
in
stdenv.mkDerivation {
  inherit pname version;

  src = fetchurl { inherit (asset) url hash; };

  dontUnpack = !unpack;

  nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [ autoPatchelfHook ];
  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    glibc
    stdenv.cc.cc.lib
  ];

  meta = {
    mainProgram = bin;
  }
  // lib.optionalAttrs (homepage != null) { inherit homepage; };

  installPhase = ''
    runHook preInstall
    install -Dm755 ${
      if unpack then
        (if binary == null then throw "${pname}: set binary for an archive asset" else binary)
      else
        "$src"
    } $out/bin/${bin}
    runHook postInstall
  '';
}
