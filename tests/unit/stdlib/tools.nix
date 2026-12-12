# Tool declaration / discover coverage against mock-framework tools only.
# Real tool inventories live in per-owner suites under tools/**/tests/unit.
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  devenvLoad = import ../../../stdlib/devenv.nix { inherit lib; };
  toolLib = import ../../../stdlib/tool.nix { inherit lib; };
  shapes = ../../fixtures/tool-shapes;
  mock = import ../../lib/mock-framework.nix { inherit lib; };
  discovered = stdlib.mkTool.specs (stdlib.discover [ mock.tools ]);
  byName = lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d) discovered);
  spec = name: byName.${name}.spec;
  names = lib.sort (a: b: a < b) (map (d: d.spec.name) discovered);
  byCategory =
    cat:
    lib.sort (a: b: a < b) (map (d: d.spec.name) (lib.filter (d: d.spec.category == cat) discovered));

  freeform = lib.types.submodule {
    freeformType = lib.types.lazyAttrsOf lib.types.anything;
  };

  # devenv options the loader and the mock tools write.
  hostOptions = {
    name = lib.mkOption {
      type = lib.types.str;
      default = "fixture";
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
  };

  evalWith =
    modules: extra:
    (lib.evalModules {
      modules = [
        {
          _module.args.pkgs = {
            hello = "hello-fixture";
            demo-bin = "demo-bin-fixture";
          };
        }
        {
          options = hostOptions;
          config = extra;
        }
      ]
      ++ modules;
    }).config;

  # The mock tools tree alone, lowered the way devenv.load lowers tools/.
  evalTools = evalWith (devenvLoad.modulesFor { tools = [ mock.tools ]; });

  # One inline declaration, for behaviour the mock tree does not carry.
  specOf = decl: (toolLib.fromDeclaration "inline" decl).spec;
  evalDeclaration = decl: evalWith [ (toolLib.moduleOf (toolLib.fromDeclaration "inline" decl)) ];

  demoNix =
    extra:
    {
      name = "demo";
      category = "profilers.cpu";
      install = {
        kind = "nix";
        attr = "hello";
      };
    }
    // extra;

  demoBinary =
    extra:
    {
      name = "demo";
      category = "cache";
      install = {
        kind = "binary";
        package = pkgs: pkgs.demo-bin;
      };
    }
    // extra;

  demoProject = {
    name = "demo";
    category = "cache";
    install.kind = "project";
  };

  # A host declaring one skill option, for requiresSkills.
  skillHost = _: {
    options.skills.demo-skill.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
    };
  };

  enabledTools =
    cfg: lib.sort (a: b: a < b) (lib.attrNames (lib.filterAttrs (_: t: t.enable) cfg.tools));
