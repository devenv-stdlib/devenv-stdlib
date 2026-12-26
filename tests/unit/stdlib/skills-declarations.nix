# The repository's skill declarations load as one catalog: every spec has a
# source, a path and a namespace, and leaf names stay unique. Runs without a
# lock so the declarations are covered from the level they land on.
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  catalog = import ../../../stdlib/private/skills-catalog.nix {
    inherit lib;
    inherit (stdlib) skills;
  };
  discovered = lib.filter (d: (d.framework or "recommended") == "recommended") (
    catalog.merge (stdlib.skills.specs (stdlib.discover [ ../../../skills ]))
  );
  specs = map (entry: entry.spec) discovered;
  names = map (spec: spec.name) specs;
  readme = builtins.readFile ../../../.agents/skills/README.md;
  # Declarations whose name differs from the upstream directory leaf, with
  # the leaf they install from. Keep in sync with .agents/skills/README.md.
  upstreamLeaf = {
    template-skill = "template";
  };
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

  # Every declared source is attributed beside the tree.
  testRepoSkillSourcesAttributed = {
    expr = lib.filter (source: !(lib.hasInfix "github.com/${source})" readme)) (
      lib.unique (map (spec: spec.source) specs)
    );
    expected = [ ];
  };

  # A declaration's path leaf is its name, or a documented upstream rename.
  testRepoSkillPathLeaves = {
    expr = map (spec: "${spec.name}: ${baseNameOf spec.path}") (
      lib.filter (spec: (upstreamLeaf.${spec.name} or spec.name) != baseNameOf spec.path) specs
    );
    expected = [ ];
  };
}
