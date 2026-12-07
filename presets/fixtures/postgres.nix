# Fixture exemplar: services.postgres.enable pulls usql.
# usql has no tool leaf, so the project payload adds the package itself.
_: {
  path = [
    "fixtures"
    "postgres"
  ];
  description = "Exemplar: postgres adds the usql client.";
  when = cfg: ((cfg.services or { }).postgres or { }).enable or false;
  project =
    { pkgs, ... }:
    {
      packages = [ pkgs.usql ];
    };
}
