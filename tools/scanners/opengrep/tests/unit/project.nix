# The opengrep scanner leaf through the published loader: the hook fails on
# findings by default, the policy path or the tool option keeps it reporting
# without failing, and the applied preset is what covers the obligation. It
# also scans the pinned upstream rules AND the framework's local rules, and
# the local list is an option a project can extend.
{ lib, ... }:
let
  stdlib = import <devenv4monorepo/stdlib> { inherit lib; };
  host = import <devenv4monorepo/tests/lib/devenv-host.nix> { inherit lib stdlib; };
  obligations = import <devenv4monorepo/stdlib/obligations.nix> { inherit lib; };
  policy = import <devenv4monorepo/stdlib/policy.nix> { inherit lib; };
  devenvLoad = import <devenv4monorepo/stdlib/devenv.nix> { inherit lib; };

  pkgs = {
    opengrep = {
      type = "derivation";
      outPath = "/pkgs/opengrep";
      meta.mainProgram = "opengrep";
    };
    # Rule tree fixture with a rust directory, so the hook gets one upstream
    # --config; the local rules are the subject of their own tests.
    fetchFromGitHub = _: ../fixtures/rules;
  };

  eval =
    extra:
    (lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        host
        { config = extra; }
        (stdlib.devenv.load { })
      ];
    }).config;

  on = {
    presets.scanners.opengrep.enable = true;
  };

  hookOf = cfg: cfg.git-hooks.hooks.opengrep or { };
  entryOf = extra: (hookOf (eval (on // extra))).entry;
  has = needle: s: lib.hasInfix needle s;

  toolSpecs = map (d: d.spec) (stdlib.mkTool.specs [ <devenv4monorepo/tools/scanners/opengrep.nix> ]);
  presetDecls = devenvLoad.declsOf (devenvLoad.defaultRoots <devenv4monorepo/presets>) (
    stdlib.mkTool.refsFromSpecs (stdlib.mkTool.specs [ <devenv4monorepo/tools/scanners/opengrep.nix> ])
  );

  # One applicable obligation entry, resolved against the evaluated config.
  resolutionOf =
    cfg: id:
    policy.resolve
      {
        config = cfg;
        inherit presetDecls toolSpecs;
        linterCatalog = { };
        now = "2026-06-15";
      }
      {
        inherit id;
        applies = _: true;
        description = "test obligation";
      };

  localDir = <devenv4monorepo/tools/scanners/opengrep/rules>;
  configArg = path: "--config ${lib.escapeShellArg (toString path)}";
in
{
  # A finding is an error: the hook runs the scan with --error.
  testFindingFailsByDefault = {
    expr = {
      enabled = (hookOf (eval on)).enable;
      errors = has "--error" (entryOf { });
      scansWholeTree = (hookOf (eval on)).pass_filenames;
      configsRust = has "--config" (entryOf { });
    };
    expected = {
      enabled = true;
      errors = true;
      scansWholeTree = false;
      configsRust = true;
    };
  };

  # Explicit opt-out: scan and report, never fail.
  testOptOutDoesNotFail = {
    expr = has "--error" (entryOf {
      tools.opengrep.failOnFindings = false;
    });
    expected = false;
  };

  # The ordinary reasoned waiver path does the same.
  testWaiverDoesNotFail = {
    expr = has "--error" (entryOf {
      stdlib.policy.scanners.opengrep.waiver = "findings triaged; scanner stays advisory here";
    });
    expected = false;
  };

  # The applied preset covers the obligation. This is the positive case.
  testObligationMetByPreset = {
    expr =
      let
        resolved = resolutionOf (eval on) "scanners.opengrep";
      in
      {
        inherit (resolved) outcome;
        inherit (resolved) by;
      };
    expected = {
      outcome = "met";
      by = "presets.scanners.opengrep";
    };
  };

  # Negative case: the tool without the preset leaves it open, so the id can
  # fail - it is not satisfied by the very predicate that applies it.
  testObligationOpenWithoutThePreset = {
    expr =
      let
        resolved = resolutionOf (eval {
          tools.opengrep.enable = true;
        }) "scanners.opengrep";
      in
      resolved.outcome;
    expected = "fail";
  };

  # A waiver holds the obligation even when no leaf covers it.
  testObligationHeldByWaiver = {
    expr =
      let
        resolved = resolutionOf (eval {
          tools.opengrep.enable = true;
          stdlib.policy.scanners.opengrep.waiver = "triaged";
        }) "scanners.opengrep";
      in
      {
        inherit (resolved) outcome;
        inherit (resolved) by;
      };
    expected = {
      outcome = "met";
      by = "waived: triaged";
    };
  };

  # The opt-out removes the obligation instead of leaving it unmet.
  testOptOutRemovesTheObligation = {
    expr =
      let
        cfg = eval {
          tools.opengrep.enable = true;
          tools.opengrep.failOnFindings = false;
        };
        ids = map (entry: entry.id) (obligations.applicable cfg);
      in
      lib.elem "scanners.opengrep" ids;
    expected = false;
  };

  # The shipped rules directory is the default, so enabling the preset is
  # enough to run them.
  testOpengrepLocalRulesDefault = {
    expr = map toString (eval { }).tools.opengrep.localRules;
    expected = [ (toString localDir) ];
  };

  testOpengrepHookPassesLocalRules = {
    expr = lib.hasInfix (configArg localDir) (entryOf { });
    expected = true;
  };

  # A project can replace the default with its own rules.
  testOpengrepLocalRulesAreConfigurable = {
    expr = lib.hasInfix (configArg <devenv4monorepo/tools/scanners/opengrep/rules/tests>) (entryOf {
      tools.opengrep.localRules = [ <devenv4monorepo/tools/scanners/opengrep/rules/tests> ];
    });
    expected = true;
  };
}
