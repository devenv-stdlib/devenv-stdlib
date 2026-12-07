# osv-scanner checks lockfiles against the OSV advisory database. It needs the
# network, so nothing runs it on commit. presets.ci.github_actions.advisories
# runs it on a schedule.
{
  name = "osv-scanner";
  category = "scanners";
  description = "checks lockfiles against the OSV advisory database";
  install = {
    kind = "nix";
    attr = "osv-scanner";
  };
}
