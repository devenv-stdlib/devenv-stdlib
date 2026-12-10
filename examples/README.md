# Consumer examples

## Starter bundle

Copy `starter-presets/starter/` into your consumer tree as `presets/starter/`,
enable it, and turn on the languages you use:

```nix
# devenv.nix (or devenv.local.nix)
{
  presets.starter.baseline.enable = true;
  languages.python.enable = true;
  supported.python.min = "3.12";
}
```

The composition turns on catalog linters, the language-matrix and advisories
CI presets, and the language leaves for Python, Rust, Go, JavaScript and
TypeScript. Category policy keeps language leaves inert until that language
is on. With every family enabled, all 35 obligations are covered; with none,
the 20 that always apply are.

Pair with `consumer-flake.nix.example` and `consumer-devenv.yaml.example` at
the repository root. See [Consume the package](../docs/content/apply.md) and
[Standard library — Obligations](../docs/content/stdlib.md).
