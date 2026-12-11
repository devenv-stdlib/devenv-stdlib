# google/elephant-goldfish-model - agent skills.
# Installed by the skills:install task; the source is pinned in
# skills.lock.json at the repository root.
let
  defaults = {
    source = "google/elephant-goldfish-model";
    defaultEnable = true;
  };
in
[
  (
    defaults
    // {
      name = "egm-bootstrap";
      path = "skills/egm-bootstrap";
    }
  )
  (
    defaults
    // {
      name = "egm-brainstorm";
      path = "skills/egm-brainstorm";
    }
  )
  (
    defaults
    // {
      name = "egm-draft";
      path = "skills/egm-draft";
    }
  )
  (
    defaults
    // {
      name = "egm-drift-report";
      path = "skills/egm-drift-report";
    }
  )
  (
    defaults
    // {
      name = "egm-lite";
      path = "skills/egm-lite";
    }
  )
  (
    defaults
    // {
      name = "egm-resolve";
      path = "skills/egm-resolve";
    }
  )
  (
    defaults
    // {
      name = "egm-review";
      path = "skills/egm-review";
    }
  )
  (
    defaults
    // {
      name = "egm-review-loop";
      path = "skills/egm-review-loop";
    }
  )
]
