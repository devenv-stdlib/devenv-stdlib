# Hegel for C++: property-based tests linked through CMake FetchContent.
# Hegel is a library, not a CLI: the project pulls it with CMake, so this
# leaf installs nothing. The preset is what enables it.
_: {
  name = "hegel-cplusplus";
  category = "lang.cplusplus";
  description = "Hegel property-based testing for C++ (CMake FetchContent)";
  install.kind = "project";
  requiresSkills = [ "hegel" ];
}
