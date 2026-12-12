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
  policyMissing = lib.filter (id: !(stdlib.categories.policy.policies ? ${id})) langs;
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
      policy = stdlib.categories.policy.policies.${id};
    in
    {
      off = policy.available { };
      on = policy.available {
        languages = {
          ${id}.enable = true;
        };
      };
      override = policy.available {
        stdlib.categories.policies = {
          ${id}.available = true;
        };
      };
      modeOn = policy.available {
        stdlib.categories.policies = {
          ${id}.mode = "on";
        };
      };
      modeOff = policy.available {
        languages = {
          ${id}.enable = true;
        };
        stdlib.categories.policies = {
          ${id}.mode = "off";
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
  # The catalog is newest-first, so the first non-EOL release is the newest
  # supported one. The fallback keeps an all-EOL list from throwing on `head`;
  # a malformed row reports `eol = null`, which fails the `releaseShape` check.
  firstSupported =
    product:
    let
      rel = releasesOf product;
    in
    if rel == [ ] then
      { latest = null; }
    else
      lib.findFirst (r: (r.eol or true) == false) (lib.head rel) rel;

  catalogShape = lib.genAttrs catalogKeys (product: {
    hasReleases = releasesOf product != [ ];
    # `firstSupported` relies on the head being the newest supported release:
    # it must be non-EOL and no other release may be newer. (The EOL tail is
    # not version-ordered, so this checks the head, not the whole list.)
    newestFirst =
      let
        rel = releasesOf product;
        head = lib.head rel;
      in
      rel != [ ] && head.eol == false && lib.all (r: !(lib.versionOlder head.cycle r.cycle)) rel;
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
        # builtins.match requires the whole line to match, so indented keys
        # (a product moved under a parent) already never match.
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
    extensionToolchain =
      if base.options ? python.extensionToolchain then
        base.options.python.extensionToolchain.default
      else
        null;
  };

  ts = evalModulesWith { } {
    languages.typescript.enable = true;
    presets.typescript.bundler.enable = true;
    typescript.bundler = "vite";
  };
  tsLenientBundler = evalModulesWith { } {
    languages.typescript.enable = true;
    presets.typescript.bundler.enable = true;
    presets.typescript.bundler.strict = false;
  };
  tsStrictBundler = evalModulesWith { } {
    languages.typescript.enable = true;
    presets.typescript.bundler.enable = true;
  };
  # Both type presets on: exactly the one pythonTypeChecker names applies.
  ty = evalModulesWith { } {
    languages.python.enable = true;
    presets.python.type.ty.enable = true;
    presets.python.type.pyright.enable = true;
    pythonTypeChecker = "ty";
  };
  pyright = evalModulesWith { } {
    languages.python.enable = true;
    presets.python.type.ty.enable = true;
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
      inherit policyMissing;
      inherit presetDirMissing;
      inherit toolDirMissing;
      inherit servicePresetDirMissing;
      nLanguages = builtins.length langs;
      nServices = builtins.length svcs;
      nPolicies = builtins.length stdlib.categories.policy.policyIds;
      policyIds = stdlib.categories.policy.policyIds == policyIdsExpected;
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
      presetPolicy = map (id: (stdlib.categories.policy.forPresetPath [ id ]).id) langs;
      toolPolicy = map (id: (stdlib.categories.policy.forToolCategory "lang.${id}").id) langs;
    };
    expected = {
      categoryPolicy = langs;
      lintersNode = true;
      presetPolicy = langs;
      toolPolicy = langs;
    };
  };

  testLanguageAvailabilityEnableOverrideMode = {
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
          modeOn = true;
          modeOff = false;
        });
  };

  testVersionPolicyLanguagesAreExactlyTheMatrixLanguages = {
    expr = {
      inherit supportedPresetOwners;
      # The options the loader declares: exactly those languages, nothing else.
      inherit supportedOwners;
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
      inherit catalogKeys;
      inherit policyProducts;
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
      inherit ymlKeys;
      ymlMatchesCatalog = ymlKeys == catalogKeys;
    };
    expected = {
      shape = lib.genAttrs catalogKeys (_: {
        hasReleases = true;
        newestFirst = true;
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
    expr = lib.genAttrs catalogKeys resolveNewest;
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
      extensionToolchain = false;
    };
  };

  testTypeCheckerSelectsExactlyOneTypePreset = {
    expr = {
      # pythonTypeChecker = "ty": ty applies, pyright does not.
      tyOn = applied ty [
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
      pyrightOff = applied ty [
        "presets"
        "python"
        "type"
        "pyright"
        "result"
        "applied"
      ];
      # Default (pyright): the mirror image.
      pyrightOn = applied pyright [
        "presets"
        "python"
        "type"
        "pyright"
        "result"
        "applied"
      ];
      tyOff = applied pyright [
        "presets"
        "python"
        "type"
        "ty"
        "result"
        "applied"
      ];
    };
    expected = {
      tyOn = true;
      tyTools = [ "ty" ];
      pyrightOff = false;
      pyrightOn = true;
      tyOff = false;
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
      # Without the option set the leaf fails closed with the bundler message
      # (strict off shows the warning instead of throwing).
      missingInert = applied tsLenientBundler [
        "presets"
        "typescript"
        "bundler"
        "result"
        "inert"
      ];
      missingWarns =
        let
          warnings = tryValue tsLenientBundler.config.warnings;
        in
        warnings != null && lib.any (w: lib.hasInfix "requires typescript.bundler" w) warnings;
    };
    expected = {
      applied = true;
      missingInert = true;
      missingWarns = true;
    };
  };

  # Default strictness: the missing bundler fails closed with the bundler
  # message instead of dead-ending on an undeclared option.
  testTypescriptBundlerMissingFailsClosed = {
    expr = tsStrictBundler.config.presets.typescript.bundler.result.applied;
    expectedError.type = "ThrownError";
    expectedError.msg = "languages[.]typescript[.]enable requires typescript[.]bundler";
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

  # F2: the language matrix report follows the plan's runner-profile labels.
  testLanguageMatrixReportRunnersFollowPlan = {
    expr = {
      default = (versions.languageMatrixReport { }).runners;
      aarch64 = (versions.languageMatrixReport { arches = [ "aarch64" ]; }).runners;
      override =
        (versions.languageMatrixReport {
          runnerProfiles = {
            only = {
              os = "linux";
              distro = "ubuntu";
              release = "24.04";
              arch = "x86_64";
              providers.github_actions.runs-on = [ "self-hosted" ];
            };
          };
        }).runners;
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
      override = [ "self-hosted" ];
    };
  };
}
