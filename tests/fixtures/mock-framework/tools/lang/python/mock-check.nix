{
  name = "mock-check";
  category = "lang.python";
  install.kind = "project";
  # Representative tool-declared devenv tasks (auto-lowered on enable).
  tasks.verify.exec = "echo mock-check-verify";
  project.git-hooks.hooks.mock-check.enable = true;
}
