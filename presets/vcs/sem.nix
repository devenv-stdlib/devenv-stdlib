# sem preset: put the semantic-diff CLI on PATH for this repository.
# The tool leaf (tools/vcs/sem.nix) owns the pinned release.
{ tools, ... }:
{
  path = [
    "vcs"
    "sem"
  ];
  description = "sem — semantic diffs, blame and impact analysis over git history.";
  defaultEnable = false;
  categoryPolicy = false;
  when = _: true;
  tools = [ tools.vcs.sem ];
}
