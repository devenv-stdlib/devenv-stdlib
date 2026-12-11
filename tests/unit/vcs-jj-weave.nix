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

  lines = cfg: lib.splitString "\n" (cfg.enterShell or "");
  hasWiring = cfg: lib.any (line: lib.hasInfix "merge-tools.weave" line) (lines cfg);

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
  testJjWeaveWiringWritesMergeTool = {
    expr = hasWiring wired.config;
    expected = true;
  };

  testJjWeaveWiringSetsMergeEditor = {
    expr = lib.any (line: lib.hasInfix "ui.merge-editor" line) (lines wired.config);
    expected = true;
  };

  testJjWeaveWiringInertWithoutJj = {
    expr = {
      inherit (weaveOnly.config.presets.vcs.jj-weave.result) applied inert;
      writes = hasWiring weaveOnly.config;
    };
    expected = {
      applied = false;
      inert = true;
      writes = false;
    };
  };
}
