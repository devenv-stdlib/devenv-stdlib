# Languages and versions

How to turn a devenv language on, pin the versions CI tests, and choose Rust editions and compilers.

Languages stay off in this publisher checkout. Consumer monorepos enable them in `devenv.local.nix`, which also turns on that language's git hooks. The pin manages no editor configuration: no editor extensions, no `.vscode/extensions.json` or `.vscode/settings.json`. MCP configuration is opt-in: `presets.mcp.serena` writes `.serena/project.yml` from `tools.serena.*`, defaulting its language-server list from the enabled languages.

Set `name`, `languages.*`, and `supported.*` in `devenv.local.nix`. Add extra options from `devenv.local.nix.example` (debtmap, packages, `supported.*.max`).

```nix
# devenv.local.nix
{
  languages.rust.enable = true;
  supported.rust.min = "1.85.0";
  supported.rust.edition = "2024";
}
```

Enter the shell to pick up the language and its hooks:

```bash
devenv shell
```

## Version policy

Each enabled language requires `supported.<lang>.min`. Optional `max` and `unsupported` bound the range, and `versions` lists the CI versions explicitly.

| `supported.<lang>` | Versions CI tests |
| --- | --- |
| `min` / `max` without a patch (`3.12`, `22`) | The latest patch of each non-EOL cycle in the range, from `modules/languages/catalog.json` (refresh with `refresh-toolchain-latest`) |
| `min` / `max` with a patch (`1.80.0`–`1.85.0`) | Each version from stepping the one component that changes, minus `unsupported` |
| `versions` | Exactly these, minus `unsupported` |

When min/max omit a patch, evaluation fails if either bound is EOL or missing from the catalog. When a patch is set, evaluation fails if min and max differ in more than one component (set `versions` explicitly) or if the range leaves no version to test. The suggested max defaults in `includes/toolchain-latest.yml` are aligned so min and max differ in at most one component.

## Rust edition

Optional `supported.rust.edition` (`2015`, `2018`, `2021`, `2024`) is the workspace edition for rustfmt. Set the same value in Cargo.toml. The recommended defaults are `2024` and `supported.rust.min = "1.85.0"`. devenv eval fails if min or max is older than the edition needs (2024 needs rustc 1.85, 2021 needs 1.56, 2018 needs 1.31).

`supported.rust.channels` defaults to `[ "stable" ]`. `stable` is required; `beta` and `nightly` are optional extras.

## Rust compilers

`supported.rust.compilers` selects the Rust build frontends: `cargo` (the default, the rustc driver that `languages.rust` installs) and `forge` (the [Forge](https://github.com/0xtlt/forge) codegen backend, which wraps cargo and compiles without LLVM). The list is additive, so both can be on at once:

```nix
supported.rust.compilers = [ "cargo" "forge" ];
presets.rust.forge.enable = true;
```

`forge` installs the pinned Forge release (the `forge` command and its backend plugins) and points it at the shell's toolchain through `FORGE_CARGO` and `FORGE_RUSTC`. The plugins load into the official rustc builds 1.100.1, 1.99.1, and the nightly build of 2026-11-13, so select a rust-overlay channel (`languages.rust.channel = "stable"`); with any other rustc a build still succeeds through LLVM after a warning. The `presets.rust.forge` preset wires it when `languages.rust` is available and the list contains `forge`. `[ "forge" ]` alone is allowed; the list must not be empty. The default is `[ "cargo" ]`.

## Rust Cargo plugins

Enabling Rust also enables two Cargo plugins through presets that are on by default and stay inert while Rust is off: `presets.rust.cargo-nextest` (the `cargo nextest` test runner, the test path of the project's plans, D-60) and `presets.rust.cargo-make` (the `cargo make` task runner). `presets.rust.tuist` is opt-in: it installs the [Tuist](https://tuist.dev) CLI, which wraps cargo to record build and test insights (`tuist cargo build`), and it also stays inert while Rust is off. Three more plugins are opt-in because a project does not need them every day:

```nix
presets.rust.cargo-binstall.enable = true; # cargo binstall
presets.rust.cargo-expand.enable = true;   # cargo expand
presets.rust.cargo-insta.enable = true;    # cargo insta
```

All five install from the pinned nixpkgs when Rust is available. The crates.io crate literally named `cargo-task` is not used: it has not been released since 2021 and the pinned nixpkgs does not package it, so `cargo-make` is the task runner.

## Rust linker

`presets.rust.mold.enable = true;` links Rust builds with [mold](https://github.com/rui314/mold) on Linux. The preset turns on upstream devenv's `languages.rust.mold.enable`, which installs mold and points the host target's linker at it. It is opt-in. On macOS the preset applies but keeps the option false, so nothing is installed and nothing changes (mold does not link Mach-O).

mold owns `CARGO_TARGET_<triple>_LINKER` for the host target, so it replaces any linker selected there. It is mutually exclusive with `languages.rust.lld.enable` and `languages.rust.wild.enable`: upstream asserts that at most one linker is enabled. Cross-compilation targets (`cargo --target <triple>`) are not covered; only the host target is configured. A changed linker changes Cargo's fingerprints and the build cache key, so the first build after switching mold on or off is cold. `presets.rust.mold.strict` is loader-generated; this preset declares no extra requirements, so it does not change behavior.

With `presets.rust.forge.enable` also on, forge builds link with mold too, because forge reuses Cargo's linker configuration for the host target. This was measured on the pinned Forge release with `FORGE_NO_LLD` unset; forge's own `FORGE_NO_LLD=1` switch turns off its bundled rust-lld default, and that default's interaction with mold is not covered here.
Property-based testing with Hegel is opt-in per language (`presets.<lang>.hegel`, see [Tools and CLI](#tools)).

## Other languages

- JavaScript or TypeScript must pick at least one of `nodejs`, `bun`, or `deno`.
- Python is 3+ only, with `cpython` and/or `pypy`. Generated CI cells install the selected implementation; see [CI and tests](#ci).
- A repeated entry in `supported.javascript.runtimes`, `supported.python.implementations`, `supported.rust.channels`, or `supported.rust.compilers` is included once, in first-seen order. Nix list options concatenate, so setting the same list in `devenv.nix` and `devenv.local.nix` does not double those matrix jobs. A new selectable list (for example C/C++ compilers) uses `uniqueListOf` from `presets/_shared/unique-list.nix` at the option declaration.
- Pinning `languages.python.version` (including the generated per-version `test.yml` matrix) needs the `nixpkgs-python` input in `devenv.yaml`; this package already includes it.
- `python.extensionToolchain` puts `cc`, `c++`, `make`, `pkg-config`, `rustc`, and `cargo` on PATH for pip/uv source builds. It does not enable `languages.c` or `languages.rust`.
- Rust channels other than `nixpkgs` (stable/beta/nightly in the matrix) need a `rust-overlay` input; add it when you enable Rust version matrices.
- `languages.typescript.enable` requires `typescript.bundler`: `vite`, `turbopack`, `rspack`, `tsup`, or `tsdown`. The bundler stays a `package.json` dependency.
