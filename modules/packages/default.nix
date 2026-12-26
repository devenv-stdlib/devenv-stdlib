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
    pkgs.nixfmt
    pkgs.bats
    pkgs.parallel # bats --jobs
    pkgs.shellcheck
    pkgs.commitlint
    (import ./copier.nix { inherit pkgs; })
    pkgs.nodejs
    pkgs.navi
  ]
  ++ lib.optional config.services.redis.enable pkgs.iredis;
}
