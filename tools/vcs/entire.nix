# Entire CLI (entireio/cli) is a version-control CLI for Entire, a Git forge
# built around agent-human collaboration. Repositories are hosted on
# entire:// remotes (with optional GitHub mirrors); Trails replace pull
# requests. https://entire.com · https://github.com/entireio/cli
#
# Pinned to the upstream GitHub release instead of nixpkgs: nixpkgs lags
# (entire-0.10.x) and the docs/cheats here target the current CLI. The
# release tarball also ships git-remote-entire, installed next to the CLI so
# entire:// remotes work.
{ lib, stdlib, ... }:
let
  release = stdlib.binary.fromGithubRelease {
    pname = "entire";
    version = "0.13.7";
    owner = "entireio";
    repo = "cli";
    bin = "entire";
    archives = {
      x86_64-linux = {
        archive = "entire_linux_amd64.tar.gz";
        hash = "sha256-nGeh5eeBwtD+COfQF5En0Cwyjyw1vKRm8U6aFcUd6Vg=";
      };
      aarch64-linux = {
        archive = "entire_linux_arm64.tar.gz";
        hash = "sha256-s8Op4S7GN7UT9w1nM7n94uTvWOIbQb5wYcmtoxmt+n8=";
      };
      x86_64-darwin = {
        archive = "entire_darwin_amd64.tar.gz";
        hash = "sha256-PdLXhofB1gWpbSKRCkUAsqdxvuObrg13IZ64+B/qcOI=";
      };
      aarch64-darwin = {
        archive = "entire_darwin_arm64.tar.gz";
        hash = "sha256-1IRzpb4Giogv5M0pQ4TwikAQs2jV+ytq/PhAwYyeA0c=";
      };
    };
    # The shared builder installs only `bin`; the same tarball also carries
    # the git remote helper at its root, so add it here.
    postFixup = _pkgs: ''
      install -m755 git-remote-entire $out/bin/git-remote-entire
    '';
    meta = {
      description = "CLI for the Entire Git forge: Trails instead of pull requests";
      license = lib.licenses.mit;
    };
  };

  # Tests may stub pkgs.entire; real evals use the GitHub release.
  package = pkgs': pkgs'.entire or (release pkgs');
in
{
  name = "entire";
  category = "vcs";
  description = "CLI for the Entire Git forge: Trails instead of pull requests";
  install = {
    kind = "binary";
    inherit package;
  };
}
