# Local pyright git-hook leaf.
{
  name = "pyright";
  category = "lang.python.linters";
  install.kind = "project";
  provides = [ "python.types" ];
  project.git-hooks.hooks.pyright.enable = true;
}
