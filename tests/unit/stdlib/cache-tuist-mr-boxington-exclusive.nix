# presets.rust.tuist and presets.cache.mr-boxington together trigger the pin
# obligation cache.tuist-mr-boxington-exclusive. Clear it by disabling one preset
# or with stdlib.policy.cache.tuist-mr-boxington-exclusive.waiver.
{ lib, stdlib, ... }:
let
  host = import ../../lib/devenv-host.nix { inherit lib stdlib; };
  pkgs = {
    tuist = "tuist-fixture";
    mr-boxington = "mbx-fixture";
    writeShellScriptBin = name: _: "/${name}";
  };

  eval =
    extra:
    lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        host
        { config = extra; }
        (stdlib.devenv.load { })
      ];
    };

  rustOn = {
    languages.rust.enable = true;
    presets.rust.supported.enable = true;
    presets.rust.cargo-nextest.enable = false;
    presets.rust.cargo-make.enable = false;
  };

  obligationFails =
    e:
    lib.any (
      a: !a.assertion && lib.hasInfix "cache.tuist-mr-boxington-exclusive" a.message
    ) e.config.assertions;

  appliedPresets = e: {
    tuist = e.config.presets.rust.tuist.result.applied or false;
    mbx = e.config.presets.cache.mr-boxington.result.applied or false;
  };
in
{
  testTuistAloneDoesNotDemandExclusiveObligation = {
    expr =
      let
        e = eval (rustOn // { presets.rust.tuist.enable = true; });
      in
      {
        applied = appliedPresets e;
        fails = obligationFails e;
      };
    expected = {
      applied = {
        tuist = true;
        mbx = false;
      };
      fails = false;
    };
  };

  testMrBoxingtonAloneDoesNotDemandExclusiveObligation = {
    expr =
      let
        e = eval { presets.cache.mr-boxington.enable = true; };
      in
      {
        applied = appliedPresets e;
        fails = obligationFails e;
      };
    expected = {
      applied = {
        tuist = false;
        mbx = true;
      };
      fails = false;
    };
  };

  testBothPresetsAppliedFailsExclusiveObligation = {
    expr =
      let
        e = eval (
          rustOn
          // {
            presets.rust.tuist.enable = true;
            presets.cache.mr-boxington.enable = true;
          }
        );
      in
      {
        applied = appliedPresets e;
        fails = obligationFails e;
        noProvider = lib.any (
          a: !a.assertion && lib.hasInfix "(no framework provider)" a.message
        ) e.config.assertions;
      };
    expected = {
      applied = {
        tuist = true;
        mbx = true;
      };
      fails = true;
      noProvider = true;
    };
  };

  testWaiverClearsExclusiveObligation = {
    expr =
      let
        e = eval (
          rustOn
          // {
            presets.rust.tuist.enable = true;
            presets.cache.mr-boxington.enable = true;
            stdlib.policy.cache.tuist-mr-boxington-exclusive.waiver =
              "temporary: consumer PATH wrapper until stdlib mutual-exclusion ships on the pin";
          }
        );
      in
      {
        applied = appliedPresets e;
        fails = obligationFails e;
      };
    expected = {
      applied = {
        tuist = true;
        mbx = true;
      };
      fails = false;
    };
  };
}
