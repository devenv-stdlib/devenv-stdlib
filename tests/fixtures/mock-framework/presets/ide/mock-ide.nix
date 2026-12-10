{ tools, ... }:
{
  path = [
    "ide"
    "mock-ide"
  ];
  description = "Mock one-tool IDE preset.";
  defaultEnable = true;
  tools = [ tools.ide.mock-ide ];
}
