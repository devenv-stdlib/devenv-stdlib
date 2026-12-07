# The 1.x shape: a devenv module. The loader rejects it by its arguments.
{
  pkgs,
  lib,
  config,
  ...
}:
{
  name = if false then pkgs lib config else "shape-module";
  category = "cache";
  install.kind = "project";
}
