# Local golangci-lint git-hook leaf.
{
  name = "golangci-lint";
  category = "lang.go.linters";
  install.kind = "project";
  provides = [ "go.lint" ];
  project =
    { pkgs, ... }:
    {
      # install.kind = project has no implicit package; put golangci-lint on PATH too.
      packages = [ pkgs.golangci-lint ];
      git-hooks.hooks.golangci-lint.enable = true;
    };
}
