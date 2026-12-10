{
  name = "mock-ext";
  category = "ide";
  install = {
    kind = "vscode-extension";
    publisher = "mock";
    extension = "mock-ext";
    registry = "open-vsx";
  };
  upgrade = "catalog";
  defaultEnable = true;
}
