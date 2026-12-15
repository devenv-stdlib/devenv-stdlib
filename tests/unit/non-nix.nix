{ stdlib, ... }:
let
  nonNix = stdlib.catalog;

  fakePkg =
    {
      version,
      homepage ? "",
      pname ? "tool",
    }:
    {
      inherit version pname;
      meta = { inherit homepage; };
      outPath = "/nix/store/fake-${pname}";
    };

  pkgsMissing = { };

  pkgsWrongHomepage = {
    exampleCli = fakePkg {
      version = "9.99.0";
      homepage = "https://example.com/other";
    };
  };

  pkgsPromotable = {
    exampleCli = fakePkg {
      version = "9.99.0";
      homepage = "https://github.com/example/example-cli";
    };
  };

  sampleCli = {
    name = "example-cli";
    kind = "cli";
    scope = "project";
    pin = "1.0.0";
    mise = "ubi:example/example-cli";
    nixAttr = [ "exampleCli" ];
    homepageContains = "example/example-cli";
    bin = null;
  };

  sampleDockerImage = {
    name = "sample-docker-image";
    kind = "docker-image";
    scope = "project";
    pin = "1.0.0";
    image = "example/sample";
    mise = null;
    bin = null;
    nixAttr = [ ];
    homepageContains = null;
  };
in
{
  # There is no mise installer backend: a CLI that does not resolve to Nix
  # fails evaluation instead of falling back to mise.
  testNonNixMissingAttrThrows = {
    expr = (builtins.tryEval (nonNix.resolveOne pkgsMissing sampleCli).via).success;
    expected = false;
  };

  testNonNixWrongHomepageThrows = {
    expr = (builtins.tryEval (nonNix.resolveOne pkgsWrongHomepage sampleCli).via).success;
    expected = false;
  };

  testNonNixVersionAndHomepagePromote = {
    expr = (nonNix.resolveOne pkgsPromotable sampleCli).via;
    expected = "nix";
  };

  testNonNixDevenvExtensionIsTheOnlyShippedUserEntry = {
    expr = map (e: e.name) (nonNix.filterScope "user" nonNix.shipped);
    expected = [ "devenv-vscode" ];
  };

  testNonNixImageRefMissingIsNull = {
    expr = nonNix.imageRef "docker-mcp";
    expected = null;
  };

  testNonNixDockerImagesList = {
    expr = nonNix.dockerImages [ sampleDockerImage ];
    expected = [ "example/sample:1.0.0" ];
  };

  testNonNixShippedCatalogNonEmpty = {
    expr = builtins.length nonNix.shipped > 0;
    expected = true;
  };

  testNonNixBinNameFallsBackWhenBinNull = {
    expr = nonNix.binName sampleCli;
    expected = "example-cli";
  };

  testNonNixDevenvExtensionUsesMarketplace = {
    expr =
      let
        e = nonNix.entryByName "devenv-vscode";
      in
      {
        inherit (e)
          kind
          publisher
          extension
          registry
          ;
      };
    expected = {
      kind = "vscode-extension";
      publisher = "datakurre";
      extension = "devenv";
      registry = "marketplace";
    };
  };
}
