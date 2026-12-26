# devenv declares git-hooks as a submodule option.
{ lib, stdlib, ... }:
let
  root = ../../../../../..;
  host = import (root + "/tests/lib/devenv-host.nix") { inherit lib stdlib; };
  hostWithoutHooks = {
    options = removeAttrs host.options [ "git-hooks" ];
  };
  eval =
    enabled: runTestHooks:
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
        hostWithoutHooks
        {
          options.git-hooks = lib.mkOption {
            type = lib.types.submodule {
              freeformType = lib.types.lazyAttrsOf lib.types.anything;
              options.enable = lib.mkOption {
                type = lib.types.bool;
                default = false;
              };
            };
            default = { };
          };
          config = {
            git-hooks.enable = enabled;
            tasks."devenv:git-hooks:run".exec = "prek run --all-files";
            presets.ci.github_actions.language-matrix = {
              enable = true;
              inherit runTestHooks;
            };
          };
        }
        (stdlib.devenv.load { })
      ];
    }).config;
  result =
    enabled: runTestHooks:
    let
      cfg = eval enabled runTestHooks;
    in
    {
      exec = cfg.tasks."devenv:git-hooks:run".exec;
      lintRunsHooks = lib.elem "devenv:git-hooks:run" cfg.tasks."ci:language-matrix-lint".after;
    };
in
{
  testCiLanguageMatrixHooksWithDevenvSubmodule = {
    expr = {
      local = result true true;
      cell = result true false;
      disabled = result false true;
    };
    expected = {
      local = {
        exec = "prek run --all-files";
        lintRunsHooks = true;
      };
      cell = {
        exec = ''echo "Git hooks run in the lint job."'';
        lintRunsHooks = true;
      };
      disabled = {
        exec = "prek run --all-files";
        lintRunsHooks = false;
      };
    };
  };
}
