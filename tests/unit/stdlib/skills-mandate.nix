# stdlib.skills.require / requirePacks (#297): fail-closed presence mandate.
# The checks read the filesystem, so this suite evaluates impurely against
# tests/fixtures/skill-mandate.
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  inherit (stdlib) skills;
  messages = stdlib."assert".messages;
  fixture = ../../fixtures/skill-mandate;
  root = fixture + "/agents/skills";
  host = import ../../lib/devenv-host.nix { inherit lib stdlib; };

  eval =
    extra:
    (lib.evalModules {
      modules = [
        { _module.args.pkgs = throw "skills mandate must not force pkgs"; }
        host
        {
          options.devenv.root = lib.mkOption {
            type = lib.types.path;
            default = fixture;
          };
          config.stdlib.skills.root = lib.mkDefault "agents/skills";
        }
        extra
        (stdlib.devenv.load { })
      ];
    }).config;

  failed = cfg: map (row: row.message) (lib.filter (row: !row.assertion) cfg.assertions);

  # Only the rows this mandate owns: the loader's policy module also asserts
  # in a bare host, and categories are orthogonal (SKL-10).
  mandateRows = cfg: lib.filter (message: lib.hasPrefix "stdlib.skills:" message) (failed cfg);
in
{
  # --- Pure helpers ---------------------------------------------------------

  testSkillMandateNamespacesSorted = {
    expr = skills.namespacesOf root;
    expected = [
      "acme"
      "other"
      "packs"
    ];
  };

  # A missing root is reported as no namespaces, not thrown (pure eval).
  testSkillMandateNamespacesMissingRoot = {
    expr = skills.namespacesOf (fixture + "/does-not-exist");
    expected = [ ];
  };

  testSkillMandateEscapeDetection = {
    expr = {
      absolute = skills.isEscaped "/abs/pack";
      parent = skills.isEscaped "../packs/pack";
      nested = skills.isEscaped "a/../b";
      plain = skills.isEscaped "packs/egm";
      dottedName = skills.isEscaped "pack..name";
    };
    expected = {
      absolute = true;
      parent = true;
      nested = true;
      plain = false;
      dottedName = false;
    };
  };

  testSkillMandatePackPath = {
    expr = {
      relative = toString (skills.packPath root "packs/present-pack");
      escaped = toString (skills.packPath root "../../escape/present-pack");
      absolute = toString (skills.packPath root "/nix/store");
    };
    expected = {
      relative = toString (root + "/packs/present-pack");
      escaped = toString (root + "/../../escape/present-pack");
      absolute = "/nix/store";
    };
  };

  # --- Presence checks ------------------------------------------------------

  testSkillMandateMissingSkillsEmpty = {
    expr = skills.missingSkills {
      inherit root;
      require = [ ];
    };
    expected = [ ];
  };

  testSkillMandateMissingSkillsPresent = {
    expr = skills.missingSkills {
      inherit root;
      require = [
        "writing-plans"
        "tdd"
      ];
    };
    expected = [ ];
  };

  # Several requires with one missing names exactly the missing one.
  testSkillMandateMissingSkillsNamesMissing = {
    expr = skills.missingSkills {
      inherit root;
      require = [
        "writing-plans"
        "not-installed"
      ];
    };
    expected = [ { skill = "not-installed"; } ];
  };

  testSkillMandateMissingPacksEmpty = {
    expr = skills.missingPacks {
      inherit root;
      requirePacks = [ ];
    };
    expected = [ ];
  };

  testSkillMandateMissingPacksPresent = {
    expr = skills.missingPacks {
      inherit root;
      requirePacks = [ "packs/present-pack" ];
    };
    expected = [ ];
  };

  testSkillMandateMissingPacksEscape = {
    expr = skills.missingPacks {
      inherit root;
      requirePacks = [ "../../escape/present-pack" ];
    };
    expected = [ ];
  };

  testSkillMandateMissingPacksEscapeMissing = {
    expr = skills.missingPacks {
      inherit root;
      requirePacks = [ "../../escape/absent-pack" ];
    };
    expected = [ { pack = "../../escape/absent-pack"; } ];
  };

  testSkillMandateMissingPacksAbsoluteMissing = {
    expr = skills.missingPacks {
      inherit root;
      requirePacks = [ "/nix/store/devenv-stdlib-297-absent" ];
    };
    expected = [ { pack = "/nix/store/devenv-stdlib-297-absent"; } ];
  };

  # --- Loader surface -------------------------------------------------------

  # Empty require is idle, even with no skill tree under the root.
  testSkillMandateDefaultsEmpty = {
    expr =
      let
        cfg = eval { };
      in
      {
        inherit (cfg.stdlib.skills) require requirePacks;
        mandateRows = mandateRows cfg;
      };
    expected = {
      require = [ ];
      requirePacks = [ ];
      mandateRows = [ ];
    };
  };

  testSkillMandatePresentPasses = {
    expr = mandateRows (eval {
      stdlib.skills.require = [ "writing-plans" ];
      stdlib.skills.requirePacks = [
        "packs/present-pack"
        "../../escape/present-pack"
      ];
    });
    expected = [ ];
  };

  testSkillMandateMissingSkillFails = {
    expr = mandateRows (eval {
      stdlib.skills.require = [ "not-installed" ];
    });
    expected = [
      (messages."MSG-SKILL-MISSING".format {
        skill = "not-installed";
        root = toString root;
      })
    ];
  };

  testSkillMandateMissingPackFails = {
    expr = mandateRows (eval {
      stdlib.skills.requirePacks = [ "absent-pack" ];
    });
    expected = [
      (messages."MSG-SKILL-PACK-MISSING".format {
        pack = "absent-pack";
        root = toString root;
      })
    ];
  };

  # The mandate asserts presence only; lock integrity is inventory #9, so a
  # pack that exists passes even with no skills.lock.json beside it.
  testSkillMandatePackIsNotSkillsLock = {
    expr = {
      lockExists = builtins.pathExists (fixture + "/skills.lock.json");
      mandateRows = mandateRows (eval {
        stdlib.skills.requirePacks = [ "packs/present-pack" ];
      });
    };
    expected = {
      lockExists = false;
      mandateRows = [ ];
    };
  };

  # Skills missing while the category system is quiet: only MSG-SKILL-* rows
  # fire for the skills failure, with no category or obligation noise.
  testSkillMandateNoCategoryNoise = {
    expr = mandateRows (eval {
      stdlib.skills.require = [ "not-installed" ];
    });
    expected = [
      (messages."MSG-SKILL-MISSING".format {
        skill = "not-installed";
        root = toString root;
      })
    ];
  };

  testSkillMandateDefaultRoot = {
    expr = mandateRows (eval {
      stdlib.skills.root = ".agents/skills";
      stdlib.skills.require = [ "default-skill" ];
      stdlib.skills.requirePacks = [ "acme" ];
    });
    expected = [ ];
  };

  testSkillMandateAbsoluteRoot = {
    expr = mandateRows (eval {
      stdlib.skills.root = toString root;
      stdlib.skills.require = [ "writing-plans" ];
    });
    expected = [ ];
  };

  testSkillMandateIgnoresProjectRootSkills = {
    expr = mandateRows (eval {
      stdlib.skills.root = ".agents/skills";
      stdlib.skills.require = [ "writing-plans" ];
    });
    expected = [
      (messages."MSG-SKILL-MISSING".format {
        skill = "writing-plans";
        root = toString (fixture + "/.agents/skills");
      })
    ];
  };
}
