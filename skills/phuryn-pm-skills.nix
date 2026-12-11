# phuryn/pm-skills - agent skills.
# Installed by the skills:install task; the source is pinned in
# skills.lock.json at the repository root.
let
  defaults = {
    source = "phuryn/pm-skills";
    defaultEnable = true;
  };
in
[
  (
    defaults
    // {
      name = "analyze-feature-requests";
      path = "pm-product-discovery/skills/analyze-feature-requests";
    }
  )
  (
    defaults
    // {
      name = "brainstorm-experiments-existing";
      path = "pm-product-discovery/skills/brainstorm-experiments-existing";
    }
  )
  (
    defaults
    // {
      name = "brainstorm-experiments-new";
      path = "pm-product-discovery/skills/brainstorm-experiments-new";
    }
  )
  (
    defaults
    // {
      name = "brainstorm-ideas-existing";
      path = "pm-product-discovery/skills/brainstorm-ideas-existing";
    }
  )
  (
    defaults
    // {
      name = "brainstorm-ideas-new";
      path = "pm-product-discovery/skills/brainstorm-ideas-new";
    }
  )
  (
    defaults
    // {
      name = "brainstorm-okrs";
      path = "pm-execution/skills/brainstorm-okrs";
    }
  )
  (
    defaults
    // {
      name = "create-prd";
      path = "pm-execution/skills/create-prd";
    }
  )
  (
    defaults
    // {
      name = "dummy-dataset";
      path = "pm-execution/skills/dummy-dataset";
    }
  )
  (
    defaults
    // {
      name = "identify-assumptions-existing";
      path = "pm-product-discovery/skills/identify-assumptions-existing";
    }
  )
  (
    defaults
    // {
      name = "identify-assumptions-new";
      path = "pm-product-discovery/skills/identify-assumptions-new";
    }
  )
  (
    defaults
    // {
      name = "interview-script";
      path = "pm-product-discovery/skills/interview-script";
    }
  )
  (
    defaults
    // {
      name = "job-stories";
      path = "pm-execution/skills/job-stories";
    }
  )
  (
    defaults
    // {
      name = "metrics-dashboard";
      path = "pm-product-discovery/skills/metrics-dashboard";
    }
  )
  (
    defaults
    // {
      name = "opportunity-solution-tree";
      path = "pm-product-discovery/skills/opportunity-solution-tree";
    }
  )
  (
    defaults
    // {
      name = "outcome-roadmap";
      path = "pm-execution/skills/outcome-roadmap";
    }
  )
  (
    defaults
    // {
      name = "pre-mortem";
      path = "pm-execution/skills/pre-mortem";
    }
  )
  (
    defaults
    // {
      name = "prioritization-frameworks";
      path = "pm-execution/skills/prioritization-frameworks";
    }
  )
  (
    defaults
    // {
      name = "prioritize-assumptions";
      path = "pm-product-discovery/skills/prioritize-assumptions";
    }
  )
  (
    defaults
    // {
      name = "prioritize-features";
      path = "pm-product-discovery/skills/prioritize-features";
    }
  )
  (
    defaults
    // {
      name = "product-strategy";
      path = "pm-product-strategy/skills/product-strategy";
    }
  )
  (
    defaults
    // {
      name = "product-vision";
      path = "pm-product-strategy/skills/product-vision";
    }
  )
  (
    defaults
    // {
      name = "release-notes";
      path = "pm-execution/skills/release-notes";
    }
  )
  (
    defaults
    // {
      name = "retro";
      path = "pm-execution/skills/retro";
    }
  )
  (
    defaults
    // {
      name = "sprint-plan";
      path = "pm-execution/skills/sprint-plan";
    }
  )
  (
    defaults
    // {
      name = "stakeholder-map";
      path = "pm-execution/skills/stakeholder-map";
    }
  )
  (
    defaults
    // {
      name = "strategy-red-team";
      path = "pm-execution/skills/strategy-red-team";
    }
  )
  (
    defaults
    // {
      name = "summarize-interview";
      path = "pm-product-discovery/skills/summarize-interview";
    }
  )
  (
    defaults
    // {
      name = "summarize-meeting";
      path = "pm-execution/skills/summarize-meeting";
    }
  )
  (
    defaults
    // {
      name = "test-scenarios";
      path = "pm-execution/skills/test-scenarios";
    }
  )
  (
    defaults
    // {
      name = "user-stories";
      path = "pm-execution/skills/user-stories";
    }
  )
  (
    defaults
    // {
      name = "wwas";
      path = "pm-execution/skills/wwas";
    }
  )
]
