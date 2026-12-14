# Opt-in cargo-expand: print macro-expanded Rust source.
{ tools, ... }:
{
  path = [
    "rust"
    "cargo-expand"
  ];
  description = "cargo-expand for macro-expanded source when Rust is available.";
  defaultEnable = false;
  tools = [ tools.rust.cargo-expand ];
}
