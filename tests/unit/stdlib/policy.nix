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

  policy = import ../../../stdlib/policy.nix { inherit lib; };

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

  # openMessage is the MSG-OBLIG-OPEN body: header, aligned rows, hints.
  testPolicyOpenMessageShape = {
    expr =
      let
        msg = policy.openMessage {
          open = [ { id = "docs.link-check"; } ];
          suggest = _: [ ];
        };
        two = policy.openMessage {
          open = [
            { id = "docs.link-check"; }
            { id = "nix.format"; }
          ];
          suggest = id: [ "presets.acme.${id}" ];
        };
      in
      {
        singular = lib.hasInfix "1 obligation is open." msg;
        noProvider = lib.hasInfix "(no framework provider)" msg;
        plural = lib.hasInfix "2 obligations are open." two;
        listsProvider = lib.hasInfix "presets.acme.nix.format" two;
        hasHints = lib.hasInfix "providedBy" two && lib.hasInfix "waiver" two;
      };
    expected = {
      singular = true;
      noProvider = true;
      plural = true;
      listsProvider = true;
      hasHints = true;
    };
  };

  # The id field is 32 columns wide: providers of a short id start at column 34.
  testPolicyOpenMessageAlignment = {
    expr =
      let
        msg = policy.openMessage {
          open = [ { id = "docs.link-check"; } ];
          suggest = _: [ "presets.acme.x" ];
        };
        row = lib.findFirst (line: lib.hasInfix "docs.link-check" line) "" (lib.splitString "\n" msg);
      in
      lib.substring 34 7 row;
    expected = "presets";
  };

  # Consumer extra ids have no length limit; the message must still render.
  testPolicyOpenMessageLongIdDoesNotThrow = {
    expr =
      let
        long = "consumer.extra.obligation.id.that.is.long";
        id32 = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
        render =
          id:
          policy.openMessage {
            open = [ { inherit id; } ];
            suggest = _: [ "presets.acme.x" ];
          };
        rendered = builtins.tryEval (render long);
      in
      {
        longerThan32 = builtins.stringLength long > 32;
        inherit (rendered) success;
        keepsSpaceAfterLongId = lib.hasInfix "${long} presets.acme.x" (
          if rendered.success then rendered.value else ""
        );
        keepsSpaceAfter32 = lib.hasInfix "${id32} presets.acme.x" (render id32);
      };
    expected = {
      longerThan32 = true;
      success = true;
      keepsSpaceAfterLongId = true;
      keepsSpaceAfter32 = true;
    };
  };
}
