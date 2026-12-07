# A bundle: when it applies, the presets it includes are turned on.
{ presets, ... }:
{
  description = "Mock bundle that includes two opt-in presets.";
  categoryPolicy = false;
  defaultEnable = false;
  when = _: true;
  includes = [
    presets.demo.opt-in
    presets.demo.opt-in-module
  ];
}
