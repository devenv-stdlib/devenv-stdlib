# Export mock-cpu's tasks with an overridden exec while enabling the tool, and
# compose an edge on the same task. Before #180's single-source rule this is
# two conflicting definitions of tasks."mock-cpu:sample".exec; after it, the
# enabled tool's body wins and the workflow edge still lands.
{ tools, lib, ... }:
{
  path = [
    "demo"
    "task-override"
  ];
  description = "Mock preset that enables and exports one tool with an override.";
  categoryPolicy = false;
  defaultEnable = false;
  when = _: true;
  tools = [ tools.profilers.cpu.mock-cpu ];
  exportTasks = [
    {
      name = "mock-cpu";
      tasks = {
        sample.exec = "echo exported-override";
        # Already a module property: the priority rule must not wrap it again.
        # No tool defines this leaf, so the definition is forced.
        stats.exec = lib.mkDefault "echo exported-stats";
      };
    }
  ];
  workflows = [
    {
      around = "demo:build";
      before = [ "mock-cpu:sample" ];
    }
  ];
  project = { };
}
