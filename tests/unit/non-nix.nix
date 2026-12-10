{ lib, stdlib, ... }:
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
  testNonNixMissingAttrStaysMise = {
    expr = (nonNix.resolveOne pkgsMissing sampleCli).via;
    expected = "cli";
  };

  testNonNixWrongHomepageStaysMise = {
    expr = (nonNix.resolveOne pkgsWrongHomepage sampleCli).via;
    expected = "cli";
  };

  testNonNixVersionAndHomepagePromote = {
    expr = (nonNix.resolveOne pkgsPromotable sampleCli).via;
    expected = "nix";
  };

  testNonNixDockerNeverInMiseToml = {
    expr =
      let
        toml = nonNix.toMiseToml [ (sampleDockerImage // { via = "docker-image"; }) ];
      in
      lib.hasInfix "example/sample" toml || lib.hasInfix "sample-docker-image" toml;
    expected = false;
  };

  testNonNixUbiKeyQuotedInToml = {
    expr =
      let
        toml = nonNix.toMiseToml [ (nonNix.resolveOne pkgsMissing sampleCli) ];
      in
      (fromTOML toml).tools."ubi:example/example-cli";
    expected = "1.0.0";
  };

  testNonNixMiseTomlEnablesPipxUvx = {
    expr = lib.hasInfix "pipx.uvx = true" (nonNix.toMiseToml [ ]);
    expected = true;
  };

  testNonNixDevenvExtensionIsTheOnlyShippedUserEntry = {
    expr = map (e: e.name) (nonNix.filterScope "user" nonNix.shipped);
    expected = [ "devenv-vscode" ];
  };

  testNonNixProjectMiseIncludesAletheore = {
    expr =
      let
        project = nonNix.filterScope "project" (nonNix.resolve pkgsMissing);
      in
      (fromTOML (nonNix.toMiseToml project)).tools ? "pipx:aletheore";
    expected = true;
  };

  testNonNixProjectMiseIncludesOpenspec = {
    expr =
      let
        project = nonNix.filterScope "project" (nonNix.resolve pkgsMissing);
      in
      (fromTOML (nonNix.toMiseToml project)).tools ? "npm:@fission-ai/openspec";
    expected = true;
  };

  testNonNixProjectMiseIncludesSpecify = {
    expr =
      let
        project = nonNix.filterScope "project" (nonNix.resolve pkgsMissing);
      in
      (fromTOML (nonNix.toMiseToml project)).tools ? "pipx:specify-cli";
    expected = true;
  };

  testNonNixTrustPolicyExcludesInToml = {
    expr =
      let
        toml = nonNix.toMiseToml [
          (
            sampleCli
            // {
              via = "cli";
              trustPolicyExcludes = [ "example-cli@1.0.0" ];
              allowBuilds = true;
              allowLowDownloads = true;
            }
          )
        ];
      in
      (fromTOML toml).tools."ubi:example/example-cli";
    expected = {
      version = "1.0.0";
      trust_policy_excludes = [ "example-cli@1.0.0" ];
      allow_builds = true;
      allow_low_downloads = true;
    };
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
