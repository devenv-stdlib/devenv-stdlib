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
  pkgs = throw "load tests must not force pkgs";

  evalWith =
    load: args: extra:
    lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        host
        { config = extra; }
        (load args)
      ];
    };
  eval = evalWith stdlib.devenv.load;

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
