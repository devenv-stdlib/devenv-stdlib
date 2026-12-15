# The published loader, lib.devenv.load: one module holding the framework
# catalog plus the caller's own directories.
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  devenvLoad = import ../../../stdlib/devenv.nix { inherit lib; };
  host = import ../../lib/devenv-host.nix { inherit lib stdlib; };
  consumer = ../../fixtures/consumer;
  consumerDirs = {
    presets = [ (consumer + "/presets") ];
    tools = [ (consumer + "/tools") ];
  };
  # A consumer preset that provides an id the consumer registers.
  extraObligations = ../../fixtures/extra-obligations;
  extraObligationDirs = {
    presets = [ (extraObligations + "/presets") ];
  };
  extraObligation = {
    id = "acme.license";
    description = "license headers are checked";
  };
  pkgs = throw "load tests must not force pkgs";

  evalWithPkgs =
    pkgs: load: args: extra:
    lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        host
        { config = extra; }
        (load args)
      ];
    };

  evalWith = evalWithPkgs pkgs;
  eval = evalWith stdlib.devenv.load;

  # An enabled debtmap hook builds its package wrapper, so that one case names
  # the two pkgs attributes it reads instead of proving pkgs stays lazy.
  # lib.getExe wants a derivation, so the wrapper stub carries outPath.
  debtmapPkgs = {
    debtmap = {
      pname = "debtmap";
      version = "1.0.0";
      type = "derivation";
      outPath = "/debtmap";
      meta = {
        homepage = "https://github.com/thedrow/debtmap";
        mainProgram = "debtmap";
      };
    };
  };
  evalDebtmap = evalWithPkgs debtmapPkgs stdlib.devenv.load;

  # Whether load refuses these arguments. Forcing the import list reads every
  # preset and tool file.
  rejects = args: !(builtins.tryEval (builtins.length (stdlib.devenv.load args).imports)).success;
