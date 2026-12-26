# stdlib.gitignore: template catalog, entry merge, block render, and the
# loader module (managed section options, writer, generated entry, report).
{
  lib,
  ...
}:
let
  stdlib = import ../../../stdlib { inherit lib; };
  inherit (stdlib) gitignore;
  devenvLoad = import ../../../stdlib/devenv.nix { inherit lib; };
  toolLib = import ../../../stdlib/tool.nix { inherit lib; };
  mock = import ../../lib/mock-framework.nix { inherit lib; };

  contains = needle: haystack: lib.hasInfix needle haystack;

  # Availability as the category policy reads it.
  cfgWith =
    extra:
    {
      languages = { };
      services = { };
      stdlib.categories.policies = { };
    }
    // extra;

  templateIds =
    cfg:
    map (d: d.id) (
      gitignore.defaults {
        config = cfg;
      }
    );

  inlineTool = decl: toolLib.moduleOf (toolLib.fromDeclaration "inline" decl);

  demoIgnorer = {
    name = "demo-ignorer";
    category = "cache";
    install.kind = "project";
    gitignore = [
      ".demo-cache/"
      "!keep.demo"
    ];
  };

  # Host options the loader's modules write, matching the other stdlib suites.
  freeform = lib.types.submodule {
    freeformType = lib.types.lazyAttrsOf lib.types.anything;
  };
  fixtureOptions = {
    name = lib.mkOption {
      type = lib.types.str;
      default = "fixture";
    };
    languages = lib.mkOption {
      type = freeform;
      default = { };
    };
    services = lib.mkOption {
      type = freeform;
      default = { };
    };
    demo = lib.mkOption {
      type = freeform;
      default = { };
    };
    packages = lib.mkOption {
      type = lib.types.listOf lib.types.anything;
      default = [ ];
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
      type = lib.types.attrsOf lib.types.anything;
      default = { };
    };
    scripts = lib.mkOption {
      type = lib.types.lazyAttrsOf lib.types.anything;
      default = { };
    };
    tasks = lib.mkOption {
      type = lib.types.lazyAttrsOf lib.types.anything;
      default = { };
    };
  };

  evalLoaded =
    loaded: extra:
    (lib.evalModules {
      modules = [
        { _module.args.pkgs = { }; }
        {
          options = fixtureOptions;
          config = extra;
        }
      ]
      ++ loaded;
    }).config;

  evalHost = extra: evalLoaded (devenvLoad.modulesFor mock.loadArgs) extra;

  # The host with the managed section enabled and a Python stack.
  evalGitignore =
    extra:
    evalHost (
      lib.recursiveUpdate {
        languages.python.enable = true;
        stdlib.gitignore.enable = true;
      } extra
    );
