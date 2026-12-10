# Defaults itself off in its own module, the way the opt-in CI presets do.
{ lib, ... }:
{
  description = "Mock preset that turns itself off by default in its module.";
  categoryPolicy = false;
  defaultEnable = true;
  when = _: true;
  module = _: {
    config.presets.demo.opt-in-module.enable = lib.mkDefault false;
  };
  project.stdlib.markers.optInModule = true;
}
