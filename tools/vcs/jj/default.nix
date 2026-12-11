# jj (Jujutsu): a Git-compatible VCS with automatic snapshots and first-class
# conflicts. https://jj-vcs.github.io/jj
#
# The package comes from nixpkgs (pkgs.jujutsu, the upstream attribute name),
# not a pinned release: jj's CLI output is not part of any contract here.
{ ... }:
{
  name = "jj";
  category = "vcs";
  description = "Jujutsu, a Git-compatible VCS with first-class conflicts";
  install = {
    kind = "nix";
    attr = "jujutsu";
  };
}
