# Local git-hooks check-python leaf.
{
  name = "check-python";
  category = "lang.python";
  install.kind = "project";
  project.git-hooks.hooks.check-python.enable = true;
}
