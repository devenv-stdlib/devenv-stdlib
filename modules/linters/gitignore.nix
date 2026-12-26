# Adds cache files written by enabled linters to the managed .gitignore section.
{
  lib,
  config,
  options,
  ...
}:
{
  config = lib.mkIf ((options.stdlib or { }) ? gitignore) (
    lib.mkIf config.linters.lychee.enable {
      stdlib.gitignore.enable = lib.mkDefault true;
      stdlib.gitignore.declarations = [
        {
          name = "linters.lychee";
          entries = [ ".lycheecache" ];
        }
      ];
    }
  );
}
