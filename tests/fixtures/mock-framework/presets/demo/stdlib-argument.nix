# Reads the published attrset from each place the loader hands it to: the
# file's own arguments, the project payload and the preset module.
{ stdlib, ... }:
let
  fileSaw = stdlib.version;
in
{
  path = [
    "demo"
    "stdlib-argument"
  ];
  description = "Mock preset that names the stdlib argument.";
  categoryPolicy = false;
  defaultEnable = true;
  when = _: true;
  module =
    { stdlib, ... }:
    {
      stdlib.markers.stdlibArgModule = stdlib ? devenv;
    };
  project =
    { stdlib, ... }:
    {
      stdlib.markers.stdlibArgFile = fileSaw;
      stdlib.markers.stdlibArgPayload = stdlib.apiVersion;
    };
}
