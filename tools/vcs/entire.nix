# Entire CLI (entireio/cli) is a version-control CLI for Entire, a Git forge
# built around agent-human collaboration. Repositories are hosted on
# entire:// remotes (with optional GitHub mirrors); Trails replace pull
# requests. https://entire.com · https://github.com/entireio/cli
{
  name = "entire";
  category = "vcs";
  description = "CLI for the Entire Git forge: Trails instead of pull requests";
  install = {
    kind = "nix";
    attr = "entire";
  };
}
