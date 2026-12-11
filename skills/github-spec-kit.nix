# github/spec-kit - agent skills.
# Installed by the skills:install task; the source is pinned in
# the repository skill lock at the root.
#
# Only the skills that live in the spec-kit repository are declared here.
# `specify init --integration cursor-agent` generates the ten `speckit-*`
# skills locally; they are repository-local skills (see
# .agents/skills/README.md) and are not vendored from github/spec-kit.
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
  # Upstream leaf is .github/skills/code-review; the declared name adds the
  # source prefix so it does not collide with mattpocock/skills' code-review.
  (
    defaults
    // {
      name = "spec-kit-code-review";
      path = ".github/skills/code-review";
    }
  )
]
