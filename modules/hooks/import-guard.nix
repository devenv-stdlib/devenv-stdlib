# Keeps the framework reachable only through its published surface. The hook
# runs modules/hooks/import-guard.py on *.nix files:
# - only stdlib/, flake.nix and the tests listed in import-guard-tests.txt
#   may name stdlib/ by path;
# - a file under tools/ or presets/ may name paths only inside its own tree.
{ pkgs, ... }:
{
  git-hooks.hooks.stdlib-import-guard = {
    enable = true;
    name = "stdlib-import-guard";
    description = "Reject imports of stdlib/ by path and leaf imports that leave their tree";
    # Relative paths: prek runs hooks from the repository root.
    entry = "${pkgs.python3}/bin/python3 modules/hooks/import-guard.py --allow modules/hooks/import-guard-tests.txt";
    files = "\\.nix$";
  };
}
