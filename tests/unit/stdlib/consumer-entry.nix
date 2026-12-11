# #214 consumer entrypoints (E1–E4). Docs/examples are the primary wire;
# these goldens keep the pin, the examples, and this repository's dogfood
# call site from drifting apart.
{ lib, ... }:
let
  root = ../../..;
  flake = builtins.getFlake (toString root);
  consumerDevenvNix = builtins.readFile (root + "/consumer-devenv.nix.example");
  consumerDevenvYaml = builtins.readFile (root + "/consumer-devenv.yaml.example");
  consumerFlake = builtins.readFile (root + "/consumer-flake.nix.example");
  applyMd = builtins.readFile (root + "/docs/content/apply.md");
  dogfoodBarrel = builtins.readFile (root + "/modules/devenv.nix");
  has = needle: haystack: lib.hasInfix needle haystack;
in
{
  # E1: the pin publishes lib only.
  testConsumerEntryFlakeOutputsLibOnly = {
    expr = {
      names = builtins.attrNames flake.outputs;
      noDevenvModules = !(flake ? devenvModules);
      noStdlibAlias = !(flake ? stdlib);
    };
    expected = {
      names = [ "lib" ];
      noDevenvModules = true;
      noStdlibAlias = true;
    };
  };

  # E2: canonical entry is devenv.nix importing the load result.
  testConsumerEntryDevenvExampleLoadsLib = {
    expr = {
      hasLoad = has "inputs.devenv-stdlib.lib.devenv.load" consumerDevenvNix;
      hasPresets = has "presets = [ ./presets ]" consumerDevenvNix;
      yamlImportsDevenvNix = has "- ./devenv.nix" consumerDevenvYaml;
      yamlPinsStdlib = has "devenv-stdlib:" consumerDevenvYaml;
      applyNamesDevenvEntry = has "consumer-devenv.nix.example" applyMd;
      applyRejectsFlakeFalse = has "flake: false" applyMd;
    };
    expected = {
      hasLoad = true;
      hasPresets = true;
      yamlImportsDevenvNix = true;
      yamlPinsStdlib = true;
      applyNamesDevenvEntry = true;
      applyRejectsFlakeFalse = true;
    };
  };

  # E3: the optional flake example is pin + follows, not an unwired shell module.
  # Match nested (`devenvModules =`) and dotted (`devenvModules.default =`)
  # assignment forms. Comment-only mentions (no `=` / `.` after the name) pass.
  testConsumerEntryFlakeExampleHasNoDevenvModulesDefault = {
    expr = {
      noDefaultAssign = !(has "devenvModules =" consumerFlake) && !(has "devenvModules." consumerFlake);
      mentionsLibOnly = has "lib only" consumerFlake || has "only flake output is lib" consumerFlake;
      pointsAtDevenvNix = has "consumer-devenv.nix.example" consumerFlake;
    };
    expected = {
      noDefaultAssign = true;
      mentionsLibOnly = true;
      pointsAtDevenvNix = true;
    };
  };

  # E4 / I9: this repository acquires lib via callable flake outputs and calls load.
  testConsumerEntryDogfoodCallsLoad = {
    expr = {
      callableOutputs = has "(import ../flake.nix).outputs" dogfoodBarrel;
      usesLib = has ").lib;" dogfoodBarrel || has ").lib\n" dogfoodBarrel;
      callsLoad = has "stdlib.devenv.load" dogfoodBarrel;
      privateBundle = has "presets = [ ../bundle ]" dogfoodBarrel;
      # #225: policy modules reach the dogfood shell through load, never by
      # importing modules/ directly.
      noDirectDebtmap = !(has "./debtmap" dogfoodBarrel);
    };
    expected = {
      callableOutputs = true;
      usesLib = true;
      callsLoad = true;
      privateBundle = true;
      noDirectDebtmap = true;
    };
  };
}
