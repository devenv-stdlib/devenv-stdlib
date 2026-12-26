# Copier 9.19.2 and later support `copier update` in SHA-256 Git repositories,
# including recording conflicts, while retaining support for SHA-1 repositories.
{ pkgs }:
if pkgs.lib.versionAtLeast pkgs.copier.version "9.19.2" then
  pkgs.copier
else
  pkgs.copier.overrideAttrs (old: {
    version = "9.19.2";
    src = pkgs.fetchurl {
      url = "https://github.com/copier-org/copier/archive/refs/tags/v9.19.2.tar.gz";
      hash = "sha256-l+DDBxCAoWnrqlO4KjfesLBvNd5NChKmKBj0DI6+0JA=";
    };
    dependencies = (old.dependencies or [ ]) ++ [ pkgs.python3Packages.platformdirs ];
  })
