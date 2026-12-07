# Shared fixtures for topic files. Not a nix-unit suite itself.
{ lib }:
let
  stdlib = import ../../stdlib { inherit lib; };
in
{
  inherit lib stdlib;
  inherit (stdlib) ci project debtmap;
  versions = stdlib.versions { };

  policy =
    {
      min,
      max ? null,
      versions ? [ ],
      unsupported ? [ ],
    }:
    {
      inherit
        min
        max
        versions
        unsupported
        ;
    };

  contains = needle: haystack: lib.hasInfix needle haystack;
}
