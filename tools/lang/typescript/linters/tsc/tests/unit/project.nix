# The tsc leaf through the published loader: one git hook that type-checks the
# whole project, off until a project turns it on.
{ lib, stdlib, ... }:
let
  host = import <devenv4monorepo/tests/lib/devenv-host.nix> { inherit lib stdlib; };

  # The project's own settings, as a list of modules.
  eval =
    project:
    (lib.evalModules {
      modules = [
        { _module.args.pkgs.typescript = "/pkgs/typescript"; }
        host
        (stdlib.devenv.load { })
      ]
      ++ project;
    }).config;

  hookOf = cfg: cfg.git-hooks.hooks.tsc or { };

  # The bundler requirement reads an option that the loader's modules do not
  # declare, so this project turns that preset off.
  typescript = {
    languages.typescript.enable = true;
    presets.typescript.bundler.enable = false;
  };
  on = [
    typescript
    { presets.typescript.type.tsc.enable = true; }
  ];

  # Whether the hook runs for a changed file. The hook runner searches the
  # path for the pattern; builtins.match has to match all of it.
  runsOn = path: builtins.match ".*${(hookOf (eval on)).files}" path != null;
in
{
  # A TypeScript project does not get the hook by turning the language on.
  testTscIsOffUntilEnabled = {
    expr =
      let
        cfg = eval [ typescript ];
      in
      {
        preset = cfg.presets.typescript.type.tsc.enable;
        tool = cfg.tools.tsc.enable;
        hook = (hookOf cfg).enable or false;
      };
    expected = {
      preset = false;
      tool = false;
      hook = false;
    };
  };

  # tsc reads the project from tsconfig.json at the repository root and is not
  # handed the changed files: it checks the project as a whole.
  testTscChecksTheWholeProject = {
    expr = {
      inherit (hookOf (eval on))
        enable
        entry
        args
        pass_filenames
        ;
    };
    expected = {
      enable = true;
      entry = "/pkgs/typescript/bin/tsc --noEmit";
      args = [
        "--project"
        "."
      ];
      pass_filenames = false;
    };
  };

  # A project whose tsconfig.json is somewhere else sets args. Its value
  # replaces the default and is not added to it.
  testTscProjectLocationCanBeSet = {
    expr =
      (hookOf (
        eval (
          on
          ++ [
            {
              git-hooks.hooks.tsc.args = [
                "--project"
                "web"
              ];
            }
          ]
        )
      )).args;
    expected = [
      "--project"
      "web"
    ];
  };

  # The hook runs when a TypeScript source or a tsconfig file changes.
  testTscRunsForSourcesAndTsconfig = {
    expr = lib.genAttrs [
      "src/a.ts"
      "src/App.tsx"
      "lib/x.mts"
      "lib/x.cts"
      "types/a.d.ts"
      "tsconfig.json"
      "web/tsconfig.build.json"
      "src/a.js"
      "package.json"
      "web/mytsconfig.json"
      "tsconfig.json.bak"
    ] runsOn;
    expected = {
      "src/a.ts" = true;
      "src/App.tsx" = true;
      "lib/x.mts" = true;
      "lib/x.cts" = true;
      "types/a.d.ts" = true;
      "tsconfig.json" = true;
      "web/tsconfig.build.json" = true;
      "src/a.js" = false;
      "package.json" = false;
      "web/mytsconfig.json" = false;
      "tsconfig.json.bak" = false;
    };
  };
}
