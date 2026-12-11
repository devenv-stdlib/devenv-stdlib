# lane: copy-on-write git worktrees with persistent memory notes
# (https://lane.lukeed.com). The pin lives in the non-nix catalog; add lane to
# modules/non-nix/catalog.local.toml (or the shipped catalog) to install it.
#
# lane and jj are exclusive (jj asserts it: a lane tree is a git worktree and
# jj snapshots the parent workspace from inside it). Use `jj workspace add`
# for parallel jj work instead of nesting the two.
{ ... }:
{
  name = "lane";
  category = "vcs";
  description = "Copy-on-write git worktrees with memory notes";
  install = {
    kind = "catalog";
    name = "lane";
  };
  upgrade = "catalog";
}
