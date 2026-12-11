# modules/debtmap: options and the generated .debtmap.toml split from the
# prek hook (#225). Imported directly, not through stdlib.devenv.load.
{ lib, stdlib, ... }:
let
  host = import ../../lib/devenv-host.nix { inherit lib stdlib; };
  dlib = stdlib.debtmap;

  stubPkgs = {
    mise = "/mise";
    writeShellScriptBin = name: _: "/${name}";
  };
  # lib.getExe appends /bin/<mainProgram>, so the entry test needs a
  # derivation-shaped stub instead of a plain path string.
  exePkgs = stubPkgs // {
    writeShellScriptBin = name: _: {
      type = "derivation";
      outPath = "/${name}";
      meta.mainProgram = name;
    };
  };

  evalWith =
    pkgs: extra:
    (lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        { _module.args.stdlib = stdlib; }
        host
        { config = extra; }
        { imports = [ ../../../modules/debtmap ]; }
      ];
    }).config;
  eval = evalWith stubPkgs;
in
{
  testDebtmapOptionDefaultsFollowOfficial = {
    expr =
      let
        cfg = eval { };
      in
      {
        complexity = cfg.debtmap.thresholds.complexity;
        duplication = cfg.debtmap.thresholds.duplication;
        maxFileLength = cfg.debtmap.thresholds.maxFileLength;
        format = cfg.debtmap.output.defaultFormat;
        entropyWeight = cfg.debtmap.entropy.weight;
      };
    expected = {
      complexity = dlib.official.thresholds.complexity;
      duplication = dlib.official.thresholds.duplication;
      maxFileLength = dlib.official.thresholds.maxFileLength;
      format = dlib.official.defaultFormat;
      entropyWeight = dlib.official.entropy.weight;
    };
  };

  # Opt-in per language: no file and no hook until a language opts in.
  testDebtmapOffByDefault = {
    expr =
      let
        cfg = eval { };
      in
      {
        files = builtins.attrNames cfg.files;
        languages = cfg.debtmap.languages;
        enable = cfg.debtmap.enable;
        hook = cfg.git-hooks.hooks.debtmap.enable or false;
      };
    expected = {
      files = [ ];
      languages = [ ];
      enable = false;
      hook = false;
    };
  };

  testDebtmapPythonOptsIn = {
    expr =
      let
        cfg = evalWith exePkgs { languages.python.enable = true; };
        toml = cfg.files.".debtmap.toml".toml;
      in
      {
        files = builtins.attrNames cfg.files;
        enabled = toml.languages.enabled;
        ignoreHasVenv = lib.elem "venv/**" toml.ignore.patterns;
        hook = cfg.git-hooks.hooks.debtmap.enable;
        hookFiles = cfg.git-hooks.hooks.debtmap.files;
      };
    expected = {
      files = [ ".debtmap.toml" ];
      enabled = [ "python" ];
      ignoreHasVenv = true;
      hook = true;
      hookFiles = "\\.(py)$";
    };
  };

  # Forcing debtmap on without a preset falls back to the enabled languages,
  # so the generated file and the hook glob are not empty (M2).
  testDebtmapForcedEnableUsesEnabledLanguages = {
    expr =
      let
        cfg = evalWith exePkgs {
          languages.python.enable = true;
          debtmap.enable = true;
        };
        toml = cfg.files.".debtmap.toml".toml;
      in
      {
        languages = cfg.debtmap.languages;
        enabled = toml.languages.enabled;
        ignoreHasVenv = lib.elem "venv/**" toml.ignore.patterns;
        hookFiles = cfg.git-hooks.hooks.debtmap.files;
      };
    expected = {
      languages = [ "python" ];
      enabled = [ "python" ];
      ignoreHasVenv = true;
      hookFiles = "\\.(py)$";
    };
  };

  # Forcing it on with no supported language would run the hook on every file.
  testDebtmapForcedEnableWithoutLanguageFails = {
    expr =
      let
        failed = lib.filter (a: !a.assertion) (evalWith exePkgs { debtmap.enable = true; }).assertions;
      in
      {
        count = builtins.length failed;
        namesDebtmap = lib.any (a: lib.hasInfix "debtmap.enable" a.message) failed;
      };
    expected = {
      count = 1;
      namesDebtmap = true;
    };
  };

  testDebtmapEnableFalseGatesFileAndHook = {
    expr =
      let
        cfg = eval {
          languages.python.enable = true;
          debtmap.enable = false;
        };
      in
      {
        files = builtins.attrNames cfg.files;
        hook = cfg.git-hooks.hooks.debtmap.enable or false;
      };
    expected = {
      files = [ ];
      hook = false;
    };
  };

  testDebtmapThresholdsFlowIntoTheToml = {
    expr =
      (eval {
        languages.python.enable = true;
        debtmap.thresholds.complexity = 15;
      }).files.".debtmap.toml".toml.thresholds.complexity;
    expected = 15;
  };

  testDebtmapExtraMergesLast = {
    expr =
      (eval {
        languages.python.enable = true;
        debtmap.extra.output.default_format = "json";
      }).files.".debtmap.toml".toml.output.default_format;
    expected = "json";
  };

  testDebtmapHookShape = {
    expr =
      let
        hook = (evalWith exePkgs { languages.python.enable = true; }).git-hooks.hooks.debtmap;
      in
      {
        inherit (hook) name;
        package = toString hook.package;
        inherit (hook) entry;
        passFilenames = hook.pass_filenames;
      };
    expected = {
      name = "debtmap";
      package = "/debtmap";
      entry = "/debtmap/bin/debtmap analyze . --no-tui --quiet";
      passFilenames = false;
    };
  };
}
