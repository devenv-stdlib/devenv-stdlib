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
}
