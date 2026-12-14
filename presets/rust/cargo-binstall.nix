# Opt-in cargo-binstall: install Cargo binaries from prebuilt artifacts.
{ tools, ... }:
{
  path = [
    "rust"
    "cargo-binstall"
  ];
  description = "cargo-binstall for prebuilt Cargo binaries when Rust is available.";
  defaultEnable = false;
  tools = [ tools.rust.cargo-binstall ];
}
