# lane preset: put the lane worktree CLI on PATH for this repository.
# The tool leaf (tools/vcs/lane.nix) owns the install; jj asserts that the two
# cannot share a working copy.
{ tools, ... }:
{
  path = [
    "vcs"
    "lane"
  ];
  description = "lane — copy-on-write git worktrees with persistent memory notes.";
  defaultEnable = false;
  categoryPolicy = false;
  when = _: true;
  tools = [ tools.vcs.lane ];
}
