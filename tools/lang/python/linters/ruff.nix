# Local Ruff lint + format via treefmt.
{
  name = "ruff";
  category = "lang.python.linters";
  install.kind = "project";
  project = {
    # Ruff lint+format via treefmt-nix (ruff-check / ruff-format programs).
    treefmt.config.programs = {
      ruff-check.enable = true;
      ruff-format.enable = true;
    };
  };
}
