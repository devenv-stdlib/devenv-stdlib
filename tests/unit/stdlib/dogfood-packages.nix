# The dogfood packages module keeps only convenience tools. Provider-backed
# tools (nixfmt, shellcheck, commitlint, ...) come from their enabled
# linters.* entries, so this list must not shadow them with duplicates.
{ lib, ... }:
let
  packagesModule = import ../../../modules/packages/default.nix;
  stubPkgs = {
    inherit lib;
    git = "/git";
    gh = "/gh";
    jq = "/jq";
    ripgrep = "/ripgrep";
    fd = "/fd";
    direnv = "/direnv";
    bats = "/bats";
    parallel = "/parallel";
    copier = {
      version = "9.19.2";
    };
    nodejs = "/nodejs";
    navi = "/navi";
    iredis = "/iredis";
    # Provider-backed tools are stubbed too: the module must not reference them.
    nixfmt = "/nixfmt";
    shellcheck = "/shellcheck";
    commitlint = "/commitlint";
  };
  evalWith =
    redis:
    (packagesModule {
      pkgs = stubPkgs;
      inherit lib;
      config.services.redis.enable = redis;
    }).packages;
in
{
  testDogfoodPackagesKeepOnlyConvenienceTools = {
    expr = evalWith false;
    expected = [
      "/git"
      "/gh"
      "/jq"
      "/ripgrep"
      "/fd"
      "/direnv"
      "/bats"
      "/parallel"
      stubPkgs.copier
      "/nodejs"
      "/navi"
    ];
  };

  testDogfoodPackagesDoNotInstallProviderBackedTools = {
    expr = {
      nixfmt = builtins.elem stubPkgs.nixfmt (evalWith false);
      shellcheck = builtins.elem stubPkgs.shellcheck (evalWith false);
      commitlint = builtins.elem stubPkgs.commitlint (evalWith false);
    };
    expected = {
      nixfmt = false;
      shellcheck = false;
      commitlint = false;
    };
  };

  testDogfoodPackagesKeepOptionalIredis = {
    expr = lib.last (evalWith true);
    expected = "/iredis";
  };
}
