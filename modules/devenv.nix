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
    # linters.*, debtmap.* and residual prek hooks ship through
    # stdlib.devenv.load below (consumer path). Import-guard stays dogfood-only.
    ./hooks/import-guard.nix
    ./hooks/pinned-actions.nix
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
    # Language-scoped options (pythonTypeChecker, typescript.bundler, …) ship
    # through stdlib.devenv.load below, like linters and debtmap.
    # container:build / container:push: layered Docker image of this devenv
    # (modules/container/image.nix explains the Nix/Docker cache bridge).
    ./container
    # Dogfood-default OpenSpec + Spec Kit CLIs (catalog → mise install + PATH
    # wrappers). Scaffold tasks stay opt-in (openspec:init / speckit:init).
    ./openspec
    ./speckit
    ./mise
    ./mcp
    ./non-nix
    ./update
    ./test/devenv.nix
    # Same entry point as consumers, plus this repository's private bundle
    # outside presets/ (#219). Catalog linters, debtmap policy and the
    # fail-closed policy ship through load (#225). devenvModules adds
    # language/service ids from the pinned devenv input to the
    # stdlib/devenv-supported.nix snapshot.
    (stdlib.devenv.load {
      presets = [ ../bundle ];
      devenvModules = inputs.devenv or null;
      # Agent skills: declarations under skills/, installed from pinned
      # sources by the skills:install task (skills.lock.json).
      skills = [ ../skills ];
    })
  ];
}
