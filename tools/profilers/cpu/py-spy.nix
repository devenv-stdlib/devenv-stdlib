# Python sampling profiler. No rebuild of the target program.
{
  name = "py-spy";
  category = "profilers.cpu";
  install = {
    kind = "nix";
    attr = "py-spy";
  };
}
