# Local Astral ty type-checker git-hook leaf.
{
  name = "ty";
  category = "lang.python.linters";
  install.kind = "project";
  provides = [ "python.types" ];
  project =
    { pkgs, ... }:
    {
      git-hooks.hooks.ty = {
        enable = true;
        name = "ty";
        description = "Astral ty type checker (beta)";
        package = pkgs.ty;
        entry = "${pkgs.ty}/bin/ty check";
        files = "\\.py$";
      };
    };
}
