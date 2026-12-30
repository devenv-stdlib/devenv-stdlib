# Local Prettier formatter for JS/TS via treefmt.
_: {
  name = "prettier";
  category = "lang.javascript.linters";
  # Shared with TypeScript — do not require languages.javascript.enable.
  categoryPolicy = "javascript-or-typescript";
  install.kind = "project";
  # Prettier formats. It is not a linter.
  provides = [
    "javascript.format"
    "typescript.format"
  ];
  project =
    { lib, pkgs, ... }:
    {
      # install.kind = project has no implicit package; put Prettier on PATH too.
      packages = [ pkgs.prettier ];
      # treefmt prettier defaults also cover md/yaml/json; keep the former
      # git-hooks scope (JS/TS only) so yamlfmt / other formatters stay sole owners.
      treefmt.config = {
        programs.prettier.enable = true;
        # mkForce: treefmt-nix defaults also include md/yaml/json/css/html;
        # replace those so only JS/TS stay in scope (yamlfmt owns YAML).
        settings.formatter.prettier.includes = lib.mkForce [
          "*.cjs"
          "*.js"
          "*.jsx"
          "*.mjs"
          "*.ts"
          "*.tsx"
        ];
        # yamlfmt owns YAML. Keep prettier off *.yml even if treefmt-nix defaults leak.
        settings.formatter.prettier.excludes = [
          "*.yml"
          "*.yaml"
        ];
      };
    };
}
