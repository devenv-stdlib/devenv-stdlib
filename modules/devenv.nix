{
  lib,
  inputs ? { },
  ...
}:
let
  # This repository's own flake output, read the way a consumer reads the
  # pin's: inputs.devenv-stdlib.lib.
  stdlib =
    ((import ../flake.nix).outputs {
      nixpkgs = { inherit lib; };
      nix-log = inputs.nix-log or null;
    }).lib;
in
{
  imports = [
    ./packages
    # linters.* and residual prek hooks ship through stdlib.devenv.load below
    # (consumer path). Import-guard stays dogfood-only.
    ./hooks/import-guard.nix
    # Tool declarations under tools/lang/... plus thin presets under
    # presets/<lang>/<category>/ (attrpaths like python.lint.ruff) come from
    # the framework catalog that stdlib.devenv.load builds in, below. No empty
    # compat shims for the old modules/hooks or modules/ides paths —
    # pre-release, nothing public to break. presets/examples/ is
    # documentation only.
    # CI language/OS matrix strategy is
    # presets/ci/github_actions/language-matrix.nix
    # (attrpath ci.github_actions.language-matrix).
    # Opt-in PR quality / AI-slop gate is
    # presets/ci/github_actions/anti-slop.nix
    # (attrpath ci.github_actions.anti-slop → pr-quality.yml; dogfood enable in
    # root devenv.nix). presets/examples/ is documentation only.
    # Evidence-grounded PR review diffs are
    # presets/ci/github_actions/aletheore.nix
    # (attrpath ci.github_actions.aletheore → aletheore.yml).
    ./debtmap/hooks.nix
    ./languages
    ./debtmap
    # Dogfood-default OpenSpec CLI (catalog → mise install + PATH wrapper; scaffold opt-in).
    ./openspec
    # Opt-in Spec Kit CLI tasks (catalog pin; no auto-scaffold).
    ./speckit
    ./mise
    ./non-nix
    ./update
    ./test/devenv.nix
    # Same entry point as consumers, plus this repository's private bundle
    # outside presets/ (#219). Catalog linters ship through load (#225).
    (stdlib.devenv.load { presets = [ ../bundle ]; })
  ];
}
