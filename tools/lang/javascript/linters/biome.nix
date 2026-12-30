# Biome as a linter only, for JavaScript and TypeScript. Formatting stays with
# a formatter such as Prettier. Biome reads the project's own biome.json.
{
  name = "biome";
  category = "lang.javascript.linters";
  description = "lints JavaScript and TypeScript with Biome";
  # Shared with TypeScript — do not require languages.javascript.enable.
  categoryPolicy = "javascript-or-typescript";
  install.kind = "project";
  # Biome lints here. It does not format.
  provides = [
    "javascript.lint"
    "typescript.lint"
  ];
  project =
    { pkgs, ... }:
    {
      # install.kind = project has no implicit package; put Biome on PATH too.
      packages = [ pkgs.biome ];
      # A treefmt formatter entry of its own. treefmt runs it from the project
      # root, where Biome finds biome.json. treefmt-nix's programs.biome passes
      # a generated --config-path, which turns that lookup off, and its default
      # command also formats.
      treefmt.config.settings.formatter.biome-lint = {
        command = "${pkgs.biome}/bin/biome";
        # --write applies the safe fixes. Anything left fails the run.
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
    };
}
