# Copy to presets/starter/languages.nix. Language leaves for every family
# that has obligations; category policy keeps them inert until the language
# is on.
{ presets, ... }:
{
  description = "Starter language providers for the five obligation families.";
  categoryPolicy = false;
  when = _: true;
  includes = [
    presets.python.supported
    presets.python.debtmap
    presets.python.lint.ruff
    presets.python.type.pyright
    presets.rust.supported
    presets.rust.debtmap
    presets.rust.lint.rustfmt
    presets.rust.lint.clippy
    presets.go.supported
    presets.go.debtmap
    presets.go.lint.gofmt
    presets.go.lint.golangci-lint
    presets.javascript.supported
    presets.javascript.debtmap
    presets.javascript.lint.prettier
    presets.javascript.lint.biome
    presets.typescript.ci-matrix
    presets.typescript.debtmap
    presets.typescript.type.tsc
    presets.nix.debtmap
  ];
}
