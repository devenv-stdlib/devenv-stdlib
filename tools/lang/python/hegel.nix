# Hegel for Python: property-based tests with the `hegeltest` package.
# Hegel is a library, not a CLI: the project pulls it with pip, so this
# leaf installs nothing. The preset is what enables it.
_: {
  name = "hegel-python";
  category = "lang.python";
  description = "Hegel property-based testing for Python (hegeltest package)";
  install.kind = "project";
  requiresSkills = [ "hegel" ];
}
