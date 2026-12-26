# The framework catalog as the published loader returns it, the module
# modules/devenv.nix imports for `devenv shell`. Host options are the devenv
# surface that loader writes (assertions, enterShell, files, …). Forces
# preset realize.
{
  lib,
  ...
}:
let
  stdlib = import ../../stdlib { inherit lib; };
  pkgs = throw "devenv-shell test must not force pkgs";
  supported = stdlib.devenvSupported;
  enableOpt = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
    };
  };
  host = {
    options = {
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
      name = lib.mkOption {
        type = lib.types.str;
        default = "devenv-shell";
      };
      packages = lib.mkOption {
        type = lib.types.listOf lib.types.raw;
        default = [ ];
      };
      env = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        default = { };
      };
      scripts = lib.mkOption {
        type = lib.types.lazyAttrsOf lib.types.anything;
        default = { };
      };
      files = lib.mkOption {
        type = lib.types.lazyAttrsOf lib.types.anything;
        default = { };
      };
      git-hooks = lib.mkOption {
        type = lib.types.lazyAttrsOf lib.types.anything;
        default = { };
      };
      treefmt = lib.mkOption {
        type = lib.types.lazyAttrsOf lib.types.anything;
        default = { };
      };
      processes = lib.mkOption {
        type = lib.types.lazyAttrsOf lib.types.anything;
        default = { };
      };
      # modules/linters (through load) overrides devenv:treefmt:run.
      tasks = lib.mkOption {
        type = lib.types.lazyAttrsOf lib.types.anything;
        default = { };
      };
      # rust.mold is upstream rust's linker option, written by presets.rust.mold.
      languages = lib.genAttrs supported.languages (_: enableOpt) // {
        rust = enableOpt // {
          mold = enableOpt;
        };
      };
      services = lib.genAttrs supported.services (_: enableOpt);
    };
  };
  cfg =
    (lib.evalModules {
      modules = [
        {
          _module.args.pkgs = pkgs;
        }
        host
        (stdlib.devenv.load { })
      ];
    }).config;
  # Same loader with typos on, to pin the generated formatter options.
  cfgTypos =
    (lib.evalModules {
      modules = [
        {
          _module.args.pkgs = pkgs;
        }
        host
        (stdlib.devenv.load { })
        { linters.typos.enable = true; }
      ];
    }).config;
  # The settings hatch cannot turn writing back on: the catalog's plain
  # `false` and a settings `true` are conflicting definitions.
  cfgTyposWrite =
    (lib.evalModules {
      modules = [
        {
          _module.args.pkgs = pkgs;
        }
        host
        (stdlib.devenv.load { })
        {
          linters.typos.enable = true;
          linters.typos.settings.autoFix = true;
        }
      ];
    }).config;
  cfgCustomSkills =
    (lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        host
        (stdlib.devenv.load { })
        { stdlib.skills.root = "./vendor/agent+(skills)/"; }
      ];
    }).config;

  excludedBy =
    c: path:
    lib.any (
      pattern:
      let
        full = if lib.hasSuffix "$" pattern then pattern else pattern + ".*";
      in
      builtins.match full path != null
    ) c.git-hooks.excludes;

  vendoredPaths = [
    ".agents/skills/acme/example/SKILL.md"
    ".cursor/skills/speckit-plan/SKILL.md"
    ".claude/skills/example/SKILL.md"
    ".codex/skills/example/SKILL.md"
    ".github/skills/example/SKILL.md"
    ".future-agent/skills/example/SKILL.md"
    ".opencode/commands/speckit.plan.md"
    ".claude/commands/opsx/propose.md"
    ".cursor/commands/opsx-propose.md"
    ".gemini/commands/speckit.plan.md"
    ".github/prompts/speckit.plan.prompt.md"
    ".github/agents/speckit.plan.agent.md"
    ".clinerules/workflows/opsx-propose.md"
    ".specify/templates/spec-template.md"
    "stdlib/gitignore/templates/example.txt"
  ];

  ownedPaths = [
    "README.md"
    "AGENTS.md"
    "docs/content/skills.md"
    "docs/skills/example/SKILL.md"
    ".agents/README.md"
    ".cursor/rules/documentation.mdc"
    ".claude/commands/release.md"
    ".github/pull_request_template.md"
    ".github/prompts/release.prompt.md"
    ".github/workflows/README.md"
    ".specify/memory/constitution.md"
    "specs/feature/spec.md"
    "openspec/specs/feature/spec.md"
    "vendor/agent+(skills)/example/SKILL.md"
  ];
