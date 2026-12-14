# apfmt preset: the alternative Rust formatter. It selects tools.rust.lint.formatter.apfmt,
# which shares lang.rust.linters.formatter with rustfmt, so selecting both
# presets fails (stdlib/preset.nix registryFailures).
{ tools, ... }:
{
  path = [
    "rust"
    "lint"
    "apfmt"
  ];
  description = "apfmt, an alternative Rust formatter to rustfmt (mutually exclusive with presets.rust.lint.rustfmt).";
  tools = [ tools.rust.lint.formatter.apfmt ];
}
