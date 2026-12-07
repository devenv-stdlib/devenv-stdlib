# Type-checks the TypeScript project with `tsc --noEmit`, using the compiler
# languages.typescript puts on PATH. The project's tsconfig.json is expected
# at the repository root; set git-hooks.hooks.tsc.args to check another one.
{
  name = "tsc";
  category = "lang.typescript.linters";
  description = "type-checks the TypeScript project with tsc --noEmit";
  install.kind = "project";
  provides = [ "typescript.types" ];
  project =
    { lib, pkgs, ... }:
    {
      git-hooks.hooks.tsc = {
        enable = true;
        name = "tsc";
        description = "Type-check the TypeScript project (tsc --noEmit)";
        entry = "${pkgs.typescript}/bin/tsc --noEmit";
        # The directory that holds tsconfig.json, or the file itself.
        args = lib.mkDefault [
          "--project"
          "."
        ];
        # TypeScript sources and the tsconfig files that decide how they are
        # checked.
        files = "(\\.(ts|tsx|mts|cts)|(^|/)tsconfig[^/]*\\.json)$";
        # tsc checks the project as a whole, not the files that changed.
        pass_filenames = false;
      };
    };
}
