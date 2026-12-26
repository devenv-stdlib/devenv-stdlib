# The dogfood baseline enables dura; its version probe remains opt-in.
{ lib, ... }:
let
  stdlib = import <devenv4monorepo/stdlib> { inherit lib; };
  host = import <devenv4monorepo/tests/lib/devenv-host.nix> { inherit lib stdlib; };
  dura =
    (builtins.derivation {
      name = "fake-dura";
      system = builtins.currentSystem;
      builder = "/bin/sh";
    })
    // {
      meta.mainProgram = "dura";
    };
  eval =
    fixture: config:
    (lib.evalModules {
      modules = [
        {
          _module.args.pkgs = {
            inherit dura;
            runCommandLocal =
              name: _env: _script:
              if fixture == null then throw "unexpected version probe: ${name}" else ./. + "/${fixture}";
          };
        }
        host
        { inherit config; }
        (stdlib.devenv.load { presets = [ <devenv4monorepo/bundle> ]; })
      ];
    }).config;
  result =
    fixture: config:
    let
      cfg = eval fixture config;
    in
    {
      enabled = cfg.tools.dura.enable;
      exec = cfg.stdlib."assert".exec.enable;
      gates = lib.filter (a: lib.hasPrefix "stdlib.assert.minVersion:" a.message) cfg.assertions;
      warnings = lib.filter (lib.hasPrefix "stdlib.assert.exec:") cfg.warnings;
    };
  enabled = {
    presets.project.baseline.enable = true;
  };
  probing = enabled // {
    stdlib."assert".exec.enable = true;
  };
in
{
  testDuraDefaultOffDoesNotProbe = {
    expr = result null { };
    expected = {
      enabled = false;
      exec = false;
      gates = [ ];
      warnings = [ ];
    };
  };

  testDuraPresetWarnsWhenExecOff = {
    expr = result null enabled;
    expected = {
      enabled = true;
      exec = false;
      gates = [ ];
      warnings = [
        (stdlib."assert".messages."MSG-EXEC-DISABLED".format {
          n = 1;
          names = "dura";
          docsUrl = stdlib."assert".messages.docsUrlExec;
        })
      ];
    };
  };

  testDuraCurrentVersionPasses = {
    expr = result "dura-current.txt" probing;
    expected = {
      enabled = true;
      exec = true;
      gates = [
        {
          assertion = true;
          message = "stdlib.assert.minVersion: tools.dura: installed 0.2.0 < minVersion 0.2.0";
        }
      ];
      warnings = [ ];
    };
  };

  testDuraOldVersionFails = {
    expr = (result "dura-old.txt" probing).gates;
    expected = [
      {
        assertion = false;
        message = "stdlib.assert.minVersion: tools.dura: installed 0.1.0 < minVersion 0.2.0";
      }
    ];
  };
}
