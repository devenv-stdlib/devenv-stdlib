# tests/lib/suite.nix: what a suite directory loads, skips, and refuses.
# Fixture: tests/fixtures/suite-load (default.nix and harness.nix throw, a
# nested directory throws, so a successful load proves all three are skipped).
{ lib, ... }:
let
  suite = import ../../lib/suite.nix { inherit lib; };
  loaded = suite.load ../../fixtures/suite-load;
in
{
  # default.nix and harness.nix are the suite entry and the shared fixtures,
  # not topics; the nested directory is not a topic either.
  testSuiteLoadSkipsEntryHarnessAndNested = {
    expr = builtins.attrNames loaded;
    expected = [
      "testA"
      "testB"
    ];
  };

  # Topics are imported with the harness argument set, like owner suites.
  testSuiteLoadPassesHarnessArguments = {
    expr = loaded.testA.expr;
    expected = true;
  };

  testSuiteLoadKeepsTopicPayload = {
    expr = loaded.testB;
    expected = {
      expr = true;
      expected = true;
    };
  };

  # Two topics may not define the same test name: one would silently win.
  testSuiteMergeRejectsDuplicate = {
    expr =
      (builtins.tryEval (
        suite.mergeTests "dup"
          {
            shared = {
              expr = 1;
              expected = 1;
            };
          }
          {
            shared = {
              expr = 2;
              expected = 2;
            };
          }
      )).success;
    expected = false;
  };

  testSuiteMergeKeepsDistinct = {
    expr = builtins.attrNames (suite.mergeTests "ok" { a = { }; } { b = { }; });
    expected = [
      "a"
      "b"
    ];
  };

  # The main suite is cross-cutting only: it folds its own directory and
  # stdlib/, and never imports production tools/ or presets/ (real leaves are
  # covered by owner suites). tests/unit/devenv-shell.nix and surface.nix may
  # evaluate them from inside a topic, which is not an import of the suite.
  testMainSuiteEntryImportsOnlyLocalRoots = {
    expr =
      let
        entry = builtins.readFile ../default.nix;
      in
      {
        tools = lib.hasInfix "../../tools" entry;
        presets = lib.hasInfix "../../presets" entry;
        local = lib.hasInfix "./." entry && lib.hasInfix "./stdlib" entry;
      };
    expected = {
      tools = false;
      presets = false;
      local = true;
    };
  };
}
