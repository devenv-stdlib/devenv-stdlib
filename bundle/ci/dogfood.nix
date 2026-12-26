# Private to this repository (#219). Forge CI this checkout dogfoods, plus the
# scheduled advisories scan and the generated language-matrix workflow.
{ presets, lib, ... }:
{
  description = "GitHub Actions presets this repository turns on.";
  # Select CI matrix languages without enabling their toolchains locally.
  project = lib.mapAttrsRecursive (_: lib.mkDefault) {
    # ci.yml runs Lint (prek) before calling the language matrix.
    presets.ci.github_actions.language-matrix.hooks = "external";
    stdlib.lang.python.ciMatrix = true;
    stdlib.lang.javascript.ciMatrix = true;
    supported.python = {
      min = "3.12";
      max = "3.14";
      # Latest patch releases available in the locked nixpkgs-python input.
      versions = [
        "3.12.13"
        "3.13.14"
        "3.14.6"
      ];
    };
    supported.javascript = {
      runtimes = [ "nodejs" ];
      nodejs.min = "22";
    };
  };
  categoryPolicy = false;
  when = _: true;
  includes = [
    presets.ci.github_actions.language-matrix
    presets.ci.github_actions.advisories
    presets.ci.github_actions.pr-metrics
    presets.ci.github_actions.anti-slop
    presets.ci.github_actions.aletheore
  ];
}
