{ lib, ... }:
{
  categoryPolicy = false;
  exportTasks = [
    {
      name = "dedupe";
      tasks = {
        conditional = {
          exec = lib.mkIf true "echo conditional";
          description = lib.mkIf false (throw "inactive description evaluated");
        };
        forced.exec = lib.mkForce "echo forced";
      };
    }
  ];
}
