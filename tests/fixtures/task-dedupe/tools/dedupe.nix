{ lib, ... }:
{
  name = "dedupe";
  category = "profilers.cpu";
  install.kind = "project";
  project = { };
  tasks =
    { pkgs, ... }:
    {
      run = {
        package = pkgs.taskPackage;
        exec = "echo run";
        before = [ "demo:build" ];
        after = [ "demo:prepare" ];
      };
      plain.exec = "echo plain";
    };
}
