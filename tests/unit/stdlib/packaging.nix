# Packaging: the flake publishes the devenv-stdlib attrset as `lib`, and as
# nothing else. version / apiVersion goldens live in api.nix; this suite
# covers flake wiring.
{ lib, ... }:
let
  root = ../../..;
  stdlib = import (root + "/stdlib") { inherit lib; };
  flake = builtins.getFlake (toString root);
  required = [
    "apiVersion"
    "devenv"
    "mkTool"
    "version"
  ];
in
{
  testStdlibPublishesLoaders = {
    expr = map (name: builtins.hasAttr name stdlib) required;
    expected = [
      true
      true
      true
      true
    ];
  };

  testFlakeLibVersion = {
    expr = flake.lib.version;
    expected = stdlib.version;
  };

  testFlakeLibMatchesStdlibNames = {
    expr = builtins.attrNames flake.lib;
    expected = builtins.attrNames stdlib;
  };

  testFlakeOutputNames = {
    expr = builtins.attrNames flake.outputs;
    expected = [ "lib" ];
  };

  # modules/devenv.nix reads this repository's own output by calling the
  # flake's outputs function with the devenv inputs.
  testFlakeOutputsCallableWithoutFlakeInputs = {
    expr =
      ((import (root + "/flake.nix")).outputs {
        nixpkgs = { inherit lib; };
        nix-log = null;
      }).lib.version;
    expected = stdlib.version;
  };

  testFlakeInputNames = {
    expr = builtins.attrNames flake.inputs;
    expected = [
      "nix-log"
      "nixpkgs"
    ];
  };
}
