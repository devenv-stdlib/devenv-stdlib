# jj + weave wiring: presets.vcs.jj-weave points jj's merge tool at
# weave-driver (jj ignores weave's .gitattributes setup). The wiring is its own
# opt-in preset, active only when both jj and weave are enabled.
#
# Shape follows tests/unit/surface.nix: evaluate the published loader against
# the devenv host fixture and inspect only the rendered enterShell snippet.
{ lib, ... }:
let
  stdlib = import ../../stdlib { inherit lib; };
  pkgs = throw "vcs-jj-weave goldens must not force pkgs";
  host = import ../lib/devenv-host.nix { inherit lib stdlib; };

  evalWith =
    extra:
    lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        host
        extra
        (stdlib.devenv.load { })
      ];
    };

  # Every `jj config set --repo` call the wiring makes, in written order,
  # as "<name> <value>" (line continuations joined, blank lines dropped).
  sets =
    cfg:
    let
      joined = builtins.foldl' (
        acc: line:
        let
          l = lib.trim line;
        in
        if l == "" then
          acc
        else if acc != [ ] && lib.hasSuffix "\\" (lib.last acc) then
          lib.init acc ++ [ (lib.trim (lib.removeSuffix "\\" (lib.last acc)) + " " + l) ]
        else
          acc ++ [ l ]
      ) [ ] (lib.splitString "\n" (cfg.enterShell or ""));
      prefix = "jj config set --repo ";
    in
    map (lib.removePrefix prefix) (lib.filter (line: lib.hasPrefix prefix line) joined);

  wired = evalWith {
    presets.vcs.jj.enable = true;
    presets.vcs.weave.enable = true;
    presets.vcs.jj-weave.enable = true;
  };

  weaveOnly = evalWith {
    presets.vcs.weave.enable = true;
    presets.vcs.jj-weave.enable = true;
    # strict off: a triggered preset with failed requirements warns instead of
    # throwing, which is exactly the inert state under test.
    presets.vcs.jj-weave.strict = false;
  };
in
{
  # The exact jj config contract. merge-conflict-exit-codes (plural, a list)
  # and merge-tool-edits-conflict-markers are what let jj read weave's
  # conflict markers when weave cannot resolve; a singular
  # merge-conflict-exit-code is silently ignored by jj and every conflict
  # aborts the resolve.
  testJjWeaveWiringSetsExactConfig = {
    expr = sets wired.config;
    expected = [
      "merge-tools.weave.program weave-driver"
      "merge-tools.weave.merge-args '[\"$base\", \"$left\", \"$right\", \"-o\", \"$output\", \"-l\", \"$marker_length\", \"-p\", \"$path\"]'"
      "merge-tools.weave.merge-conflict-exit-codes '[1]'"
      "merge-tools.weave.merge-tool-edits-conflict-markers true"
      "merge-tools.weave.conflict-marker-style git"
      "ui.merge-editor weave"
    ];
  };

  testJjWeaveWiringInertWithoutJj = {
    expr = {
      inherit (weaveOnly.config.presets.vcs.jj-weave.result) applied inert;
      writes = sets weaveOnly.config != [ ];
    };
    expected = {
      applied = false;
      inert = true;
      writes = false;
    };
  };

  # Strict (the default): a triggered wiring preset with a missing requirement
  # fails evaluation instead of silently doing nothing. expectedError needs a
  # type or msg: an empty attrset makes nix-unit abort on its own EvalError.
  testJjWeaveWiringThrowsWithoutJj = {
    expr =
      (evalWith {
        presets.vcs.weave.enable = true;
        presets.vcs.jj-weave.enable = true;
      }).config.presets.vcs.jj-weave.result.applied;
    expectedError.type = "ThrownError";
    expectedError.msg = "jj-weave wiring requires presets[.]vcs[.]jj[.]enable";
  };
}
