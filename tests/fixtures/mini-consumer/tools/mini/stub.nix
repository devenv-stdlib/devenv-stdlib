# Minimal tool for #203 slice load fixtures (tools.shell.mini-stub).
{
  name = "mini-stub";
  category = "shell";
  description = "Mini consumer tool stub";
  install = {
    kind = "nix";
    attr = "hello";
  };
}
