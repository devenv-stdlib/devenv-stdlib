# Private to this repository (#219). Forge CI this checkout dogfoods, plus the
# scheduled advisories scan and the generated language-matrix workflow.
{ presets, ... }:
{
  description = "GitHub Actions presets this repository turns on.";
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
