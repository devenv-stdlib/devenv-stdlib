# One Nix derivation per non-Nix catalog CLI. Names must match the catalog's
# nixAttr so stdlib/catalog.nix can resolve them.
{ pkgs, lib }:
{
  aletheore = import ./aletheore.nix { inherit pkgs; };
  debtmap = import ./debtmap.nix { inherit pkgs; };
  openspec = import ./openspec.nix { inherit pkgs lib; };
  skills = import ./skills.nix { inherit pkgs lib; };
  specify = import ./specify.nix { inherit pkgs; };
}
