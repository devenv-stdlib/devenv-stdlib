# Jujutsu (jj) is a version-control CLI with automatic working-copy
# snapshots, first-class conflicts and an operation log. It runs on a Git
# backend (colocated repos are common). https://jj-vcs.github.io/jj
#
# jj refuses two neighbours, asserted here on the jj side so both a direct
# tools.<name>.enable and a preset enable fail the same way:
# - lane: a lane tree is a git worktree, and jj run inside it snapshots the
#   parent workspace instead of the lane's working copy. Use `jj workspace add`.
# - Entire: jj does not run git hooks, so Entire checkpoints cannot link.
#   Upstream: entireio/cli#3346 and jj-vcs/jj#3577.
{ ... }:
{
  name = "jj";
  category = "vcs";
  description = "Jujutsu VCS: automatic snapshots, first-class conflicts, operation log";
  install = {
    kind = "nix";
    attr = "jujutsu";
  };
  project =
    { config, pkgs, ... }:
    {
      packages = [ pkgs.jujutsu ];
      assertions = [
        {
          assertion = !(config.tools.lane.enable or false);
          message = "lane and jj cannot share a working copy; use `jj workspace add` instead of lane under jj";
        }
        {
          assertion = !(config.tools.entire.enable or false);
          message = "Entire and jj are exclusive until upstream support (entireio/cli#3346, jj-vcs/jj#3577); use a Git spine or lane worktree for Entire";
        }
      ];
    };
}
