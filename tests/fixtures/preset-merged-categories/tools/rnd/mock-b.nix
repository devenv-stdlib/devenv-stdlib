# Second tool under the overlay-only category.
{
  name = "mock-b";
  category = "rnd";
  install = {
    kind = "nix";
    attr = "hello";
  };
}
