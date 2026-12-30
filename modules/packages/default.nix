{
  pkgs,
  lib,
  config,
  ...
}:
{
  packages = [
    pkgs.git
    pkgs.gh
    pkgs.jq
    pkgs.ripgrep
    pkgs.fd
    pkgs.direnv
    pkgs.bats
    pkgs.parallel # bats --jobs
    (import ./copier.nix { inherit pkgs; })
    pkgs.nodejs
    pkgs.navi
  ]
  ++ lib.optional config.services.redis.enable pkgs.iredis;
}
