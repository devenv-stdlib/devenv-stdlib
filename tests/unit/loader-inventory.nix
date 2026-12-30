# Loader and repository integrity (INV-01–INV-10): the diagnostics emitted
# when a consumer or the repository violates an inventory rule.
{
  lib,
  stdlib,
  versions,
  ...
}@harness:
let
  host = import ../lib/devenv-host.nix { inherit lib stdlib; };
  presetLib = import ../../stdlib/preset.nix { inherit lib; };
  fixtures = ../fixtures;
  inventory = fixtures + "/loader-inventory";

  eval =
    pkgs: args: config:
    (lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        host
        { inherit config; }
        (stdlib.devenv.load args)
      ];
    }).config;

  failed = cfg: map (a: a.message) (lib.filter (a: !a.assertion) cfg.assertions);
  loadSize = args: builtins.length (stdlib.devenv.load args).imports;
  thrown = msg: {
    type = "ThrownError";
    inherit msg;
  };

  unmet = {
    name = "demo";
    requires = [
      {
        assertion = false;
        message = "demo requirement unmet";
      }
    ];
  };

  linterPackages = {
    actionlint = "actionlint";
    commitlint = "commitlint";
    deadnix = "deadnix";
    gitleaks = "gitleaks";
    harper = "harper";
    nixf-diagnose = "nixf-diagnose";
    nixfmt = "nixfmt";
    proselint = "proselint";
    shellcheck = "shellcheck";
    shfmt = "shfmt";
    statix = "statix";
    taplo = "taplo";
    taplo-lint = "taplo";
    trivy = "trivy";
    typos = "typos";
    vale = "vale";
    yamlfmt = "yamlfmt";
  };
  linterFailures =
    pkgs: name:
    lib.filter (lib.hasPrefix "stdlib.assert.pkgs:") (
      failed (eval pkgs { } { linters.${name}.enable = true; })
    );

  packaging = import ./stdlib/packaging.nix harness;
  consumer = import ./stdlib/consumer-entry.nix harness;
