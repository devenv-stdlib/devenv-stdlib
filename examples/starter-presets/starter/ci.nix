# Copy to presets/starter/ci.nix. CI pipeline, tests, and advisories.
{ presets, ... }:
{
  description = "Starter GitHub Actions presets for ci.* and supply.advisories.";
  categoryPolicy = false;
  when = _: true;
  includes = [
    presets.ci.github_actions.language-matrix
    presets.ci.github_actions.advisories
  ];
}
