# Packaging: the flake publishes the devenv-stdlib attrset as `lib`, and as
# nothing else. version / apiVersion goldens live in api.nix; this suite
# covers flake wiring.
{ lib, ... }:
let
  root = ../../..;
  stdlib = import (root + "/stdlib") { inherit lib; };
  flake = builtins.getFlake (toString root);
  # Same call shape as modules/devenv.nix: import flake.nix and invoke outputs.
  calledOutputs = (import (root + "/flake.nix")).outputs {
    nixpkgs = { inherit lib; };
    nix-log = null;
  };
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

  # #214 E1: no module output beside lib (devenvModules would be a deliberate expansion).
  testFlakeHasNoDevenvModulesOutput = {
    expr = flake ? devenvModules;
    expected = false;
  };

  # I2 / decision 7: the published loader's helpers are private. lib.devenv is
  # the load function, and nothing else.
  testLoaderInternalsAreNotPublished = {
    expr = builtins.attrNames flake.lib.devenv;
    expected = [ "load" ];
  };

  # PRD 213 section 5 (#94): the conventionalcommits preset counts a
  # `feat!:` subject as breaking, so semantic-release bumps the major and
  # apiVersion follows.
  testReleaseUsesConventionalCommits = {
    expr =
      let
        release = builtins.fromJSON (builtins.readFile (root + "/.releaserc.json"));
        plugin = name: lib.findFirst (p: builtins.isList p && builtins.head p == name) null release.plugins;
        preset =
          name:
          let
            p = plugin name;
          in
          if p != null && builtins.length p > 1 then (builtins.elemAt p 1).preset or null else null;
      in
      {
        analyzer = preset "@semantic-release/commit-analyzer";
        notes = preset "@semantic-release/release-notes-generator";
      };
    expected = {
      analyzer = "conventionalcommits";
      notes = "conventionalcommits";
    };
  };

  # modules/devenv.nix reads this repository's own output by calling the
  # flake's outputs function with the devenv inputs.
  testFlakeOutputsCallableWithoutFlakeInputs = {
    expr = calledOutputs.lib.version;
    expected = stdlib.version;
  };

  # #214 E4: callable outputs expose devenv.load the way consumers call the pin.
  testFlakeOutputsExposeDevenvLoad = {
    expr = builtins.isFunction calledOutputs.lib.devenv.load;
    expected = true;
  };

  testFlakeInputNames = {
    expr = builtins.attrNames flake.inputs;
    expected = [
      "nix-log"
      "nixpkgs"
    ];
  };
}
