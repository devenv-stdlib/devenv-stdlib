# Fission-AI/OpenSpec - agent skills.
# Installed by the skills:install task; the source is pinned in
# skills.lock.json at the repository root.
let
  defaults = {
    source = "Fission-AI/OpenSpec";
    defaultEnable = true;
  };
in
[
  (
    defaults
    // {
      name = "openspec";
      path = "skills/openspec";
    }
  )
  (
    defaults
    // {
      name = "openspec-apply-change";
      path = "skills/openspec-apply-change";
    }
  )
  (
    defaults
    // {
      name = "openspec-archive-change";
      path = "skills/openspec-archive-change";
    }
  )
  (
    defaults
    // {
      name = "openspec-bulk-archive-change";
      path = "skills/openspec-bulk-archive-change";
    }
  )
  (
    defaults
    // {
      name = "openspec-continue-change";
      path = "skills/openspec-continue-change";
    }
  )
  (
    defaults
    // {
      name = "openspec-explore";
      path = "skills/openspec-explore";
    }
  )
  (
    defaults
    // {
      name = "openspec-ff-change";
      path = "skills/openspec-ff-change";
    }
  )
  (
    defaults
    // {
      name = "openspec-new-change";
      path = "skills/openspec-new-change";
    }
  )
  (
    defaults
    // {
      name = "openspec-onboard";
      path = "skills/openspec-onboard";
    }
  )
  (
    defaults
    // {
      name = "openspec-propose";
      path = "skills/openspec-propose";
    }
  )
  (
    defaults
    // {
      name = "openspec-sync-specs";
      path = "skills/openspec-sync-specs";
    }
  )
  (
    defaults
    // {
      name = "openspec-update-change";
      path = "skills/openspec-update-change";
    }
  )
  (
    defaults
    // {
      name = "openspec-verify-change";
      path = "skills/openspec-verify-change";
    }
  )
]
