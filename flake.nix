# Publishes the devenv-stdlib attrset as outputs.lib (and only lib). Consumers
# pin this flake and import lib.devenv.load from devenv.nix — see
# consumer-devenv.nix.example and consumer-devenv.yaml.example.
{
  description = "devenv-stdlib: presets and tools for devenv shells";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    # Private backend for stdlib.log (not part of the public stdlib API).
    nix-log.url = "github:rvolosatovs/nix-log";
  };

  outputs = inputs: {
    lib = import ./stdlib {
      inherit (inputs.nixpkgs) lib;
      # stdlib.log wraps it; callers never see nix-log.
      inherit (inputs) nix-log;
    };
  };
}
