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
  # mkDefault: a consumer's linters.<name>.enable = false still wins. Vale
  # needs a project .vale.ini (it exits 2 without one), so only enable it when
  # that file exists; harper runs with its defaults.
  project =
    { config, ... }:
    let
      root = (config.devenv or { }).root or ./.;
    in
    {
      linters = {
        vale.enable = lib.mkDefault (builtins.pathExists (root + "/.vale.ini"));
        harper.enable = lib.mkDefault true;
      };
    };
  # The module is loaded even when the preset does not apply: warn when the
  # user opted in but the root cannot be read (pure evaluation or a missing
  # root). A permission-denied root throws in Nix before this can warn.
  module =
    { config, ... }:
    let
      root = (config.devenv or { }).root or ./.;
      presence = import ./_presence.nix { inherit lib; } root;
    in
    lib.mkIf ((config.presets.docs.lint.enable or false) && !presence.readable) {
      warnings = [
        "docs.lint is enabled but ${toString root} cannot be read (pure evaluation or a missing root); the preset did not apply."
      ];
    };
}
