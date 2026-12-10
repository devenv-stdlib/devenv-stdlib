# On by default for the category and enable tests, so it installs nothing.
{
  name = "mock-bash";
  category = "shell";
  install = {
    kind = "nix";
    attr = "bash";
  };
  defaultEnable = true;
  project = { };
}
