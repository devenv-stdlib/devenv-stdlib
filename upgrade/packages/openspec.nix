# OpenSpec CLI (npm package `@fission-ai/openspec`), packaged from the
# upstream npm tarball. It ships plain JavaScript, so nothing is compiled:
# buildNpmPackage only installs the runtime dependencies.
{ pkgs, lib }:
let
  version = "2.3.0";
  npmTarball = pkgs.fetchurl {
    url = "https://registry.npmjs.org/@fission-ai/openspec/-/openspec-${version}.tgz";
    hash = "sha256-NNhtOi5PkQRJOi2MMQk/2LxSpgFu2wiNBz58Z5s8VLA=";
  };
in
pkgs.buildNpmPackage {
  pname = "openspec";
  inherit version;

  src = pkgs.runCommand "openspec-${version}-source" { } ''
    mkdir -p $out
    tar -xzf ${npmTarball} --strip-components=1 -C $out
    cp ${./openspec/package-lock.json} $out/package-lock.json
  '';

  npmDepsHash = "sha256-PLiZ+epBQgS5Pfr5BYYdvB3aR1FXQMVG9Ic0IC1fYCI=";
  npmFlags = [
    "--omit=dev"
    "--ignore-scripts"
  ];
  dontNpmBuild = true;

  meta = {
    description = "AI-native system for spec-driven development";
    homepage = "https://openspec.dev/";
    license = lib.licenses.mit;
    mainProgram = "openspec";
  };
}
