# The preset declaration contract: identity and path segments, declaration
# shapes, field semantics, and the registry/cardinality check. Uses the mock
# framework only; real leaves stay in their owner suites.
{ lib, ... }:
let
  devenvLoad = import ../../../stdlib/devenv.nix { inherit lib; };
  presetLib = import ../../../stdlib/preset.nix { inherit lib; };
  categoryPolicy = import ../../../stdlib/category-policy.nix { inherit lib; };
  toolLib = import ../../../stdlib/tool.nix { inherit lib; };
  mock = import ../../lib/mock-framework.nix { inherit lib; };
  shapes = ../../fixtures/preset-shapes;

  freeform = lib.types.submodule {
    freeformType = lib.types.lazyAttrsOf lib.types.anything;
  };

  # Same host shape as presets-devenv.nix: just what the loader's modules write.
  fixtureOptions = {
    name = lib.mkOption {
      type = lib.types.str;
      default = "fixture";
    };
    languages = lib.mkOption {
      type = freeform;
      default = { };
    };
    demo = lib.mkOption {
      type = freeform;
      default = { };
    };
    services.postgres.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
    };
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
    warnings = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };
    enterShell = lib.mkOption {
      type = lib.types.lines;
      default = "";
    };
    git-hooks.hooks = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = { };
    };
    files = lib.mkOption {
      type = lib.types.attrsOf freeform;
      default = { };
    };
    scripts = lib.mkOption {
      type = lib.types.attrsOf freeform;
      default = { };
    };
  };

  evalModules =
    extra:
    lib.evalModules {
      modules = [
        { _module.args.pkgs = { }; }
        {
          options = fixtureOptions;
          config = extra;
        }
      ]
      ++ devenvLoad.modulesFor mock.loadArgs;
    };

  eval = extra: (evalModules extra).config;
  evalOptions = extra: (evalModules extra).options;

  # Force one realize result: tryEval alone would stop at the lazy attrset.
  realizes =
    args:
    let
      decision = presetLib.realize args;
      result = [
        decision.triggered
        decision.applied
        decision.inert
        decision.warnings
        decision.assertions
        decision.includeTools
      ];
    in
    (builtins.tryEval (builtins.deepSeq result result)).success;

  throws = f: !(builtins.tryEval (builtins.deepSeq f f)).success;
