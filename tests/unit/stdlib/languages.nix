# Language contract: the devenv language/service snapshot, its category
# policies, the per-language preset/tool scaffolds, the toolchain catalog and
# the version-policy option surface the loader ships.
#
# A change here is a change to the public language contract (docs/prd-221-language.md,
# openspec/specs/language). Snapshot counts change only with a devenv input bump.
{
  lib,
  stdlib,
  versions,
  ...
}:
let
  root = ../../..;
  supported = stdlib.devenvSupported;
  langs = supported.languages;
  svcs = supported.services;

  sorted = list: lib.sort (a: b: a < b) list;

  # Id lists are sorted, unique, non-empty strings.
  listContract = list: {
    sortedUnique = list == sorted (lib.unique list);
    strings = lib.all (id: builtins.isString id && id != "") list;
  };

  # Every id has its category node, its policy, and its scaffold directories.
  policyMissing = lib.filter (id: !(stdlib.categoryPolicy.policies ? ${id})) langs;
  presetDirMissing = lib.filter (id: !(builtins.pathExists (root + "/presets/${id}"))) langs;
  toolDirMissing = lib.filter (id: !(builtins.pathExists (root + "/tools/lang/${id}"))) langs;
  servicePresetDirMissing = lib.filter (
    id: !(builtins.pathExists (root + "/presets/services/${id}"))
  ) svcs;

  policyIdsExpected = sorted (
    langs ++ map (id: "services.${id}") svcs ++ [ "javascript-or-typescript" ]
  );

  # Availability is enable-or-override for every language, off by default.
  availability =
    id:
    let
      policy = stdlib.categoryPolicy.policies.${id};
    in
    {
      off = policy.available { };
      on = policy.available {
        languages = {
          ${id}.enable = true;
        };
      };
      override = policy.available {
        stdlib.categoryPolicies = {
          ${id}.available = true;
        };
      };
    };

  # Framework preset owners: exactly the version-policy languages.
  supportedPresetOwners = sorted (
    map (path: baseNameOf (dirOf path)) (
      lib.filter (path: baseNameOf path == "supported.nix") (stdlib.discover [ (root + "/presets") ])
    )
  );

  catalog = stdlib.toolchainCatalog;
  catalogKeys = sorted (builtins.attrNames catalog);
  # Every catalog product has a version-policy surface: JS runtimes + go/python/rust.
  policyProducts = sorted (
    versions.jsRuntimes
    ++ [
      "go"
      "python"
      "rust"
    ]
  );

  releasesOf = product: catalog.${product}.releases or [ ];
  firstSupported =
    product: lib.findFirst (r: !r.eol) (lib.head (releasesOf product)) (releasesOf product);

  catalogShape = lib.genAttrs catalogKeys (product: {
    hasReleases = releasesOf product != [ ];
    topLatestIsNewestSupported = catalog.${product}.latest == (firstSupported product).latest;
    cyclesUnique =
      map (r: r.cycle) (releasesOf product) == lib.unique (map (r: r.cycle) (releasesOf product));
    releaseShape = lib.all (
      r: (r.cycle or null) != null && (r.latest or null) != null && builtins.isBool (r.eol or null)
    ) (releasesOf product);
  });

  cataloged = stdlib.versions { catalog = stdlib.toolchainCatalog; };
  resolveNewest =
    product:
    cataloged.resolvedVersionsFor product (
      cataloged.emptyPolicy // { min = (firstSupported product).cycle; }
    );

  catalogJson = builtins.fromJSON (builtins.readFile (root + "/modules/languages/catalog.json"));
  ymlText = builtins.readFile (root + "/includes/toolchain-latest.yml");
  ymlKeys = sorted (
    map (m: builtins.head m) (
      builtins.filter (m: m != null) (
        map (line: builtins.match "([a-z]+): \".*\"" line) (lib.splitString "\n" ymlText)
      )
    )
  );

  # Consumer-style eval: the published loader on a minimal devenv host.
  host = import ../../lib/devenv-host.nix { inherit lib stdlib; };
  evalModulesWith =
    pkgs: extra:
    lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        host
        extra
        (stdlib.devenv.load { })
      ];
    };
  attempt = value: (builtins.tryEval value);
  tryValue =
    value:
    let
      r = attempt value;
    in
    if r.success then r.value else null;

  base = evalModulesWith { } { };
  baseOptionNames = map (option: option.name) (lib.optionAttrSetToDocList base.options);

  # supported.<id> exists for exactly the version-policy languages.
  supportedOwners = sorted (
    lib.unique (
      map (parts: lib.elemAt parts 1) (
        map (lib.splitString ".") (lib.filter (name: lib.hasPrefix "supported." name) baseOptionNames)
      )
    )
  );

  # F1: the loader ships modules/languages, so these options are settable.
  optionDefaults = {
    hasChecker = base.options ? pythonTypeChecker;
    checker = if base.options ? pythonTypeChecker then base.options.pythonTypeChecker.default else null;
    hasBundler = base.options ? typescript.bundler;
    bundler =
      if base.options ? typescript.bundler then base.options.typescript.bundler.default else null;
    hasExtensionToolchain = base.options ? python.extensionToolchain;
  };

  ts = evalModulesWith { } {
    languages.typescript.enable = true;
    presets.typescript.bundler.enable = true;
    typescript.bundler = "vite";
  };
  tsWithoutBundler = evalModulesWith { } {
    languages.typescript.enable = true;
    presets.typescript.bundler.enable = true;
  };
  ty = evalModulesWith { } {
    languages.python.enable = true;
    presets.python.type.ty.enable = true;
    pythonTypeChecker = "ty";
  };
  pyright = evalModulesWith { } {
    languages.python.enable = true;
    presets.python.type.pyright.enable = true;
  };
  pythonOn = evalModulesWith { } { languages.python.enable = true; };
  extensionToolchain =
    evalModulesWith
      {
        stdenv.cc = "cc";
        gnumake = "make";
        pkg-config = "pkg-config";
        rustc = "rustc";
        cargo = "cargo";
      }
      {
        python.extensionToolchain = true;
      };

  applied = cfg: path: tryValue (lib.attrByPath path null cfg.config);
