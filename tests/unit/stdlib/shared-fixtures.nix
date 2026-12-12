# tests/lib/harness.nix and tests/lib/devenv-host.nix: the fixtures every
# topic file shares, and the devenv option surface they stand in for.
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  harness = import ../../lib/harness.nix { inherit lib; };
  host = import ../../lib/devenv-host.nix { inherit lib stdlib; };
  hostOptions = builtins.attrNames host.options;
in
{
  # Topics get the library, the stdlib attrset, and its common members.
  testHarnessForwardsSharedFixtures = {
    expr = {
      # A marker, not ==: attribute equality would force all of nixpkgs lib.
      sameLib = harness.lib.version == lib.version;
      stdlib = harness.stdlib ? mkTool && harness.stdlib ? nixUnit;
      ci = harness.ci ? backends && harness.ci ? matrix;
      project = harness.project ? vscodeRecommendations;
      debtmap = harness.debtmap ? official;
      versions = harness.versions ? languageMatrixPlan;
    };
    expected = {
      sameLib = true;
      stdlib = true;
      ci = true;
      project = true;
      debtmap = true;
      versions = true;
    };
  };

  testHarnessPolicyDefaultsAndOverrides = {
    expr = {
      defaults = harness.policy { min = "1.0"; };
      full = harness.policy {
        min = "1.0";
        max = "2.0";
        versions = [ "1.5" ];
        unsupported = [ "9.9" ];
      };
    };
    expected = {
      defaults = {
        min = "1.0";
        max = null;
        versions = [ ];
        unsupported = [ ];
      };
      full = {
        min = "1.0";
        max = "2.0";
        versions = [ "1.5" ];
        unsupported = [ "9.9" ];
      };
    };
  };

  testHarnessContains = {
    expr = [
      (harness.contains "b" "abc")
      (harness.contains "z" "abc")
    ];
    expected = [
      true
      false
    ];
  };

  # The host fixture stands in for devenv: the options the loader writes to.
  # The whole list is the contract, so a dropped option fails here.
  testHostDeclaresDevenvSurface = {
    expr = hostOptions;
    expected = [
      "assertions"
      "enterShell"
      "env"
      "files"
      "git-hooks"
      "languages"
      "name"
      "packages"
      "processes"
      "scripts"
      "services"
      "tasks"
      "treefmt"
      "warnings"
    ];
  };

  testHostEnablesNothingByDefault = {
    expr = {
      python = host.options.languages.python.enable.default;
      postgres = host.options.services.postgres.enable.default;
      tasks = host.options.tasks.default;
    };
    expected = {
      python = false;
      postgres = false;
      tasks = { };
    };
  };
}
