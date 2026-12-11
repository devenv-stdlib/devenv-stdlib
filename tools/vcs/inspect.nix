# inspect: entity-level code review (Ataraxy Labs stack).
# Upstream ships raw single-binary releases (no archive), so this leaf builds
# the package inline instead of going through stdlib.binary.nix archive helpers.
{ lib, ... }:
let
  package =
    pkgs:
    pkgs.stdenv.mkDerivation {
      pname = "inspect";
      version = "0.1.1";

      src = pkgs.fetchurl {
        url = "https://github.com/Ataraxy-Labs/inspect/releases/download/v0.1.1/inspect-linux-x86_64";
        hash = "sha256-mc9OoqKhBI2Ok2mmpaEeX4TuPzxwbgveBy+bK9ROlro=";
      };

      nativeBuildInputs = lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.autoPatchelfHook ];
      buildInputs = lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.stdenv.cc.libc ];

      dontConfigure = true;
      dontBuild = true;
      dontUnpack = true;

      installPhase = ''
        runHook preInstall
        mkdir -p $out/bin
        install -m755 $src $out/bin/inspect
        runHook postInstall
      '';

      meta = {
        description = "Entity-level code review: structural risk triage of diffs and PRs";
        homepage = "https://github.com/Ataraxy-Labs/inspect";
        mainProgram = "inspect";
        platforms = [ "x86_64-linux" ];
        sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      };
    };
in
{
  name = "inspect";
  category = "vcs";
  description = "structural risk triage for diffs and pull requests";
  install = {
    kind = "binary";
    inherit package;
  };
}
