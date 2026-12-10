# Sampling profiler for Rust and other native binaries.
{
  name = "samply";
  category = "profilers.cpu";
  install = {
    kind = "nix";
    attr = "samply";
  };
}
