# Rust flamegraphs. The package also ships a flamegraph binary.
{
  name = "cargo-flamegraph";
  category = "profilers.cpu";
  install = {
    kind = "nix";
    attr = "cargo-flamegraph";
  };
}
