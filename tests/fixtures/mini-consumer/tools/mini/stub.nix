# Minimal tool for #203 slice load fixtures (tools.mini).
{
  name = "mini-stub";
  category = "shell";
  description = "Mini consumer tool stub";
  install = {
    kind = "nix";
    attr = "hello";
  };
}
