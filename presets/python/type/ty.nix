{ stdlib, tools, ... }:
let
  # Named pythonPolicy so `tools.python…` is not shadowed by a `python` binding.
  pythonPolicy = stdlib.categories.policy.policies.python;
in
{
  path = [
    "python"
    "type"
    "ty"
  ];
  description = "Astral ty type-checker hook when Python is available and pythonTypeChecker = ty.";
  when = cfg: (pythonPolicy.available cfg) && ((cfg.pythonTypeChecker or "pyright") == "ty");
  tools = [ tools.python.lint.ty ];
}
