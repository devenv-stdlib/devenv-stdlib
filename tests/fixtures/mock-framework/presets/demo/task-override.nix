# Export mock-cpu's tasks with an overridden exec while enabling the tool.
# Before #180's single-source rule this is two conflicting definitions of
# tasks."mock-cpu:sample".exec; after it, the enabled tool's body wins.
{ tools, ... }:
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
      tasks.sample.exec = "echo exported-override";
    }
  ];
  project = { };
}
