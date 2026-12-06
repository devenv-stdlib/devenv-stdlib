# Local Ruff lint + format via treefmt.
args@{
  pkgs,
  lib,
  config,
  ...
}:
if false then
  { inherit pkgs config; }
else
  let
    tool = import ../../../../stdlib/tool.nix { inherit lib; };
    spec = {
      name = "ruff";
      category = "lang.python.linters";
      install = {
        kind = "project";
      };
      upgrade = "none";
      project = {
        # Ruff lint+format via treefmt-nix (ruff-check / ruff-format programs).
        treefmt.config.programs = {
          ruff-check.enable = true;
          ruff-format.enable = true;
        };
      };
    };
  in
  if args.__stdlibMeta or false then tool.meta spec else tool.applyLocal args spec
