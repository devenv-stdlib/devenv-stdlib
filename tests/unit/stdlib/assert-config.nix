# Config asserts (#305): parse + expect/pred rows, fail-closed messages, and
# the Augeas root/lens rules. Converters are stubbed (no IFD build in the
# suite): pkgs.runCommandLocal returns a fixture directory shaped like the
# derivation output ($out/json, $out/error or $out/tree).
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  assertLib = stdlib."assert";
  inherit (assertLib)
    messages
    parse
    augeas
    configFile
    ;
  inherit (assertLib) config;

  fixtures = ../../fixtures/config-asserts;

  stubProgram = name: {
    type = "derivation";
    outPath = "/${name}";
    meta.mainProgram = name;
  };

  stubPkgs = fixture: {
    yq-go = stubProgram "yq";
    hcl2json = stubProgram "hcl2json";
    augeas = stubProgram "augtool";
    runCommandLocal =
      _name: _env: _script:
      fixtures + "/${fixture}";
  };

  # One assertion row for an entry, rooted at the fixture directory.
  rowOf =
    {
      extra ? { },
      pkgs ? stubPkgs "conv-yaml-ok",
    }:
    entry:
    configFile {
      root = fixtures;
      inherit pkgs;
    } (entry // extra);

  passOf = entry: (rowOf { } entry).assertion;
in
{
  # CFG-01: an empty list imposes no asserts.
  testConfigEmptyListDoesNothing = {
    expr = config.checkAll {
      entries = [ ];
    };
    expected = [ ];
  };

  # CFG-02.
  testJsonExpectPass = {
    expr = passOf {
      path = "app.json";
      expect."server.port" = 8080;
    };
    expected = true;
  };

  testJsonExpectNestedAndArrayIndex = {
    expr = passOf {
      path = "app.json";
      expect = {
        "server.host" = "localhost";
        "features.0" = "alpha";
        "settings" = [ ];
      };
    };
    expected = true;
  };

  # CFG-03.
  testJsonExpectMismatchUsesLockedMessage = {
    expr =
      (rowOf { } {
        path = "app.json";
        expect."server.port" = 9090;
      }).message;
    expected = messages."MSG-CFG-EXPECT".format {
      path = "app.json";
      key = "server.port";
      expected = "9090";
      actual = "8080";
    };
  };

  testJsonExpectMissingKeyReportsMissing = {
    expr =
      (rowOf { } {
        path = "app.json";
        expect."server.missing" = 1;
      }).message;
    expected = messages."MSG-CFG-EXPECT".format {
      path = "app.json";
      key = "server.missing";
      expected = "1";
      actual = "<missing>";
    };
  };

  # CFG-04: pred gets the parsed value; false fails with the locked message.
  testJsonPredPass = {
    expr = passOf {
      path = "app.json";
      pred = v: v.server.port == 8080;
    };
    expected = true;
  };

  testJsonPredFailUsesLockedMessage = {
    expr =
      (rowOf { } {
        path = "app.json";
        pred = _: false;
      }).message;
    expected = messages."MSG-CFG-PRED".format {
      path = "app.json";
      optionalSuffix = "";
    };
  };

  testJsonPredFailAppendsConsumerMessage = {
    expr =
      (rowOf { } {
        path = "app.json";
        pred = _: false;
        message = "bad value";
      }).message;
    expected = messages."MSG-CFG-PRED".format {
      path = "app.json";
      optionalSuffix = " (bad value)";
    };
  };

  testJsonPredNonBoolFailsClosed = {
    expr =
      (rowOf { } {
        path = "app.json";
        pred = _: "yes";
      }).message;
    expected = messages."MSG-CFG-PRED".format {
      path = "app.json";
      optionalSuffix = " (predicate must return a bool, got string)";
    };
  };

  testJsonPredThrowFailsClosed = {
    expr =
      (rowOf { } {
        path = "app.json";
        pred = _: throw "boom";
      }).message;
    expected = messages."MSG-CFG-PRED".format {
      path = "app.json";
      optionalSuffix = " (predicate threw)";
    };
  };

  testExpectAndPredTogetherRejected = {
    expr =
      (rowOf { } {
        path = "app.json";
        expect."server.port" = 8080;
        pred = _: true;
      }).message;
    expected = "stdlib.assert.config: app.json: set expect or pred, not both";
  };

  # Parse-only entry: a file that must parse, no value assertions.
  testParseOnlyEntryPasses = {
    expr = passOf { path = "app.json"; };
    expected = true;
  };

  # CFG-05: TOML uses the native parser; expect/pred apply the same way.
  testTomlNativeExpectPass = {
    expr = passOf {
      path = "app.toml";
      format = "toml";
      expect."server.port" = 8080;
    };
    expected = true;
  };

  testTomlAutoDetectedFromExtension = {
    expr = passOf {
      path = "app.toml";
      expect."features.enabled" = true;
    };
    expected = true;
  };

  # CFG-10: missing path fails closed instead of skipping.
  testMissingFileUsesLockedMessage = {
    expr = (rowOf { } { path = "nope.json"; }).message;
    expected = messages."MSG-CFG-MISSING".format { path = "nope.json"; };
  };

  # CFG-09: unknown format is rejected before touching the file.
  testUnknownFormatUsesLockedMessage = {
    expr =
      (rowOf { } {
        path = "app.json";
        format = "nope";
      }).message;
    expected = messages."MSG-CFG-FORMAT".format {
      path = "app.json";
      format = "nope";
    };
  };

  testAutoUnknownExtensionIsFormatError = {
    expr =
      let
        m = (rowOf { } { path = "app.conf"; }).message;
      in
      lib.hasPrefix "stdlib.assert.config: unknown format" m;
    expected = true;
  };

  # CFG-06: YAML goes through the converter (yq-go) derivation.
  testYamlThroughConverterPass = {
    expr =
      (rowOf { pkgs = stubPkgs "conv-yaml-ok"; } {
        path = "app.yaml";
        format = "yaml";
        expect."server.port" = 8080;
      }).assertion;
    expected = true;
  };

  # CFG-07: converter failure surfaces the tool error through MSG-CFG-PARSE.
  testYamlBrokenUsesParseMessage = {
    expr =
      (rowOf { pkgs = stubPkgs "conv-yaml-error"; } {
        path = "app.yaml";
        format = "yaml";
      }).message;
    expected = messages."MSG-CFG-PARSE".format {
      path = "app.yaml";
      format = "yaml";
      detail = "Error: yaml: unmarshal errors:\n  line 2: cannot unmarshal !!str `not-a-map` into map";
    };
  };

  # CFG-08: HCL goes through hcl2json before expect/pred. hcl2json wraps a
  # block in a list, so the expect path indexes it.
  testHclThroughConverterPass = {
    expr =
      (rowOf { pkgs = stubPkgs "conv-hcl-ok"; } {
        path = "app.hcl";
        format = "hcl";
        expect."server.0.port" = 8080;
      }).assertion;
    expected = true;
  };

  testDetectFormatByExtension = {
    expr = map parse.detect [
      "a.json"
      "a.toml"
      "a.yaml"
      "a.yml"
      "a.hcl"
      "a.tf"
      "a.conf"
    ];
    expected = [
      "json"
      "toml"
      "yaml"
      "yaml"
      "hcl"
      "hcl"
      null
    ];
  };

  # CFG-11: stock lens over the project-rooted tree; values addressable.
  testAugeasStockLensPass = {
    expr =
      (rowOf { pkgs = stubPkgs "conv-augeas-ok"; } {
        path = "nginx.conf";
        format = "augeas";
        lens = "Nginx.lns";
        expect."http.server.listen" = "81";
      }).assertion;
    expected = true;
  };

  testAugeasTreeKeepsEscapedValues = {
    expr = augeas.parseTree (builtins.readFile (fixtures + "/augeas-tree.txt"));
    expected = {
      user = "www-data";
      http.server = {
        listen = "81";
        server_name = "\"exa mple\"";
      };
    };
  };

  # CFG-12: a lens that fails to load is a lens error naming lens and file.
  testAugeasBadLensUsesLensMessage = {
    expr =
      (rowOf { pkgs = stubPkgs "conv-augeas-error"; } {
        path = "nginx.conf";
        format = "augeas";
        lens = "Bogus.lns";
      }).message;
    expected = messages."MSG-CFG-LENS".format {
      path = "nginx.conf";
      lens = "Bogus.lns";
      detail = "Error in Bogus (Can not find lens Bogus.lns)";
    };
  };

  # CFG-13: no project root (or host /) is refused before augtool runs.
  testAugeasWithoutRootUsesLockedMessage = {
    expr =
      (configFile { root = null; } {
        path = "nginx.conf";
        format = "augeas";
        lens = "Nginx.lns";
      }).message;
    expected = messages."MSG-CFG-AUGEAS-ROOT".format { root = "<unset>"; };
  };

  testAugeasHostRootUsesLockedMessage = {
    expr =
      (configFile { root = "/"; } {
        path = "nginx.conf";
        format = "augeas";
        lens = "Nginx.lns";
      }).message;
    expected = messages."MSG-CFG-AUGEAS-ROOT".format { root = "/"; };
  };

  # CFG-14: the augtool argv root and AUGEAS_ROOT are the project root.
  testAugeasScriptRootsAtProjectRoot = {
    expr =
      let
        script = augeas.script {
          augtool = "/augtool/bin/augtool";
          root = "/home/me/project";
          lens = "Nginx.lns";
          path = "conf/nginx.conf";
        };
      in
      {
        envRoot = lib.hasInfix "export AUGEAS_ROOT=/home/me/project" script;
        argvRoot = lib.hasInfix "-r \"$AUGEAS_ROOT\"" script;
        neverHostRoot = !(lib.hasInfix "-r /" script);
        transform = lib.hasInfix "Nginx.lns incl" script;
      };
    expected = {
      envRoot = true;
      argvRoot = true;
      neverHostRoot = true;
      transform = true;
    };
  };

  testAugeasTransformQuotesSpaces = {
    expr = augeas.transform {
      lens = "Nginx.lns";
      path = "my conf/nginx.conf";
    };
    expected = "Nginx.lns incl \"/my conf/nginx.conf\"";
  };

  # CFG-15: a lens path is rejected; a custom lens is a module name plus
  # `lenses` (#310).
  testCustomLensFileRejected = {
    expr =
      (rowOf { } {
        path = "nginx.conf";
        format = "augeas";
        lens = "./lenses/custom.lns";
      }).message;
    expected = messages."MSG-CFG-LENS".format {
      path = "nginx.conf";
      lens = "./lenses/custom.lns";
      detail = "lens must be a module name (e.g. Nginx.lns); list custom lens files with lenses";
    };
  };

  testLensesOutsideAugeasRejected = {
    expr =
      (rowOf { } {
        path = "app.json";
        lenses = [ fixtures ];
      }).message;
    expected = messages."MSG-CFG-LENS".format {
      path = "app.json";
      lens = "none";
      detail = "lenses applies only to format augeas";
    };
  };

  # #310: the stock lens directory is always searched before custom ones.
  testLensIncludeDirsStockFirst = {
    expr = augeas.lensIncludeDirs {
      augeas = "/augeas";
      lensDirs = [
        "/custom-a"
        "/custom-b"
      ];
    };
    expected = [
      "/augeas/share/augeas/lenses/dist"
      "/custom-a"
      "/custom-b"
    ];
  };

  testAugeasScriptSearchesStockBeforeCustom = {
    expr =
      let
        script = augeas.script {
          augtool = "/augtool";
          root = "/project";
          lens = "Appconf.lns";
          path = "app.conf";
          lensIncludes = [
            "/stock"
            "/custom"
          ];
        };
      in
      {
        nostdinc = lib.hasInfix "-S" script;
        order = lib.hasInfix "-I /stock -I /custom -t" script;
      };
    expected = {
      nostdinc = true;
      order = true;
    };
  };

  testAugeasScriptKeepsDefaultLensesWithoutCustom = {
    expr = lib.hasInfix "-S" (
      augeas.script {
        augtool = "/augtool";
        root = "/project";
        lens = "Nginx.lns";
        path = "nginx.conf";
      }
    );
    expected = false;
  };

  testAugeasMissingLensRejected = {
    expr =
      (rowOf { } {
        path = "nginx.conf";
        format = "augeas";
      }).message;
    expected = messages."MSG-CFG-LENS".format {
      path = "nginx.conf";
      lens = "none";
      detail = "lens is required";
    };
  };

  testLensIsStock = {
    expr = map augeas.lensIsStock [
      "Nginx.lns"
      "Httpd.lns"
      "Bogus"
      "./custom.lns"
      "/abs/custom.lns"
    ];
    expected = [
      true
      true
      false
      false
      false
    ];
  };

  testKeyAtDistinguishesMissingFromNull = {
    expr =
      let
        tree = {
          a = null;
          b = {
            c = 1;
          };
        };
      in
      {
        missing = config.keyAt tree "b.nope";
        nullValue = config.keyAt tree "a";
        nested = config.keyAt tree "b.c";
        listIndex = config.keyAt [ "x" ] "0";
      };
    expected = {
      missing = {
        found = false;
        value = null;
      };
      nullValue = {
        found = true;
        value = null;
      };
      nested = {
        found = true;
        value = 1;
      };
      listIndex = {
        found = true;
        value = "x";
      };
    };
  };
}
