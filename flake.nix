# Publishes the devenv-stdlib attrset. outputs.stdlib and outputs.lib are the
# same value. Consumers pin this flake and load presets with
# stdlib.devenv.load (see consumer-flake.nix.example).
{
  description = "devenv-stdlib: presets and tools for devenv shells";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    # Private backend for stdlib.log (not part of the public stdlib API).
    nix-log.url = "github:rvolosatovs/nix-log";
  };

  outputs =
    inputs:
    let
      stdlib = import ./stdlib {
        inherit (inputs.nixpkgs) lib;
        # stdlib.log wraps it; callers never see nix-log.
        inherit (inputs) nix-log;
      };
    in
    {
      inherit stdlib;
      lib = stdlib;
    };
}
