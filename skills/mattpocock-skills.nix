# mattpocock/skills - agent skills.
# Installed by the skills:install task; the source is pinned in
# the repository skill lock at the root.
#
# `mattpocock-retro` is not declared here: it is the upstream
# skills/engineering/retro renamed to avoid a clash with phuryn's `retro`,
# so it is a repository-local skill (see .agents/skills/README.md).
let
  defaults = {
    source = "mattpocock/skills";
    defaultEnable = true;
  };
in
[
  (
    defaults
    // {
      name = "ask-matt";
      path = "skills/engineering/ask-matt";
    }
  )
  (
    defaults
    // {
      name = "chief-of-staff";
      path = "skills/in-progress/chief-of-staff";
    }
  )
  (
    defaults
    // {
      name = "claude-handoff";
      path = "skills/in-progress/claude-handoff";
    }
  )
  (
    defaults
    // {
      name = "code-review";
      path = "skills/engineering/code-review";
    }
  )
  (
    defaults
    // {
      name = "codebase-design";
      path = "skills/engineering/codebase-design";
    }
  )
  (
    defaults
    // {
      name = "diagnosing-bugs";
      path = "skills/engineering/diagnosing-bugs";
    }
  )
  (
    defaults
    // {
      name = "domain-modeling";
      path = "skills/engineering/domain-modeling";
    }
  )
  (
    defaults
    // {
      name = "git-guardrails-claude-code";
      path = "skills/misc/git-guardrails-claude-code";
    }
  )
  (
    defaults
    // {
      name = "grill-me";
      path = "skills/productivity/grill-me";
    }
  )
  (
    defaults
    // {
      name = "grill-with-docs";
      path = "skills/engineering/grill-with-docs";
    }
  )
  (
    defaults
    // {
      name = "grilling";
      path = "skills/productivity/grilling";
    }
  )
  (
    defaults
    // {
      name = "handoff";
      path = "skills/productivity/handoff";
    }
  )
  (
    defaults
    // {
      name = "implement";
      path = "skills/engineering/implement";
    }
  )
  (
    defaults
    // {
      name = "implement-spec";
      path = "skills/engineering/implement-spec";
    }
  )
  (
    defaults
    // {
      name = "improve-codebase-architecture";
      path = "skills/engineering/improve-codebase-architecture";
    }
  )
  (
    defaults
    // {
      name = "loop-me";
      path = "skills/in-progress/loop-me";
    }
  )
  (
    defaults
    // {
      name = "migrate-to-shoehorn";
      path = "skills/misc/migrate-to-shoehorn";
    }
  )
  (
    defaults
    // {
      name = "perfect-docs";
      path = "skills/in-progress/perfect-docs";
    }
  )
  (
    defaults
    // {
      name = "pr";
      path = "skills/engineering/pr";
    }
  )
  (
    defaults
    // {
      name = "prototype";
      path = "skills/engineering/prototype";
    }
  )
  (
    defaults
    // {
      name = "research";
      path = "skills/engineering/research";
    }
  )
  (
    defaults
    // {
      name = "scaffold-exercises";
      path = "skills/misc/scaffold-exercises";
    }
  )
  (
    defaults
    // {
      name = "setup-matt-pocock-skills";
      path = "skills/engineering/setup-matt-pocock-skills";
    }
  )
  (
    defaults
    // {
      name = "setup-pre-commit";
      path = "skills/misc/setup-pre-commit";
    }
  )
  (
    defaults
    // {
      name = "setup-ts-deep-modules";
      path = "skills/in-progress/setup-ts-deep-modules";
    }
  )
  (
    defaults
    // {
      name = "software-factory";
      path = "skills/in-progress/software-factory";
    }
  )
  (
    defaults
    // {
      name = "tdd";
      path = "skills/engineering/tdd";
    }
  )
  (
    defaults
    // {
      name = "teach";
      path = "skills/productivity/teach";
    }
  )
  (
    defaults
    // {
      name = "to-questionnaire";
      path = "skills/productivity/to-questionnaire";
    }
  )
  (
    defaults
    // {
      name = "to-spec";
      path = "skills/engineering/to-spec";
    }
  )
  (
    defaults
    // {
      name = "to-tickets";
      path = "skills/engineering/to-tickets";
    }
  )
  (
    defaults
    // {
      name = "triage";
      path = "skills/engineering/triage";
    }
  )
  (
    defaults
    // {
      name = "wait-what";
      path = "skills/productivity/wait-what";
    }
  )
  (
    defaults
    // {
      name = "wayfinder";
      path = "skills/engineering/wayfinder";
    }
  )
  (
    defaults
    // {
      name = "wizard";
      path = "skills/engineering/wizard";
    }
  )
  (
    defaults
    // {
      name = "writing-beats";
      path = "skills/in-progress/writing-beats";
    }
  )
  (
    defaults
    // {
      name = "writing-for-agents";
      path = "skills/productivity/writing-for-agents";
    }
  )
  (
    defaults
    // {
      name = "writing-fragments";
      path = "skills/in-progress/writing-fragments";
    }
  )
  (
    defaults
    // {
      name = "writing-shape";
      path = "skills/in-progress/writing-shape";
    }
  )
]
