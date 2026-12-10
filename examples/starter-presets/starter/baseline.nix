# Copy examples/starter-presets/starter/ to presets/starter/ in a consumer
# tree, then enable presets.starter.baseline. Meets all 35 obligations when
# every language family is on; fewer apply when languages stay off.
{ presets, ... }:
{
  description = "Starter composition that meets the 2.0 obligations.";
  categoryPolicy = false;
  when = _: true;
  includes = [
    presets.starter.quality
    presets.starter.languages
    presets.starter.ci
  ];
}
