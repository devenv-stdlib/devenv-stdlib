# This repository's private bundle outside presets/ (#219 / decision 13).
# Loaded the same way a consumer loads its own presets directory.
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  host = import ../../lib/devenv-host.nix { inherit lib stdlib; };
  bundle = ../../../bundle;
  # Stub pkgs: enabling catalog hooks through the baseline forces package paths.
  pkgs = {
    commitlint = "/commitlint";
    gitleaks = "/gitleaks";
    proselint = "/proselint";
    taplo = "/taplo";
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
    lychee = {
      outPath = "/lychee";
      meta.mainProgram = "lychee";
    };
    writeText = name: text: {
      inherit name text;
      outPath = "/tmp/${name}";
    };
    writeShellScriptBin = name: _: {
      type = "derivation";
      outPath = "/${name}";
      meta.mainProgram = name;
    };
  };

  eval =
    extra:
    (lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        host
        { config = extra; }
        (stdlib.devenv.load { presets = [ bundle ]; })
      ];
    }).config;

  withBaseline = {
    presets.project.baseline.enable = true;
    # Match dogfood: waive link-check while lychee stays off.
    stdlib.policy.docs.link-check.waiver = "test waiver";
  };
in
{
  # The bundle directory is not under presets/, so the framework catalog does
  # not ship it to consumers. load with that directory exposes its presets.
  testDogfoodBundlePresetsAreLoaded = {
    expr =
      let
        cfg = eval { };
      in
      {
        baseline = cfg.presets.project ? baseline;
        quality = cfg.presets.quality ? linters;
        languages = cfg.presets.languages ? matrix-cells;
        ci = cfg.presets.ci ? dogfood;
      };
    expected = {
      baseline = true;
      quality = true;
      languages = true;
      ci = true;
    };
  };

  # Applying the baseline turns on catalog providers this repository needs
  # once defaults go off (shfmt, and the always-on set named explicitly).
  testDogfoodBundleEnablesCatalogProviders = {
    expr =
      let
        cfg = eval withBaseline;
      in
      {
        baselineApplied = cfg.presets.project.baseline.result.applied;
        shfmt = cfg.linters.shfmt.enable;
        nixfmt = cfg.linters.nixfmt.enable;
        gitleaks = cfg.linters.gitleaks.enable;
        # lychee stays off; docs.link-check is waived when fail-closed lands.
        lychee = cfg.linters.lychee.enable;
      };
    expected = {
      baselineApplied = true;
      shfmt = true;
      nixfmt = true;
      gitleaks = true;
      lychee = false;
    };
  };

  # Debtmap reaches the dogfood shell through the same loader, and the bundle's
  # language presets opt in per language: turning Python on writes the policy
  # file and enables the hook; JavaScript stays off, so it adds nothing.
  testDogfoodBundleOptsIntoDebtmapPerLanguage = {
    expr =
      let
        cfg = eval (withBaseline // { languages.python.enable = true; });
      in
      {
        file = cfg.files ? ".debtmap.toml";
        languages = cfg.files.".debtmap.toml".toml.languages.enabled;
        hook = cfg.git-hooks.hooks.debtmap.enable;
      };
    expected = {
      file = true;
      languages = [ "python" ];
      hook = true;
    };
  };

  testDogfoodCommittedLanguageMatrixMatchesGenerator = {
    expr =
      let
        cfg = eval (
          withBaseline
          // {
            supported.javascript.runtimes = [ "nodejs" ];
            supported.javascript.nodejs.min = "22";
          }
        );
        generated =
          path:
          (lib.findFirst (g: g.path == path) (throw "missing generated file ${path}") cfg.stdlib.generated)
          .source.text;
      in
      {
        workflow =
          generated ".github/workflows/test.yml" == builtins.readFile ../../../.github/workflows/test.yml;
        actionlint =
          generated ".github/actionlint.yaml" == builtins.readFile ../../../.github/actionlint.yaml;
        pythonEnabledLocally = cfg.languages.python.enable;
        javascriptEnabledLocally = cfg.languages.javascript.enable;
      };
    expected = {
      workflow = true;
      actionlint = true;
      pythonEnabledLocally = false;
      javascriptEnabledLocally = false;
    };
  };

  # CI cells that turn Python or JavaScript on get that language's providers
  # through includes (gated by category policy when the language is off).
  testDogfoodBundleIncludesLanguageProviders = {
    expr =
      let
        cfg = eval withBaseline;
      in
      {
        pythonSupported = cfg.presets.python.supported.enable;
        pythonDebtmap = cfg.presets.python.debtmap.enable;
        ruffEnabled = cfg.presets.python.lint.ruff.enable;
        checkPython = cfg.presets.python.hooks.check-python.enable;
        jsSupported = cfg.presets.javascript.supported.enable;
        jsDebtmap = cfg.presets.javascript.debtmap.enable;
        prettierEnabled = cfg.presets.javascript.lint.prettier.enable;
        biomeEnabled = cfg.presets.javascript.lint.biome.enable;
        matrixEnabled = cfg.presets.ci.github_actions.language-matrix.enable;
        advisoriesEnabled = cfg.presets.ci.github_actions.advisories.enable;
      };
    expected = {
      pythonSupported = true;
      pythonDebtmap = true;
      ruffEnabled = true;
      checkPython = true;
      jsSupported = true;
      jsDebtmap = true;
      prettierEnabled = true;
      biomeEnabled = true;
      matrixEnabled = true;
      advisoriesEnabled = true;
    };
  };
}
