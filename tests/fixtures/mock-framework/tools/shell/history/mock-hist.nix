# On by default for the category and enable tests, so it installs nothing.
{
  name = "mock-hist";
  category = "shell.history";
  install = {
    kind = "nix";
    attr = "hello";
  };
  defaultEnable = true;
  project = { };
}
