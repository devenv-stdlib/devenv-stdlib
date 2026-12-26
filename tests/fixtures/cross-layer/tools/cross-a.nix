{
  name = "cross-a";
  category = "lang.python.cross";
  install = {
    kind = "nix";
    attr = "hello";
  };
  minVersion = "2.0.0";
  provides = [ "acme.license" ];
}
