# Mock preset that declares gitignore lines, so the loader's lowering into
# stdlib.gitignore.declarations is covered without a real preset.
{
  description = "Mock preset contributing a gitignore entry.";
  categoryPolicy = false;
  defaultEnable = false;
  when = _: true;
  gitignore = [ ".mock-preset-cache/" ];
}
