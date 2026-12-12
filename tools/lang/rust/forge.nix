# Foundry's forge build/test frontend, selected beside cargo by
# supported.rust.compilers. nixpkgs attr `foundry` ships forge, cast, anvil
# and chisel; the `forge` attribute there is an unrelated package.
{
  name = "forge";
  category = "lang.rust";
  description = "Foundry forge build/test frontend for Solidity and EVM projects";
  install = {
    kind = "nix";
    attr = "foundry";
  };
  # forge writes these at the project root; anchored so a nested out/ or
  # cache/ directory stays tracked.
  gitignore = [
    "/out/"
    "/cache/"
  ];
}
