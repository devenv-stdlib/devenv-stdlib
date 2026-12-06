# realize coverage: strict throw, strict=false inert warning, when=false quiet.
# Preset identity is nested attrpaths (presets.cache.mr-boxington), not flat strings.
{ lib, ... }:
let
  presetLib = import ../../../stdlib/preset.nix { inherit lib; };

  unmet = {
    name = "demo";
    requires = [
      {
        assertion = false;
        message = "demo requirement unmet";
      }
    ];
  };

  presets = presetLib.refsFromPaths [
    [
      "python"
      "lint"
      "ruff"
    ]
    [
      "cache"
      "mr-boxington"
    ]
  ];

in
{
  testPresetStrictThrows = {
    expr = {
      lenient = (presetLib.realize (unmet // { strict = false; })).inert;
      globalLenient = (presetLib.realize (unmet // { globalStrict = false; })).inert;
      threw = !(builtins.tryEval (presetLib.realize unmet).applied).success;
    };
    expected = {
      lenient = true;
      globalLenient = true;
      threw = true;
    };
  };

  testPresetStrictFalseWarnsAndInert = {
    expr =
      let
        result = presetLib.realize (unmet // { strict = false; });
      in
      {
        inherit (result)
          inert
          applied
          includeTools
          assertions
          ;
        warned = lib.any (text: lib.hasInfix "demo requirement unmet" text) result.warnings;
      };
    expected = {
      inert = true;
      applied = false;
      includeTools = [ ];
      assertions = [ ];
      warned = true;
    };
  };

  testPresetWhenFalseIsInertWithoutWarning = {
    expr =
      let
        result = presetLib.realize {
          name = "demo.when";
          when = cfg: cfg.languages.python.enable or false;
          requires = [
            {
              assertion = false;
              message = "must not fire when the trigger is off";
            }
          ];
        };
      in
      {
        inherit (result)
          inert
          applied
          triggered
          warnings
          ;
      };
    expected = {
      inert = true;
      applied = false;
      triggered = false;
      warnings = [ ];
    };
  };

  testPresetAppliedIncludesTools = {
    expr =
      let
        toolLib = import ../../../stdlib/tool.nix { inherit lib; };
        tools = toolLib.refsFromPaths [
          [
            "python"
            "lint"
            "pyright"
          ]
        ];
        result = presetLib.realize {
          name = "python.type.pyright";
          tools = [ tools.python.lint.pyright ];
        };
      in
      {
        inherit (result) applied includeTools;
      };
    expected = {
      applied = true;
      includeTools = [ "pyright" ];
    };
  };

  testToolsRejectStringLiterals = {
    expr =
      let
        toolLib = import ../../../stdlib/tool.nix { inherit lib; };
        tools = toolLib.refsFromPaths [
          [
            "python"
            "lint"
            "pyright"
          ]
        ];
        bad = builtins.tryEval (presetLib.normalizeTool "pyright");
        good = presetLib.normalizeTool tools.python.lint.pyright;
      in
      {
        rejectsString = !bad.success;
        inherit (good) name path;
      };
    expected = {
      rejectsString = true;
      name = "pyright";
      path = [
        "python"
        "lint"
        "pyright"
      ];
    };
  };

  testRefsFromPathsAreAttrpaths = {
    expr = {
      ruff = presets.python.lint.ruff.path;
      mbx = presets.cache.mr-boxington.path;
    };
    expected = {
      ruff = [
        "python"
        "lint"
        "ruff"
      ];
      mbx = [
        "cache"
        "mr-boxington"
      ];
    };
  };
}
