# Gap-filling docs checks: vale and harper, enabled when the project has docs.
# Attrpath: docs.lint.
#
# when = docs.any: a docs/ or documentation/ directory (any depth), a
# README / AGENTS / CLAUDE / CONTRIBUTING / CHANGELOG file (any depth), or
# any Markdown at the repository root. See _triggers.nix for the list and
# _presence.nix for the test. Root is devenv.root (the project root).
{
  lib,
  config ? { },
  ...
}:
let
  root = (config.devenv or { }).root or ./.;
  docs = import ./_presence.nix { inherit lib; } root;
in
{
  path = [
    "docs"
    "lint"
  ];
  description = "Vale and harper prose linters when the project has docs.";
  categoryPolicy = false;
  # Presence alone turns this on: unlike the opt-in language presets, the
  # `when` condition (docs exist) is the whole decision. Set
  # presets.docs.lint.enable = false to opt out.
  defaultEnable = true;
  when = _: docs.any;
  project.linters = {
    vale.enable = true;
    harper.enable = true;
  };
}
