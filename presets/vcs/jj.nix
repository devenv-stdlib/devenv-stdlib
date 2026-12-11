# jj preset: put Jujutsu on PATH for this repository.
# The tool leaf (tools/vcs/jj.nix) owns the package and the exclusivity
# assertions for jj + lane and jj + Entire.
{ tools, ... }:
{
  path = [
    "vcs"
    "jj"
  ];
  description = "jj — Jujutsu VCS: automatic snapshots, first-class conflicts, operation log.";
  defaultEnable = false;
  categoryPolicy = false;
  when = _: true;
  tools = [ tools.vcs.jj ];
}
