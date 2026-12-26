# stdlib.skills.require / requirePacks options and their fail-closed
# assertions (#297). The presence checks are stdlib.skills.missingSkills /
# missingPacks; this module only reads the config, the project root and the
# locked MSG-SKILL-* templates.
#
# These checks read the filesystem at evaluation time (see
# stdlib/skills.nix): under pure evaluation the root cannot be read and a
# non-empty require fails closed rather than passing silently.
{
  lib,
  skills,
  messages,
}:
{ config, options, ... }:
let
  cfg = config.stdlib.skills;
  # stdlib.skills.root is resolved against the project root (devenv.root); the
  # fallback keeps fixtures and direct module evaluation working (same pattern
  # as presets/docs/lint.nix).
  projectRoot = (config.devenv or { }).root or ./.;
  skillsDir = cfg.root or ".agents/skills";
  root =
    if lib.hasPrefix "/" skillsDir then
      /. + skillsDir
    else if builtins.isPath projectRoot then
      projectRoot + "/${skillsDir}"
    else
      /. + "${toString projectRoot}/${skillsDir}";
  rootText = toString root;

  skillRows =
    map
      (problem: {
        assertion = false;
        inherit (problem) skill;
        message = messages."MSG-SKILL-MISSING".format {
          inherit (problem) skill;
          root = rootText;
        };
      })
      (
        skills.missingSkills {
          inherit root;
          inherit (cfg) require;
        }
      );

  packRows =
    map
      (problem: {
        assertion = false;
        inherit (problem) pack;
        message = messages."MSG-SKILL-PACK-MISSING".format {
          inherit (problem) pack;
          root = rootText;
        };
      })
      (
        skills.missingPacks {
          inherit root;
          inherit (cfg) requirePacks;
        }
      );
in
{
  options.stdlib.skills = {
    require = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Skill leaf names that must be installed under the skills root
        (<root>/<namespace>/<name>). A missing one fails with
        MSG-SKILL-MISSING. Presence only: the lock stays inventory #9.
      '';
    };
    requirePacks = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Skill pack directories that must exist: relative to the skills root,
        or an escape path (absolute or with ..). Presence only. A missing one
        fails with MSG-SKILL-PACK-MISSING.
      '';
    };
  };
  # A host without an `assertions` option (warnings-only fixtures) cannot
  # fail closed; the mandate is a no-op there.
  config = lib.optionalAttrs (options ? assertions) {
    assertions = skillRows ++ packRows;
  };
}
