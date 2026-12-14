# Hegel for Java: property-based tests with dev.hegel:hegel.
# Hegel is a library, not a CLI: the project pulls it with Maven or Gradle,
# so this leaf installs nothing. The preset is what enables it.
_: {
  name = "hegel-java";
  category = "lang.java";
  description = "Hegel property-based testing for Java (dev.hegel:hegel)";
  install.kind = "project";
  requiresSkills = [ "hegel" ];
}
