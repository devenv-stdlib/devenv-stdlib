# apfmt: experimental Rust formatter, an alternative to rustfmt. It shares
# lang.rust.linters.formatter with rustfmt, so the two are mutually exclusive
# (see stdlib/categories.nix).
#
# nixpkgs does not package apfmt, so the package is built from the crates.io
# release with rustPlatform. apfmt formats one file from stdin or a path to
# stdout and has no in-place mode, so the treefmt formatter wraps it: each file
# is written back only after apfmt succeeds with --result-check, which rejects
# output whose syntax tree differs from the input.
#
# Upstream: https://github.com/spirali/apfmt
{ lib, ... }:
let
  version = "0.2.0";

  release =
    pkgs:
    pkgs.rustPlatform.buildRustPackage {
      pname = "apfmt";
      inherit version;
      src = pkgs.fetchCrate {
        pname = "apfmt";
        inherit version;
        hash = "sha256-Q1jzsQRIqKtywfut1TswsHGnOFEYPHtz/3LwP6fRvWo=";
      };
      cargoHash = "sha256-Q4oIIifzUj+i8LBMYxQ/amXzdFYsffEmuu9hwVLZiHA=";
      meta = {
        description = "An experimental Rust code formatter";
        homepage = "https://github.com/spirali/apfmt";
        license = [
          lib.licenses.mit
          lib.licenses.asl20
        ];
        mainProgram = "apfmt";
      };
    };

  # Tests may stub pkgs.apfmt; real evals build the crate.
  package = pkgs': pkgs'.apfmt or (release pkgs');

  # treefmt hands the formatter file paths and expects them rewritten in place.
  # `cat >` keeps the file's mode and owner, which `mv` would replace.
  inPlace =
    pkgs:
    pkgs.writeShellScript "apfmt-in-place" ''
      set -euo pipefail
      for file in "$@"; do
        tmp="$(mktemp "$file.apfmt.XXXXXX")"
        if ${package pkgs}/bin/apfmt --result-check "$file" > "$tmp"; then
          cat "$tmp" > "$file"
          rm -f "$tmp"
        else
          rm -f "$tmp"
          exit 1
        fi
      done
    '';
in
{
  name = "apfmt";
  category = "lang.rust.linters.formatter";
  description = "apfmt — experimental Rust formatter, an alternative to rustfmt (mutually exclusive with it).";

  install = {
    kind = "binary";
    inherit package;
  };

  provides = [ "rust.format" ];

  # A custom project replaces the binary kind's default, so put the package on
  # PATH here. The treefmt entry is guarded: unit-test fixture hosts have no
  # treefmt option.
  project =
    {
      pkgs,
      options,
      ...
    }:
    {
      packages = [ (package pkgs) ];
    }
    // lib.optionalAttrs (options ? treefmt) {
      treefmt.config.settings.formatter.apfmt = {
        command = inPlace pkgs;
        includes = [ "*.rs" ];
      };
    };
}