in
{
  testDevenvSupportedListsSortedUnique = {
    expr = {
      languages = listContract langs;
      services = listContract svcs;
    };
    expected = {
      languages = {
        sortedUnique = true;
        strings = true;
      };
      services = {
        sortedUnique = true;
        strings = true;
      };
    };
  };

  testEverySupportedIdHasCategoryPolicyAndScaffold = {
    expr = {
      policyMissing = policyMissing;
      presetDirMissing = presetDirMissing;
      toolDirMissing = toolDirMissing;
      servicePresetDirMissing = servicePresetDirMissing;
      nLanguages = builtins.length langs;
      nServices = builtins.length svcs;
      nPolicies = builtins.length stdlib.categoryPolicy.policyIds;
      policyIds = stdlib.categoryPolicy.policyIds == policyIdsExpected;
    };
    expected = {
      policyMissing = [ ];
      presetDirMissing = [ ];
      toolDirMissing = [ ];
      servicePresetDirMissing = [ ];
      nLanguages = 58;
      nServices = 43;
      nPolicies = 102;
      policyIds = true;
    };
  };

  testEveryLanguageHasNodeAndPolicy = {
    expr = {
      categoryPolicy = map (id: (stdlib.categories.resolve "lang.${id}").categoryPolicy) langs;
      lintersNode = lib.all (id: stdlib.categories.resolve "lang.${id}.linters" != null) langs;
      presetPolicy = map (id: (stdlib.categoryPolicy.forPresetPath [ id ]).id) langs;
      toolPolicy = map (id: (stdlib.categoryPolicy.forToolCategory "lang.${id}").id) langs;
    };
    expected = {
      categoryPolicy = langs;
      lintersNode = true;
      presetPolicy = langs;
      toolPolicy = langs;
    };
  };

  testLanguageAvailabilityIsEnableOrOverride = {
    expr = lib.genAttrs [
      "python"
      "haskell"
      "deno"
    ] availability;
    expected =
      lib.genAttrs
        [
          "python"
          "haskell"
          "deno"
        ]
        (_: {
          off = false;
          on = true;
          override = true;
        });
  };

  testVersionPolicyLanguagesAreExactlyTheMatrixLanguages = {
    expr = {
      supportedPresetOwners = supportedPresetOwners;
      # The options the loader declares: exactly those languages, nothing else.
      supportedOwners = supportedOwners;
    };
    expected = {
      supportedPresetOwners = [
        "go"
        "javascript"
        "python"
        "rust"
      ];
      supportedOwners = [
        "go"
        "javascript"
        "python"
        "rust"
      ];
    };
  };

  testToolchainCatalogProductsAreThePolicyProducts = {
    expr = {
      catalogKeys = catalogKeys;
      policyProducts = policyProducts;
      matchesPolicy = catalogKeys == policyProducts;
      exported = catalog == catalogJson;
    };
    expected = {
      catalogKeys = [
        "bun"
        "deno"
        "go"
        "nodejs"
        "python"
        "rust"
      ];
      policyProducts = [
        "bun"
        "deno"
        "go"
        "nodejs"
        "python"
        "rust"
      ];
      matchesPolicy = true;
      exported = true;
    };
  };

  testToolchainCatalogShape = {
    expr = {
      shape = catalogShape;
      ymlKeys = ymlKeys;
      ymlMatchesCatalog = ymlKeys == catalogKeys;
    };
    expected = {
      shape = lib.genAttrs catalogKeys (_: {
        hasReleases = true;
        topLatestIsNewestSupported = true;
        cyclesUnique = true;
        releaseShape = true;
      });
      ymlKeys = [
        "bun"
        "deno"
        "go"
        "nodejs"
        "python"
        "rust"
      ];
      ymlMatchesCatalog = true;
    };
  };

  testToolchainCatalogResolvesNewestCycle = {
    expr = lib.genAttrs catalogKeys (product: resolveNewest product);
    expected = lib.genAttrs catalogKeys (product: [ (firstSupported product).latest ]);
  };

  testLoaderShipsLanguageOptions = {
    expr = optionDefaults;
    expected = {
      hasChecker = true;
      checker = "pyright";
      hasBundler = true;
      bundler = null;
      hasExtensionToolchain = true;
    };
  };

  testTypeCheckerSelectsTypePreset = {
    expr = {
      ty = applied ty [
        "presets"
        "python"
        "type"
        "ty"
        "result"
        "applied"
      ];
      tyTools = applied ty [
        "presets"
        "python"
        "type"
        "ty"
        "result"
        "includeTools"
      ];
      pyright = applied pyright [
        "presets"
        "python"
        "type"
        "pyright"
        "result"
        "applied"
      ];
    };
    expected = {
      ty = true;
      tyTools = [ "ty" ];
      pyright = true;
    };
  };

  testTypescriptBundlerOptionSatisfiesLeaf = {
    expr = {
      applied = applied ts [
        "presets"
        "typescript"
        "bundler"
        "result"
        "applied"
      ];
      # Without the option set the leaf fails closed instead of dead-ending.
      missingFails =
        applied tsWithoutBundler [
          "presets"
          "typescript"
          "bundler"
          "result"
          "applied"
        ] == null;
    };
    expected = {
      applied = true;
      missingFails = true;
    };
  };

  testPythonExtensionToolchainAddsCompilers = {
    expr = {
      off = tryValue (evalModulesWith { } { }).config.packages;
      on = tryValue extensionToolchain.config.packages;
    };
    expected = {
      off = [ ];
      on = [
        "cc"
        "make"
        "pkg-config"
        "rustc"
        "cargo"
      ];
    };
  };

  testEnablingLanguageDoesNotAutoEnablePresets = {
    expr = {
      supported = applied pythonOn [
        "presets"
        "python"
        "supported"
        "result"
        "applied"
      ];
      ruff = applied pythonOn [
        "presets"
        "python"
        "lint"
        "ruff"
        "result"
        "applied"
      ];
      tool = tryValue pythonOn.config.tools.ruff.enable;
    };
    expected = {
      supported = false;
      ruff = false;
      tool = false;
    };
  };

  # F2: the language matrix report follows the plan's runner labels.
  testLanguageMatrixReportRunnersFollowPlan = {
    expr = {
      default = (versions.languageMatrixReport { }).runners;
      aarch64 = (versions.languageMatrixReport { arches = [ "aarch64" ]; }).runners;
    };
    expected = {
      default = [
        "ubuntu-24.04"
        "ubuntu-26.04"
      ];
      aarch64 = [
        "ubuntu-24.04-arm"
        "ubuntu-26.04-arm"
      ];
    };
  };
}
