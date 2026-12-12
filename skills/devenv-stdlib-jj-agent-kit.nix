# devenv-stdlib/jj-agent-kit - agent skills.
# Installed by the skills:install task; the source is pinned in
# the repository skill lock at the root.
let
  defaults = {
    source = "devenv-stdlib/jj-agent-kit";
    defaultEnable = true;
  };
in
[
  (
    defaults
    // {
      name = "jj";
      path = "skills/jj";
    }
  )
]
