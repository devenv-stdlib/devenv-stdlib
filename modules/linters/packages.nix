# Install every enabled catalog linter's Nix package into the devenv shell.
# A treefmt-backed tool otherwise only exists inside treefmt's formatter
# command, so `command -v <tool>` fails interactively; the dogfood packages
# module masked that by duplicating pkgs.nixfmt / pkgs.shellcheck /
# pkgs.commitlint. Installing the catalog package for every backend keeps the
# CLI on PATH consistently, independent of a hook runner's own package wiring.
#
# Catalog entries name their nixpkgs attribute in `package` (null for hooks
# that need no package). Missing packages fail through MSG-PKGS instead of a
# raw missing-attribute error, keeping stub-pkgs unit fixtures evaluable.
{
  lib,
  config,
  pkgs,
  stdlib,
  ...
}:
let
  lintersLib = stdlib.linters;
  cfg = config.linters;
  enabledNames = lib.filter (name: cfg.${name}.enable) (builtins.attrNames lintersLib.catalog);

  required = lib.filter (entry: entry.package != null) (
    map (name: {
      inherit name;
      package = lintersLib.catalog.${name}.package or null;
    }) enabledNames
  );

  # taplo and taplo-lint both run pkgs.taplo: install it once.
  packageNames = lib.unique (map (entry: entry.package) required);
  hasPackage = name: pkgs ? ${name};
  present = lib.filter hasPackage packageNames;
  missing = lib.filter (entry: !hasPackage entry.package) required;
in
{
  assertions = map (entry: {
    assertion = false;
    message = stdlib."assert".messages."MSG-PKGS".format {
      inherit (entry) name;
      pkg = entry.package;
    };
  }) missing;

  packages = map (name: pkgs.${name}) present;
}
