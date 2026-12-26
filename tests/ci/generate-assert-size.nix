# CI-06–CI-07: runner CPU and memory generation assertions.
# Reuses the feature suites so each scenario has one definition.
harness@{ lib, stdlib, ... }:
let
  e2e = import ../lib/e2e.nix { inherit lib; };
in
e2e.select harness [
  {
    file = ../unit/assert-ci.nix;
    cases = {
      testCi06SizePasses = "testRunnerLargerExternalRunnersPass";
      testCi07CpuUndersized = "testRunnerCpuFloorFails";
      testCi07MemoryUndersized = "testRunnerMemoryFloorFails";
    };
  }
]
