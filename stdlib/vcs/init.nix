# Initialize new consumer projects with SHA-256 at shell entry.
{ lib, options, ... }:
{
  config = lib.optionalAttrs (options ? enterShell) {
    enterShell = lib.mkBefore (builtins.readFile ./init.sh);
  };
}
