# Gap-filling docs checks: vale and harper, when a project with docs opts in.
# Attrpath: docs.lint.
#
# when reads config at realize time: `devenv.root` is the project root, so
# the presence test runs against the consumer tree, not this preset's
# directory. See _triggers.nix for the names and _presence.nix for the test.
{
  lib,
  ...
}:
{
  path = [
    "docs"
    "lint"
  ];
  description = "Vale and harper prose linters when the project has docs.";
  categoryPolicy = false;
  # Opt-in like every other preset (decision 12): presence of docs is not a
  # reason to turn on linters whose config files (.vale.ini, a harper
  # dictionary) live in the project. Set presets.docs.lint.enable = true and
  # see docs/content/hooks.md for the files the hooks read.
  defaultEnable = false;
  when = config: (import ./_presence.nix { inherit lib; } ((config.devenv or { }).root or ./.)).any;
  project.linters = {
    vale.enable = true;
    harper.enable = true;
  };
}
