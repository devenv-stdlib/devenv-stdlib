# The Biome leaf through the published loader: a linter only, off until a
# project turns it on, and run from the project root so Biome reads the
# project's own biome.json.
{ lib, stdlib, ... }:
let
  host = import <devenv4monorepo/tests/lib/devenv-host.nix> { inherit lib stdlib; };

  # The project's own settings, as a list of modules.
  eval =
    project:
    (lib.evalModules {
      modules = [
        { _module.args.pkgs.biome = "/pkgs/biome"; }
        host
        (stdlib.devenv.load { })
      ]
      ++ project;
    }).config;

  treefmtOf = cfg: cfg.treefmt.config or { };
  formattersOf = cfg: (treefmtOf cfg).settings.formatter or { };

  javascript.languages.javascript.enable = true;
  # The bundler requirement reads an option that the loader's modules do not
  # declare, so this project turns that preset off.
  typescript = {
    languages.typescript.enable = true;
    presets.typescript.bundler.enable = false;
  };
  on.presets.javascript.lint.biome.enable = true;
in
{
  # A JavaScript project does not get Biome by turning the language on.
  testBiomeIsOffUntilEnabled = {
    expr =
      let
        cfg = eval [ javascript ];
      in
      {
        preset = cfg.presets.javascript.lint.biome.enable;
        tool = cfg.tools.biome.enable;
        formatter = formattersOf cfg ? biome-lint;
      };
    expected = {
      preset = false;
      tool = false;
      formatter = false;
    };
  };

  # One treefmt formatter entry that runs `biome lint`. treefmt-nix's
  # programs.biome stays off: it formats by default and passes a generated
  # --config-path, so Biome would not read the project's biome.json. The
  # status report lists the entry with the other treefmt linters.
  testBiomeLintsAndDoesNotFormat = {
    expr =
      let
        cfg = eval [
          javascript
          on
        ];
      in
      {
        formatter = (formattersOf cfg).biome-lint;
        treefmtNixProgram = ((treefmtOf cfg).programs or { }) ? biome;
        statusReport = lib.any (lib.hasInfix "\n  - biome-lint\n") cfg.warnings;
      };
    expected = {
      formatter = {
        command = "/pkgs/biome/bin/biome";
        options = [
          "lint"
          "--write"
          "--no-errors-on-unmatched"
        ];
        includes = [
          "*.cjs"
          "*.cts"
          "*.js"
          "*.jsx"
          "*.mjs"
          "*.mts"
          "*.ts"
          "*.tsx"
        ];
      };
      treefmtNixProgram = false;
      statusReport = true;
    };
  };

  # Either language makes the preset apply. With neither it stays inert.
  testBiomeAppliesToJavascriptOrTypescript = {
    expr =
      let
        applied = cfg: cfg.presets.javascript.lint.biome.result.applied;
      in
      {
        javascript = applied (eval [
          javascript
          on
        ]);
        typescript = applied (eval [
          typescript
          on
        ]);
        typescriptTool =
          (eval [
            typescript
            on
          ]).tools.biome.enable;
        neither = applied (eval [ on ]);
        neitherTool = (eval [ on ]).tools.biome.enable;
      };
    expected = {
      javascript = true;
      typescript = true;
      typescriptTool = true;
      neither = false;
      neitherTool = false;
    };
  };
}
