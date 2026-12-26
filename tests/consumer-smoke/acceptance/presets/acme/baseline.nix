# #213 and #218: a consumer-owned bundle with included presets and requirements.
{ presets, tools, ... }:
{
  description = "Acme baseline";
  includes = [
    presets.ci.github_actions.language-matrix
    presets.python.lint.ruff
  ];
  tools = [ tools.python.lint.pyright ];
  requires = [
    {
      assertion = cfg: (cfg.acme or { }).token or null != null;
      message = "acme.baseline requires acme.token";
    }
  ];
  provides = [ "acme.license" ];
  project.linters.nixfmt.enable = true;
}
