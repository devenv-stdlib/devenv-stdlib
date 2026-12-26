# Agent skills shipped by stdlib.devenv.load. A consumer declaration with the
# same leaf name replaces the shipped skill.
{ lib, skills }:
let
  lockFile = ../skills/lock.json;

  read = file: group: map (d: d // { framework = group; }) (skills.specs [ file ]);

  shipped = read ../skills/recommended.nix "recommended";

  merge =
    consumer:
    let
      names = map (d: d.spec.name) consumer;
    in
    consumer ++ lib.filter (d: !(builtins.elem d.spec.name names)) shipped;
in
{
  inherit
    lockFile
    shipped
    merge
    ;
}
