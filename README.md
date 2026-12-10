# devenv-stdlib

A [devenv](https://devenv.sh/) project toolchain that matches CI,. Nothing is installed outside the project shell.

Pin the flake in your monorepo. Compose presets and tools against that revision. Stop pasting `devenv.nix` between trees and hoping the laptops still agree.

**[Documentation](https://devenv-stdlib.github.io/devenv-stdlib/)** · **[Contribution guide](https://devenv-stdlib.github.io/devenv-stdlib/#contributing)**

## Why not rustup + nvm + a wiki page?

A monorepo is several languages and several products in one git history. Per-laptop installers drift. This package keeps those lifetimes apart:

- **devenv** — compilers, hooks, and a generated version matrix for *this* tree
- **Flake pin** — one `devenv-stdlib` revision so frameworks, presets, and tools move together

Ubuntu 26.04 LTS and 24.04 LTS (x86_64 or aarch64) are the supported hosts.

## Use in a monorepo

```nix
# devenv.nix — see consumer-devenv.nix.example
imports = [
  (inputs.devenv-stdlib.lib.devenv.load {
    presets = [ ./presets ];
    tools = [ ./tools ];
  })
];
```

Pin the flake in `devenv.yaml` (`consumer-devenv.yaml.example`). The framework catalog is built into that module. Enable languages in your own `devenv.local.nix`.

Full walkthrough: [Consume](https://devenv-stdlib.github.io/devenv-stdlib/#apply) · [Bootstrap](https://devenv-stdlib.github.io/devenv-stdlib/#bootstrap) · [Architecture](https://devenv-stdlib.github.io/devenv-stdlib/#architecture) · [Tools](https://devenv-stdlib.github.io/devenv-stdlib/#tools)
