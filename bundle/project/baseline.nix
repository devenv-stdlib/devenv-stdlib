# Private to this repository (#219). Composition root for dogfood obligations.
# Outside presets/, so consumers never load it through the framework catalog.
{ presets, ... }:
{
  description = "devenv-stdlib dogfood baseline: quality, language cells, and CI.";
  categoryPolicy = false;
  when = _: true;
  includes = [
    presets.durability.dura
    presets.quality.linters
    presets.languages.matrix-cells
    presets.ci.dogfood
  ];
}
