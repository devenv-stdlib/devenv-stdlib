# CI schema asserts (lib.assert.ci): step effect (#298), runner OS (#300) and
# CPU/memory floors (#301), applied to a MatrixPlan at generate time.
#
# Each check returns true (or the plan) on success and throws the locked
# MSG-CI-* text on failure. The `*Problems` functions return every problem as
# a list instead, for reports and tests.
{ lib }:
let
  steps = import ./steps.nix { inherit lib; };
  runners = import ./runners.nix { inherit lib; };
  plan = import ./plan.nix { inherit lib; };
in
{
  inherit (steps)
    stepProblems
    checkSteps
    ;
  inherit (runners)
    runnerProblems
    checkRunner
    ;
  inherit (plan)
    planSteps
    planProblems
    checkPlan
    ;
}
