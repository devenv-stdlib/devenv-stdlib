# GNU Valgrind (memcheck and related tools). nixpkgs attr: valgrind.
{
  name = "valgrind";
  category = "profilers.memory";
  install = {
    kind = "nix";
    attr = "valgrind";
  };
}
