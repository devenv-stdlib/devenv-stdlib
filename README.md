# devenv-stdlib

[![CI](https://github.com/devenv-stdlib/devenv-stdlib/actions/workflows/ci.yml/badge.svg)](https://github.com/devenv-stdlib/devenv-stdlib/actions/workflows/ci.yml)
[![Docs](https://github.com/devenv-stdlib/devenv-stdlib/actions/workflows/pages.yml/badge.svg)](https://devenv-stdlib.github.io/devenv-stdlib/)
[![Docs site](https://img.shields.io/badge/docs-devenv--stdlib.github.io-1f5a63)](https://devenv-stdlib.github.io/devenv-stdlib/)
[![devenv](https://img.shields.io/badge/devenv-2.4-32475f)](https://devenv.sh/)
[![Nix flake](https://img.shields.io/badge/nix-flake-5277c3?logo=nixos&logoColor=white)](https://nixos.org/)
[![Hosts](https://img.shields.io/badge/hosts-Ubuntu%2024.04%20%7C%2026.04-E95420?logo=ubuntu&logoColor=white)](#supported-hosts)
[![Commits](https://img.shields.io/badge/commits-conventional-fe5196)](https://www.conventionalcommits.org/)

A development environment for polyglot monorepos: one devenv toolchain, pinned by
flake, that keeps every language, hook and CI matrix in step with the repository
that declares them.

A monorepo holds several products and several languages in one git history. The
usual laptop setup fights that: `rustup`, `pyenv`, `nvm` and Homebrew each drift
between machines, and a `devenv.nix` copied between trees freezes whatever policy
existed the day it was copied. devenv-stdlib splits the problem by lifetime: the
flake pin carries the framework, presets and tools at one locked revision, while
devenv owns the compilers, linters and hooks for *this* tree. Nothing is
installed outside the project shell.

## Quickstart

Start from the Copier template (`copier copy gh:devenv-stdlib/devenv-stdlib-template my-project -d stdlib_ref=<tag-or-sha>`, then `git init --object-format=sha256` and commit before `copier update` to stay in sync), or pin the flake in your monorepo by hand:

```yaml
# devenv.yaml
inputs:
  devenv-stdlib:
    url: github:devenv-stdlib/devenv-stdlib/<tag-or-sha>
  nixpkgs:
    follows: devenv-stdlib/nixpkgs
imports:
  - ./devenv.nix
```

Import the loader in your shell:

```nix
# devenv.nix
{ inputs, ... }:
{
  imports = [
    # Framework catalog alone. With your own composition, pass:
    #   presets = [ ./presets ];  # must exist: a missing presets path fails evaluation
    #   tools = [ ./tools ];      # optional: a missing tools path is skipped
    (inputs.devenv-stdlib.lib.devenv.load { })
  ];
}
```

Turn on languages and version bounds in `devenv.local.nix`, then enter the shell:

```bash
devenv shell
```

The framework catalog, the obligation policy and the debtmap/linter options all
arrive through that one module. Nothing auto-enables: evaluation fails closed
until each applicable obligation is covered, named under
`stdlib.policy.*.providedBy`, or waived with a reason.

Read on: [Consume the package](https://devenv-stdlib.github.io/devenv-stdlib/#apply) ·
[Bootstrap](https://devenv-stdlib.github.io/devenv-stdlib/#bootstrap).

## What you get

- **One shell for every language.** Python, Rust, Go, JavaScript, TypeScript and
  more, enabled per tree with version bounds CI reuses.
- **Hooks that match CI.** treefmt for formatting, prek for the rest, Conventional
  Commits and semantic-release tags.
- **Generated CI you can read.** A language matrix built from `supported.<lang>.*`
  and refreshed by tasks instead of hand-edited YAML.
- **A fail-closed policy.** Every project obligation (format, lint, tests, secrets,
  advisories, …) is covered by an enabled leaf, provided elsewhere, or waived
  with a reason.
- **A framework you can extend.** Declare tools and presets as small Nix files;
  the loader turns them into devenv modules with stable attrpaths.
- **Agent-ready.** Vendored skills for planning, review and VCS work, plus specs
  an agent can read.

## Use it from an agent

The repository ships skills under `.agents/skills/`: EGM for design and review,
sem/weave/inspect/jj/lane/entire for version control, and OpenSpec and Spec Kit
for spec-driven work. Point your agent at them:

```bash
devenv tasks run skills:install   # materialize the declared skill tree
skills list                      # in the project shell
```

See [Agent guide](https://devenv-stdlib.github.io/devenv-stdlib/#agents) and
[Agent skills](https://devenv-stdlib.github.io/devenv-stdlib/#skills).

## Supported hosts

Ubuntu 26.04 LTS and 24.04 LTS, x86_64 or aarch64. You need `curl`, a user that
can create `/nix`, and rootless Docker for local `act`. `./setup.sh` installs
Nix, devenv and Cachix; it installs no user-global configuration and no Docker.

## Documentation

- [Overview](https://devenv-stdlib.github.io/devenv-stdlib/#overview) ·
  [Architecture](https://devenv-stdlib.github.io/devenv-stdlib/#architecture) ·
  [Standard library](https://devenv-stdlib.github.io/devenv-stdlib/#stdlib)
- [Contribution guide](https://devenv-stdlib.github.io/devenv-stdlib/#contributing)
