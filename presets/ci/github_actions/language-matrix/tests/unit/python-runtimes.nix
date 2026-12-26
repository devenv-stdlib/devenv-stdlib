# Generated Python cells select CPython or PyPy and install that interpreter.
{
  lib,
  stdlib,
  contains,
  ...
}:
let
  root = ../../../../../..;
  host = import (root + "/tests/lib/devenv-host.nix") { inherit lib stdlib; };
  pkg =
    name:
    derivation {
      inherit name;
      system = "x86_64-linux";
      builder = "/bin/sh";
    };
  cpython = pkg "cpython-3.11.9";
  pypy = pkg "pypy-3.11";
  local = pkg "local-python";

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
            stdenv.system = "x86_64-linux";
            pypy311 = pypy;
          };
        }
        host
        {
          options = {
            languages.python.package = lib.mkOption {
              type = lib.types.package;
              default = local;
            };
            languages.python.version = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
            };
            lib.getInput = lib.mkOption {
              type = lib.types.raw;
              default = _: {
                packages.x86_64-linux."3.11.9" = cpython;
              };
            };
          };
          config = {
            languages.python.enable = true;
            supported.python.min = "3.11.9";
            presets.python.supported.enable = true;
            presets.ci.github_actions.language-matrix.enable = true;
          };
        }
        { config = extra; }
        (stdlib.devenv.load { })
      ];
    }).config;

  runtime =
    name: version:
    eval {
      languages.python.package = local;
      presets.ci.github_actions.language-matrix.pythonRuntime = name;
      presets.ci.github_actions.language-matrix.pythonRuntimeVersion = version;
    };
  defaults = eval { };
  c = runtime "cpython" "3.11.9";
  p = runtime "pypy" "3.11.9";
  missing = runtime "pypy" "3.14.0";
  missingC = runtime "cpython" "3.14.0";
  both = eval {
    supported.python.implementations = [
      "cpython"
      "pypy"
      "cpython"
      "pypy"
    ];
  };
  workflow =
    (lib.findFirst (g: g.path == ".github/workflows/test.yml") {
      source.text = "";
    } both.stdlib.generated).source.text;
  fails = cfg: !(builtins.tryEval cfg.languages.python.package.name).success;
in
{
  testCiLanguageMatrixSelectsPythonRuntimes = {
    expr = {
      default = defaults.languages.python.package.name;
      cpython = c.languages.python.package.name;
      cpythonVersion = c.languages.python.version;
      pypy = p.languages.python.package.name;
      pypyVersion = p.languages.python.version;
      missingPyPy = fails missing;
      missingCPython = fails missingC;
      implementations = map (
        cell: cell.implementation
      ) both.stdlib.markers.ciMatrixPlan.jobs.python.cells;
      selectsRuntime = contains "--option presets.ci.github_actions.language-matrix.pythonRuntime:string \${{ matrix.implementation }}" workflow;
      selectsVersion = contains "--option presets.ci.github_actions.language-matrix.pythonRuntimeVersion:string \${{ matrix.version }}" workflow;
    };
    expected = {
      default = "local-python";
      cpython = "cpython-3.11.9";
      cpythonVersion = "3.11.9";
      pypy = "pypy-3.11";
      pypyVersion = null;
      missingPyPy = true;
      missingCPython = true;
      implementations = [
        "cpython"
        "cpython"
        "pypy"
        "pypy"
      ];
      selectsRuntime = true;
      selectsVersion = true;
    };
  };
}