in
{
  testStdlibTerminalCategoryExactlyOne = {
    expr = (stdlib.categories.resolve "terminal").cardinality;
    expected = "exactly-one";
  };

  testStdlibProfilerNodesAreBundles = {
    expr = {
      cpu = (stdlib.categories.resolve "profilers.cpu").cardinality;
      memory = (stdlib.categories.resolve "profilers.memory").cardinality;
    };
    expected = {
      cpu = "bundle";
      memory = "bundle";
    };
  };

  testMockDiscoverSkipsUnderscoreDirs = {
    expr = {
      inherit names;
      hasIgnored = byName ? "not-a-tool";
    };
    expected = {
      names = [
        "mock-alt"
        "mock-bash"
        "mock-check"
        "mock-cpu"
        "mock-ext"
        "mock-hist"
        "mock-ide"
        "mock-mem"
        "mock-mem-dep"
        "mock-prettier"
        "mock-pyright"
        "mock-ruff"
        "mock-rustfmt"
        "mock-term"
        "mock-zsh"
      ];
      hasIgnored = false;
    };
  };

  testMockNoToolUsesFlatProfilerCategory = {
    expr = lib.any (d: d.spec.category == "profilers") discovered;
    expected = false;
  };

  testStdlibUnknownCategoryRejected = {
    expr =
      (builtins.tryEval (
        stdlib.mkTool.meta {
          name = "nope";
          category = "cli.nope";
          install = {
            kind = "nix";
            attr = "hello";
          };
          upgrade = "flake";
        }
      )).success;
    expected = false;
  };

  testMockProfilerCategories = {
    expr = {
      cpu = byCategory "profilers.cpu";
      memory = byCategory "profilers.memory";
    };
    expected = {
      cpu = [ "mock-cpu" ];
      memory = [
        "mock-mem"
        "mock-mem-dep"
      ];
    };
  };

  testMockMemDepDependsOnMem = {
    expr = {
      inherit ((spec "mock-mem-dep")) category dependsOn;
      inherit ((spec "mock-mem-dep").install) attr;
    };
    expected = {
      category = "profilers.memory";
      dependsOn = [ "mock-mem" ];
      attr = "hello";
    };
  };

  testMockToolCategoriesAndInstallKinds = {
    expr = {
      term = (spec "mock-term").category;
      altDefault = (spec "mock-alt").defaultEnable;
      bash = (spec "mock-bash").category;
      hist = (spec "mock-hist").category;
      ide = {
        inherit ((spec "mock-ide")) category upgrade;
        inherit ((spec "mock-ide").install) kind;
        packageIsFn = builtins.isFunction (spec "mock-ide").install.package;
      };
      ext = {
        inherit ((spec "mock-ext")) upgrade;
        inherit ((spec "mock-ext").install)
          kind
          publisher
          extension
          registry
          ;
      };
    };
    expected = {
      term = "terminal";
      altDefault = false;
      bash = "shell";
      hist = "shell.history";
      ide = {
        category = "ide";
        upgrade = "self";
        kind = "binary";
        packageIsFn = true;
      };
      ext = {
        upgrade = "catalog";
        kind = "vscode-extension";
        publisher = "mock";
        extension = "mock-ext";
        registry = "open-vsx";
      };
    };
  };

  testMockProfilersOffByDefault = {
    expr = {
      cpu = (spec "mock-cpu").defaultEnable;
      mem = (spec "mock-mem").defaultEnable;
    };
    expected = {
      cpu = false;
      mem = false;
    };
  };

  testMockLangTools = {
    expr =
      let
        ruff = spec "mock-ruff";
      in
      {
        ruff = {
          inherit (ruff) category upgrade;
          inherit (ruff.install) kind;
        };
        prettier = (spec "mock-prettier").category;
        rustfmt = (spec "mock-rustfmt").category;
        check = (spec "mock-check").category;
      };
    expected = {
      ruff = {
        category = "lang.python.linters";
        kind = "project";
        upgrade = "none";
      };
      prettier = "lang.javascript.linters";
      rustfmt = "lang.rust.linters";
      check = "lang.python";
    };
  };

  testStdlibInstallKinds = {
    expr = stdlib.mkTool.installKinds;
    expected = [
      "nix"
      "catalog"
      "vscode-extension"
      "docker-image"
      "binary"
      "project"
    ];
  };

  # devenv.load builds a module for every discovered tool, whatever its install kind.
  testMockEveryToolIsDevenvModule = {
    expr =
      let
        cfg = evalTools { };
      in
      {
        declared = lib.sort (a: b: a < b) (lib.attrNames cfg.tools);
        enabled = enabledTools cfg;
        inherit (cfg) packages;
      };
    expected = {
      declared = names;
      enabled = [
        "mock-bash"
        "mock-ext"
        "mock-hist"
        "mock-ide"
        "mock-term"
      ];
      packages = [ ];
    };
  };

  # An install.kind = nix tool puts its package in the devenv shell, and
  # dependsOn enables the dependency in the same module set.
  testMockNixToolInstallsIntoShell = {
    expr =
      let
        cfg = evalTools { tools.mock-mem-dep.enable = true; };
      in
      {
        mem = cfg.tools.mock-mem.enable;
        inherit (cfg) packages;
        failed = lib.filter (a: !a.assertion) cfg.assertions;
      };
    expected = {
      mem = true;
      packages = [
        "hello-fixture"
        "hello-fixture"
      ];
      failed = [ ];
    };
  };

  testNixDeclarationProjectReplacesDefaultPackage = {
    expr =
      let
        decl = demoNix { project.enterShell = "echo demo"; };
        off = evalDeclaration decl { };
        on = evalDeclaration decl { tools.demo.enable = true; };
      in
      {
        offEnterShell = off.enterShell;
        onEnterShell = on.enterShell;
        onPackages = on.packages;
      };
    expected = {
      offEnterShell = "";
      onEnterShell = "echo demo";
      onPackages = [ ];
    };
  };

  testBinaryDeclarationInstallsIntoShell = {
    expr =
      let
        decl = demoBinary { };
      in
      {
        off = (evalDeclaration decl { }).packages;
        on = (evalDeclaration decl { tools.demo.enable = true; }).packages;
      };
    expected = {
      off = [ ];
      on = [ "demo-bin-fixture" ];
    };
  };

  testBinaryDeclarationProjectReplacesDefaultPackage = {
    expr =
      (evalDeclaration (demoBinary { project.enterShell = "echo demo"; }) {
        tools.demo.enable = true;
      }).packages;
    expected = [ ];
  };

  # The fields a tool file may declare. A change here is a change to the
  # public contract.
  testToolDeclarationFields = {
    expr = toolLib.declarationFields;
    expected = [
      "name"
      "category"
      "description"
      "install"
      "upgrade"
      "project"
      "tasks"
      "dependsOn"
      "requiresSkills"
      "provides"
      "defaultEnable"
      "categoryPolicy"
      "options"
      "imports"
      "gitignore"
      "minVersion"
    ];
  };

  testToolDeclarationUpgradeDefaultsByKind = {
    expr = {
      nix = (specOf (demoNix { })).upgrade;
      binary = (specOf (demoBinary { })).upgrade;
      project = (specOf demoProject).upgrade;
      explicit =
        (specOf (demoNix {
          upgrade = "self";
        })).upgrade;
      # Other kinds have no default: upgrade is required.
      catalog =
        (builtins.tryEval
          (specOf {
            name = "demo";
            category = "cache";
            install = {
              kind = "catalog";
              name = "demo";
            };
          }).upgrade
        ).success;
    };
    expected = {
      nix = "flake";
      binary = "self";
      project = "none";
      explicit = "self";
      catalog = false;
    };
  };

  testToolDeclarationUnknownFieldRejected = {
    expr = {
      typo = (builtins.tryEval (specOf (demoProject // { instal = { }; })).name).success;
      # `path` comes from the category and the name; a file cannot set it.
      path = (builtins.tryEval (specOf (demoProject // { path = [ "demo" ]; })).name).success;
      known = (builtins.tryEval (specOf (demoProject // { description = "ok"; })).name).success;
    };
    expected = {
      typo = false;
      path = false;
      known = true;
    };
  };

  testToolDescriptionReachesTheEnableOption = {
    expr =
      let
        option =
          decl:
          (lib.evalModules {
            modules = [
              { _module.args.pkgs = { }; }
              { options = hostOptions; }
              (toolLib.moduleOf (toolLib.fromDeclaration "inline" decl))
            ];
          }).options.tools.demo.enable.description;
      in
      {
        plain = option demoProject;
        described = option (demoProject // { description = "a demo"; });
      };
    expected = {
      plain = "Enable the demo tool (cache).";
      described = "Enable the demo tool (cache): a demo";
    };
  };

  # A tool file may be an attrset or a function of lib and stdlib. Its
  # project function can name stdlib too.
  testToolFileAsFunctionReceivesLibAndStdlib = {
    expr =
      let
        found = toolLib.specs [ (shapes + "/function.nix") ];
        cfg = evalWith (map toolLib.moduleOf found) { tools.shape-function.enable = true; };
      in
      {
        inherit ((builtins.head found).spec) name description;
        inherit (cfg) enterShell;
      };
    expected = {
      name = "shape-function";
      description = "sees lib and stdlib ${stdlib.apiVersion}";
      enterShell = "echo ${stdlib.version}";
    };
  };

  # Tool declarations receive the loaded catalog's skill refs.
  testToolFileReceivesSkillRefs = {
    expr =
      let
        refs = {
          demo-skill = {
            _type = "skill-ref";
            name = "demo-skill";
          };
        };
        found = toolLib.specsWith { skills = refs; } [ (shapes + "/requires-skill.nix") ];
      in
      (builtins.head found).spec.requiresSkills;
    expected = [ "demo-skill" ];
  };

  # Errors and option declarations name the tool file, not the loader.
  testToolModuleReportsItsFile = {
    expr =
      let
        file = shapes + "/function.nix";
      in
      (lib.evalModules {
        modules = [
          { _module.args.pkgs = { }; }
          { options = hostOptions; }
        ]
        ++ map toolLib.moduleOf (toolLib.specs [ file ]);
      }).options.tools.shape-function.enable.declarations == [ (toString file) ];
    expected = true;
  };

  testToolFileShapesRejected = {
    expr = {
      module = (builtins.tryEval (toolLib.specs [ (shapes + "/module.nix") ])).success;
      notAttrs = (builtins.tryEval (toolLib.specs [ (shapes + "/not-a-declaration.nix") ])).success;
    };
    expected = {
      module = false;
      notAttrs = false;
    };
  };

  testMockToolAttrpathsMirrorCategories = {
    expr =
      let
        refs = stdlib.mkTool.refsFromSpecs discovered;
      in
      {
        pyright = (spec "mock-pyright").path;
        ruff = (spec "mock-ruff").path;
        bash = (spec "mock-bash").path;
        hist = (spec "mock-hist").path;
        cpu = (spec "mock-cpu").path;
        ref = refs.python.lint.mock-pyright._ref.path;
      };
    expected = {
      pyright = [
        "python"
        "lint"
        "mock-pyright"
      ];
      ruff = [
        "python"
        "lint"
        "mock-ruff"
      ];
      bash = [
        "shell"
        "mock-bash"
      ];
      hist = [
        "shell"
        "history"
        "mock-hist"
      ];
      cpu = [
        "profilers"
        "cpu"
        "mock-cpu"
      ];
      ref = [
        "python"
        "lint"
        "mock-pyright"
      ];
    };
  };

  testStdlibBinaryApiExposesReleaseBuilders = {
    expr = {
      fromGithub = builtins.isFunction stdlib.binary.fromGithubRelease;
      fromZip = builtins.isFunction stdlib.binary.fromZipRelease;
      platform = builtins.isFunction stdlib.binary.githubStylePlatform;
    };
    expected = {
      fromGithub = true;
      fromZip = true;
      platform = true;
    };
  };

  testStdlibBinaryKindRequiresPackage = {
    expr =
      let
        # Missing install.package must throw at meta time.
        result = builtins.tryEval (
          stdlib.mkTool.meta {
            name = "example-bin";
            category = "ide";
            install = {
              kind = "binary";
            };
            upgrade = "self";
          }
        );
      in
      result.success;
    expected = false;
  };

  # requiresSkills normalizes refs to names and rejects anything else.
  testToolRequiresSkillsField = {
    expr = {
      names =
        (specOf (
          demoProject
          // {
            requiresSkills = [
              "a"
              {
                _type = "skill-ref";
                name = "b";
              }
            ];
          }
        )).requiresSkills;
      bad =
        (builtins.tryEval (
          builtins.head (specOf (demoProject // { requiresSkills = [ 1 ]; })).requiresSkills
        )).success;
      default = (specOf demoProject).requiresSkills;
    };
    expected = {
      names = [
        "a"
        "b"
      ];
      bad = false;
      default = [ ];
    };
  };

  # Enabling a tool with a declared skill enables it and the assertion holds.
  testToolRequiresSkillsEnablesThem = {
    expr =
      let
        cfg =
          evalWith
            [
              skillHost
              (toolLib.moduleOf (
                toolLib.fromDeclaration "inline" (
                  demoProject
                  // {
                    requiresSkills = [
                      {
                        _type = "skill-ref";
                        name = "demo-skill";
                      }
                    ];
                  }
                )
              ))
            ]
            {
              tools.demo.enable = true;
            };
      in
      {
        skill = cfg.skills.demo-skill.enable;
        failed = lib.filter (a: !a.assertion) cfg.assertions;
      };
    expected = {
      skill = true;
      failed = [ ];
    };
  };

  # A user's explicit false wins over the tool's default enable, and the
  # assertion explains the requirement.
  testToolRequiresSkillUserCanDisable = {
    expr =
      let
        cfg =
          evalWith
            [
              skillHost
              (toolLib.moduleOf (
                toolLib.fromDeclaration "inline" (
                  demoProject
                  // {
                    requiresSkills = [
                      {
                        _type = "skill-ref";
                        name = "demo-skill";
                      }
                    ];
                  }
                )
              ))
            ]
            {
              tools.demo.enable = true;
              skills.demo-skill.enable = false;
            };
        failed = lib.filter (a: !a.assertion) cfg.assertions;
      in
      {
        skill = cfg.skills.demo-skill.enable;
        messages = map (
          a: lib.hasInfix "tools.demo.enable requires skills.demo-skill.enable" a.message
        ) failed;
      };
    expected = {
      skill = false;
      messages = [ true ];
    };
  };

  # An undeclared skill fails closed with a message that names it.
  testToolRequiresUndeclaredSkillFails = {
    expr =
      let
        cfg =
          evalWith
            [
              (toolLib.moduleOf (
                toolLib.fromDeclaration "inline" (demoProject // { requiresSkills = [ "demo-skill" ]; })
              ))
            ]
            {
              tools.demo.enable = true;
            };
        failed = lib.filter (a: !a.assertion) cfg.assertions;
      in
      map (a: lib.hasInfix "no skill declaration named demo-skill" a.message) failed;
    expected = [ true ];
  };
}
