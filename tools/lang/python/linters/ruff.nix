# Local Ruff lint + format via treefmt.
{
  name = "ruff";
  category = "lang.python.linters";
  install.kind = "project";
  # Ruff formats and, with its default rule set, sorts imports (I), flags
  # outdated syntax (UP) and likely bugs (B). It does not check types.
  provides = [
    "python.format"
    "python.import-sort"
    "python.upgrade"
    "python.best-practices"
  ];
  project =
    { pkgs, ... }:
    {
      # install.kind = project has no implicit package; put ruff on PATH too.
      packages = [ pkgs.ruff ];
      # Ruff lint+format via treefmt-nix (ruff-check / ruff-format programs).
      treefmt.config.programs = {
        ruff-check.enable = true;
        ruff-format.enable = true;
      };
    };
}
