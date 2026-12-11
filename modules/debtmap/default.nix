# debtmap policy: options and the generated .debtmap.toml (options.nix) plus
# the prek hook (hooks.nix). hooks.nix imports options.nix, so either can be
# used standalone; this aggregate adds no second options owner.
{
  imports = [
    ./options.nix
    ./hooks.nix
  ];
}
