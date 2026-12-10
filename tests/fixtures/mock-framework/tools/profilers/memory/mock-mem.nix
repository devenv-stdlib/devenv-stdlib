# install.kind = nix: enabling the tool puts pkgs.<attr> in the devenv shell.
{
  name = "mock-mem";
  category = "profilers.memory";
  install = {
    kind = "nix";
    attr = "hello";
  };
}
