# CI-08–CI-10: workflow step generation assertions.
# Reuses the feature suites so each scenario has one definition.
harness@{ lib, stdlib, ... }:
let
  e2e = import ../lib/e2e.nix { inherit lib; };
in
e2e.select harness [
  {
    file = ../unit/assert-ci.nix;
    cases = {
      testCi08StepUsesOrRun = "testStepUsesOrRunPasses";
      testCi09StepEmpty = "testStepMissingUsesAndRun";
      testCi10StepInert = "testStepIfFalseIsInert";
    };
  }
]
