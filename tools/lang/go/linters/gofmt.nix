# Local gofmt git-hook leaf.
{
  name = "gofmt";
  category = "lang.go.linters";
  install.kind = "project";
  provides = [ "go.format" ];
  # Format via devenv treefmt (git-hooks.hooks.treefmt runs the suite).
  project.treefmt.config.programs.gofmt.enable = true;
}
