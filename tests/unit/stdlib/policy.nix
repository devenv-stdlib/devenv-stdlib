# Fail-closed obligations: with nothing enabled, applicable ids are open;
# enabling a provider or writing a waiver clears them (decision 12 / I12–I13).
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  host = import ../../lib/devenv-host.nix { inherit lib stdlib; };
  pkgs = {
    commitlint = "/commitlint";
    gitleaks = "/gitleaks";
    proselint = "/proselint";
    taplo = "/taplo";
    lychee = {
      outPath = "/lychee";
      meta.mainProgram = "lychee";
    };
    writeShellScriptBin = name: _: "/${name}";
  };

  eval =
    extra:
    lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        host
        { config = extra; }
        (stdlib.devenv.load { })
      ];
    };

in
{
  # Nothing enabled: always-on obligations are open. Languages off, so
  # language-gated ids are not demanded.
  testPolicyFailsClosedWithNothingEnabled = {
    expr =
      let
        e = eval { };
        failed = lib.filter (a: !a.assertion) e.config.assertions;
      in
      {
        hasFailure = failed != [ ];
        namesPipeline = lib.any (a: lib.hasInfix "ci.pipeline" a.message) failed;
        namesNixfmt = lib.any (a: lib.hasInfix "nix.format" a.message) failed;
        namesShfmt = lib.any (a: lib.hasInfix "shell.format" a.message) failed;
        omitsPython = !(lib.any (a: lib.hasInfix "python.format" a.message) failed);
      };
    expected = {
      hasFailure = true;
      namesPipeline = true;
      namesNixfmt = true;
      namesShfmt = true;
      omitsPython = true;
    };
  };

  # A waiver with a non-empty reason clears that obligation.
  testPolicyWaiverClearsObligation = {
    expr =
      let
        e = eval {
          stdlib.policy.docs.link-check.waiver = "network flake rate; scheduled check later";
        };
        failed = lib.filter (a: !a.assertion) e.config.assertions;
      in
      lib.any (a: lib.hasInfix "docs.link-check" a.message) failed;
    expected = false;
  };
}
