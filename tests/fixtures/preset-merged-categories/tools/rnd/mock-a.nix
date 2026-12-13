# A tool under a category that only a load.categories overlay defines.
{
  name = "mock-a";
  category = "rnd";
  install = {
    kind = "nix";
    attr = "hello";
  };
}
