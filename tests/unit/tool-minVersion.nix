# VER-01–VER-08: fail-closed tool version gates and dependencies.
# Reuses the feature suites so each scenario has one definition.
harness@{ lib, stdlib, ... }:
let
  e2e = import ../lib/e2e.nix { inherit lib; };

  host = import ../lib/devenv-host.nix { inherit lib stdlib; };
  hello =
    (builtins.derivation {
      name = "fake-hello";
      system = builtins.currentSystem;
      builder = "/bin/sh";
    })
    // {
      meta.mainProgram = "hello";
    };
  eval =
    tools: version: config:
    (lib.evalModules {
      modules = [
        {
          _module.args.pkgs = {
            inherit hello;
            runCommandLocal =
              name: _env: _script:
              if version == null then
                throw "unexpected version probe: ${name}"
              else
                ../fixtures/tool-version + "/${version}";
          };
        }
        host
        { inherit config; }
        (stdlib.devenv.load {
          inherit tools;
          obligations = [ { id = "acme.license"; } ];
          categories = {
            tree.lang.python.cross.categoryPolicy = "version-lab";
            policies.version-lab = stdlib.categories.policy.mkOverlayPolicy {
              message = "version lab required";
            };
          };
        })
      ];
    }).config;
  rows =
    prefixes: cfg: lib.filter (a: lib.any (p: lib.hasPrefix p a.message) prefixes) cfg.assertions;
  gated = [ ../fixtures/cross-layer/tools ];
  deps = [ ../fixtures/loader-inventory/tools ];
in
e2e.select harness [
  {
    file = ./stdlib/tool-version-gates.nix;
    cases = {
      testVer01AtOrAboveMinimum = "testGatePassesWhenCliAtLeastMin";
      testVer03NoMinimum = "testNoMinVersionEmitsNothingAndNeverProbes";
      testVer04NoWarnKnob = "testNoWarnKnob";
    };
  }
  {
    file = ./stdlib/tool-version.nix;
    cases = {
      testVer05SatisfiesUnknown = "testSatisfiesUnknownInstalled";
      testVer05SatisfiesEqual = "testSatisfiesEqualWithPadding";
    };
  }
]
// {
  testVer02BelowMinimum = {
    expr = rows [ "stdlib.assert.minVersion:" ] (
      eval gated "below.txt" {
        languages.python.enable = true;
        stdlib.categories.policies.version-lab.mode = "on";
        tools.cross-a.enable = true;
        stdlib."assert".exec.enable = true;
      }
    );
    expected = [
      {
        assertion = false;
        message = "stdlib.assert.minVersion: tools.cross-a: installed 1.9.0 < minVersion 2.0.0";
      }
    ];
  };

  # VER-06: with the category unavailable and the tool left off, no probe runs.
  testVer06UnavailableCategoryLeavesGateIdle = {
    expr =
      let
        cfg = eval gated null {
          languages.python.enable = true;
          stdlib.categories.policies.version-lab.available = false;
          stdlib."assert".exec.enable = true;
        };
        forced = eval gated "at-least.txt" {
          languages.python.enable = true;
          stdlib.categories.policies.version-lab.available = false;
          stdlib."assert".exec.enable = true;
          tools.cross-a.enable = true;
        };
      in
      {
        enabled = cfg.tools.cross-a.enable;
        gate = rows [ "stdlib.assert.minVersion:" ] cfg;
        forcedCategoryFails = lib.any (
          a: !a.assertion && lib.hasPrefix "category version-lab:" a.message
        ) forced.assertions;
      };
    expected = {
      enabled = false;
      gate = [ ];
      forcedCategoryFails = true;
    };
  };

  testVer07DependencyUnmet = {
    expr = rows [ "tools.inventory-dependent.enable requires" ] (
      eval deps null {
        tools.inventory-dependent.enable = true;
        tools.inventory-base.enable = lib.mkForce false;
      }
    );
    expected = [
      {
        assertion = false;
        message = "tools.inventory-dependent.enable requires tools.inventory-base.enable";
      }
    ];
  };

  testVer08DependencyMet = {
    expr =
      let
        cfg = eval deps null { tools.inventory-dependent.enable = true; };
      in
      {
        base = cfg.tools.inventory-base.enable;
        rows = rows [ "tools.inventory-dependent.enable requires" ] cfg;
      };
    expected = {
      base = true;
      rows = [
        {
          assertion = true;
          message = "tools.inventory-dependent.enable requires tools.inventory-base.enable";
        }
      ];
    };
  };
}
