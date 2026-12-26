# Overview

devenv-stdlib is a Nix flake package for a Linux monorepo: a [devenv](https://devenv.sh/) project toolchain that matches CI. Consumers pin `github:devenv-stdlib/devenv-stdlib/<tag-or-sha>` and compose presets and tools against that revision. Clone this repository to develop or dogfood the package itself; see the [Contribution guide](#contributing).

The package stays inside the project shell: it installs no terminal, editor, or user-global configuration.

## Why this package

A monorepo holds several products and languages in one git tree, and the usual laptop setup fights that. Each language brings its own installer (`rustup`, `pyenv`, `nvm`, Homebrew), so two clones on one machine silently drift. Copy-pasting a `devenv.nix` between repos means the next policy change (hooks, CI, Rust edition) never reaches the others.

The package splits those problems:

| Need | Mechanism |
| --- | --- |
| Shared framework, tools, and presets at a locked revision | Flake input `devenv-stdlib` |
| Compilers, linters, and hooks for *this* tree | devenv (`devenv.nix` plus local `devenv.local.nix`) |
| CI that matches the versions developers can use | `supported.<lang>.*` and a generated `test.yml` |

Languages stay **off** in this publisher checkout, so work on the framework pulls no language toolchains; the shell still carries `pkgs.nodejs` for the docs site and `pkgs.python3` for the scripts. Consumer repos turn languages on in their own `devenv.local.nix`.

## What you get

- A devenv shell; this checkout prints `devenv4monorepo ready: <user>@<hostname>`
- Git hooks, Conventional Commits, and semantic-release tags (this checkout enables the project baseline; consumers opt in)
- Per-language version matrices and generated GitHub Actions
- The flake output `lib` (the framework attrset), with shippable `presets/` and `tools/` in the tree

## Try it

Start a new project from the [Copier](https://copier.readthedocs.io/en/stable) template:

```bash
# inside this repository's devenv shell (or with copier installed on the
# host), from the parent directory
copier copy gh:devenv-stdlib/devenv-stdlib-template my-project \
  -d stdlib_ref=<tag-or-sha>
cd my-project
git init --object-format=sha256 && git add . && git commit -m "chore: scaffold from template"
devenv shell
```

Or clone this repository to develop or dogfood the package itself:

```bash
git clone https://github.com/devenv-stdlib/devenv-stdlib
cd devenv-stdlib
./setup.sh        # installs Nix, devenv, and Cachix; needs sudo once
devenv shell      # prints: devenv4monorepo ready: <user>@<hostname>
```

## Supported hosts

Use the current Ubuntu LTS or the previous one (26.04 or 24.04; x86_64 or aarch64). You need `curl`, a user that can create `/nix` (the Nix installer usually needs `sudo` once), and **rootless Docker** for local `act`. `setup.sh` does not install Docker. See [Docker rootless mode](https://docs.docker.com/engine/security/rootless/). Set `DOCKER_HOST=unix:///var/run/docker.sock` only if you must use a rootful daemon.
