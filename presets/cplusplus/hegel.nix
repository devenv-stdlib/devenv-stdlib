# Opt-in Hegel: property-based tests for C++ through CMake FetchContent.
# when inherits cplusplus category policy (languages.cplusplus.enable or override).
{ tools, ... }:
{
  path = [
    "cplusplus"
    "hegel"
  ];
  description = "Hegel property-based testing when C++ is available.";
  defaultEnable = false;
  tools = [ tools.cplusplus.hegel-cplusplus ];
}