in
{
  # INV-01 / INV-02: MSG-REQ keeps the preset's existing requirement text.
  testInv01PresetRequiresStrict = {
    expr = (presetLib.realize unmet).applied;
    expectedError = thrown "preset demo requirements failed:[[:space:]]*- demo requirement unmet";
  };

  testInv02PresetRequiresSoft = {
    expr =
      let
        result = presetLib.realize (unmet // { strict = false; });
      in
      {
        inherit (result) applied warnings;
      };
    expected = {
      applied = false;
      warnings = [ "preset demo is inert: demo requirement unmet" ];
    };
  };

  # INV-03: MSG-SUPPORTED keeps the versions.nix problem strings.
  testInv03SupportedLanguageOutOfBounds = {
    expr = versions.problems {
      pythonOn = true;
    };
    expected = [ "languages.python.enable requires supported.python.min" ];
  };

  # INV-04: MSG-CATALOG-DUP keeps the catalog's existing diagnostic.
  testInv04CatalogDuplicateName = {
    expr =
      builtins.length
        (import ../../stdlib/catalog.nix {
          inherit lib;
          catalogFile = inventory + "/duplicate-catalog.toml";
          localCatalogFile = inventory + "/absent.toml";
        }).catalog;
    expectedError = thrown "non-nix catalog: duplicate tool name\\(s\\): duplicate-demo\\.";
  };

  # INV-05: MSG-PKGS on the published consumer loader.
  testInv05MissingLinterPackages = {
    expr = lib.mapAttrs (name: _: linterFailures { } name) linterPackages // {
      lychee = linterFailures { } "lychee";
      lycheeWriter = linterFailures { lychee = "/lychee"; } "lychee";
    };
    expected =
      lib.mapAttrs (name: pkg: [
        "stdlib.assert.pkgs: linters.${name}.enable requires pkgs.${pkg} to exist"
      ]) linterPackages
      // {
        lychee = [ "stdlib.assert.pkgs: linters.lychee.enable requires pkgs.lychee to exist" ];
        lycheeWriter = [
          "stdlib.assert.pkgs: linters.lychee.enable requires pkgs.writeShellScriptBin to exist"
        ];
      };
  };

  testInv05PresentOrDisabledLinterPackages = {
    expr = {
      present = linterFailures { gitleaks = "/gitleaks"; } "gitleaks";
      disabled = lib.filter (lib.hasPrefix "stdlib.assert.pkgs:") (failed (eval { } { } { }));
    };
    expected = {
      present = [ ];
      disabled = [ ];
    };
  };

  # INV-06: MSG-LOAD-DUP for tools and presets.
  testInv06DuplicateToolAttrpath = {
    expr = loadSize {
      tools = [
        (inventory + "/tools")
        (inventory + "/tools")
      ];
    };
    expectedError = thrown "^stdlib[.]assert[.]loader: duplicate leaf attrpath scanners[.]inventory-base, scanners[.]inventory-dependent$";
  };

  testInv06DuplicatePresetAttrpath = {
    expr = loadSize {
      presets = [
        (fixtures + "/preset-shapes/valid")
        (fixtures + "/preset-shapes/valid")
      ];
    };
    expectedError = thrown "^stdlib[.]assert[.]loader: duplicate leaf attrpath shapes[.]plain$";
  };

  # INV-07: MSG-LOAD-INCLUDES.
  testInv07UnknownInclude = {
    expr = loadSize { presets = [ (fixtures + "/preset-shapes/unknown-include") ]; };
    expectedError = thrown "^stdlib[.]assert[.]loader: preset shapes[.]a: invalid includes [(]includes name presets that are not loaded: shapes[.]absent[)]$";
  };

  testInv07IncludeCycle = {
    expr = loadSize { presets = [ (fixtures + "/preset-shapes/include-cycle") ]; };
    expectedError = thrown "^stdlib[.]assert[.]loader: preset shapes[.]a: invalid includes [(]includes form a cycle: shapes[.]a → shapes[.]b → shapes[.]a[)]$";
  };

  testInv07NonReferenceInclude = {
    expr = loadSize { presets = [ (fixtures + "/preset-shapes/include-string") ]; };
    expectedError = thrown "^stdlib[.]assert[.]loader: preset shapes[.]a: invalid includes [(]includes takes preset refs";
  };

  # INV-08: the import guard emits MSG-IMPORT-GUARD; tests/import-guard.bats
  # exercises the script's rejection behavior.
  testInv08ImportGuardMessage = {
    expr =
      let
        script = builtins.readFile ../../modules/hooks/import-guard.py;
        template = stdlib."assert".messages."MSG-IMPORT-GUARD".template;
      in
      lib.hasInfix (lib.replaceStrings [ "{path}" ] [ "{written}" ] template) script;
    expected = true;
  };

  # INV-09: MSG-SKILLS-LOCK from the Nix lock checker and the repository's
  # tree-integrity script.
  testInv09SkillsLockMismatch = {
    expr =
      let
        script = builtins.readFile ../skills.bats;
        prefix = lib.head (lib.splitString "{detail}" stdlib."assert".messages."MSG-SKILLS-LOCK".template);
      in
      {
        checker = stdlib.skills.checkLock {
          lock = {
            version = 1;
            sources = { };
            skills.stray = { };
          };
          discovered = [ ];
        };
        scriptChecks = builtins.length (lib.splitString prefix script) - 1;
      };
    expected = {
      checker = [
        "stdlib.assert.skills-lock: installed skills do not match skills.lock.json (lock has skill stray that is not declared)"
      ];
      scriptChecks = 4;
    };
  };

  # INV-10: flake surface.
  testInv10FlakeLibOnly = consumer.testConsumerEntryFlakeOutputsLibOnly;
  testInv10FlakeApiVersion = packaging.testFlakeLibVersion;
}
