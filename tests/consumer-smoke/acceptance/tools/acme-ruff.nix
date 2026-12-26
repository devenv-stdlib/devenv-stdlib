# #216: a consumer tool with a minimum version.
{
  name = "acme-ruff";
  category = "lang.python.spikes.lab";
  install = {
    kind = "nix";
    attr = "ruff";
  };
  minVersion = "0.6.0";
  tasks = {
    before = {
      exec = ''echo before >> "$DEVENV_ROOT/.devenv-workflow"'';
    };
    after = {
      exec = ''echo after >> "$DEVENV_ROOT/.devenv-workflow"'';
    };
  };
}
