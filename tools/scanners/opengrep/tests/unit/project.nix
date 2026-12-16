# The opengrep leaf through the published loader: the hook scans the pinned
# upstream rules AND the framework's local rules, and the local list is an
# option a project can extend.
{ lib, stdlib, ... }:
let
  host = import <devenv4monorepo/tests/lib/devenv-host.nix> { inherit lib stdlib; };

  # Stub packages: the leaf only needs an executable name and the rules path.
  # fetchFromGitHub returns a path with no language directories, so the
  # upstream config list is empty here; the local rules are the subject.
  eval =
    extra:
    (lib.evalModules {
      modules = [
        {
          _module.args.pkgs = {
            opengrep = {
              type = "derivation";
              outPath = "/pkgs/opengrep";
              meta.mainProgram = "opengrep";
            };
            fetchFromGitHub = _: "/upstream-rules";
          };
        }
        host
        (stdlib.devenv.load { })
        extra
      ];
    }).config;

  hookOf =
    extra: (eval ({ presets.scanners.opengrep.enable = true; } // extra)).git-hooks.hooks.opengrep;
  localDir = <devenv4monorepo/tools/scanners/opengrep/rules>;
  configArg = path: "--config ${lib.escapeShellArg (toString path)}";
in
{
  # The shipped rules directory is the default, so enabling the preset is
  # enough to run them.
  testOpengrepLocalRulesDefault = {
    expr = map toString (eval { }).tools.opengrep.localRules;
    expected = [ (toString localDir) ];
  };

  testOpengrepHookPassesLocalRules = {
    expr = lib.hasInfix (configArg localDir) (hookOf { }).entry;
    expected = true;
  };

  # A project can replace the default with its own rules.
  testOpengrepLocalRulesAreConfigurable = {
    expr =
      lib.hasInfix (configArg <devenv4monorepo/tools/scanners/opengrep/rules/tests>)
        (hookOf {
          tools.opengrep.localRules = [ <devenv4monorepo/tools/scanners/opengrep/rules/tests> ];
        }).entry;
    expected = true;
  };
}
