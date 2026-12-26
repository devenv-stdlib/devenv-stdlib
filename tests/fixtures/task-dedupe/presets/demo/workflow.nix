{
  categoryPolicy = false;
  workflows = [
    {
      around = "demo:prepare";
      after = [ "dedupe:run" ];
    }
    {
      around = "demo:extra";
      after = [
        "dedupe:run"
        "devenv:enterShell"
      ];
    }
  ];
}
