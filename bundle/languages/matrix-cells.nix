# Private to this repository (#219). CI cells turn Python or JavaScript on
# with --option; those cells owe that language's obligations. Includes are
# gated by category policy when the language is off locally.
{ presets, ... }:
{
  description = "Python and JavaScript providers for language-matrix CI cells.";
  categoryPolicy = false;
  when = _: true;
  includes = [
    presets.python.supported
    presets.python.debtmap
    presets.python.lint.ruff
    presets.python.type.pyright
    presets.python.hooks.check-python
    presets.python.hooks.debug-statements
    presets.python.hooks.sort-requirements-txt
    presets.javascript.supported
    presets.javascript.debtmap
    presets.javascript.lint.prettier
    presets.javascript.lint.biome
  ];
}
