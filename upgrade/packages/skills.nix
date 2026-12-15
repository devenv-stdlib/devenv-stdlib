# Vercel skills CLI (npm package `skills`), packaged from the upstream npm
# tarball. It ships plain JavaScript, so nothing is compiled: buildNpmPackage
# only installs the runtime dependencies.
{ pkgs, lib }:
let
  version = "1.5.25";
  npmTarball = pkgs.fetchurl {
    url = "https://registry.npmjs.org/skills/-/skills-${version}.tgz";
    hash = "sha256-URPbbJmcTBzi5j5fXpbxtO7EOEP+t3DQ0r2V71jIIgM=";
  };
in
pkgs.buildNpmPackage {
  pname = "skills";
  inherit version;

  src = pkgs.runCommand "skills-${version}-source" { } ''
    mkdir -p $out
    tar -xzf ${npmTarball} --strip-components=1 -C $out
    cp ${./skills/package-lock.json} $out/package-lock.json
  '';

  npmDepsHash = "sha256-u/7fr8BZKz+sc6+RLqr+vOLp4foG41AgFkAjJC5uPmk=";
  npmFlags = [
    "--omit=dev"
    "--ignore-scripts"
  ];
  dontNpmBuild = true;

  meta = {
    description = "The open agent skills ecosystem";
    homepage = "https://skills.sh/";
    license = lib.licenses.mit;
    mainProgram = "skills";
  };
}
