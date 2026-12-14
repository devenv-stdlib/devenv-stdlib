# Opt-in cargo-insta: review and update insta snapshot tests.
{ tools, ... }:
{
  path = [
    "rust"
    "cargo-insta"
  ];
  description = "cargo-insta snapshot review when Rust is available.";
  defaultEnable = false;
  tools = [ tools.rust.cargo-insta ];
}
