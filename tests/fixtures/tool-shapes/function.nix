# A tool file may be a function of `lib` and `stdlib`.
{ lib, stdlib, ... }:
{
  name = "shape-function";
  category = "cache";
  description = "sees ${
    lib.concatStringsSep " and " [
      "lib"
      "stdlib ${stdlib.apiVersion}"
    ]
  }";
  install.kind = "project";
  project =
    { stdlib, ... }:
    {
      enterShell = "echo ${stdlib.version}";
    };
}
