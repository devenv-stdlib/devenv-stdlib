# Tool version gate wiring (#216): the minVersion assertion is emitted only for
# an enabled tool with exec asserts on, and never forces the probe otherwise.
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  toolLib = import ../../../stdlib/tool.nix { inherit lib; };
  messages = stdlib."assert".messages;

  freeform = lib.types.submodule {
    freeformType = lib.types.lazyAttrsOf lib.types.anything;
  };

  hostOptions = {
    packages = lib.mkOption {
      type = lib.types.listOf lib.types.anything;
      default = [ ];
    };
    tasks = lib.mkOption {
      type = freeform;
      default = { };
    };
    assertions = lib.mkOption {
      type = lib.types.listOf lib.types.anything;
      default = [ ];
    };
    stdlib."assert".exec.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
    };
  };

  hello =
    (builtins.derivation {
      name = "fake-hello";
      system = builtins.currentSystem;
      builder = "/bin/sh";
    })
    // {
      meta.mainProgram = "hello";
    };

  # runCommandLocal is stubbed with a fixture file: no build, and readFile
  # yields exactly what the fake CLI would have printed.
  fixtures = ../../fixtures/tool-version;
  pkgsFor = fixture: {
    inherit hello;
    runCommandLocal =
      _name: _env: _script:
      fixtures + "/${fixture}";
  };

  spec =
    extra:
    {
      name = "demo";
      category = "scanners";
      install = {
        kind = "nix";
        attr = "hello";
      };
      upgrade = "flake";
    }
    // extra;

  eval =
    {
      decl,
      pkgs,
      config,
    }:
    lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        {
          options = hostOptions;
          config = config // {
            tools.demo.enable = config.tools.demo.enable or true;
          };
        }
        (toolLib.moduleOf (toolLib.fromDeclaration "inline" decl))
      ];
    };

  evalTool = args: (eval args).config;

  # fromDeclaration keeps spec lazy; force it so meta errors are caught.
  specOk =
    decl:
    (builtins.tryEval (
      let
        d = toolLib.fromDeclaration "inline" decl;
      in
      builtins.deepSeq d.spec d.spec
    )).success;

  assertionsOf = args: (evalTool args).assertions;
  messageOf = args: map (a: a.message) (assertionsOf args);
  passedOf = args: map (a: a.assertion) (assertionsOf args);
in
{
  testGatePassesWhenCliAtLeastMin = {
    expr = passedOf {
      decl = spec { minVersion = "2.0.0"; };
      pkgs = pkgsFor "at-least.txt";
      config.stdlib."assert".exec.enable = true;
    };
    expected = [ true ];
  };

  testGateFailsWithLockedMessage = {
    expr = messageOf {
      decl = spec { minVersion = "2.0.0"; };
      pkgs = pkgsFor "below.txt";
      config.stdlib."assert".exec.enable = true;
    };
    expected = [
      (messages."MSG-MINVER".format {
        name = "demo";
        actual = "1.9.0";
        required = "2.0.0";
      })
    ];
  };

  testNoMinVersionEmitsNothingAndNeverProbes = {
    expr = assertionsOf {
      decl = spec { };
      pkgs = throw "probe forced";
      config = { };
    };
    expected = [ ];
  };

  testExecOffEmitsNothingAndNeverProbes = {
    expr = assertionsOf {
      decl = spec { minVersion = "2.0.0"; };
      pkgs = throw "probe forced";
      config = { };
    };
    expected = [ ];
  };

  testDisabledToolEmitsNothingAndNeverProbes = {
    expr = assertionsOf {
      decl = spec { minVersion = "2.0.0"; };
      pkgs = throw "probe forced";
      config = {
        tools.demo.enable = false;
        stdlib."assert".exec.enable = true;
      };
    };
    expected = [ ];
  };

  # No warn-only knob: the tool module declares only the enable option.
  testNoWarnKnob = {
    expr =
      builtins.attrNames
        (eval {
          decl = spec { };
          pkgs = pkgsFor "at-least.txt";
          config = { };
        }).options.tools.demo;
    expected = [ "enable" ];
  };

  # The gate lives on the tool, not the category node.
  testGateIsNotOnCategory = {
    expr = (stdlib.categories.resolve "scanners") ? version;
    expected = false;
  };

  testMinVersionRejectedOnProjectKind = {
    expr = specOk {
      name = "demo";
      category = "cache";
      install.kind = "project";
      minVersion = "2.0.0";
    };
    expected = false;
  };

  testMinVersionMustBeParseable = {
    expr = specOk (spec {
      minVersion = "not-a-version";
    });
    expected = false;
  };
}
