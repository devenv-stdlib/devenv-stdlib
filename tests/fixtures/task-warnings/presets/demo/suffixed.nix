{
  categoryPolicy = false;
  workflows = [
    {
      around = "demo:server@ready";
      after = [ "demo:report" ];
    }
    {
      around = "devenv:processes:web@started";
      after = [ "demo:report" ];
    }
  ];
}
