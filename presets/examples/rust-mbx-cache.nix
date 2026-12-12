# Example composition only — not loaded by modules/devenv.nix defaultRoots.
# Opt-in: load presets/examples and set presets.examples.rust-mbx-cache.enable = true
# (or copy the workflows into a consumer preset).
#
# Intent: with tools.mr-boxington on + a rust:build task (#73), run
#   doctor before build; gc + stats after.
# Entry: `devenv tasks run rust:build --mode all` (default `before` mode skips
# downstream gc/stats; `--mode all` includes the after edges).
#
# Do not also `exportTasks` mr-boxington: the enabled tool already defines
# its tasks, and a second definition can still duplicate edges on a field both
# sources declare (OPEN Q1, the #180 residual), even though the task body and
# `exec` conflict are fixed.
{ tools, ... }:
{
  path = [
    "examples"
    "rust-mbx-cache"
  ];
  description = ''
    Example workflow: mr-boxington doctor before rust:build; gc and stats after.
    Enables the mr-boxington tool; provide rust:build (see #73).
    Run with: devenv tasks run rust:build --mode all
  '';
  defaultEnable = false;
  categoryPolicy = false;
  when = _: true;
  tools = [ tools.cache.mr-boxington ];
  workflows = [
    {
      around = "rust:build";
      before = [ "mr-boxington:doctor" ];
      after = [
        "mr-boxington:gc"
        "mr-boxington:stats"
      ];
    }
  ];
}
