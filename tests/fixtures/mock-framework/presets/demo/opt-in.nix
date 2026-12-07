# Off until a project or an including preset turns it on. Declares no path:
# the file location decides it.
{
  description = "Mock opt-in preset.";
  categoryPolicy = false;
  defaultEnable = false;
  when = _: true;
  project.stdlib.markers.optIn = true;
}
