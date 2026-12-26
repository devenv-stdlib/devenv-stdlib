{ tools, ... }:
{
  categoryPolicy = false;
  tools = [ tools.profilers.cpu.dedupe ];
  exportTasks = [ tools.profilers.cpu.dedupe ];
}
