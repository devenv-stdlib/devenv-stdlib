# cargo-make is on by default when Rust is available: it is the Cargo task
# runner the project uses for ad-hoc build and test tasks. The tool leaf owns
# the nixpkgs package.
{ tools, ... }:
{
  path = [
    "rust"
    "cargo-make"
  ];
  description = "cargo-make task runner, on by default when Rust is available.";
  defaultEnable = true;
  tools = [ tools.rust.cargo-make ];
}
