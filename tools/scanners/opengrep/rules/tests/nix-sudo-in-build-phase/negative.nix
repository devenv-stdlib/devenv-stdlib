# Negative fixture for nix-sudo-in-build-phase: an ordinary install phase.
{ stdenv }:
stdenv.mkDerivation {
  pname = "safe";
  version = "0";
  installPhase = ''
    install -m 644 /dev/null $out
  '';
}
