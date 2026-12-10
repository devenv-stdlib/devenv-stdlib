# Terminal tool (exactly-one category peer of mock-alt). On by default for
# the category and enable tests, so it installs nothing.
{
  name = "mock-term";
  category = "terminal";
  install = {
    kind = "nix";
    attr = "hello";
  };
  defaultEnable = true;
  project = { };
}
