# hegeldev/hegel-skill - agent skills.
# Installed by the skills:install task; the source is pinned in
# the repository skill lock at the root.
let
  defaults = {
    source = "hegeldev/hegel-skill";
    defaultEnable = true;
  };
in
[
  (
    defaults
    // {
      name = "hegel";
      path = "skills/hegel";
    }
  )
  (
    defaults
    // {
      name = "hegel-review";
      path = "skills/hegel-review";
    }
  )
]
