# inspect preset: put the entity-level review CLI on PATH.
# The tool leaf (tools/vcs/inspect.nix) owns the pinned release.
{ tools, ... }:
{
  path = [
    "vcs"
    "inspect"
  ];
  description = "inspect — structural risk triage for diffs and pull requests.";
  defaultEnable = false;
  categoryPolicy = false;
  when = _: true;
  tools = [ tools.vcs.inspect ];
}