in
{
  # --- Template catalog -----------------------------------------------------

  testGitignoreCatalogMapsSupportedIds = {
    expr = {
      serviceIds = lib.sort (a: b: a < b) (builtins.attrNames gitignore.catalog.services);
      allSupported = lib.all (id: lib.elem id stdlib.devenvSupported.languages) (
        builtins.attrNames gitignore.catalog.languages
      );
      allServicesSupported = lib.all (id: lib.elem id stdlib.devenvSupported.services) (
        builtins.attrNames gitignore.catalog.services
      );
      nonEmpty = builtins.attrNames gitignore.catalog.languages != [ ];
    };
    expected = {
      serviceIds = [ "redis" ];
      allSupported = true;
      allServicesSupported = true;
      nonEmpty = true;
    };
  };

  # Every mapped template exists and reads as non-empty pattern lines.
  testGitignoreCatalogTemplatesExist = {
    expr =
      let
        names = lib.unique (
          builtins.attrValues gitignore.catalog.languages ++ builtins.attrValues gitignore.catalog.services
        );
      in
      {
        missing = lib.filter (
          name: !(builtins.pathExists (../../../stdlib/gitignore/templates + "/${name}.gitignore"))
        ) names;
        empty = lib.filter (name: gitignore.templateLines name == [ ]) names;
      };
    expected = {
      missing = [ ];
      empty = [ ];
    };
  };

  # Comments and blank lines are dropped; negations are kept.
  testGitignoreTemplateLinesKeepNegations = {
    expr =
      let
        lines = gitignore.templateLines "Node";
      in
      {
        hasNegation = lib.elem "!.env.example" lines;
        hasComment = lib.any (line: lib.hasPrefix "#" line) lines;
        hasBlank = lib.elem "" lines;
      };
    expected = {
      hasNegation = true;
      hasComment = false;
      hasBlank = false;
    };
  };

  # --- Availability gating --------------------------------------------------

  testGitignoreDefaultsGateOnLanguageAvailability = {
    expr = {
      off = templateIds (cfgWith { });
      enabled = templateIds (cfgWith {
        languages.python.enable = true;
      });
      policy = templateIds (cfgWith {
        stdlib.categories.policies.python.available = true;
      });
    };
    expected = {
      off = [ ];
      enabled = [ "lang.python" ];
      policy = [ "lang.python" ];
    };
  };

  testGitignoreDefaultsOverrideOptsOut = {
    expr = map (d: d.id) (
      gitignore.defaults {
        config = cfgWith { languages.python.enable = true; };
        languages.python = false;
      }
    );
    expected = [ ];
  };

  testGitignoreDefaultsGateOnServiceAvailability = {
    expr = {
      off = templateIds (cfgWith { });
      enabled = templateIds (cfgWith {
        services.redis.enable = true;
      });
      policy = templateIds (cfgWith {
        stdlib.categories.policies."services.redis".available = true;
      });
    };
    expected = {
      off = [ ];
      enabled = [ "services.redis" ];
      policy = [ "services.redis" ];
    };
  };

  # Two languages sharing one template contribute it once after merge.
  testGitignoreSharedTemplateMergesOnce = {
    expr =
      let
        cfg = cfgWith {
          languages = {
            javascript.enable = true;
            typescript.enable = true;
          };
        };
        lines = gitignore.entries { config = cfg; };
        nodeLines = gitignore.templateLines "Node";
        dupes = lib.filter (line: lib.count (x: x == line) lines > 1) lines;
      in
      {
        ids = templateIds cfg;
        hasDuplicates = dupes != [ ];
        coversTemplate = lib.all (line: lib.elem line lines) nodeLines;
      };
    expected = {
      ids = [
        "lang.javascript"
        "lang.typescript"
      ];
      hasDuplicates = false;
      coversTemplate = true;
    };
  };

  # --- Entry merge ----------------------------------------------------------

  testGitignoreEntriesSortPatternsNegationsExtra = {
    expr = gitignore.entries {
      config = cfgWith { };
      declarations = [
        {
          name = "b";
          entries = [
            "zeta/"
            "!keep"
            "# declared"
          ];
        }
        {
          name = "a";
          entries = [
            "alpha/"
            "zeta/"
          ];
        }
      ];
      extra = [
        "project/"
        "alpha/"
      ];
    };
    expected = [
      "alpha/"
      "zeta/"
      ""
      "!keep"
      ""
      "# declared"
      "project/"
      "alpha/"
    ];
  };

  # Declaration order is module order; the result sorts by name.
  testGitignoreEntriesDeclarationOrderIndependent = {
    expr =
      let
        decls = [
          {
            name = "b";
            entries = [ "b/" ];
          }
          {
            name = "a";
            entries = [ "a/" ];
          }
        ];
      in
      {
        forward = gitignore.entries { declarations = decls; };
        backward = gitignore.entries { declarations = lib.reverseList decls; };
      };
    expected = {
      forward = [
        "a/"
        "b/"
      ];
      backward = [
        "a/"
        "b/"
      ];
    };
  };

  testGitignoreEntriesSplitMultilineDeclarations = {
    expr = gitignore.entries {
      declarations = [
        {
          name = "a";
          entries = [
            "one/\ntwo/"
            ""
            "three/"
          ];
        }
      ];
    };
    expected = [
      "one/"
      "three/"
      "two/"
    ];
  };

  # extra follows the same line contract as declarations, and its lines stay
  # last so a project can override a generated pattern.
  testGitignoreEntriesExtraLines = {
    expr = gitignore.entries {
      declarations = [
        {
          name = "a";
          entries = [
            "generated/"
            "!keep.generated"
          ];
        }
      ];
      extra = [
        "one/\ntwo/"
        ""
        "# note"
        "!keep.generated"
        "generated/"
      ];
    };
    expected = [
      "generated/"
      ""
      "!keep.generated"
      ""
      "one/"
      "two/"
      "# note"
      "!keep.generated"
      "generated/"
    ];
  };

  # An extra line equal to a generated negation survives, so the project can
  # re-ignore what a template re-includes.
  testGitignoreEntriesExtraCanOverrideNegation = {
    expr =
      let
        lines = gitignore.entries {
          config = cfgWith { languages.python.enable = true; };
          extra = [ ".pixi/*" ];
        };
        pixi = lib.filter (line: lib.hasPrefix ".pixi" line || line == "!.pixi/config.toml") lines;
        position =
          line:
          lib.last (lib.filter (i: builtins.elemAt lines i == line) (lib.range 0 (lib.length lines - 1)));
      in
      {
        inherit pixi;
        extraAfterNegation = position ".pixi/*" > position "!.pixi/config.toml";
      };
    expected = {
      pixi = [
        ".pixi/*"
        "!.pixi/config.toml"
        ".pixi/*"
      ];
      extraAfterNegation = true;
    };
  };

  testGitignoreEntriesEmptyIsEmpty = {
    expr = gitignore.entries { };
    expected = [ ];
  };

  # Extra lines stay after the generated ones (git: last match wins).
  testGitignoreEntriesExtraLast = {
    expr =
      let
        lines = gitignore.entries {
          config = cfgWith { languages.rust.enable = true; };
          extra = [
            "*.rs.bk"
            "target/"
          ];
        };
      in
      {
        tail = lib.drop (lib.length lines - 1) lines;
        # *.rs.bk is in Rust.gitignore already: kept once, in its sorted place.
        countRsBk = lib.count (line: line == "*.rs.bk") lines;
      };
    expected = {
      tail = [
        "target/"
      ];
      countRsBk = 1;
    };
  };

  # --- Block render ---------------------------------------------------------

  testGitignoreRenderBlock = {
    expr = {
      markers = gitignore.renderBlock { };
      withLines = gitignore.renderBlock {
        lines = [
          "a/"
          "!b"
        ];
      };
    };
    expected = {
      markers = "# >>> devenv-stdlib >>>\n# <<< devenv-stdlib <<<\n";
      withLines = "# >>> devenv-stdlib >>>\na/\n!b\n# <<< devenv-stdlib <<<\n";
    };
  };

  # --- Options --------------------------------------------------------------

  testGitignoreOptionsDefaults = {
    expr =
      let
        cfg = (lib.evalModules { modules = [ gitignore.optionsModule ]; }).config;
      in
      {
        inherit (cfg.stdlib.gitignore)
          enable
          path
          extra
          languages
          services
          declarations
          ;
      };
    expected = {
      enable = false;
      path = ".gitignore";
      extra = [ ];
      languages = { };
      services = { };
      declarations = [ ];
    };
  };

  # The path is relative to DEVENV_ROOT: absolute, empty and `..` forms are
  # rejected when the option is read.
  testGitignorePathRejectsEscapes = {
    expr =
      let
        pathOf =
          value:
          (lib.evalModules {
            modules = [
              gitignore.optionsModule
              { stdlib.gitignore.path = value; }
            ];
          }).config.stdlib.gitignore.path;
        ok = value: (builtins.tryEval (builtins.seq (pathOf value) true)).success;
      in
      lib.genAttrs [
        ".gitignore"
        "sub/.gitignore"
        "/abs/.gitignore"
        "../escape"
        "a/../b"
        ""
      ] ok;
    expected = {
      ".gitignore" = true;
      "sub/.gitignore" = true;
      "/abs/.gitignore" = false;
      "../escape" = false;
      "a/../b" = false;
      "" = false;
    };
  };

  # --- Loader module --------------------------------------------------------

  testGitignoreModuleOffByDefault = {
    expr =
      let
        cfg = evalHost { languages.python.enable = true; };
      in
      {
        blockEntries = lib.filter (g: (g.mode or "") == "block") cfg.stdlib.generated;
        hasScript = cfg.scripts ? sync-gitignore;
        hasTask = cfg.tasks ? "stdlib:update-gitignore";
      };
    expected = {
      blockEntries = [ ];
      hasScript = false;
      hasTask = false;
    };
  };

  testGitignoreModuleRegistersBlockEntry = {
    expr =
      let
        cfg = evalGitignore { };
        entry = builtins.head cfg.stdlib.generated;
      in
      {
        inherit (entry)
          path
          task
          script
          mode
          ;
        hasTask = cfg.tasks ? "stdlib:update-gitignore";
        hasScript = cfg.scripts ? sync-gitignore;
      };
    expected = {
      path = ".gitignore";
      task = "stdlib:update-gitignore";
      script = "sync-gitignore";
      mode = "block";
      hasTask = true;
      hasScript = true;
    };
  };

  testGitignoreModuleHonorsPathOption = {
    expr =
      let
        cfg = evalGitignore { stdlib.gitignore.path = "sub/.gitignore"; };
        entry = builtins.head cfg.stdlib.generated;
      in
      {
        inherit (entry) path;
        writerHasPath = contains "sub/.gitignore" cfg.scripts.sync-gitignore.exec;
      };
    expected = {
      path = "sub/.gitignore";
      writerHasPath = true;
    };
  };

  # Tool declarations lower under tools.<name>.enable.
  testGitignoreModuleLowersEnabledTool = {
    expr =
      let
        eval =
          enabled:
          (lib.evalModules {
            modules = [
              { _module.args.pkgs = { }; }
              {
                options = fixtureOptions;
                config.stdlib.gitignore.enable = true;
              }
            ]
            ++ devenvLoad.modulesFor { tools = [ mock.tools ]; }
            ++ [ (inlineTool demoIgnorer) ]
            ++ lib.optional enabled { tools.demo-ignorer.enable = true; };
          }).config;
      in
      {
        on = map (d: { inherit (d) name entries; }) (eval true).stdlib.gitignore.declarations;
        off = (eval false).stdlib.gitignore.declarations;
      };
    expected = {
      on = [
        {
          name = "demo-ignorer";
          entries = [
            ".demo-cache/"
            "!keep.demo"
          ];
        }
      ];
      off = [ ];
    };
  };

  # A mock preset's gitignore declaration reaches the collector only when the
  # preset applies.
  testGitignoreModuleLowersAppliedPreset = {
    expr =
      let
        cfgOn = evalHost {
          stdlib.gitignore.enable = true;
          presets.demo.gitignore.enable = true;
        };
        cfgOff = evalHost { stdlib.gitignore.enable = true; };
      in
      {
        on = map (d: { inherit (d) name entries; }) cfgOn.stdlib.gitignore.declarations;
        off = map (d: d.name) cfgOff.stdlib.gitignore.declarations;
      };
    expected = {
      on = [
        {
          name = "demo.gitignore";
          entries = [ ".mock-preset-cache/" ];
        }
      ];
      off = [ ];
    };
  };

  testGitignoreLycheeCacheFollowsLinter = {
    expr =
      let
        host = import ../../lib/devenv-host.nix { inherit lib stdlib; };
        eval =
          args: extra:
          (lib.evalModules {
            modules = [
              { _module.args.pkgs = { }; }
              host
              { stdlib.report.enable = false; }
              { config = extra; }
              (stdlib.devenv.load args)
            ];
          }).config;
        starterArgs.presets = [ ../../../examples/starter-presets ];
        starter.presets.starter.baseline.enable = true;
        block =
          cfg:
          let
            generated = lib.filter (g: (g.mode or "") == "block") cfg.stdlib.generated;
          in
          if generated == [ ] then "" else builtins.readFile (builtins.head generated).source;
        state = cfg: {
          ignores = contains "\n.lycheecache\n" (block cfg);
          automatic = contains "gitignore-block.sh" cfg.enterShell;
        };
      in
      {
        default = state (eval { } { });
        enabled = state (eval { } { linters.lychee.enable = true; });
        starter = state (eval starterArgs starter);
        starterDisabled = state (
          eval starterArgs (
            starter
            // {
              linters.lychee.enable = lib.mkForce false;
            }
          )
        );
        optOut = state (
          eval { } {
            linters.lychee.enable = true;
            stdlib.gitignore.enable = false;
          }
        );
        starterOptOut = state (
          eval starterArgs (
            starter
            // {
              stdlib.gitignore.enable = false;
            }
          )
        );
        manual = state (eval { } { stdlib.gitignore.enable = true; });
        overridden = lib.hasSuffix "\n!.lycheecache\n# <<< devenv-stdlib <<<\n" (
          block (
            eval { } {
              linters.lychee.enable = true;
              stdlib.gitignore.extra = [ "!.lycheecache" ];
            }
          )
        );
      };
    expected =
      let
        off = {
          ignores = false;
          automatic = false;
        };
        on = {
          ignores = true;
          automatic = true;
        };
      in
      {
        default = off;
        enabled = on;
        starter = on;
        starterDisabled = off;
        optOut = off;
        starterOptOut = off;
        manual = off;
        overridden = true;
      };
  };

  testGitignorePreCommitFollowsGeneratedConfig = {
    expr =
      let
        host = import ../../lib/devenv-host.nix { inherit lib stdlib; };
        eval =
          args: extra:
          (lib.evalModules {
            modules = [
              { _module.args.pkgs = { }; }
              host
              { stdlib.report.enable = false; }
              { config = extra; }
              (stdlib.devenv.load args)
            ];
          }).config;
        starterArgs.presets = [ ../../../examples/starter-presets ];
        # devenv sets git-hooks.enable when the starter preset enables hooks.
        starter = {
          presets.starter.baseline.enable = true;
          git-hooks.enable = true;
        };
        hooks = {
          git-hooks.enable = true;
          git-hooks.hooks.end-of-file-fixer.enable = true;
          linters.lychee.enable = false;
        };
        block =
          cfg:
          let
            generated = lib.filter (g: (g.mode or "") == "block") cfg.stdlib.generated;
          in
          if generated == [ ] then "" else builtins.readFile (builtins.head generated).source;
        state = cfg: {
          ignores = contains "\n.pre-commit-config.yaml\n" (block cfg);
          automatic = contains "gitignore-block.sh" cfg.enterShell;
        };
        custom = eval { } (lib.recursiveUpdate hooks { git-hooks.configPath = "config/hooks.yaml"; });
      in
      {
        default = state (eval { } { });
        enabled = state (eval { } hooks);
        explicit = state (eval { } { git-hooks.enable = true; });
        starter = state (eval starterArgs starter);
        starterWithoutLychee = state (
          eval starterArgs (starter // { linters.lychee.enable = lib.mkForce false; })
        );
        disabledHooks = state (eval { } (lib.recursiveUpdate hooks { git-hooks.enable = false; }));
        optOut = state (eval { } (lib.recursiveUpdate hooks { stdlib.gitignore.enable = false; }));
        starterOptOut = state (eval starterArgs (starter // { stdlib.gitignore.enable = false; }));
        custom =
          contains "\nconfig/hooks.yaml\n" (block custom)
          && contains "--pre-commit-config" custom.scripts.sync-gitignore.exec;
        overridden = lib.hasSuffix "\n!.pre-commit-config.yaml\n# <<< devenv-stdlib <<<\n" (
          block (
            eval { } (
              lib.recursiveUpdate hooks {
                stdlib.gitignore.extra = [ "!.pre-commit-config.yaml" ];
              }
            )
          )
        );
      };
    expected =
      let
        off = {
          ignores = false;
          automatic = false;
        };
        on = {
          ignores = true;
          automatic = true;
        };
      in
      {
        default = off;
        enabled = on;
        explicit = on;
        starter = on;
        starterWithoutLychee = on;
        disabledHooks = off;
        optOut = off;
        starterOptOut = off;
        custom = true;
        overridden = true;
      };
  };

  # A malformed gitignore declaration fails when the tool is read.
  testGitignoreToolRejectsNonList = {
    expr =
      (builtins.tryEval (
        builtins.deepSeq (toolLib.fromDeclaration "inline" {
          name = "demo";
          category = "cache";
          install.kind = "project";
          upgrade = "none";
          gitignore = "nope";
        }) true
      )).success;
    expected = false;
  };

  # --- Report dry-run -------------------------------------------------------

  testGitignoreBlockModeDryRunsWriter = {
    expr =
      let
        snippet = stdlib.report.mkEnterShellGeneratedCheck [
          {
            path = ".gitignore";
            task = "stdlib:update-gitignore";
            script = "sync-gitignore";
            source = "/nix/store/eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee-block";
            mode = "block";
          }
        ];
      in
      {
        runsWriter = contains "sync-gitignore --dry-run" snippet;
        noCmp = !(contains "cmp -s" snippet);
        namesTask = contains "stdlib:update-gitignore" snippet;
      };
    expected = {
      runsWriter = true;
      noCmp = true;
      namesTask = true;
    };
  };
}
