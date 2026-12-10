{
  name = "mock-cpu";
  category = "profilers.cpu";
  install = {
    kind = "nix";
    attr = "hello";
  };
  # Off by default: demo.task-workflow exports these tasks without
  # enabling the tool.
  tasks = {
    sample.exec = "echo mock-cpu-sample";
    report.exec = "echo mock-cpu-report";
  };
}
