# entire preset: put the Entire CLI on PATH for this repository.
# The tool leaf (tools/vcs/entire.nix) owns the package.
{ tools, ... }:
{
  path = [
    "vcs"
    "entire"
  ];
  description = "entire — CLI for the Entire Git forge (Trails, checkpoints, sessions).";
  defaultEnable = false;
  categoryPolicy = false;
  when = _: true;
  tools = [ tools.vcs.entire ];
}
