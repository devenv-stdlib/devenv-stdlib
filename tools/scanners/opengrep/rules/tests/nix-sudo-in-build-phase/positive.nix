# Positive fixture for nix-sudo-in-build-phase: privilege escalation in a
# sandboxed build, after another statement.
{ stdenv }:
stdenv.mkDerivation {
  pname = "unsafe";
  version = "0";
  installPhase = ''
    mkdir -p $out; sudo install -m 644 /dev/null $out
  '';
}
