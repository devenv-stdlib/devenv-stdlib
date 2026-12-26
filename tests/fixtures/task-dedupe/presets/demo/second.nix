{
  categoryPolicy = false;
  tools = [ ];
  exportTasks = [ "dedupe" ];
  workflows = [
    {
      around = "demo:first";
      after = [ "dedupe:run" ];
    }
    {
      around = "demo:second";
      after = [ "dedupe:run" ];
    }
  ];
}
