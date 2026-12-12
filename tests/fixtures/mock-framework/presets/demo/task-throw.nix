# A disabled preset must not evaluate its exports: taskConfig sits under
# lib.mkIf applied, and mkIf pushes down the static `tasks` key.
{ ... }:
{
  path = [
    "demo"
    "task-throw"
  ];
  description = "Mock preset whose task exports throw when evaluated.";
  categoryPolicy = false;
  defaultEnable = false;
  when = _: false;
  exportTasks = throw "exportTasks evaluated";
  workflows = throw "workflows evaluated";
  project = { };
}
