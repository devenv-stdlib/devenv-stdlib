# Optional product management plugins are disabled until a consumer selects one.
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  catalog = import ../../../stdlib/private/skills-catalog.nix {
    inherit lib;
    inherit (stdlib) skills;
  };
  host = import ../../lib/devenv-host.nix { inherit lib stdlib; };
  eval =
    skills: extra:
    (lib.evalModules {
      modules = [
        { _module.args.pkgs = throw "skills plugins test must not force pkgs"; }
        host
        extra
        (stdlib.devenv.load { inherit skills; })
      ];
    }).config;
  base = eval [ ] { };
  shipping = eval [ ] {
    stdlib.skills.plugins.pm-ai-shipping.enable = true;
    skills.ship-check.enable = false;
  };
  repo = eval [ ../../../skills ] { stdlib.skills.recommended.enable = true; };
  pluginNames = lib.attrNames catalog.plugins;
  enabledIn =
    cfg:
    lib.sort (a: b: a < b) (
      map (d: d.spec.name) (lib.filter (d: cfg.skills.${d.spec.name}.enable) catalog.shipped)
    );
  shippedLock = stdlib.skills.readLock catalog.lockFile;
  repoLock = stdlib.skills.readLock ../../../skills.lock.json;
in
{
  testSkillPluginsDisabledByDefault = {
    expr = {
      plugins = lib.filter (p: base.stdlib.skills.plugins.${p}.enable) pluginNames;
      enabled = enabledIn base;
    };
    expected = {
      plugins = [ ];
      enabled = [ ];
    };
  };

  testSkillPluginEnablesItsSkills = {
    expr = enabledIn shipping;
    expected = lib.sort (a: b: a < b) (
      lib.remove "ship-check" (map (s: s.name) catalog.plugins.pm-ai-shipping.skills)
    );
  };

  testSkillPluginPreservesBothCodeReviews = {
    expr = {
      shipping = shipping.skills.pm-code-review.enable;
      recommended = shipping.skills.code-review.enable;
      repository = repo.skills.code-review.enable;
      repositoryPlugin = repo.skills.pm-code-review.enable;
      source = shippedLock.skills.pm-code-review.source;
    };
    expected = {
      shipping = true;
      recommended = false;
      repository = true;
      repositoryPlugin = false;
      source = "phuryn/product-engineering";
    };
  };

  testSkillPluginsPreserveExistingRepositorySkills = {
    expr =
      let
        existing = map (s: s.name) (import ../../../skills/phuryn-pm-skills.nix);
      in
      {
        disabled = lib.filter (name: !repo.skills.${name}.enable) existing;
        mismatched = lib.filter (name: repoLock.skills.${name} != shippedLock.skills.${name}) existing;
      };
    expected = {
      disabled = [ ];
      mismatched = [ ];
    };
  };
}
