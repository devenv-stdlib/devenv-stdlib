# devenv-stdlib/vcs-agent-kit - agent skills.
# Installed by the skills:install task; the source is pinned in
# skills.lock.json at the repository root.
let
  defaults = {
    source = "devenv-stdlib/vcs-agent-kit";
    defaultEnable = true;
  };
in
[
  (
    defaults
    // {
      name = "entire";
      path = "skills/entire";
    }
  )
  (
    defaults
    // {
      name = "inspect";
      path = "skills/inspect";
    }
  )
  (
    defaults
    // {
      name = "lane";
      path = "skills/lane";
    }
  )
  (
    defaults
    // {
      name = "sem";
      path = "skills/sem";
    }
  )
  (
    defaults
    // {
      name = "weave";
      path = "skills/weave";
    }
  )
]
