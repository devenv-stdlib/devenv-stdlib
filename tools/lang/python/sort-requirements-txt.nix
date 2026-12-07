# Local git-hooks leaf: sort requirements.txt.
{
  name = "sort-requirements-txt";
  category = "lang.python";
  install.kind = "project";
  project.git-hooks.hooks.sort-requirements-txt.enable = true;
}
