# SKL-01–SKL-10: required skills and skill packs.
# Reuses the feature suites so each scenario has one definition.
harness@{ lib, stdlib, ... }:
let
  e2e = import ../lib/e2e.nix { inherit lib; };
in
e2e.select harness [
  {
    file = ./stdlib/skills-mandate.nix;
    cases = {
      testSkl01EmptyDefault = "testSkillMandateDefaultsEmpty";
      testSkl02SkillPresent = "testSkillMandateMissingSkillsPresent";
      testSkl03SkillMissing = "testSkillMandateMissingSkillFails";
      testSkl04PackPresent = "testSkillMandateMissingPacksPresent";
      testSkl05PackMissing = "testSkillMandateMissingPackFails";
      testSkl06PackPathEscape = "testSkillMandateMissingPacksEscape";
      testSkl07PackPathMissing = "testSkillMandateMissingPacksEscapeMissing";
      testSkl08IndependentOfSkillsLock = "testSkillMandatePackIsNotSkillsLock";
      testSkl09MultipleRequires = "testSkillMandateMissingSkillsNamesMissing";
      testSkl10OrthogonalToCategories = "testSkillMandateNoCategoryNoise";
    };
  }
]