in
{
  testLoadReturnsOneModule = {
    expr = builtins.attrNames (stdlib.devenv.load { });
    expected = [ "imports" ];
  };

  # With no arguments the module is the framework catalog and nothing else.
  testLoadWithNoArgumentsIsTheFrameworkCatalog = {
    expr =
      let
        inherit (eval { } { }) options;
      in
      {
        frameworkPreset = options.presets.python.lint ? ruff;
        frameworkTool = options.tools ? samply;
        consumerPreset = options.presets ? acme;
        consumerTool = options.tools ? acme-cache;
      };
    expected = {
      frameworkPreset = true;
      frameworkTool = true;
      consumerPreset = false;
      consumerTool = false;
    };
  };

  # The linter catalog (modules/linters + hooks/common) ships through load, so
  # a consumer that only imports the loader gets options.linters.* — not only
  # this repository's modules/devenv.nix (#225 minimum / decision 13).
  testLoadExposesTheLinterCatalog = {
    expr =
      let
        inherit (eval { } { }) options;
      in
      {
        nixfmt = options.linters ? nixfmt;
        gitleaks = options.linters ? gitleaks;
        shfmt = options.linters ? shfmt;
        lychee = options.linters ? lychee;
      };
    expected = {
      nixfmt = true;
      gitleaks = true;
      shfmt = true;
      lychee = true;
    };
  };

  # The debtmap policy and the fail-closed policy ship through load too, so a
  # consumer that only imports the loader gets options.debtmap.* and
  # options.stdlib.policy.* (#225).
  testLoadExposesDebtmapAndPolicy = {
    expr =
      let
        inherit (eval { } { }) options config;
      in
      {
        debtmap = options ? debtmap;
        thresholds = options.debtmap ? thresholds;
        enable = options.debtmap ? enable;
        # Submodule options are not attributes of options.stdlib.policy; read
        # the evaluated config instead.
        policy = config.stdlib.policy ? ci;
        strict = config.stdlib.policy ? strict;
        graceUntil = config.stdlib.policy ? graceUntil;
        today = config.stdlib.policy ? today;
      };
    expected = {
      debtmap = true;
      thresholds = true;
      enable = true;
      policy = true;
      strict = true;
      graceUntil = true;
      today = true;
    };
  };

  # Debtmap is opt-in per supported language (like the opengrep scanner): the
  # generated .debtmap.toml and the prek hook stay off until a language's
  # debtmap preset applies.
  testLoadDebtmapIsOptInPerLanguage = {
    expr =
      let
        off = eval { } { };
        on = evalDebtmap { } {
          languages.python.enable = true;
          presets.python.debtmap.enable = true;
        };
      in
      {
        offFiles = builtins.attrNames off.config.files;
        offHook = off.config.git-hooks.hooks.debtmap.enable or false;
        onFiles = builtins.attrNames on.config.files;
        onLanguages = on.config.files.".debtmap.toml".toml.languages.enabled;
        onHook = on.config.git-hooks.hooks.debtmap.enable;
      };
    expected = {
      offFiles = [ ];
      offHook = false;
      onFiles = [ ".debtmap.toml" ];
      onLanguages = [ "python" ];
      onHook = true;
    };
  };

  # The caller's directories sit beside the catalog. Its bundle includes a
  # framework preset and lists one of its own tools. Nothing auto-enables,
  # so the consumer turns its composition root on explicitly.
  testLoadAddsTheCallersDirectories = {
    expr =
      let
        inherit
          (eval consumerDirs {
            presets.acme.baseline.enable = true;
            presets.team.enable = true;
          })
          options
          config
          ;
      in
      {
        frameworkPreset = options.presets.python.lint ? ruff;
        frameworkTool = options.tools ? samply;
        bundle = config.presets.acme.baseline.result.applied;
        # A default.nix names its category directory.
        categoryPreset = config.presets.team.result.applied;
        includedFrameworkPreset = config.presets.ci.github_actions.anti-slop.enable;
        ownTool = config.tools.acme-cache.enable;
      };
    expected = {
      frameworkPreset = true;
      frameworkTool = true;
      bundle = true;
      categoryPreset = true;
      includedFrameworkPreset = true;
      ownTool = true;
    };
  };

  # A consumer extra id joins this load call only: its policy options exist,
  # a consumer preset may provide it, and the pin load beside it is unchanged.
  # Without the registration the same preset fails when it loads.
  testLoadExtraObligations = {
    expr =
      let
        extraArgs = extraObligationDirs // {
          obligations = [ extraObligation ];
        };
        withProvider = (eval extraArgs { presets.acme.license.enable = true; }).config;
        withoutProvider = (eval extraArgs { }).config;
        fails = cfg: lib.any (a: !a.assertion && lib.hasInfix "acme.license" a.message) cfg.assertions;
      in
      {
        family = withoutProvider.stdlib.policy ? acme;
        capability = withoutProvider.stdlib.policy.acme ? license;
        open = fails withoutProvider;
        provided = fails withProvider;
        perCall = (eval { } { }).config.stdlib.policy ? acme;
        unregistered = rejects extraObligationDirs;
      };
    expected = {
      family = true;
      capability = true;
      open = true;
      provided = false;
      perCall = false;
      unregistered = true;
    };
  };

  # The catalog writes no file on its own, with languages off or on. In
  # particular nothing under .serena/.
  testLoadWritesNoFiles = {
    expr = {
      nothingSet = builtins.attrNames (eval { } { }).config.files;
      languagesOn =
        builtins.attrNames
          (eval { } {
            languages = lib.genAttrs [ "go" "javascript" "python" "rust" ] (_: {
              enable = true;
            });
          }).config.files;
    };
    expected = {
      nothingSet = [ ];
      languagesOn = [ ];
    };
  };

  testLoadRejectsWhatItCannotUse = {
    expr = {
      accepted = rejects consumerDirs;
      # The 1.x forms: a list of roots, and the framework's own directories.
      list = rejects [ (consumer + "/presets") ];
      frameworkPresets = rejects { presets = [ ../../../presets/python ]; };
      frameworkTools = rejects { tools = [ ../../../tools ]; };
      unknownArgument = rejects { preset = [ ]; };
      notAList = rejects { presets = consumer + "/presets"; };
      # One category directory where a presets directory belongs, with and
      # without a declared path in its files.
      categoryDirectory = rejects { presets = [ ../../fixtures/mock-framework/presets/demo ]; };
      categoryDirectoryWithoutPaths = rejects { presets = [ (consumer + "/presets/acme") ]; };
      # A preset file directly in a presets directory has no category.
      topLevelFile = rejects { presets = [ ../../fixtures/preset-shapes/top-level-file ]; };
      topLevelDefault = rejects { presets = [ ../../fixtures/preset-shapes/top-level-default ]; };
      # A preset at an attrpath the catalog already has is an error, not an
      # override. The mock tree has its own python.supported.
      duplicateOfFramework = rejects { presets = [ ../../fixtures/mock-framework/presets ]; };
      # Consumer extra obligation declarations.
      extraAccepted = rejects { obligations = [ { id = "acme.x"; } ]; };
      extraNotAList = rejects { obligations = "acme.x"; };
      extraPinClash = rejects { obligations = [ { id = "nix.format"; } ]; };
      extraRepeated = rejects {
        obligations = [
          { id = "acme.x"; }
          { id = "acme.x"; }
        ];
      };
      extraMalformed = rejects { obligations = [ { id = "acme"; } ]; };
    };
    expected = {
      accepted = false;
      list = true;
      frameworkPresets = true;
      frameworkTools = true;
      unknownArgument = true;
      notAList = true;
      categoryDirectory = true;
      categoryDirectoryWithoutPaths = true;
      topLevelFile = true;
      topLevelDefault = true;
      duplicateOfFramework = true;
      extraAccepted = false;
      extraNotAList = true;
      extraPinClash = true;
      extraRepeated = true;
      extraMalformed = true;
    };
  };

  # The 1.x call forms get a message that says what to write instead.
  testLoadProblemMessages = {
    expr =
      let
        says = needle: args: lib.hasInfix needle (devenvLoad.loadProblem args);
      in
      {
        fine = devenvLoad.loadProblem consumerDirs;
        noArguments = devenvLoad.loadProblem { };
        list = says "returns one module, got a list" [ ];
        frameworkPresets = says "already includes the framework catalog" {
          presets = [ ../../../presets/python ];
        };
        frameworkTools = says "already includes the framework catalog" { tools = [ ../../../tools ]; };
        unknownArgument = says "preset (did you mean presets?)" { preset = [ ]; };
        notAList = says "are lists of directories" { presets = consumer + "/presets"; };
        categoryDirectory = says "holds preset files directly: baseline.nix" {
          presets = [ (consumer + "/presets/acme") ];
        };
        topLevelDefault = says "holds preset files directly: default.nix" {
          presets = [ ../../fixtures/preset-shapes/top-level-default ];
        };
        # Extra obligation problems render the locked MSG-LOAD-OBLIG for a pin
        # clash, and name the declaration for a shape error.
        extraPinClash = devenvLoad.loadProblem { obligations = [ { id = "nix.format"; } ]; };
        extraRepeated = says "acme.x is listed twice" {
          obligations = [
            { id = "acme.x"; }
            { id = "acme.x"; }
          ];
        };
        extraMalformed = says "must be <family>.<capability>" {
          obligations = [ { id = "acme"; } ];
        };
        extraNotAList = says "list of declarations" { obligations = "acme.x"; };
        extraAccepted = devenvLoad.loadProblem { obligations = [ { id = "acme.x"; } ]; };
      };
    expected = {
      fine = null;
      noArguments = null;
      list = true;
      frameworkPresets = true;
      frameworkTools = true;
      unknownArgument = true;
      notAList = true;
      categoryDirectory = true;
      topLevelDefault = true;
      extraPinClash = "stdlib.assert.loader: obligation id collides with pin: nix.format";
      extraRepeated = true;
      extraMalformed = true;
      extraNotAList = true;
      extraAccepted = null;
    };
  };

  # The published loader logs through the backend the attrset was built with.
  testPublishedLoaderUsesTheGivenLogBackend = {
    expr =
      let
        pass = _: value: value;
        tag =
          message: _: value:
          value // { warnings = (value.warnings or [ ]) ++ [ "logged: ${message}" ]; };
        backend.mkLog = _: {
          trace = pass;
          debug = pass;
          info = pass;
          warn = pass;
          warnIf = _: pass;
          trace' = _: pass;
          debug' = tag;
          info' = tag;
          warn' = _: pass;
        };
        published = import ../../../stdlib {
          inherit lib;
          nix-log = backend;
        };
      in
      (evalWith published.devenv.load consumerDirs {
        presets.acme.baseline.enable = true;
      }).config.presets.acme.baseline.result.warnings;
    expected = [ "logged: preset applied" ];
  };
}
