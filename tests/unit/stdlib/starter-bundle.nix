# The docs starter under presets/examples/bundles meets every applicable
# obligation when the matching languages are on.
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  host = import ../../lib/devenv-host.nix { inherit lib stdlib; };
  obligations = import ../../../stdlib/obligations.nix { inherit lib; };
  bundles = ../../../examples/starter-presets;
  pkgs = {
    actionlint = "/actionlint";
    commitlint = "/commitlint";
    deadnix = "/deadnix";
    gitleaks = "/gitleaks";
    harper = "/harper";
    nixf-diagnose = "/nixf-diagnose";
    nixfmt = "/nixfmt";
    proselint = "/proselint";
    shellcheck = "/shellcheck";
    shfmt = "/shfmt";
    statix = "/statix";
    taplo = "/taplo";
    trivy = "/trivy";
    typos = "/typos";
    vale = "/vale";
    yamlfmt = "/yamlfmt";
    lychee = {
      outPath = "/lychee";
      meta.mainProgram = "lychee";
    };
    writeShellScriptBin = name: _: "/${name}";
  };

  eval =
    extra:
    (lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        host
        { config = extra; }
        (stdlib.devenv.load { presets = [ bundles ]; })
      ];
    }).config;

  withStarter = {
    presets.starter.baseline.enable = true;
  };

  allLanguages = {
    languages =
      lib.genAttrs
        [
          "python"
          "rust"
          "go"
          "javascript"
          "typescript"
        ]
        (_: {
          enable = true;
        });
  };

  failedAssertions = cfg: map (a: a.message) (lib.filter (a: !a.assertion) cfg.assertions);
in
{
  testStarterBundlePresetsAreLoaded = {
    expr =
      let
        cfg = eval { };
      in
      {
        baseline = cfg.presets.starter ? baseline;
        quality = cfg.presets.starter ? quality;
        languages = cfg.presets.starter ? languages;
        ci = cfg.presets.starter ? ci;
      };
    expected = {
      baseline = true;
      quality = true;
      languages = true;
      ci = true;
    };
  };

  # With no languages on, the 20 always-on obligations hold after baseline.
  testStarterBundleCoversAlwaysOnObligations = {
    expr =
      let
        cfg = eval withStarter;
      in
      {
        applied = cfg.presets.starter.baseline.result.applied;
        applicable = builtins.length (obligations.applicable cfg);
        open = failedAssertions cfg;
        shfmt = cfg.linters.shfmt.enable;
        lychee = cfg.linters.lychee.enable;
        matrix = cfg.presets.ci.github_actions.language-matrix.enable;
        advisories = cfg.presets.ci.github_actions.advisories.enable;
      };
    expected = {
      applied = true;
      applicable = 20;
      open = [ ];
      shfmt = true;
      lychee = true;
      matrix = true;
      advisories = true;
    };
  };

  # All five language families on → all 35 obligations apply and hold.
  testStarterBundleCoversAllThirtyFive = {
    expr =
      let
        cfg = eval (withStarter // allLanguages);
      in
      {
        applicable = builtins.length (obligations.applicable cfg);
        open = failedAssertions cfg;
        ruff = cfg.presets.python.lint.ruff.enable;
        clippy = cfg.presets.rust.lint.clippy.enable;
        biome = cfg.presets.javascript.lint.biome.enable;
        tsc = cfg.presets.typescript.type.tsc.enable;
      };
    expected = {
      applicable = 35;
      open = [ ];
      ruff = true;
      clippy = true;
      biome = true;
      tsc = true;
    };
  };
}
