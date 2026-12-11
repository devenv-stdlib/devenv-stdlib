# anthropics/skills - agent skills.
# Installed by the skills:install task; the source is pinned in
# skills.lock.json at the repository root.
let
  defaults = {
    source = "anthropics/skills";
    defaultEnable = true;
  };
in
[
  (
    defaults
    // {
      name = "academy-guide";
      path = "skills/academy-guide";
    }
  )
  (
    defaults
    // {
      name = "algorithmic-art";
      path = "skills/algorithmic-art";
    }
  )
  (
    defaults
    // {
      name = "brand-guidelines";
      path = "skills/brand-guidelines";
    }
  )
  (
    defaults
    // {
      name = "canvas-design";
      path = "skills/canvas-design";
    }
  )
  (
    defaults
    // {
      name = "claude-api";
      path = "skills/claude-api";
    }
  )
  (
    defaults
    // {
      name = "discernment-nudge";
      path = "skills/discernment-nudge";
    }
  )
  (
    defaults
    // {
      name = "doc-coauthoring";
      path = "skills/doc-coauthoring";
    }
  )
  (
    defaults
    // {
      name = "docx";
      path = "skills/docx";
    }
  )
  (
    defaults
    // {
      name = "frontend-design";
      path = "skills/frontend-design";
    }
  )
  (
    defaults
    // {
      name = "internal-comms";
      path = "skills/internal-comms";
    }
  )
  (
    defaults
    // {
      name = "mcp-builder";
      path = "skills/mcp-builder";
    }
  )
  (
    defaults
    // {
      name = "pdf";
      path = "skills/pdf";
    }
  )
  (
    defaults
    // {
      name = "pptx";
      path = "skills/pptx";
    }
  )
  (
    defaults
    // {
      name = "skill-creator";
      path = "skills/skill-creator";
    }
  )
  (
    defaults
    // {
      name = "slack-gif-creator";
      path = "skills/slack-gif-creator";
    }
  )
  (
    defaults
    // {
      name = "template-skill";
      path = "template";
    }
  )
  (
    defaults
    // {
      name = "theme-factory";
      path = "skills/theme-factory";
    }
  )
  (
    defaults
    // {
      name = "web-artifacts-builder";
      path = "skills/web-artifacts-builder";
    }
  )
  (
    defaults
    // {
      name = "webapp-testing";
      path = "skills/webapp-testing";
    }
  )
  (
    defaults
    // {
      name = "xlsx";
      path = "skills/xlsx";
    }
  )
]
