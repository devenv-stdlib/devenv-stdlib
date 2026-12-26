# Cross-layer composition through lib.devenv.load (X-01–X-05): each layer
# reports its own failures, and a correctly configured consumer passes all.
{ lib, stdlib, ... }:
let
  host = import ../lib/devenv-host.nix { inherit lib stdlib; };
  obligations = import ../../stdlib/obligations.nix { inherit lib; };
  inherit (stdlib.categories.policy) mkOverlayPolicy;
  fixtures = ../fixtures;
  skillsRoot = fixtures + "/skill-mandate/agents/skills";
  sort = lib.sort (a: b: a < b);

  hello =
    (builtins.derivation {
      name = "fake-hello";
      system = builtins.currentSystem;
      builder = "/bin/sh";
    })
    // {
      meta.mainProgram = "hello";
    };

  overlay = {
    tree.lang.python.cross = {
      cardinality = "zero-or-one";
      categoryPolicy = "cross-lab";
    };
    policies.cross-lab = mkOverlayPolicy {
      message = "cross-layer lab required";
      available = cfg: (cfg.env.CROSS_LAB or "") == "1";
    };
  };

  extra = {
    id = "acme.license";
    description = "license headers are checked";
  };

  baseArgs = {
    categories = overlay;
    tools = [ (fixtures + "/cross-layer/tools") ];
    obligations = [ extra ];
  };

  # Every pin obligation is met outside devenv unless a scenario removes it.
  metPolicy = lib.foldl' (
    acc: id:
    let
      parts = lib.splitString "." id;
    in
    lib.recursiveUpdate acc (
      lib.setAttrByPath [
        (builtins.elemAt parts 0)
        (builtins.elemAt parts 1)
      ] { providedBy = [ "covered by the cross-layer consumer" ]; }
    )
  ) { } obligations.ids;

  eval =
    {
      args ? baseArgs,
      version ? "at-least.txt",
      probe ? true,
      configs ? [ ],
    }:
    let
      pkgs = {
        inherit hello;
        runCommandLocal =
          name: _env: _script:
          if probe && name == "stdlib-min-version-probe" then
            fixtures + "/tool-version/${version}"
          else
            throw "unexpected command execution: ${name}";
      };
    in
    (lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        host
        {
          options.devenv.root = lib.mkOption {
            type = lib.types.str;
            default = toString (fixtures + "/skill-mandate");
          };
        }
        {
          config = {
            languages.python.enable = true;
            stdlib.skills.root = "agents/skills";
            env.CROSS_LAB = "1";
            stdlib.policy = metPolicy;
          };
        }
      ]
      ++ map (config: { inherit config; }) configs
      ++ [ (stdlib.devenv.load args) ];
    }).config;

  failed = cfg: sort (map (a: a.message) (lib.filter (a: !a.assertion) cfg.assertions));
  execWarnings = cfg: lib.filter (lib.hasPrefix "stdlib.assert.exec:") cfg.warnings;
  categoryMessages =
    messages:
    lib.filter (
      m:
      lib.hasPrefix "category " m
      || lib.hasPrefix "stdlib.categories" m
      || lib.hasPrefix "stdlib.assert.loader: categories" m
    ) messages;

  # Enabling Python warns about its unused linter category independently of
  # the other layers.
  unusedPythonLinters = "category lang.python.linters: available but unused (no enabled tool or applied preset under this category)";

  configCheck = port: {
    path = toString (fixtures + "/config-asserts/app.json");
    expect."server.port" = port;
  };
  configPath = toString (fixtures + "/config-asserts/app.json");

  disabledCommands = {
    stdlib."assert".exec.commands = [
      {
        name = "zeta";
        argv = [ "true" ];
      }
      {
        name = "alpha";
        argv = [ "false" ];
      }
    ];
  };
  disabledWarning = "stdlib.assert.exec: 2 command(s) configured but disabled (default off for security on a tempered codebase): alpha, zeta. Enable with stdlib.assert.exec.enable = true, devenv.local.nix, or STDLIB_ASSERT_EXEC_ENABLE=1. Why: https://devenv-stdlib.github.io/devenv-stdlib/#exec-asserts-and-tempered-codebases";

  execOn = {
    tools.cross-a.enable = true;
    stdlib."assert".exec.enable = true;
  };
