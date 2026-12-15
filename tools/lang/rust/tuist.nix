# Tuist, a build and test insights service: its CLI wraps cargo
# (`tuist cargo build|test|clippy ...` run the real cargo and record the run).
#
# nixpkgs ships tuist only for aarch64-darwin, so Linux installs the upstream
# release archive. That archive is a tarball holding one `tuist` binary at its
# root. The release tag has no `v` prefix, while
# stdlib.binary.fromGithubRelease builds .../releases/download/v<version>/, so
# the derivation lives here instead.
#
# The Linux binary is statically linked: readelf -d reports no NEEDED entries.
# autoPatchelfHook and the libc/libstdc++ inputs stay in case a later release
# links dynamically again.
{ lib, ... }:
let
  version = "4.220.0";

  archives = {
    x86_64-linux = {
      archive = "tuist-linux-x86_64.tar.gz";
      hash = "sha256-foCJSuGSLnqi4yBDSv6hFWooyE/Lc3YwcA38xEF0w8Q=";
    };
    aarch64-linux = {
      archive = "tuist-linux-aarch64.tar.gz";
      hash = "sha256-+hYWJrHrBAMqUDxQFuockekEAz1TNb8pSqp7ZCf7D/c=";
    };
  };

  release =
    pkgs':
    let
      inherit (pkgs') stdenv;
      inherit (stdenv.hostPlatform) system;
      selected = archives.${system} or (throw "tuist: unsupported platform ${system}");
    in
    stdenv.mkDerivation {
      pname = "tuist";
      inherit version;
      src = pkgs'.fetchurl {
        url = "https://github.com/tuist/tuist/releases/download/${version}/${selected.archive}";
        inherit (selected) hash;
      };
      nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [ pkgs'.autoPatchelfHook ];
      buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
        stdenv.cc.libc
        stdenv.cc.cc.lib
      ];
      dontConfigure = true;
      dontBuild = true;
      sourceRoot = ".";
      installPhase = ''
        runHook preInstall
        mkdir -p $out/bin
        install -m755 tuist $out/bin/tuist
        runHook postInstall
      '';
      meta = {
        description = "Build and test insights CLI that wraps cargo";
        homepage = "https://tuist.dev";
        license = lib.licenses.mit;
        mainProgram = "tuist";
        platforms = builtins.attrNames archives;
        sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      };
    };

  # Tests stub pkgs.tuist; real evals build the release on Linux and use
  # nixpkgs' darwin-only package where it exists. nixpkgs' attribute is present
  # on every platform but its meta refuses evaluation outside aarch64-darwin,
  # so a plain `or` would never reach the release: check the platforms first.
  package =
    pkgs':
    let
      candidate = pkgs'.tuist or null;
    in
    if builtins.isAttrs candidate then
      (
        if builtins.elem pkgs'.stdenv.hostPlatform.system (candidate.meta.platforms or [ ]) then
          candidate
        else
          release pkgs'
      )
    else if candidate != null then
      candidate
    else
      release pkgs';

  # Tuist refuses to wrap cargo when it is another tool's shim (mr-boxington),
  # so point it at this shell's toolchain unless the project already chose one.
  toolchainSnippet = ''
    if [ -n "''${DEVENV_PROFILE:-}" ] && [ -x "$DEVENV_PROFILE/bin/cargo" ]; then
      export TUIST_CARGO_EXECUTABLE="''${TUIST_CARGO_EXECUTABLE:-$DEVENV_PROFILE/bin/cargo}"
    fi
  '';
in
{
  name = "tuist";
  category = "lang.rust";
  description = "Tuist build and test insights CLI, wrapping cargo";
  install = {
    kind = "binary";
    inherit package;
  };
  project =
    { pkgs, ... }:
    {
      packages = [ (package pkgs) ];
      enterShell = toolchainSnippet;
    };
}
