# mkTool / discover API coverage against mock-framework tools only.
# Real tool inventories live in per-owner suites under tools/**/tests/unit.
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  devenvLoad = import ../../../stdlib/devenv.nix { inherit lib; };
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
  evalTools = evalWith (
    devenvLoad.load {
      presets = [ ];
      tools = [ mock.tools ];
    }
  );

  # One inline leaf, for constructor behaviour the mock tree does not carry.
  evalLeaf = leaf: evalWith [ leaf ];

  # An inline tool file. `pkgs` is named so the module system passes it; the
  # false branch only marks it as used.
  leafModule = build: args@{ pkgs, ... }: if false then pkgs else build args;

  demoNixLeaf =
    extra:
    leafModule (
      args:
      stdlib.mkTool.nixLeaf args (
        {
          name = "demo";
          category = "profilers.cpu";
          attr = "hello";
        }
        // extra
      )
    );

  demoBinaryLeaf =
    extra:
    leafModule (
      args:
      stdlib.mkTool.binaryLeaf args (
        {
          name = "demo";
          category = "cache";
          package = pkgs': pkgs'.demo-bin;
        }
        // extra
      )
    );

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

  # devenv.load imports every discovered tool file, whatever its install kind.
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

  # A nixLeaf's package lands in the devenv shell, and dependsOn enables the
  # dependency in the same module set.
  testMockNixLeafInstallsIntoShell = {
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

  testStdlibNixLeafProjectReplacesDefaultPackage = {
    expr =
      let
        leaf = demoNixLeaf { project.enterShell = "echo demo"; };
        off = evalLeaf leaf { };
        on = evalLeaf leaf { tools.demo.enable = true; };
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

  testStdlibBinaryLeafInstallsIntoShell = {
    expr =
      let
        leaf = demoBinaryLeaf { };
      in
      {
        off = (evalLeaf leaf { }).packages;
        on = (evalLeaf leaf { tools.demo.enable = true; }).packages;
      };
    expected = {
      off = [ ];
      on = [ "demo-bin-fixture" ];
    };
  };

  testStdlibBinaryLeafProjectReplacesDefaultPackage = {
    expr =
      (evalLeaf (demoBinaryLeaf { project.enterShell = "echo demo"; }) {
        tools.demo.enable = true;
      }).packages;
    expected = [ ];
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
        ref = refs.python.lint.mock-pyright.path;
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
      leaf = builtins.isFunction stdlib.mkTool.binaryLeaf;
    };
    expected = {
      fromGithub = true;
      fromZip = true;
      platform = true;
      leaf = true;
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
}
