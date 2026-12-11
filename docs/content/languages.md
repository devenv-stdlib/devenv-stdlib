# Languages and versions

Languages stay off in this publisher checkout. Consumer monorepos enable them in `devenv.local.nix`. That also turns on that language's git hooks.

devenv-stdlib does not install editor extensions, write `.vscode/extensions.json` / `.vscode/settings.json`, or configure MCP servers. It no longer writes `.serena/project.yml`. Manage those yourself.

Set `name`, `languages.*`, and `supported.*` in `devenv.local.nix`. Add extra options from `devenv.local.nix.example` (debtmap, packages, `supported.*.max`).


## Version policy

Each enabled language requires `supported.<lang>.min`. Optional `max` and `unsupported` bound the range.

When min/max omit a patch (`3.12`, `22`), CI uses the latest patch of each non-EOL cycle in that range from `modules/languages/catalog.json` (refresh with `refresh-toolchain-latest`). Evaluation fails if min or max is EOL or missing from the catalog. Suggested max defaults in `includes/toolchain-latest.yml` are aligned so min and max differ in at most one component (so that range can be enumerated).

When a patch is set (`1.80.0`–`1.85.0`), CI steps the one component that changes, minus `unsupported`. Set `versions` to list them explicitly when min and max differ in more than one component. Evaluation fails when that leaves no version to test.

## Rust edition

Optional `supported.rust.edition` (`2015`, `2018`, `2021`, `2024`) is the workspace edition for rustfmt. Set the same value in Cargo.toml. Recommended defaults are `2024` and `supported.rust.min = "1.85.0"`. devenv eval fails if min or max is older than that edition (2024 needs rustc 1.85, 2021 needs 1.56, 2018 needs 1.31).

Rust always includes `stable` and may add `beta` / `nightly`.

## Rust compilers

`supported.rust.compilers` selects the Rust build frontends: `cargo` (the default; the rustc driver `languages.rust` installs) and `forge` (Foundry's forge for Solidity/EVM builds). The list is additive, so both can be on at once:

```nix
supported.rust.compilers = [ "cargo" "forge" ];
presets.rust.forge.enable = true;
```

`forge` installs nixpkgs `foundry` (it also ships `cast`, `anvil`, and `chisel`); the `presets.rust.forge` preset wires it when `languages.rust` is available and the list contains `forge`. Selecting `forge` alone is allowed (`[ "forge" ]`); the list must not be empty. The default stays `[ "cargo" ]`, so nothing changes until you opt in.

## Other languages

- JavaScript or TypeScript must pick at least one of `nodejs`, `bun`, or `deno`.
- Python is 3+ only, with `cpython` and/or `pypy`.
- A repeated entry in `supported.javascript.runtimes`, `supported.python.implementations`, `supported.rust.channels`, or `supported.rust.compilers` is included once, in first-seen order. Nix list options concatenate, so setting the same list in `devenv.nix` and `devenv.local.nix` does not double those matrix jobs. A new selectable list (for example C/C++ compilers) uses `uniqueListOf` from `presets/_shared/unique-list.nix` at the option declaration.
- Pinning `languages.python.version` (including the generated per-version `test.yml` matrix) needs the `nixpkgs-python` input in `devenv.yaml` (this package already includes it).
- `python.extensionToolchain` puts `cc`, `c++`, `make`, `pkg-config`, `rustc`, and `cargo` on PATH for pip/uv source builds. It does not enable `languages.c` or `languages.rust`.
- Rust channels other than `nixpkgs` (stable/beta/nightly in the matrix) need a `rust-overlay` input; add it when you enable Rust version matrices.
- `languages.typescript.enable` requires `typescript.bundler`: `vite`, `turbopack`, `rspack`, `tsup`, or `tsdown`. The bundler stays a `package.json` dependency.