in
{
  # X-01: exclusive category failure and an open obligation are separate rows.
  testX01CategoriesAndObligationsFailSeparately = {
    expr =
      let
        cfg = eval {
          probe = false;
          configs = [
            {
              tools.cross-a.enable = true;
              tools.cross-b.enable = true;
              stdlib.policy.docs.link-check.providedBy = lib.mkForce [ ];
            }
          ];
        };
        messages = failed cfg;
      in
      {
        count = builtins.length messages;
        categories = categoryMessages messages;
        obligations = map (m: lib.head (lib.splitString "\n" m)) (
          lib.filter (lib.hasPrefix "devenv-stdlib:") messages
        );
        namesOpenObligation = lib.any (lib.hasInfix "docs.link-check") messages;
        categoryMentionsObligation = lib.any (lib.hasInfix "docs.link-check") (categoryMessages messages);
      };
    expected = {
      count = 2;
      categories = [
        "stdlib.categories: category lang.python.cross: zero-or-one node allows at most one enabled tool (got 2: cross-a, cross-b)"
      ];
      obligations = [ "devenv-stdlib: 1 obligation is open." ];
      namesOpenObligation = true;
      categoryMentionsObligation = false;
    };
  };

  # X-02: missing skill and an old CLI fail together without category noise.
  testX02SkillsAndMinVersionFailSeparately = {
    expr =
      let
        cfg = eval {
          version = "below.txt";
          configs = [
            execOn
            { stdlib.skills.require = [ "not-installed" ]; }
          ];
        };
        baseline = eval {
          configs = [
            execOn
            { stdlib.skills.require = [ "writing-plans" ]; }
          ];
        };
      in
      {
        failed = failed cfg;
        categoryWarnings = categoryMessages cfg.warnings;
        baselineCategoryWarnings = categoryMessages baseline.warnings;
        baselineFailed = failed baseline;
        execWarnings = execWarnings cfg;
      };
    expected = {
      failed = sort [
        "stdlib.assert.minVersion: tools.cross-a: installed 1.9.0 < minVersion 2.0.0"
        "stdlib.skills: required skill not installed: not-installed (expected under ${toString skillsRoot}/<namespace>/not-installed)"
      ];
      categoryWarnings = [ unusedPythonLinters ];
      baselineCategoryWarnings = [ unusedPythonLinters ];
      baselineFailed = [ ];
      execWarnings = [ ];
    };
  };

  # X-03: a config error fails load while disabled exec only warns; neither
  # scenario runs a command.
  testX03ConfigErrorDominatesDisabledExec = {
    expr =
      let
        bad = eval {
          probe = false;
          configs = [
            disabledCommands
            { stdlib."assert".config = [ (configCheck 9090) ]; }
            { stdlib.policy.acme.license.providedBy = [ "external license check" ]; }
          ];
        };
        warnOnly = eval {
          probe = false;
          configs = [
            disabledCommands
            { stdlib."assert".config = [ (configCheck 8080) ]; }
            { stdlib.policy.acme.license.providedBy = [ "external license check" ]; }
          ];
        };
      in
      {
        bad = {
          failed = failed bad;
          warnings = execWarnings bad;
        };
        warnOnly = {
          failed = failed warnOnly;
          warnings = execWarnings warnOnly;
        };
      };
    expected = {
      bad = {
        failed = [ "stdlib.assert.config: ${configPath}: expected server.port = 9090, got 8080" ];
        warnings = [ disabledWarning ];
      };
      warnOnly = {
        failed = [ ];
        warnings = [ disabledWarning ];
      };
    };
  };

  # X-04: Form B policies and extra obligations append independently.
  testX04OverlayAndExtraObligationsCompose = {
    expr =
      let
        open = eval { probe = false; };
        on = eval {
          probe = false;
          configs = [ { tools.cross-a.enable = true; } ];
        };
        unavailable = eval {
          probe = false;
          configs = [
            {
              tools.cross-a.enable = true;
              env.CROSS_LAB = lib.mkForce "0";
            }
          ];
        };
        overlayOnly = eval {
          args = removeAttrs baseArgs [
            "obligations"
            "tools"
          ];
          probe = false;
        };
        obligationsOnly = eval {
          args = removeAttrs baseArgs [
            "categories"
            "tools"
          ];
          probe = false;
        };
        overridden = eval {
          probe = false;
          configs = [
            {
              tools.cross-a.enable = true;
              env.CROSS_LAB = lib.mkForce "0";
              stdlib.categories.policies.cross-lab.mode = "on";
            }
          ];
        };
      in
      {
        open = map (m: lib.head (lib.splitString "\n" m)) (failed open);
        openNamesExtra = lib.any (lib.hasInfix "acme.license") (failed open);
        on = failed on;
        unavailable = failed unavailable;
        overridden = failed overridden;
        obligation = on.stdlib.policy ? acme;
        overlayOnly = {
          failed = failed overlayOnly;
          obligation = overlayOnly.stdlib.policy ? acme;
        };
        obligationsOnly = {
          obligation = obligationsOnly.stdlib.policy ? acme;
          failed = map (m: lib.head (lib.splitString "\n" m)) (failed obligationsOnly);
        };
      };
    expected = {
      open = [ "devenv-stdlib: 1 obligation is open." ];
      openNamesExtra = true;
      on = [ ];
      unavailable = [
        "category cross-lab: cross-layer lab required (set stdlib.categories.policies.cross-lab.mode = \"on\" or stdlib.categories.policies.cross-lab.available = true)"
      ];
      overridden = [ ];
      obligation = true;
      overlayOnly = {
        failed = [ ];
        obligation = false;
      };
      obligationsOnly = {
        obligation = true;
        failed = [ "devenv-stdlib: 1 obligation is open." ];
      };
    };
  };

  testX04OverlayCollisionIsIndependent = {
    expr =
      builtins.length
        (stdlib.devenv.load (
          baseArgs
          // {
            categories = {
              policies.python = mkOverlayPolicy { };
            };
          }
        )).imports;
    expectedError = {
      type = "ThrownError";
      msg = "^stdlib[.]assert[.]loader: categories overlay collision: policy id python is a pin policy$";
    };
  };

  testX04ObligationCollisionIsIndependent = {
    expr =
      builtins.length
        (stdlib.devenv.load (
          baseArgs
          // {
            obligations = [ { id = "nix.format"; } ];
          }
        )).imports;
    expectedError = {
      type = "ThrownError";
      msg = "^stdlib[.]assert[.]loader: obligation id collides with pin: nix[.]format$";
    };
  };

  # X-05: every layer passes in one consumer, and its CI plan renders.
  testX05HappyPath = {
    expr =
      let
        cfg = eval {
          configs = [
            execOn
            {
              stdlib.skills.require = [ "writing-plans" ];
              stdlib.skills.requirePacks = [ "packs/present-pack" ];
              stdlib."assert".config = [ (configCheck 8080) ];
            }
          ];
        };
        idle = eval {
          probe = false;
          configs = [
            {
              tools.cross-b.enable = true;
              stdlib.policy.acme.license.providedBy = [ "external license check" ];
              stdlib.skills.require = [ "writing-plans" ];
              stdlib."assert".config = [ (configCheck 8080) ];
            }
          ];
        };
        versions = stdlib.versions { };
        plan = versions.languageMatrixPlan {
          pythonOn = cfg.languages.python.enable;
          python = versions.emptyPython // {
            min = "3.12";
          };
        };
        checked = stdlib."assert".ci.checkPlan { inherit plan; };
        yaml = stdlib.ci.backends.github_actions.render checked;
      in
      {
        failed = failed cfg;
        warnings =
          categoryMessages cfg.warnings
          ++ execWarnings cfg
          ++ lib.filter (lib.hasPrefix "devenv-stdlib:") cfg.warnings;
        tool = cfg.tools.cross-a.enable;
        nested = (stdlib.categories.resolve "lang.python") ? children;
        idle = {
          failed = failed idle;
          execEnabled = idle.stdlib."assert".exec.enable;
          warnings = execWarnings idle;
        };
        ciProblems = stdlib."assert".ci.planProblems { inherit plan; };
        rendered = lib.hasInfix "runs-on" yaml && lib.hasInfix "3.12" yaml;
      };
    expected = {
      failed = [ ];
      warnings = [ unusedPythonLinters ];
      tool = true;
      nested = true;
      idle = {
        failed = [ ];
        execEnabled = false;
        warnings = [ ];
      };
      ciProblems = [ ];
      rendered = true;
    };
  };
}
