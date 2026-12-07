# On by default for the category and enable tests, so it installs nothing.
{
  name = "mock-ide";
  category = "ide";
  install = {
    kind = "binary";
    package = pkgs: pkgs.mock-ide;
  };
  defaultEnable = true;
  project = { };
}
