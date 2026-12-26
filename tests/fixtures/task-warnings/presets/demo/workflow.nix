{
  categoryPolicy = false;
  workflows = [
    {
      around = "demo:build";
      before = [ "demo:prepare" ];
      after = [ "demo:report" ];
    }
  ];
}
