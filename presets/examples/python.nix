# Example composition only — not loaded by modules/devenv.nix defaultRoots.
# Opt-in: load presets/examples and set presets.examples.python.enable = true
# (or copy the declaration into a consumer preset root).
#
# Framework building-block presets are tool-sized (presets.python.lint.ruff,
# presets.python.type.pyright, …) and each one is gated by the python category
# policy. A consumer stack is a thin declaration that lists the tools it wants
# by attrpath ref; the loader enables each listed tool when the preset applies.
#
# To drop one framework building block instead, disable its preset in
# devenv.nix / devenv.local.nix:
#
#   presets.python.lint.ruff.enable = false;
{ tools, ... }:
{
  path = [
    "examples"
    "python"
  ];
  description = "Example user composition of Python tools (not a framework default).";
  defaultEnable = false;
  # Inherit the python category policy (languages.python.enable or override).
  categoryPolicy = "python";
  tools = [
    tools.python.lint.ruff
    tools.python.lint.pyright
    tools.python.check-python
    tools.python.debug-statements
    tools.python.sort-requirements-txt
  ];
}
