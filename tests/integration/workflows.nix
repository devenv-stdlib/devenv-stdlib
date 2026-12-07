# Generated workflow fixtures for actionlint and act. Runtime nix-build only.
{
  pkgs ? import <nixpkgs> { },
}:
let
  inherit (pkgs) lib;
  versions = import ../../stdlib/versions.nix { inherit lib; };
  gha = (import ../../stdlib/ci { inherit lib; }).backends.github_actions;
  render = args: gha.render (versions.languageMatrixPlan args);
  matrixShapes = import ./matrix-shapes.nix { inherit lib; };
  advisories = import ../../presets/ci/github_actions/advisories/_workflow-text.nix { inherit lib; };
  write = name: text: pkgs.writeText name text;
  language = [
    {
      name = "empty.yml";
      path = write "empty.yml" (render { });
    }
    {
      name = "python.yml";
      path = write "python.yml" (render {
        pythonOn = true;
        python = versions.emptyPython // {
          min = "3.12";
          max = "3.13";
        };
      });
    }
    {
      name = "rust.yml";
      path = write "rust.yml" (render {
        rustOn = true;
        rust = versions.emptyRust // {
          min = "1.80.0";
        };
      });
    }
    {
      name = "go.yml";
      path = write "go.yml" (render {
        goOn = true;
        go = versions.emptyGo // {
          min = "1.22.0";
        };
      });
    }
    {
      name = "javascript.yml";
      path = write "javascript.yml" (render {
        javascriptOn = true;
        javascript = versions.emptyJavascript // {
          runtimes = [ "deno" ];
          deno = versions.emptyPolicy // {
            min = "2.1.0";
          };
        };
      });
    }
  ];
  # Skip language-python / empty-default: already covered as python.yml / empty.yml.
  extraNames = lib.filter (
    n: n != "language-python" && n != "empty-default"
  ) matrixShapes.actionlintNames;
  extra = map (name: {
    name = "matrix-${name}.yml";
    path = write "matrix-${name}.yml" matrixShapes.fixtures.${name};
  }) extraNames;
  # Workflows that opt-in CI presets write, with their default settings.
  presets = [
    {
      name = "advisories.yml";
      path = write "advisories.yml" (
        advisories.workflowText {
          schedule = "23 4 * * *";
          excludes = [ ];
        }
      );
    }
  ];
in
assert matrixShapes.ok;
pkgs.linkFarm "workflow-fixtures" (language ++ extra ++ presets)
