# Recommended skills shipped by the published loader, combined with consumer
# declarations.
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  skillsLib = stdlib.skills;
  catalog = import ../../../stdlib/private/skills-catalog.nix {
    inherit lib;
    skills = skillsLib;
  };
  host = import ../../lib/devenv-host.nix { inherit lib stdlib; };
  fixture = ../../fixtures/skill-shapes/recommended-override;

  eval =
    args: extra:
    (lib.evalModules {
      modules = [
        { _module.args.pkgs = throw "recommended skills test must not force pkgs"; }
        host
        extra
        (stdlib.devenv.load args)
      ];
    }).config;

  base = eval { } { };
  recommended = eval { } { stdlib.skills.recommended.enable = true; };
  custom = eval { skills = [ fixture ]; } { stdlib.skills.recommended.enable = true; };
  names = map (d: d.spec.name) (lib.filter (d: d.framework == "recommended") catalog.shipped);
  enabled = cfg: lib.filter (name: cfg.skills.${name}.enable) names;
  repoSkills = lib.filter (d: (d.framework or "recommended") == "recommended") (
    catalog.merge (skillsLib.specs (stdlib.discover [ ../../../skills ]))
  );
  shippedLock = skillsLib.readLock catalog.lockFile;
  repoLock = skillsLib.readLock ../../../skills.lock.json;
in
{
  testRecommendedSkillsAreOptIn = {
    expr = {
      shipped = names != [ ];
      enabled = enabled base;
      installTask = base.tasks ? "skills:install";
    };
    expected = {
      shipped = true;
      enabled = [ ];
      installTask = false;
    };
  };

  testRecommendedSkillsEnableTogether = {
    expr = {
      enabled = enabled recommended;
      installTask = recommended.tasks ? "skills:install";
      updateTask = recommended.tasks ? "skills:update";
    };
    expected = {
      enabled = names;
      installTask = true;
      updateTask = true;
    };
  };

  testRecommendedSkillIndividualOverrides = {
    expr =
      let
        one = eval { } { skills.tdd.enable = true; };
        except = eval { } {
          stdlib.skills.recommended.enable = true;
          skills.tdd.enable = false;
        };
      in
      {
        one = enabled one;
        except = enabled except;
      };
    expected = {
      one = [ "tdd" ];
      except = lib.remove "tdd" names;
    };
  };

  testConsumerSkillsCombineWithRecommended = {
    expr = {
      customEnabled = custom.skills.acme-custom.enable;
      overrideEnabled = custom.skills.code-review.enable;
      tddEnabled = custom.skills.tdd.enable;
      overrideSource =
        (lib.findFirst (d: d.spec.name == "code-review") null (
          catalog.merge (skillsLib.specs (stdlib.discover [ fixture ]))
        )).spec.source;
      installsCustom = lib.hasInfix "install_skill acme-custom" custom.tasks."skills:install".exec;
    };
    expected = {
      customEnabled = true;
      overrideEnabled = false;
      tddEnabled = true;
      overrideSource = "acme/skills";
      installsCustom = true;
    };
  };

  testRecommendedSkillsLock = {
    expr = skillsLib.checkLock {
      lock = shippedLock;
      discovered = catalog.shipped;
    };
    expected = [ ];
  };

  testRepositoryUsesRecommendedSkills = {
    expr = {
      lock = skillsLib.checkLock {
        lock = repoLock;
        discovered = repoSkills;
      };
      sameEntries = lib.all (
        name:
        repoLock.skills.${name} == shippedLock.skills.${name}
        &&
          repoLock.sources.${shippedLock.skills.${name}.source}
          == shippedLock.sources.${shippedLock.skills.${name}.source}
      ) names;
      duplicated = lib.filter (d: builtins.elem d.spec.name names) (
        skillsLib.specs (stdlib.discover [ ../../../skills ])
      );
    };
    expected = {
      lock = [ ];
      sameEntries = true;
      duplicated = [ ];
    };
  };
}
