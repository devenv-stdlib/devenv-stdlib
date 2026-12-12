# github/spec-kit - agent skills.
# Installed by the skills:install task; the source is pinned in
# the repository skill lock at the root.
#
# Only the skills that live in the spec-kit repository are declared here.
# `spec-kit-code-review` (upstream .github/skills/code-review) is not: the
# tree renames it to avoid a clash with mattpocock/skills' code-review, so it
# is a repository-local skill (see .agents/skills/README.md).
# `specify init --integration cursor-agent` generates the nine `speckit-*`
# skills locally; they are tracked as repository-local skills, not declared
# from github/spec-kit.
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
