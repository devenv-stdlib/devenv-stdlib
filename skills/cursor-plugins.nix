# cursor/plugins - agent skills.
# Installed by the skills:install task; the source is pinned in
# skills.lock.json at the repository root.
let
  defaults = {
    source = "cursor/plugins";
    defaultEnable = true;
  };
in
[
  (
    defaults
    // {
      name = "blast-radius";
      path = "pstack/skills/blast-radius";
    }
  )
  (
    defaults
    // {
      name = "check-compiler-errors";
      path = "cursor-team-kit/skills/check-compiler-errors";
    }
  )
  (
    defaults
    // {
      name = "cli-for-agents";
      path = "cli-for-agent/skills/cli-for-agents";
    }
  )
  (
    defaults
    // {
      name = "deslop";
      path = "cursor-team-kit/skills/deslop";
    }
  )
  (
    defaults
    // {
      name = "fix-ci";
      path = "cursor-team-kit/skills/fix-ci";
    }
  )
  (
    defaults
    // {
      name = "fix-merge-conflicts";
      path = "cursor-team-kit/skills/fix-merge-conflicts";
    }
  )
  (
    defaults
    // {
      name = "get-pr-comments";
      path = "cursor-team-kit/skills/get-pr-comments";
    }
  )
  (
    defaults
    // {
      name = "loop-on-ci";
      path = "cursor-team-kit/skills/loop-on-ci";
    }
  )
  (
    defaults
    // {
      name = "make-pr-easy-to-review";
      path = "cursor-team-kit/skills/make-pr-easy-to-review";
    }
  )
  (
    defaults
    // {
      name = "new-branch-and-pr";
      path = "cursor-team-kit/skills/new-branch-and-pr";
    }
  )
  (
    defaults
    // {
      name = "no-comments";
      path = "pstack/skills/no-comments";
    }
  )
  (
    defaults
    // {
      name = "principle-fix-root-causes";
      path = "pstack/skills/principle-fix-root-causes";
    }
  )
  (
    defaults
    // {
      name = "principle-prove-it-works";
      path = "pstack/skills/principle-prove-it-works";
    }
  )
  (
    defaults
    // {
      name = "principle-subtract-before-you-add";
      path = "pstack/skills/principle-subtract-before-you-add";
    }
  )
  (
    defaults
    // {
      name = "review-and-ship";
      path = "cursor-team-kit/skills/review-and-ship";
    }
  )
  (
    defaults
    // {
      name = "run-smoke-tests";
      path = "cursor-team-kit/skills/run-smoke-tests";
    }
  )
  (
    defaults
    // {
      name = "technical-writing";
      path = "pstack/skills/technical-writing";
    }
  )
  (
    defaults
    // {
      name = "typescript-best-practices";
      path = "pstack/skills/typescript-best-practices";
    }
  )
  (
    defaults
    // {
      name = "unslop";
      path = "pstack/skills/unslop";
    }
  )
  (
    defaults
    // {
      name = "verify-this";
      path = "cursor-team-kit/skills/verify-this";
    }
  )
]
