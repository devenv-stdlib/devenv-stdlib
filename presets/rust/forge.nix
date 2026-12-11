# forge is an extra Rust build frontend beside cargo (languages.rust.enable).
# Select it with supported.rust.compilers = [ "cargo" "forge" ] (or [ "forge" ]).
{ lib, tools, ... }:
{
  path = [
    "rust"
    "forge"
  ];
  description = "Foundry forge when supported.rust.compilers includes forge.";
  when = cfg: lib.elem "forge" ((cfg.supported.rust or { }).compilers or [ ]);
  tools = [ tools.rust.forge ];
}
