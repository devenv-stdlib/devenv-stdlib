# The repository's skill declarations load as one catalog: every spec has a
# source, a path and a namespace, and leaf names stay unique. Runs without a
# lock so the declarations are covered from the level they land on.
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  discovered = stdlib.skills.specs (stdlib.discover [ ../../../skills ]);
  specs = map (entry: entry.spec) discovered;
  names = map (spec: spec.name) specs;
in
{
  testRepoSkillsLoad = {
    expr = specs != [ ];
    expected = true;
  };

  # Agents key a skill by its leaf directory name, so duplicates are rejected.
  testRepoSkillNamesUnique = {
    expr = lib.length names == lib.length (lib.unique names);
    expected = true;
  };

  testRepoSkillsAreFullyDescribed = {
    expr = lib.all (spec: spec.source != "" && spec.path != "" && spec.namespace != "") specs;
    expected = true;
  };
}
