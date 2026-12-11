# obra/superpowers - agent skills.
# Installed by the skills:install task; the source is pinned in
# skills.lock.json at the repository root.
let
  defaults = {
    source = "obra/superpowers";
    defaultEnable = true;
  };
in
[
  (
    defaults
    // {
      name = "brainstorming";
      path = "skills/brainstorming";
    }
  )
  (
    defaults
    // {
      name = "diagnosing-superpowers";
      path = "skills/diagnosing-superpowers";
    }
  )
  (
    defaults
    // {
      name = "dispatching-parallel-agents";
      path = "skills/dispatching-parallel-agents";
    }
  )
  (
    defaults
    // {
      name = "executing-plans";
      path = "skills/executing-plans";
    }
  )
  (
    defaults
    // {
      name = "finishing-a-development-branch";
      path = "skills/finishing-a-development-branch";
    }
  )
  (
    defaults
    // {
      name = "receiving-code-review";
      path = "skills/receiving-code-review";
    }
  )
  (
    defaults
    // {
      name = "requesting-code-review";
      path = "skills/requesting-code-review";
    }
  )
  (
    defaults
    // {
      name = "subagent-driven-development";
      path = "skills/subagent-driven-development";
    }
  )
  (
    defaults
    // {
      name = "systematic-debugging";
      path = "skills/systematic-debugging";
    }
  )
  (
    defaults
    // {
      name = "test-driven-development";
      path = "skills/test-driven-development";
    }
  )
  (
    defaults
    // {
      name = "using-git-worktrees";
      path = "skills/using-git-worktrees";
    }
  )
  (
    defaults
    // {
      name = "using-superpowers";
      path = "skills/using-superpowers";
    }
  )
  (
    defaults
    // {
      name = "verification-before-completion";
      path = "skills/verification-before-completion";
    }
  )
  (
    defaults
    // {
      name = "writing-plans";
      path = "skills/writing-plans";
    }
  )
  (
    defaults
    // {
      name = "writing-skills";
      path = "skills/writing-skills";
    }
  )
]