in
{
  # Identity is the file location attrpath, and one segment is one level.
  testPresetPathSegmentsAreUnambiguous = {
    expr = {
      segments = presetLib.normalizePath [
        "python"
        "lint"
        "ruff"
      ];
      single = presetLib.normalizePath "ruff";
      dottedString = throws (presetLib.normalizePath "python.lint.ruff");
      dottedSegment = throws (presetLib.normalizePath [ "python.lint" ]);
      emptySegment = throws (presetLib.normalizePath [ "" ]);
      emptyList = throws (presetLib.normalizePath [ ]);
      nonString = throws (presetLib.normalizePath [ 1 ]);
    };
    expected = {
      segments = [
        "python"
        "lint"
        "ruff"
      ];
      single = [ "ruff" ];
      # The string form is one undotted leaf name, never a dotted path.
      dottedString = true;
      dottedSegment = true;
      emptySegment = true;
      emptyList = true;
      nonString = true;
    };
  };

  # A file stem with a dot is one segment holding a dot: ambiguous with a
  # nested id, so the location itself is rejected.
  testPresetDottedFileStemIsRejected = {
    expr = throws (devenvLoad.declsOf [ (shapes + "/dotted-name/shapes") ] { });
    expected = true;
  };

  # An empty segment in the location (a file named `.nix`) is rejected too.
  testPresetEmptyFileStemIsRejected = {
    expr = throws (devenvLoad.declsOf [ (shapes + "/empty-name/shapes") ] { });
    expected = true;
  };

  # A declared path is normalized like the location it must equal.
  testPresetDeclaredPathIsNormalized = {
    expr = throws (devenvLoad.declsOf [ (shapes + "/path-dotted/shapes") ] { });
    expected = true;
  };

  # A disabled preset evaluates none of when / tools / requires.
  testPresetDisabledEvaluatesNothing = {
    expr = realizes {
      name = "demo.off";
      enable = false;
      when = throw "when forced";
      tools = throw "tools forced";
      requires = throw "requires forced";
    };
    expected = true;
  };

  # Nothing selected and nothing required: a triggered preset applies.
  testPresetBareDeclarationApplies = {
    expr =
      let
        decision = presetLib.realize {
          name = "demo.bare";
          when = false;
        };
      in
      {
        inherit (decision) triggered applied inert;
        bareApplied = (presetLib.realize { name = "demo.bare"; }).applied;
        boolWhen =
          (presetLib.realize {
            name = "demo.bool";
            when = true;
          }).triggered;
      };
    expected = {
      triggered = false;
      applied = false;
      inert = true;
      bareApplied = true;
      boolWhen = true;
    };
  };

  # requires entries are { assertion; message; }: a malformed entry is an
  # error, not a silently failed requirement with a generic message.
  testPresetRequiresShapeIsValidated = {
    expr = {
      # Non-strict on purpose: a malformed entry is an error, not a warning.
      notAnAttrset = throws (
        presetLib.realize {
          name = "demo.req";
          strict = false;
          requires = [ true ];
        }
      );
      missingAssertion = throws (
        presetLib.realize {
          name = "demo.req";
          strict = false;
          requires = [ { message = "no assertion"; } ];
        }
      );
      nonStringMessage = throws (
        presetLib.realize {
          name = "demo.req";
          strict = false;
          requires = [
            {
              assertion = true;
              message = 1;
            }
          ];
        }
      );
      nonBoolAssertion = throws (
        presetLib.realize {
          name = "demo.req";
          strict = false;
          requires = [
            {
              assertion = "yes";
              message = "must be bool";
            }
          ];
        }
      );
      functionReturnsNonBool = throws (
        presetLib.realize {
          name = "demo.req";
          cfg = { };
          strict = false;
          requires = [
            {
              assertion = _: "yes";
              message = "must be bool";
            }
          ];
        }
      );
      missingMessage = throws (
        presetLib.realize {
          name = "demo.req";
          strict = false;
          requires = [ { assertion = true; } ];
        }
      );
      functionAssertion = realizes {
        name = "demo.req";
        cfg = {
          demo = true;
        };
        requires = [
          {
            assertion = cfg: cfg.demo or false;
            message = "demo required";
          }
        ];
      };
      validEntry =
        (presetLib.realize {
          name = "demo.req";
          requires = [
            {
              assertion = true;
              message = "ok";
            }
          ];
        }).applied;
    };
    expected = {
      notAnAttrset = true;
      missingAssertion = true;
      nonStringMessage = true;
      nonBoolAssertion = true;
      functionReturnsNonBool = true;
      missingMessage = true;
      functionAssertion = true;
      validEntry = true;
    };
  };

  # A string categoryPolicy names a policy: a typo fails instead of silently
  # unbinding the preset (no when inheritance, no category requires).
  testPresetUnknownCategoryPolicyIsRejected = {
    expr = {
      known =
        (categoryPolicy.bindPreset {
          path = [
            "python"
            "lint"
            "ruff"
          ];
          policy = "python";
        }).policy.id;
      unknown = throws (
        categoryPolicy.bindPreset {
          path = [
            "cache"
            "mr-boxington"
          ];
          policy = "pythn";
        }
      );
      unbound =
        (categoryPolicy.bindPreset {
          path = [
            "cache"
            "mr-boxington"
          ];
          policy = false;
        }).when
          { };
      badType = throws (
        categoryPolicy.bindPreset {
          path = [
            "cache"
            "mr-boxington"
          ];
          policy = true;
        }
      );
    };
    expected = {
      known = "python";
      unknown = true;
      unbound = true;
      badType = true;
    };
  };

  # defaultEnable is the enable default; strict defaults to the global knob
  # and a per-preset value wins.
  testPresetDefaultEnableAndStrictDefaults = {
    expr =
      let
        options = evalOptions { };
        off = eval { };
        globalOff = eval { presets.strict = false; };
        perPresetOn = eval {
          presets.strict = false;
          presets.demo.opt-in.strict = true;
        };
      in
      {
        enableDefaultOn = options.presets.python.lint.mock-ruff.enable.default;
        enableDefaultOff = options.presets.demo.opt-in.enable.default;
        strictGlobalDefault = options.presets.strict.default;
        strictInherited = off.presets.demo.opt-in.strict;
        strictGlobalOff = globalOff.presets.demo.opt-in.strict;
        strictPerPresetWins = perPresetOn.presets.demo.opt-in.strict;
      };
    expected = {
      enableDefaultOn = true;
      enableDefaultOff = false;
      strictGlobalDefault = true;
      strictInherited = true;
      strictGlobalOff = false;
      strictPerPresetWins = true;
    };
  };

  # result is internal: the report reads it, consumers do not set it.
  testPresetResultIsInternal = {
    expr = (evalOptions { }).presets.demo.opt-in.result.internal;
    expected = true;
  };

  # project applies only when the preset applies; a failed requirement under
  # non-strict leaves it inert with a warning and no payload.
  testPresetProjectAppliesOnlyWhenApplied = {
    expr =
      let
        cfg = eval {
          presets.demo.required-project.enable = true;
          presets.demo.required-project.strict = false;
        };
        off = eval { };
      in
      {
        marker = cfg.stdlib.markers.requiredProject or false;
        applied = cfg.presets.demo.required-project.result.applied;
        inert = cfg.presets.demo.required-project.result.inert;
        warned = lib.any (w: lib.hasInfix "always unmet" w) cfg.warnings;
        notTriggered = off.stdlib.markers.requiredProject or false;
      };
    expected = {
      marker = false;
      applied = false;
      inert = true;
      warned = true;
      notTriggered = false;
    };
  };

  # module is imported whether or not the preset applies (it declares options
  # or config), unlike project.
  testPresetModuleImportsRegardlessOfApplied = {
    expr =
      let
        off = eval { };
        on = eval { presets.demo.opt-in-module.enable = true; };
      in
      {
        offEnable = off.presets.demo.opt-in-module.enable;
        onEnable = on.presets.demo.opt-in-module.enable;
        offMarker = off.stdlib.markers.optInModule or false;
        onMarker = on.stdlib.markers.optInModule or false;
      };
    expected = {
      offEnable = false;
      onEnable = true;
      offMarker = false;
      onMarker = true;
    };
  };

  # presets.strict = false is a hard veto: a preset set to strict = true
  # still only warns.
  testPresetGlobalStrictIsAVeto = {
    expr =
      let
        cfg = eval {
          presets.strict = false;
          presets.demo.required-project.enable = true;
          presets.demo.required-project.strict = true;
        };
        result = cfg.presets.demo.required-project.result;
      in
      {
        inherit (result) applied inert;
        warned = lib.any (w: lib.hasInfix "always unmet" w) cfg.warnings;
      };
    expected = {
      applied = false;
      inert = true;
      warned = true;
    };
  };

  # One preset selecting two tools of an exactly-one category fails, using
  # the caller's discovered tools (the mock terminal tools).
  testRegistryRejectsTwoToolsInExclusiveCategory = {
    expr =
      !(builtins.tryEval (
        builtins.length (eval { presets.demo.two-terminals.enable = true; }).assertions
      )).success;
    expected = true;
  };

  # Non-strict: warn, inert, and enable neither tool.
  testRegistryNonStrictWarnsAndEnablesNothing = {
    expr =
      let
        cfg = eval {
          presets.demo.two-terminals.enable = true;
          presets.demo.two-terminals.strict = false;
        };
        result = cfg.presets.demo.two-terminals.result;
      in
      {
        inherit (result) applied inert;
        tools = result.includeTools;
        warned = lib.any (w: lib.hasInfix "category terminal" w) cfg.warnings;
        # mock-term is on by its own default; mock-alt is off, and the inert
        # preset enables neither.
        altEnabled = cfg.tools.mock-alt.enable;
      };
    expected = {
      applied = false;
      inert = true;
      tools = [ ];
      warned = true;
      altEnabled = false;
    };
  };

  # The pure helper takes the caller's registry entries: without them, tools
  # this module does not know are invisible to the cardinality check.
  testRegistryTakesRegisteredTools = {
    expr =
      let
        refs = toolLib.refsFromPaths [
          [
            "terminal"
            "mock-term"
          ]
          [
            "terminal"
            "mock-alt"
          ]
        ];
        args = {
          name = "demo.two";
          tools = [
            refs.terminal.mock-term
            refs.terminal.mock-alt
          ];
        };
        registered = [
          {
            name = "mock-term";
            category = "terminal";
          }
          {
            name = "mock-alt";
            category = "terminal";
          }
        ];
        loose = presetLib.realize (
          args
          // {
            registeredTools = registered;
            strict = false;
          }
        );
      in
      {
        withoutRegistered = realizes args;
        withRegistered = realizes (args // { registeredTools = registered; });
        # Non-strict: the failure is the cardinality check (it names the
        # category), not an unknown argument, and the preset is inert.
        inherit (loose) applied inert;
        warned = lib.any (w: lib.hasInfix "category terminal" w) loose.warnings;
        # A caller tool under a category this tree does not know is skipped,
        # not an error (live-discovered languages).
        unknownCategory = realizes {
          name = "demo.unknown";
          tools = [ (toolLib.mkRef [ "newlang-lint" ]) ];
          registeredTools = [
            {
              name = "newlang-lint";
              category = "lang.newlang.linters";
            }
          ];
        };
      };
    expected = {
      withoutRegistered = true;
      withRegistered = false;
      applied = false;
      inert = true;
      warned = true;
      unknownCategory = true;
    };
  };

  # The registry resolves against the merged category tree, not the pin
  # snapshot: a category the caller overlays gets the cardinality check.
  # The loader's preset registry resolves against the merged category tree,
  # not the pin snapshot: a category the caller overlays gets the cardinality
  # check, so a two-tool preset there warns and goes inert instead of
  # applying and failing the merged-set assertion later.
  testRegistryUsesMergedCategories = {
    expr =
      let
        mergedRoot = ../../fixtures/preset-merged-categories;
        modulesFor =
          categories:
          devenvLoad.modulesFor {
            categoryRoots = [ (mergedRoot + "/presets/demo") ];
            tools = [ (mergedRoot + "/tools") ];
            inherit categories;
          };
        evalWith =
          categories: extra:
          (lib.evalModules {
            modules = [
              { _module.args.pkgs = { }; }
              {
                options = fixtureOptions;
                config = extra;
              }
            ]
            ++ modulesFor categories;
          }).config;
        overlay = {
          rnd = {
            cardinality = "exactly-one";
          };
        };
        loose = evalWith overlay {
          presets.demo.overlay-pair.enable = true;
          presets.demo.overlay-pair.strict = false;
        };
        result = loose.presets.demo.overlay-pair.result;
      in
      {
        inherit (result) applied inert;
        warned = lib.any (w: lib.hasInfix "category rnd" w) loose.warnings;
        tools = result.includeTools;
        # Inert enables neither tool.
        a = loose.tools.mock-a.enable;
        b = loose.tools.mock-b.enable;
        strictThrows =
          throws
            (evalWith overlay { presets.demo.overlay-pair.enable = true; }).presets.demo.overlay-pair.result;
      };
    expected = {
      applied = false;
      inert = true;
      warned = true;
      tools = [ ];
      a = false;
      b = false;
      strictThrows = true;
    };
  };

  # A node's multiCardinality relaxes its exclusive upper bound: the harness
  # node is exactly-one with any-of as the multi cardinality.
  testRegistryMultiCardinalityRelaxesExclusive = {
    expr =
      let
        mkLib =
          multi:
          import ../../../stdlib/preset.nix {
            inherit lib;
            categories = import ../../../stdlib/categories.nix {
              inherit lib;
              overlayTree = {
                rnd = {
                  cardinality = "exactly-one";
                  tools = [ ];
                  children = { };
                }
                // lib.optionalAttrs multi { multiCardinality = "any-of"; };
              };
            };
          };
        args = {
          name = "demo.multi";
          tools = [
            [
              "rnd"
              "a"
            ]
            [
              "rnd"
              "b"
            ]
          ];
          registeredTools = [
            {
              name = "a";
              category = "rnd";
            }
            {
              name = "b";
              category = "rnd";
            }
          ];
        };
        multi = (mkLib true).realize args;
        cfg = eval { presets.demo.two-harness.enable = true; };
        result = cfg.presets.demo.two-harness.result;
      in
      {
        inherit (multi) applied;
        tools = multi.includeTools;
        # Negative control: without multiCardinality the same selection fails.
        plainThrows = throws ((mkLib false).realize args);
        harnessApplied = result.applied;
        # No harness tool root is loaded, so nothing is wired.
        harnessOption = cfg.tools ? opencode;
      };
    expected = {
      applied = true;
      tools = [
        "a"
        "b"
      ];
      plainThrows = true;
      harnessApplied = true;
      harnessOption = false;
    };
  };
}
