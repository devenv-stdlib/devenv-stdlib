# CFG-01–CFG-16: configuration file assertions.
# Reuses the feature suites so each scenario has one definition.
harness@{ lib, stdlib, ... }:
let
  e2e = import ../lib/e2e.nix { inherit lib; };
in
e2e.select harness [
  {
    file = ./stdlib/assert-config.nix;
    cases = {
      testCfg01EmptyDefault = "testConfigEmptyListDoesNothing";
      testCfg02JsonExpectPass = "testJsonExpectPass";
      testCfg03JsonExpectFail = "testJsonExpectMismatchUsesLockedMessage";
      testCfg04JsonPredicateFail = "testJsonPredFailUsesLockedMessage";
      testCfg05Toml = "testTomlNativeExpectPass";
      testCfg06Yaml = "testYamlThroughConverterPass";
      testCfg07YamlParseFail = "testYamlBrokenUsesParseMessage";
      testCfg08Hcl = "testHclThroughConverterPass";
      testCfg09UnknownFormat = "testUnknownFormatUsesLockedMessage";
      testCfg10MissingFile = "testMissingFileUsesLockedMessage";
      testCfg11AugeasStockLens = "testAugeasStockLensPass";
      testCfg12AugeasLensFail = "testAugeasBadLensUsesLensMessage";
      testCfg13AugeasRoot = "testAugeasWithoutRootUsesLockedMessage";
      testCfg14AugeasProjectRoot = "testAugeasScriptRootsAtProjectRoot";
      testCfg15CustomLens = "testCustomLensFileRejected";
    };
  }
]
// {
  testCfg05TomlMismatch = {
    expr =
      let
        row =
          stdlib."assert".configFile
            {
              root = ../fixtures/config-asserts;
              pkgs = { };
            }
            {
              path = "app.toml";
              format = "toml";
              expect."server.port" = 9090;
            };
      in
      {
        inherit (row) assertion message;
      };
    expected = {
      assertion = false;
      message = "stdlib.assert.config: app.toml: expected server.port = 9090, got 8080";
    };
  };

  testCfg16DocsPreferConfigAsserts = {
    expr = lib.hasInfix "Prefer a config assert over an exec command whenever a parser exists" (
      builtins.readFile ../../docs/content/stdlib.md
    );
    expected = true;
  };
}
