# rustfmt and apfmt are mutually exclusive through the shared
# lang.rust.linters.formatter node: selecting both presets fails, one alone is
# fine, and a non-strict clash goes inert.
{ lib, stdlib, ... }:
let
  host = import <devenv4monorepo/tests/lib/devenv-host.nix> { inherit lib stdlib; };

  pkgsStub = {
    _module.args.pkgs = {
      rustfmt = "rustfmt-fixture";
      apfmt = "apfmt-fixture";
    };
  };

  eval =
    extra:
    (lib.evalModules {
      modules = [
        host
        pkgsStub
        (stdlib.devenv.load { })
        { languages.rust.enable = true; }
      ]
      ++ extra;
    }).config;

  formatterFailures =
    cfg:
    lib.filter (a: !a.assertion && lib.hasInfix "lang.rust.linters.formatter" a.message) cfg.assertions;
in
{
  testBothFormattersFail = {
    expr =
      let
        cfg = eval [
          {
            presets.rust.lint.rustfmt.enable = true;
            presets.rust.lint.apfmt.enable = true;
          }
        ];
      in
      lib.length (formatterFailures cfg);
    expected = 1;
  };

  testApfmtAloneIsAccepted = {
    expr =
      let
        cfg = eval [ { presets.rust.lint.apfmt.enable = true; } ];
      in
      {
        failures = lib.length (formatterFailures cfg);
        applied = cfg.presets.rust.lint.apfmt.result.applied;
        tool = cfg.tools.apfmt.enable;
      };
    expected = {
      failures = 0;
      applied = true;
      tool = true;
    };
  };

  # The clash is checked across presets, not inside one preset, so `strict =
  # false` does not make the two single-tool presets inert: the assertion
  # still fails. (A single preset that selects both tools does go inert when
  # non-strict; see the registry tests.)
  testClashFailsEvenWhenNonStrict = {
    expr =
      let
        cfg = eval [
          {
            presets.rust.lint.rustfmt.enable = true;
            presets.rust.lint.rustfmt.strict = false;
            presets.rust.lint.apfmt.enable = true;
            presets.rust.lint.apfmt.strict = false;
          }
        ];
      in
      lib.length (formatterFailures cfg);
    expected = 1;
  };
}
