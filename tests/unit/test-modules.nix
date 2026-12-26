# modules/test: the dogfood test scripts and tasks. BATS owns shell/install
# mechanics here; nix-unit owns Nix evaluation and the stdlib/nix-unit.nix
# task.
{ lib, ... }:
let
  unit = import ../../modules/test/unit.nix { };
  integration = import ../../modules/test/integration.nix { pkgs.path = "/nix/store/test-nixpkgs"; };
  devenv = import ../../modules/test/devenv.nix { pkgs = throw "test module pkgs must stay lazy"; };
  unitScript = unit.scripts.test-devenv-unit.exec;
  batsScript = unit.scripts.test-devenv-bats.exec;
  integrationScript = integration.scripts.test-devenv-integration.exec;
  devenvScript = devenv.scripts.test-devenv.exec;
  labels = [
    "ubuntu-24.04"
    "ubuntu-26.04"
    "ubuntu-24.04-arm"
    "ubuntu-26.04-arm"
  ];
  # The text after the first occurrence of `first`, for order assertions.
  after = first: text: lib.concatStringsSep first (lib.drop 1 (lib.splitString first text));
in
{
  # nix-unit first, then BATS: the order is the contract, not just presence.
  # `after` drops only the first occurrence of `first`, so matching the TAP
  # invocation (`--formatter tap`) skips the JUnit fallback (`--formatter junit`).
  testUnitScriptRunsNixUnitTask = {
    expr = {
      runs = lib.hasInfix "nix-unit-test || status=1" unitScript;
      nixUnitBeforeBats = lib.hasInfix "bats --jobs 1 --formatter tap" (
        after "nix-unit-test || status=1" unitScript
      );
    };
    expected = {
      runs = true;
      nixUnitBeforeBats = true;
    };
  };

  # BATS is serial (not verified under --jobs >1) and recursive over tests/,
  # with TAP on stdout and JUnit on disk.
  testUnitScriptBatsIsSerialRecursive = {
    expr = {
      serial = lib.hasInfix "bats --jobs 1" unitScript;
      recursive = lib.hasInfix "--recursive \"$DEVENV_ROOT/tests\"" unitScript;
      tap = lib.hasInfix "--formatter tap" unitScript;
      junit = lib.hasInfix "--report-formatter junit" unitScript;
      failures = lib.hasInfix "--print-output-on-failure" unitScript;
    };
    expected = {
      serial = true;
      recursive = true;
      tap = true;
      junit = true;
      failures = true;
    };
  };

  testUnitScriptEnrichesBatsJunit = {
    expr = {
      enrich = lib.hasInfix "enrich-bats" unitScript;
      output = lib.hasInfix "bats.xml" unitScript;
    };
    expected = {
      enrich = true;
      output = true;
    };
  };

  testUnitTasks = {
    expr = {
      unit = unit.tasks."devenv:test-devenv-unit";
      bats = unit.tasks."devenv:test-devenv-bats";
    };
    expected = {
      unit = {
        exec = "test-devenv-unit";
        showOutput = true;
      };
      bats = {
        exec = "test-devenv-bats";
        showOutput = true;
      };
    };
  };

  # CI runs the nix-unit task as its own step, so the BATS-only script must
  # not run it a second time.
  testBatsOnlyScriptSkipsNixUnit = {
    expr = lib.hasInfix "nix-unit-test" batsScript;
    expected = false;
  };

  # Integration discovers owner suites with the same prune rule as
  # tests/lib/discover-suites.nix, and logs each under a unique slug.
  testIntegrationScriptUsesOwnerDiscovery = {
    expr = {
      pruneUnderscore = lib.hasInfix "-name '_*' -prune" integrationScript;
      pruneTests = lib.hasInfix "-type d -name tests -prune -print" integrationScript;
      perSuite = lib.hasInfix "nix-build -j \"$nix_jobs\" --no-out-link \"$suite\"" integrationScript;
      slug = lib.hasInfix "sed 's|/|--|g'" integrationScript;
    };
    expected = {
      pruneUnderscore = true;
      pruneTests = true;
      perSuite = true;
      slug = true;
    };
  };

  testIntegrationScriptActGates = {
    expr = {
      insideAct = lib.hasInfix "skip act (already inside act)" integrationScript;
      hosted = lib.hasInfix "skip nested act on GitHub-hosted CI" integrationScript;
      noKvm = lib.hasInfix "skip nixosTest inside act" integrationScript;
    };
    expected = {
      insideAct = true;
      hosted = true;
      noKvm = true;
    };
  };

  testIntegrationActMapsUbuntuRunners = {
    expr = {
      integration = map (label: lib.hasInfix "-P ${label}=devenv-act:24.04" integrationScript) labels;
      local = map (
        label: lib.hasInfix "-P ${label}=devenv-act:24.04\n" (builtins.readFile ../../.actrc)
      ) labels;
      shared = lib.length (lib.splitString "\${act_platforms[@]}" integrationScript) - 1;
    };
    expected = {
      integration = map (_: true) labels;
      local = map (_: true) labels;
      shared = 3;
    };
  };

  # One local command: unit first, integration only when unit passed.
  testTestDevenvRunsUnitThenIntegration = {
    expr = {
      unit = lib.hasInfix "test-devenv-unit || status=1" devenvScript;
      unitBeforeIntegration = lib.hasInfix "test-devenv-integration || status=1" (
        after "test-devenv-unit || status=1" devenvScript
      );
      skip = lib.hasInfix "skip integration (unit suite failed)" devenvScript;
      integration = lib.hasInfix "test-devenv-integration || status=1" devenvScript;
      task = devenv.tasks."devenv:test-devenv";
    };
    expected = {
      unit = true;
      unitBeforeIntegration = true;
      skip = true;
      integration = true;
      task = {
        exec = "test-devenv";
        showOutput = true;
      };
    };
  };
}
