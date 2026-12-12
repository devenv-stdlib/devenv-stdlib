# github/spec-kit - agent skills.
# Installed by the skills:install task; the source is pinned in
# the repository skill lock at the root.
#
# Only the skills that live in the spec-kit repository are declared here.
# `specify init --integration cursor-agent` generates the nine `speckit-*`
# skills locally, and `spec-kit-code-review` is upstream
# .github/skills/code-review renamed to keep leaf names unique; neither has an
# upstream path matching the installed tree, so neither is declared from
# github/spec-kit or pinned in the lock. The vendored tree keeps them like the
# other repository-local skills.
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
]
