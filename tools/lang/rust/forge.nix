# Forge, a Rust codegen backend and shared build cache, selected beside cargo
# by supported.rust.compilers. `forge` takes cargo's command line, runs the
# real cargo and compiles with its own backend instead of LLVM.
#
# The release archive carries the CLI under bin/ and one backend plugin per
# supported rustc under backend/. stdlib.binary.fromGithubRelease installs a
# single file from the archive root, so the derivation lives here.
#
# Limits worth knowing:
# - The plugins are built for the official rustc 1.100.1, 1.99.1 and
#   nightly-2026-11-13 builds (what a rust-overlay channel installs). Any
#   other rustc still builds, through LLVM, after a one-line warning.
# - The plugin's librustc_driver dependency stays unresolved on purpose:
#   rustc provides it when it loads the plugin.
# - The prebuilt binary needs glibc 2.39 or newer from the nixpkgs it is
#   patched against.
# - `forge doctor` reports the plugin as having "no marker". `forge setup`
#   writes that marker, and a store install does not run it.
# - Only x86_64-linux has been built and run. The other two hashes come from
#   the release's signed SHA256SUMS file.
# nixpkgs' own `forge` attribute is an unrelated package.
{ lib, ... }:
let
  version = "0.2.0";

  archives = {
    x86_64-linux = {
      archive = "forge-v${version}-x86_64-unknown-linux-gnu.tar.gz";
      hash = "sha256-1zkxQ86GPx+Jh8bGc1FGkY1ChGovWyLff6NkOwLavNE=";
    };
    aarch64-linux = {
      archive = "forge-v${version}-aarch64-unknown-linux-gnu.tar.gz";
      hash = "sha256-9wvXIR83y9S7OJYLD6eJ7kX+nGzwMkfqcTjrGObeP+4=";
    };
    aarch64-darwin = {
      archive = "forge-v${version}-aarch64-apple-darwin.tar.gz";
      hash = "sha256-+/nfLosQnzJBshMK2ruMIxMzgZSzj8zUxKPLT6sv76A=";
    };
  };

  release =
    pkgs':
    let
      inherit (pkgs') stdenv;
      inherit (stdenv.hostPlatform) system;
      selected = archives.${system} or (throw "forge: unsupported platform ${system}");
    in
    stdenv.mkDerivation {
      pname = "forge";
      inherit version;
      src = pkgs'.fetchurl {
        url = "https://github.com/0xtlt/forge/releases/download/v${version}/${selected.archive}";
        inherit (selected) hash;
      };
      nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [ pkgs'.autoPatchelfHook ];
      buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
        stdenv.cc.libc
        stdenv.cc.cc.lib
      ];
      autoPatchelfIgnoreMissingDeps = [ "librustc_driver-*.so" ];
      dontConfigure = true;
      dontBuild = true;
      sourceRoot = ".";
      installPhase = ''
        runHook preInstall
        mkdir -p $out/bin
        install -m755 bin/forge $out/bin/forge
        cp -R backend $out/backend
        runHook postInstall
      '';
      meta = {
        description = "Rust codegen backend and shared build cache";
        homepage = "https://github.com/0xtlt/forge";
        license = [
          lib.licenses.mit
          lib.licenses.asl20
        ];
        mainProgram = "forge";
        platforms = builtins.attrNames archives;
        sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      };
    };

  # Tests stub pkgs.rust-forge; real evals build the release.
  package = pkgs': pkgs'.rust-forge or (release pkgs');

  # forge prefers a rustup toolchain when rustup is installed, and otherwise
  # takes cargo from PATH, where another tool may have placed a shim. Point it
  # at this shell's toolchain unless the project already chose one.
  toolchainSnippet = ''
    if [ -n "''${DEVENV_PROFILE:-}" ]; then
      if [ -z "''${FORGE_CARGO:-}" ] && [ -x "$DEVENV_PROFILE/bin/cargo" ]; then
        export FORGE_CARGO="$DEVENV_PROFILE/bin/cargo"
      fi
      if [ -z "''${FORGE_RUSTC:-}" ] && [ -x "$DEVENV_PROFILE/bin/rustc" ]; then
        export FORGE_RUSTC="$DEVENV_PROFILE/bin/rustc"
      fi
    fi
  '';
in
{
  name = "forge";
  category = "lang.rust";
  description = "Forge Rust codegen backend and shared build cache, a drop-in for cargo";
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
