# Hegel for Go: property-based tests with hegel.dev/go/hegel.
# Hegel is a library, not a CLI: the project pulls it with go get, so this
# leaf installs nothing. The preset is what enables it.
_: {
  name = "hegel-go";
  category = "lang.go";
  description = "Hegel property-based testing for Go (hegel.dev/go/hegel)";
  install.kind = "project";
  requiresSkills = [ "hegel" ];
}
