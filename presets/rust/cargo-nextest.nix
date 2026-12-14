# cargo-nextest is on by default when Rust is available: the project's test
# plans run through it (D-60). The tool leaf owns the nixpkgs package.
{ tools, ... }:
{
  path = [
    "rust"
    "cargo-nextest"
  ];
  description = "cargo-nextest test runner, on by default when Rust is available.";
  defaultEnable = true;
  tools = [ tools.rust.cargo-nextest ];
}
