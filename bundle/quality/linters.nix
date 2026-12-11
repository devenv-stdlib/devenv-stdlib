# Private to this repository (#219). Enables every catalog linter this tree can
# run once defaults go off. The list comes from stdlib.linters.catalog, so a new
# catalog entry is dogfooded here without a second copy. Excluded on purpose:
# lychee (network flake rate; docs.link-check is waived in devenv.nix) and the
# prose linters (the docs preset opts them in for documentation projects).
{ lib, stdlib, ... }:
{
  description = "Catalog formatters and residual prek hooks for this repository.";
  categoryPolicy = false;
  when = _: true;
  project.linters =
    lib.genAttrs
      (lib.subtractLists [ "lychee" "vale" "harper" ] (builtins.attrNames stdlib.linters.catalog))
      (_: {
        enable = true;
      });
}
