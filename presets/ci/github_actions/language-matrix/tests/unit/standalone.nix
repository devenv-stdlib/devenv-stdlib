# CI matrix preset loaded without the language presets.
{
  lib,
  stdlib,
  contains,
  ...
}:
let
  root = ../../../../../..;
  loader = import (root + "/stdlib/devenv.nix") { inherit lib; };
  host = import (root + "/tests/lib/devenv-host.nix") { inherit lib stdlib; };
  eval =
    categories: extra:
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
          config = lib.recursiveUpdate {
            presets.ci.github_actions.language-matrix.enable = true;
          } extra;
        }
        {
          imports = loader.modulesFor {
            categoryRoots = map (c: root + "/presets/${c}") categories;
          };
        }
      ];
    }).config;
  jobs =
    cfg:
    let
      plan = cfg.stdlib.markers.ciMatrixPlan;
    in
    lib.attrNames plan.jobs;
  python = {
    languages.python.enable = true;
    supported.python.min = "3.12";
  };
  all = lib.recursiveUpdate python {
    languages.go.enable = true;
    languages.rust.enable = true;
    supported.go.min = "1.26";
    languages.typescript.enable = true;
    supported.rust.min = "1.85.0";
    supported.javascript.runtimes = [ "nodejs" ];
    supported.javascript.nodejs.min = "22";
  };
  standalone = eval [ "ci" ] python;
  full = [
    "ci"
    "python"
    "rust"
    "go"
    "javascript"
    "typescript"
  ];
in
{
  testCiLanguageMatrixStandaloneDeclaresSupported = {
    expr = {
      supported = lib.attrNames standalone.supported;
      jobs = jobs standalone;
      generated =
        contains "\n  python:"
          (lib.findFirst (g: g.path == ".github/workflows/test.yml") {
            source.text = "";
          } standalone.stdlib.generated).source.text;
      allJobs = jobs (eval [ "ci" ] all);
      excluded = jobs (
        eval [ "ci" ] (
          python
          // {
            stdlib.lang.python.ciMatrix = false;
          }
        )
      );
      partial = jobs (eval [ "ci" "python" ] all);
      loadedOptIn = jobs (eval full python);
      loaded = jobs (
        eval full (
          python
          // {
            presets.python.supported.enable = true;
          }
        )
      );
    };
    expected = {
      supported = [
        "go"
        "javascript"
        "python"
        "rust"
      ];
      jobs = [ "python" ];
      generated = true;
      allJobs = [
        "go"
        "javascript"
        "python"
        "rust"
      ];
      excluded = [ ];
      partial = [
        "go"
        "javascript"
        "rust"
      ];
      loadedOptIn = [ ];
      loaded = [ "python" ];
    };
  };
}
