# Local git-hooks leaf: reject Python debug leftovers.
{
  name = "debug-statements";
  category = "lang.python";
  install.kind = "project";
  project.git-hooks.hooks.python-debug-statements.enable = true;
}
