# Hegel for TypeScript: property-based tests with @hegeldev/hegel.
# Hegel is a library, not a CLI: the project pulls it with npm, so this
# leaf installs nothing. The preset is what enables it.
_: {
  name = "hegel-typescript";
  category = "lang.typescript";
  description = "Hegel property-based testing for TypeScript (@hegeldev/hegel)";
  install.kind = "project";
  requiresSkills = [ "hegel" ];
}
