# devenv-stdlib/jj-agent-kit - agent skills.
# Installed by the skills:install task; the source is pinned in
# skills.lock.json at the repository root.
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
