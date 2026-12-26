# CI-01–CI-05, CI-11, CI-12: matrix, OS, and runner generation assertions.
# Reuses the feature suites so each scenario has one definition.
harness@{ lib, stdlib, ... }:
let
  e2e = import ../lib/e2e.nix { inherit lib; };
in
e2e.select harness [
  {
    file = ../unit/assert-ci.nix;
    cases = {
      testCi01MatrixNonEmpty = "testPlanProblemsAcceptsLanguagePlan";
      testCi04OsMatch = "testRunnerCatalogEntryPasses";
      testCi05OsMismatch = "testRunnerOsFloorMismatch";
      testCi11RunsOnPresent = "testCheckPlanReturnsPlan";
    };
  }
  {
    file = ../unit/ci-matrix.nix;
    cases = {
      testCi02MatrixEmpty = "testLanguagePlanEmptyRunnersThrows";
    };
  }
  {
    file = ../unit/ci-runners.nix;
    cases = {
      testCi03EmptyExpansion = "testMatrixExplicitAllowEmptyThrows";
    };
  }
]
// {
  # CI-12: parked job, permission, and workflow rows are not enforced.
  testCi12ParkedRowsNotEnforced = {
    expr =
      let
        plan = {
          runnerProfiles = stdlib.ci.runners.profilesFor [ "ubuntu-2404-x86_64" ];
          permissions = "write-all";
          needs = [ "missing-job" ];
          jobs.python = {
            command = "devenv test";
            cells = [ { runner = "ubuntu-2404-x86_64"; } ];
            container = "unpinned:latest";
            timeout-minutes = 0;
            continue-on-error = true;
            permissions = "write-all";
            needs = [ "missing-job" ];
          };
        };
      in
      {
        problems = stdlib."assert".ci.planProblems { inherit plan; };
        steps = stdlib."assert".ci.stepProblems {
          job = "python";
          steps = [
            {
              uses = "actions/checkout@main";
              run = "devenv test";
              working-directory = "..";
            }
          ];
        };
      };
    expected = {
      problems = [ ];
      steps = [ ];
    };
  };
}
