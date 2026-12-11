# devenv-stdlib/devenv-skills - agent skills.
# Installed by the skills:install task; the source is pinned in
# skills.lock.json at the repository root.
let
  defaults = {
    source = "devenv-stdlib/devenv-skills";
    defaultEnable = true;
  };
in
[
  (
    defaults
    // {
      name = "devenv-authoring";
      path = "skills/devenv-authoring";
    }
  )
  (
    defaults
    // {
      name = "devenv-ci";
      path = "skills/devenv-ci";
    }
  )
  (
    defaults
    // {
      name = "devenv-hooks";
      path = "skills/devenv-hooks";
    }
  )
  (
    defaults
    // {
      name = "devenv-interview";
      path = "skills/devenv-interview";
    }
  )
  (
    defaults
    // {
      name = "devenv-languages";
      path = "skills/devenv-languages";
    }
  )
  (
    defaults
    // {
      name = "devenv-maintainer";
      path = "skills/devenv-maintainer";
    }
  )
  (
    defaults
    // {
      name = "devenv-migrate";
      path = "skills/devenv-migrate";
    }
  )
  (
    defaults
    // {
      name = "devenv-non-nix-catalog";
      path = "skills/devenv-non-nix-catalog";
    }
  )
  (
    defaults
    // {
      name = "devenv-policy-waivers";
      path = "skills/devenv-policy-waivers";
    }
  )
  (
    defaults
    // {
      name = "devenv-setup";
      path = "skills/devenv-setup";
    }
  )
  (
    defaults
    // {
      name = "devenv-troubleshooting";
      path = "skills/devenv-troubleshooting";
    }
  )
]
