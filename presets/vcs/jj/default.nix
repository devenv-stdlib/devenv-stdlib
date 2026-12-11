# jj preset: put the jj CLI on PATH.
# The tool leaf (tools/vcs/jj.nix) owns the nixpkgs package.
{ tools, ... }:
{
  path = [
    "vcs"
    "jj"
  ];
  description = "jj — Jujutsu, a Git-compatible VCS.";
  defaultEnable = false;
  categoryPolicy = false;
  when = _: true;
  tools = [ tools.vcs.jj ];
}
