{
  name = "demo";
  category = "scanners";
  install = {
    kind = "nix";
    attr = "hello";
  };
  upgrade = "flake";
  minVersion = "2.0.0";
}
