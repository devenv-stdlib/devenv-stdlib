# weave: entity-level git merge driver (Ataraxy Labs stack).
# Two binaries are required: weave (CLI) and weave-driver (invoked by git on
# every merge). `weave setup` configures the merge driver in a repo.
{ lib, stdlib, ... }:
let
  # Prebuilt ELFs link libgcc_s (same pattern as build-cleaner / mr-boxington).
  weaveExtraLibs = pkgs': [ pkgs'.stdenv.cc.cc.lib ];

  cli = stdlib.binary.fromGithubRelease {
    pname = "weave";
    version = "0.7.1";
    owner = "Ataraxy-Labs";
    repo = "weave";
    extraBuildInputs = weaveExtraLibs;
    archives = {
      x86_64-linux = {
        archive = "weave-cli-x86_64-unknown-linux-gnu.tar.gz";
        hash = "sha256-XAERY8SXqWmloEKvP8ZGAv2ywJGY+HLYZSLensitlrE=";
      };
    };
    meta = {
      description = "Entity-level semantic merge for Git";
      homepage = "https://github.com/Ataraxy-Labs/weave";
      license = lib.licenses.mit;
    };
  };

  driver = stdlib.binary.fromGithubRelease {
    pname = "weave-driver";
    version = "0.7.1";
    owner = "Ataraxy-Labs";
    repo = "weave";
    bin = "weave-driver";
    extraBuildInputs = weaveExtraLibs;
    archives = {
      x86_64-linux = {
        archive = "weave-driver-x86_64-unknown-linux-gnu.tar.gz";
        hash = "sha256-yrkuYvZzIShQ9QiQMcWdOB1b+z2J17+0kWR80/n7zRk=";
      };
    };
    meta = {
      description = "Git merge driver for weave";
      homepage = "https://github.com/Ataraxy-Labs/weave";
      license = lib.licenses.mit;
    };
  };

  # Both binaries on PATH; git invokes weave-driver by name during merges.
  package =
    pkgs':
    pkgs'.symlinkJoin {
      name = "weave-0.7.1";
      paths = [
        (cli pkgs')
        (driver pkgs')
      ];
    };
in
{
  name = "weave";
  category = "vcs";
  description = "entity-level git merge driver";
  install = {
    kind = "binary";
    inherit package;
  };
}
