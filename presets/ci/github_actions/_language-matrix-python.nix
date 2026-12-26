# Selects the Python interpreter for a generated CI matrix cell.
{
  config,
  lib,
  options,
  pkgs ? { },
  ...
}:
let
  cfg = config.presets.ci.github_actions.language-matrix;
  runtime = cfg.pythonRuntime;
  version = cfg.pythonRuntimeVersion;
  active = runtime != null;
  cycle = lib.versions.majorMinor version;
  pypyName = "pypy${lib.replaceStrings [ "." ] [ "" ] cycle}";

  cpython =
    let
      input = config.lib.getInput {
        name = "nixpkgs-python";
        url = "github:cachix/nixpkgs-python";
        attribute = "languages.python.version";
        follows = [ "nixpkgs" ];
      };
      available = input.packages.${pkgs.stdenv.system} or { };
    in
    available.${version}
      or (throw "ci.github_actions.language-matrix: CPython ${version} is not available in the locked nixpkgs-python input");

  pypy =
    pkgs.${pypyName}
      or (throw "ci.github_actions.language-matrix: PyPy for Python ${cycle} is not available in nixpkgs (pkgs.${pypyName}); set supported.python to versions that have a PyPy package or remove pypy from supported.python.implementations");

  selected =
    if version == null then
      throw "ci.github_actions.language-matrix: pythonRuntime requires pythonRuntimeVersion"
    else if runtime == "cpython" then
      cpython
    else
      pypy;

  hasPythonPackage = lib.hasAttrByPath [ "languages" "python" "package" ] options;
in
{
  options.presets.ci.github_actions.language-matrix = {
    pythonRuntime = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.enum [
          "cpython"
          "pypy"
        ]
      );
      default = null;
      internal = true;
      description = "Python implementation installed by a generated CI matrix cell.";
    };
    pythonRuntimeVersion = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      internal = true;
      description = "Python version installed by a generated CI matrix cell.";
    };
  };

  config = lib.optionalAttrs hasPythonPackage {
    languages.python = lib.mkMerge [
      (lib.mkIf active {
        package = lib.mkForce selected;
      })
      (lib.mkIf (runtime == "cpython") {
        version = lib.mkForce version;
      })
    ];
  };
}
