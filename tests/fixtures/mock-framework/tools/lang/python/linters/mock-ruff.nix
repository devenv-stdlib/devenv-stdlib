# Local project tool: hooks when enabled via thin preset.
{
  name = "mock-ruff";
  category = "lang.python.linters";
  install.kind = "project";
  project.git-hooks.hooks = {
    mock-ruff.enable = true;
    mock-ruff-format.enable = true;
  };
}
