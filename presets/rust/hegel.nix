# Opt-in Hegel: property-based tests for Rust with the hegeltest crate.
# when inherits rust category policy (languages.rust.enable or override).
{ tools, ... }:
{
  path = [
    "rust"
    "hegel"
  ];
  description = "Hegel property-based testing when Rust is available.";
  defaultEnable = false;
  tools = [ tools.rust.hegel-rust ];
}
