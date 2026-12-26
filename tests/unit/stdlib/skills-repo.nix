# The repository's own skill catalog and lock agree. Separate from the
# generic skills topic so the stdlib commit does not depend on the migrated
# catalog.
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  skillsLib = import ../../../stdlib/skills.nix { inherit lib; };
  catalog = import ../../../stdlib/private/skills-catalog.nix {
    inherit lib;
    skills = skillsLib;
  };
  repoSkills = lib.filter (d: (d.framework or "recommended") == "recommended") (
    catalog.merge (skillsLib.specs (stdlib.discover [ ../../../skills ]))
  );
  repoLock = skillsLib.readLock ../../../skills.lock.json;
in
{
  testRepoSkillCatalogMatchesLock = {
    expr = skillsLib.checkLock {
      lock = repoLock;
      discovered = repoSkills;
    };
    expected = [ ];
  };
}
