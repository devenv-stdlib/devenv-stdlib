{
  categoryPolicy = false;
  exportTasks = [ "dedupe" ];
  workflows = [
    {
      around = "demo:build";
      before = [ "dedupe:run" ];
    }
    {
      around = "demo:first";
      after = [ "dedupe:run" ];
    }
  ];
}