in
{
  testHooksExcludeVendoredSkills = {
    expr = {
      excluded = lib.filter (excludedBy cfg) vendoredPaths;
      owned = lib.filter (excludedBy cfg) ownedPaths;
    };
    expected = {
      excluded = vendoredPaths;
      owned = [ ];
    };
  };

  testCustomSkillsRootIsExcluded = {
    expr = {
      hooks = map (excludedBy cfgCustomSkills) [
        "vendor/agent+(skills)/acme/example/SKILL.md"
        "vendor/agent+(skills)-notes/README.md"
        "vendor/agent+(skills)"
        "README.md"
      ];
      treefmt = lib.elem "vendor/agent+(skills)/*" cfgCustomSkills.treefmt.config.settings.global.excludes;
    };
    expected = {
      hooks = [
        true
        false
        false
        false
      ];
      treefmt = true;
    };
  };

  testTreefmtExcludesAgentSkills = {
    expr = lib.all (path: lib.elem path cfg.treefmt.config.settings.global.excludes) [
      ".*/skills/*"
      ".opencode/*"
      ".specify/scripts/*"
      ".specify/templates/*"
      ".specify/workflows/*"
      ".specify/integrations/*"
      "stdlib/gitignore/templates/*"
    ];
    expected = true;
  };

  testDevenvShellLoadsDefaultPresets = {
    expr = {
      mbxApplied = cfg.presets.cache.mr-boxington.result.applied;
      cleanerApplied = cfg.presets.cache.build-cleaner.result.applied;
      antiSlopApplied = cfg.presets.ci.github_actions.anti-slop.result.applied;
    };
    expected = {
      mbxApplied = false;
      cleanerApplied = false;
      antiSlopApplied = false;
    };
  };

  testDevenvShellDoesNotLoadRemovedPresetRoots = {
    expr = lib.filter (name: cfg.presets ? ${name}) [
      "ide"
      "host"
      "terminal"
    ];
    expected = [ ];
  };

  testTreefmtExcludesCopierAnswers = {
    expr = lib.all (path: lib.elem path cfg.treefmt.config.settings.global.excludes) [
      ".copier-answers*.yml"
      "**/.copier-answers*.yml"
    ];
    expected = true;
  };

  # typos must report, never rewrite: a rewrite can replace a valid identifier
  # with a dictionary word and leave the staged file corrupted. treefmt-nix
  # defaults autoFix to true, which adds --write-changes. This host fixture
  # models treefmt.config as lazyAttrsOf, not the treefmt-nix modules, so the
  # generated settings.formatter is not available here; pin the setting and
  # treat a missing value as treefmt-nix's true default.
  testTyposReportsWithoutWriting = {
    expr = cfgTypos.treefmt.config.programs.typos.autoFix or true;
    expected = false;
  };

  # linters.typos.settings is advertised as a merge, but autoFix cannot be
  # flipped back on: the plain `false` and the settings `true` conflict. Pin
  # the evaluation failure (tryEval catches the module-system throw).
  testTyposSettingsCannotEnableWriting = {
    expr =
      (builtins.tryEval (
        builtins.deepSeq cfgTyposWrite.treefmt.config.programs.typos.autoFix cfgTyposWrite.treefmt.config.programs.typos.autoFix
      )).success;
    expected = false;
  };
}
