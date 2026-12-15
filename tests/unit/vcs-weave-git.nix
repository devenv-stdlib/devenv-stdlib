# Git-side weave merge driver wiring (stdlib.vcs.weave).
{ lib, ... }:
let
  stdlib = import ../../stdlib { inherit lib; };
  pkgs = throw "vcs-weave-git goldens must not force pkgs";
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

  snippet = cfg: cfg.enterShell or "";

  wired = evalWith {
    stdlib.vcs.weave.enable = true;
  };

  presetWired = evalWith {
    presets.vcs.weave.enable = true;
  };

  off = evalWith { };

in
{
  testWeaveGitWiringSnippetRunsSetup = {
    expr = lib.any (line: lib.hasInfix "_args=(setup)" line) (
      lib.splitString "\n" (snippet wired.config)
    );
    expected = true;
  };

  testWeaveGitWiringOffByDefault = {
    expr =
      !(lib.any (line: lib.hasInfix "stdlib.vcs.weave" line) (lib.splitString "\n" (snippet off.config)));
    expected = true;
  };

  testWeavePresetDefaultsGitWiring = {
    expr = presetWired.config.stdlib.vcs.weave.enable;
    expected = true;
  };

  testWeaveGitWiringLocalFlag = {
    expr =
      let
        cfg =
          (evalWith {
            stdlib.vcs.weave.enable = true;
            stdlib.vcs.weave.local = true;
          }).config;
      in
      lib.any (line: lib.hasInfix "--local" line) (lib.splitString "\n" (snippet cfg));
    expected = true;
  };

  testWeaveGitWiringMissingBinariesNotice = {
    expr = lib.any (line: lib.hasInfix "must be on PATH" line) (
      lib.splitString "\n" (snippet wired.config)
    );
    expected = true;
  };
}
