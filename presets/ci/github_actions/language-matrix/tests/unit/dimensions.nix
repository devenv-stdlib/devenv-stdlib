# Matrix dimensions configured through the CI preset.
{
  lib,
  stdlib,
  contains,
  ...
}:
let
  root = ../../../../../..;
  host = import (root + "/tests/lib/devenv-host.nix") { inherit lib stdlib; };
  eval =
    extra:
    (lib.evalModules {
      modules = [
        {
          _module.args.pkgs = {
            writeText = name: text: {
              inherit name text;
              outPath = "/tmp/${name}";
            };
          };
        }
        host
        {
          config = {
            languages.python.enable = true;
            supported.python.min = "3.12";
            presets.python.supported.enable = true;
            presets.ci.github_actions.language-matrix.enable = true;
          };
        }
        {
          config.presets.ci.github_actions.language-matrix = extra;
        }
        (stdlib.devenv.load { })
      ];
    }).config;
  generated =
    cfg: path:
    (lib.findFirst (g: g.path == path) {
      source.text = "";
    } cfg.stdlib.generated).source.text;
  cells = cfg: cfg.stdlib.markers.ciMatrixPlan.jobs.python.cells;
  defaults = eval { };
  arm = eval {
    arches = [ "aarch64" ];
    fixtures = [
      "none"
      "postgres"
      "postgres"
    ];
    strategy = {
      failFast = true;
      maxParallel = 2;
    };
  };
  custom = eval {
    runnerProfiles = stdlib.ci.runners.profilesFor [
      "ubuntu-2404-x86_64"
      "ubuntu-2604-x86_64"
    ];
    fixtures = [ "cache" ];
    fixtureProfiles.cache.services.redis.enable = true;
    expansionProfile = "pr";
  };
  unknown = eval { fixtures = [ "missing" ]; };
  limited = eval { strategy.maxCells = 1; };
in
{
  testCiLanguageMatrixPresetDimensions = {
    expr = {
      defaultRunners = defaults.stdlib.markers.ciMatrix.runners;
      defaultFixtures = map (c: c ? fixture) (cells defaults);
      armRunners = arm.stdlib.markers.ciMatrix.runners;
      armFixtures = lib.unique (map (c: c.fixture) (cells arm));
      armCells = lib.length (cells arm);
      armWorkflow =
        let
          yml = generated arm ".github/workflows/test.yml";
        in
        {
          arm = contains "ubuntu-24.04-arm" yml;
          postgres = contains "--option services.postgres.enable:bool true" yml;
          fixtureArgs = contains "devenv\${{ matrix.fixture_args }}" yml;
          failFast = contains "fail-fast: true" yml;
          parallel = contains "max-parallel: 2" yml;
        };
      actionlint = contains "ubuntu-26.04-arm" (generated arm ".github/actionlint.yaml");
      customRunners = custom.stdlib.markers.ciMatrix.runners;
      customFixture = map (c: c.fixture_args) (cells custom);
      unknownFails = !(builtins.tryEval (builtins.deepSeq (cells unknown) true)).success;
      limitFails = !(builtins.tryEval (builtins.deepSeq (cells limited) true)).success;
    };
    expected = {
      defaultRunners = [
        "ubuntu-24.04"
        "ubuntu-26.04"
      ];
      defaultFixtures = [
        false
        false
      ];
      armRunners = [
        "ubuntu-24.04-arm"
        "ubuntu-26.04-arm"
      ];
      armFixtures = [
        "none"
        "postgres"
      ];
      armCells = 4;
      armWorkflow = {
        arm = true;
        postgres = true;
        fixtureArgs = true;
        failFast = true;
        parallel = true;
      };
      actionlint = true;
      customRunners = [ "ubuntu-26.04" ];
      customFixture = [ " --option services.redis.enable:bool true" ];
      unknownFails = true;
      limitFails = true;
    };
  };
}
