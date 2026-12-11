# debtmap policy: options and the generated .debtmap.toml (options.nix) plus
# the prek hook (hooks.nix). Either file imports options.nix, so both work
# standalone and this aggregate adds no second options owner.
{
  imports = [
    ./options.nix
    ./hooks.nix
  ];
}
