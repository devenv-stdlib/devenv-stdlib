{
  categoryPolicy = false;
  exportTasks = [
    {
      name = "dedupe";
      tasks.run.exec = "echo different";
    }
  ];
}
