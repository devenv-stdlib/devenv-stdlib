# Roots and helpers for the mock tools/presets tree used by the main suite.
# Real tools/ and presets/ stay covered by per-owner suites.
{ lib }:
let
  root = ../fixtures/mock-framework;
  presetsRoot = root + "/presets";
  toolsRoot = root + "/tools";
in
{
  inherit lib root;
  tools = toolsRoot;
  presets = presetsRoot;

  # Preset category roots of the mock tree. demo/, ide/ and terminal/ are not
  # defaultRoots categories, so they have to be named.
  presetRoots = [
    (presetsRoot + "/python")
    (presetsRoot + "/terminal")
    (presetsRoot + "/ide")
    (presetsRoot + "/demo")
    (presetsRoot + "/fixtures")
    (presetsRoot + "/ci")
  ];

  # Arguments for the loader's private modulesFor: the mock tree and nothing
  # else.
  loadArgs = {
    categoryRoots = [
      (presetsRoot + "/python")
      (presetsRoot + "/terminal")
      (presetsRoot + "/ide")
      (presetsRoot + "/demo")
      (presetsRoot + "/fixtures")
      (presetsRoot + "/ci")
    ];
    tools = [ toolsRoot ];
  };
}
