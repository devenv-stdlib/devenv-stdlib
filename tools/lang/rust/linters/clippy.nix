# Local clippy git-hook leaf.
{
  name = "clippy";
  category = "lang.rust.linters";
  install.kind = "project";
  provides = [ "rust.lint" ];
  project.git-hooks.hooks.clippy.enable = true;
}
