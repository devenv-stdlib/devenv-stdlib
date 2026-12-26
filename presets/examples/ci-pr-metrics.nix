# Example only — not loaded by modules/devenv.nix.
#
# Shows how a consumer enables microsoft/PR-Metrics (Marketplace: PR Metrics)
# with reject-above-medium. The framework preset lives at
# presets/ci/github_actions/pr-metrics.nix (attrpath ci.github_actions.pr-metrics)
# and defaults to off (marketplace Action). Set enable = true in devenv.nix /
# devenv.local.nix; then `devenv tasks run ci:update-pr-metrics` (or
# stdlib:update-generated) and commit .github/workflows/pr-metrics.yml.
#
#   presets.ci.github_actions.pr-metrics.enable = true;
#
# Defaults (when enabled):
#   - baseSize = 200, growthRate = "2.0" → medium ends at 800 product-code lines
#   - codeFileExtensions = null → nix/yml/yaml (Action + gate share the list)
#   - rejectAboveMedium = true → fail when product lines >= medium ceiling
#     (git diff only; missing base commit fails closed — no title-prefix trust)
#   - exemptDraftPrs = true → drafts skipped (ready_for_review re-runs)
#   - continueOnError = true on the annotate step (upstream recommendation)
#   - codeFileExtensions = null → derive from languages.* + always nix/yml/yaml;
#     html/ts/tsx when docs-dev/docs-build or javascript/typescript/deno is on
#
# Opt-out / override:
#
#   presets.ci.github_actions.pr-metrics.enable = false;           # remove gate
#   presets.ci.github_actions.pr-metrics.rejectAboveMedium = false; # annotate only
#   presets.ci.github_actions.pr-metrics.baseSize = 400;           # widen XS/M
#   presets.ci.github_actions.pr-metrics.codeFileExtensions = ''   # override list
#     nix
#     py
#   '';
#   # "" omits the input (Action top-10 defaults; replaces nothing — omit entirely)
#
# Optional knobs:
#
#   presets.ci.github_actions.pr-metrics = {
#     enable = true;
#     action = "microsoft/PR-Metrics@ac92804a3a0c8b711ca02dd9956ac6a7f2a1d2ca"; # v1.7.18
#     actionComment = "v1.7.18";
#     checkoutAction = "actions/checkout@d23441a48e516b6c34aea4fa41551a30e30af803"; # v6.1.0
#     baseSize = 200;
#     growthRate = "2.0";
#     testFactor = "1.0";
#     rejectAboveMedium = true;
#     exemptDraftPrs = true;
#     extraWith = {
#       # test-factor = "0.0";
#     };
#   };
#
# This template dogfoods the same enable in the root devenv.nix.
{ lib }:
{
  # Documentation-only sentinel (examples/ is not in defaultRoots).
  meta.description = lib.mkDefault ''
    Enable presets.ci.github_actions.pr-metrics in devenv.nix / devenv.local.nix.
  '';
}
