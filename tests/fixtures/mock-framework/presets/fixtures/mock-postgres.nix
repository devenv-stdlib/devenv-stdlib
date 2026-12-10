# Fixture exemplar: services.postgres.enable → packages.
_: {
  path = [
    "fixtures"
    "mock-postgres"
  ];
  description = "Mock postgres exemplar preset.";
  categoryPolicy = false;
  when = cfg: ((cfg.services or { }).postgres or { }).enable or false;
  project =
    { pkgs, ... }:
    {
      packages = [ pkgs.usql ];
    };
}
