# Local golangci-lint git-hook leaf.
{
  name = "golangci-lint";
  category = "lang.go.linters";
  install.kind = "project";
  project.git-hooks.hooks.golangci-lint.enable = true;
}
