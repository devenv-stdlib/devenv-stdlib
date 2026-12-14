# Hegel for Rust: property-based tests with the `hegeltest` crate.
# Hegel is a library, not a CLI: the project pulls it with cargo, so this
# leaf installs nothing. The preset is what enables it.
_: {
  name = "hegel-rust";
  category = "lang.rust";
  description = "Hegel property-based testing for Rust (hegeltest crate)";
  install.kind = "project";
  requiresSkills = [ "hegel" ];
}
