# github/spec-kit - agent skills.
# Installed by the skills:install task; the source is pinned in
# skills.lock.json at the repository root.
let
  defaults = {
    source = "github/spec-kit";
    defaultEnable = true;
  };
in
[
  (
    defaults
    // {
      name = "add-community-extension";
      path = ".github/skills/add-community-extension";
    }
  )
  (
    defaults
    // {
      name = "spec-kit-code-review";
      path = ".github/skills/code-review";
    }
  )
  (
    defaults
    // {
      name = "speckit-analyze";
      path = "generated/cursor-agent/speckit-analyze";
    }
  )
  (
    defaults
    // {
      name = "speckit-checklist";
      path = "generated/cursor-agent/speckit-checklist";
    }
  )
  (
    defaults
    // {
      name = "speckit-clarify";
      path = "generated/cursor-agent/speckit-clarify";
    }
  )
  (
    defaults
    // {
      name = "speckit-constitution";
      path = "generated/cursor-agent/speckit-constitution";
    }
  )
  (
    defaults
    // {
      name = "speckit-converge";
      path = "generated/cursor-agent/speckit-converge";
    }
  )
  (
    defaults
    // {
      name = "speckit-implement";
      path = "generated/cursor-agent/speckit-implement";
    }
  )
  (
    defaults
    // {
      name = "speckit-plan";
      path = "generated/cursor-agent/speckit-plan";
    }
  )
  (
    defaults
    // {
      name = "speckit-specify";
      path = "generated/cursor-agent/speckit-specify";
    }
  )
  (
    defaults
    // {
      name = "speckit-tasks";
      path = "generated/cursor-agent/speckit-tasks";
    }
  )
]
