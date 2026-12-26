# Rejects mutable GitHub Actions references in this repository's workflows,
# composite actions, and workflow generators.
{ pkgs, ... }:
let
  python = pkgs.python3.withPackages (ps: [ ps.pyyaml ]);
in
{
  env.PINNED_ACTIONS_PYTHON = "${python}/bin/python3";

  git-hooks.hooks.pinned-actions = {
    enable = true;
    name = "pinned-actions";
    description = "Require full commit SHAs for GitHub Actions and reusable workflows";
    entry = "${python}/bin/python3 modules/hooks/pinned-actions.py";
    files = "(^\\.github/workflows/[^/]+\\.ya?ml$|(^|/)action\\.ya?ml$|^stdlib/ci/backends/github_actions\\.nix$|^stdlib/ci/private/github-actions-yaml\\.nix$|^presets/ci/github_actions/advisories/_workflow-text\\.nix$)";
  };
}
