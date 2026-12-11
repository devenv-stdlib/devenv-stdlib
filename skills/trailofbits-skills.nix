# trailofbits/skills - agent skills.
# Installed by the skills:install task; the source is pinned in
# skills.lock.json at the repository root.
let
  defaults = {
    source = "trailofbits/skills";
    defaultEnable = true;
  };
in
[
  (
    defaults
    // {
      name = "agentic-actions-auditor";
      path = "plugins/agentic-actions-auditor/skills/agentic-actions-auditor";
    }
  )
  (
    defaults
    // {
      name = "differential-review";
      path = "plugins/differential-review/skills/differential-review";
    }
  )
  (
    defaults
    // {
      name = "fp-check";
      path = "plugins/fp-check/skills/fp-check";
    }
  )
  (
    defaults
    // {
      name = "gh-cli";
      path = "plugins/gh-cli/skills/gh-cli";
    }
  )
  (
    defaults
    // {
      name = "modern-python";
      path = "plugins/modern-python/skills/modern-python";
    }
  )
  (
    defaults
    // {
      name = "mutation-testing";
      path = "plugins/mutation-testing/skills/mutation-testing";
    }
  )
  (
    defaults
    // {
      name = "property-based-testing";
      path = "plugins/property-based-testing/skills/property-based-testing";
    }
  )
  (
    defaults
    // {
      name = "rust-review";
      path = "plugins/rust-review/skills/rust-review";
    }
  )
  (
    defaults
    // {
      name = "second-opinion";
      path = "plugins/second-opinion/skills/second-opinion";
    }
  )
  (
    defaults
    // {
      name = "sharp-edges";
      path = "plugins/sharp-edges/skills/sharp-edges";
    }
  )
  (
    defaults
    // {
      name = "supply-chain-risk-auditor";
      path = "plugins/supply-chain-risk-auditor/skills/supply-chain-risk-auditor";
    }
  )
]
