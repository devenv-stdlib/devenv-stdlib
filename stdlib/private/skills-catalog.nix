# Agent skills shipped by stdlib.devenv.load. A consumer declaration with the
# same leaf name replaces the shipped skill.
{ lib, skills }:
let
  lockFile = ../skills/lock.json;
  plugins = import ../skills/pm-plugins.nix;

  tag = group: file: decl: {
    inherit file;
    framework = group;
    spec = skills.fromDeclaration file decl;
  };

  recommendedFile = ../skills/recommended.nix;
  pluginsFile = ../skills/pm-plugins.nix;
  shipped =
    map (tag "recommended" recommendedFile) (import recommendedFile)
    ++ lib.concatLists (
      lib.mapAttrsToList (plugin: data: map (tag plugin pluginsFile) data.skills) plugins
    );
  shippedNames = map (d: d.spec.name) shipped;
  duplicates = lib.unique (lib.filter (name: lib.count (x: x == name) shippedNames > 1) shippedNames);

  merge =
    consumer:
    let
      names = map (d: d.spec.name) consumer;
    in
    if duplicates != [ ] then
      throw "mkSkill: duplicate skill name(s): ${toString duplicates}"
    else
      consumer ++ lib.filter (d: !(builtins.elem d.spec.name names)) shipped;
in
{
  inherit
    lockFile
    plugins
    shipped
    merge
    ;
}
