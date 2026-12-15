# Prebuilt wheel from PyPI (all runtime dependencies are in nixpkgs).
{ pkgs }:
pkgs.python3Packages.buildPythonPackage {
  pname = "specify-cli";
  version = "1.5.0";
  format = "wheel";
  src = pkgs.fetchurl {
    url = "https://files.pythonhosted.org/packages/81/db/19c1b555256e629c091ada019c1228df0154a7bfb2287223347a73f5abe6/specify_cli-1.5.0-py3-none-any.whl";
    hash = "sha256-EgsDZGRKptt6WyPow8bV4Gro1UeZfJSZ+/1WY1rf32s=";
  };
  doCheck = false;
  propagatedBuildInputs = with pkgs.python3Packages; [
    click
    json5
    lark
    mcp
    packaging
    pathspec
    pydantic
    pyyaml
    readchar
    rich
    typer
  ];
  meta.mainProgram = "specify";
}
