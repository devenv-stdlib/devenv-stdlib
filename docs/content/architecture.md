# Architecture

A devenv-stdlib setup has three layers with three lifetimes. Each layer changes at its own pace: the package at release tags, the consumer tree per commit, and the host once per machine.

```
published package (this flake)  --flake pin-->  consumer working tree
                                                      |
                                                      | devenv shell
                                                      v
                                                project PATH
                                                      ^
host (Ubuntu 24.04 or 26.04 LTS)  --setup.sh-->  Nix, devenv, Cachix
```

## Three layers

**Package (this git repo).** The publishable devenv-stdlib flake (`outputs.lib`), the framework sources under `stdlib/`, the shippable `presets/` and `tools/`, packaging helpers, the toolchain catalog, and the docs site. You develop the package here. Consumers take framework code from the flake pin; they never copy `stdlib/` or `packaging/` out of this tree.

**Consumer (the destination monorepo).** Pins `inputs.devenv-stdlib`, calls `lib.devenv.load` with its own `./presets` and `./tools`, and owns `devenv.local.nix`. `devenv shell` is the project toolchain: git hooks, language versions, and the generated `.github/workflows/test.yml`. Leaving the directory (or unloading direnv) drops that PATH.

**Host (the person).** `setup.sh` installs Nix, devenv, and Cachix once per machine. Beyond that it installs Cursor Agent sandbox profiles on AppArmor hosts and sets this repository's git rerere config; it manages no dotfiles, editors, terminals, or prompts. Supported hosts are the current Ubuntu LTS and the previous one, with **rootless Docker** as the default Engine for local `act`; GitHub Actions keeps the runner's rootful daemon.

## How a consumer wires the pin

1. Pin `devenv-stdlib` in `devenv.yaml` (see `consumer-devenv.yaml.example`). Optionally keep a separate flake for the pin plus `nixpkgs.follows` (`consumer-flake.nix.example`); the pin publishes `lib` only.
2. In `devenv.nix`, import `inputs.devenv-stdlib.lib.devenv.load { presets = [ ./presets ]; tools = [ ./tools ]; }` (see `consumer-devenv.nix.example`). The framework catalog comes with that module from the pin. Do not import the pin tree with `flake: false`.
3. Put your own presets under `./presets/<category>/` and your own tools under `./tools/`. A preset or tool with the same attrpath or name as a framework one fails evaluation; framework entries cannot be overridden.
4. Enable languages and version bounds in the committed `devenv.local.nix` (start from `devenv.local.nix.example`). In this publisher checkout the file stays gitignored so experiments do not leak.
5. Keep optional secrets in SecretSpec or `.env`, not in the flake URL.

`devenv.nix` stays a real Nix file. Extra options (debtmap thresholds, extra packages, `supported.*.max`) live in `devenv.local.nix`; see `devenv.local.nix.example`. Bump the flake input and lock when you want a newer framework revision.

The smallest consumer setup:

```yaml
# devenv.yaml
inputs:
  devenv-stdlib:
    url: github:devenv-stdlib/devenv-stdlib/<tag-or-sha>
imports:
  - ./devenv.nix
```

```nix
# devenv.nix
{ inputs, ... }:
{
  imports = [
    (inputs.devenv-stdlib.lib.devenv.load { })
  ];
}
```

```bash
devenv shell
```

A missing `presets` path fails evaluation and a missing `tools` path is skipped, so add each argument when its directory exists. [Consume the package](#apply) covers the full layout.

## How devenv evaluates the tree

In this publisher checkout, `devenv.yaml` pins inputs and imports `modules/devenv.nix`, which calls the same `lib.devenv.load` consumers use, plus publisher-only modules. A consumer's `devenv.yaml` imports `./devenv.nix` instead. Evaluation reads `languages.*` and `supported.*` from `devenv.local.nix` when the file exists:

- Language linters follow `languages.*` through `presets/<lang>/<category>/*.nix` (`stdlib.devenv.load`). Cross-cutting linters are first-class under `linters.*` (parallel to `languages.*`) and mostly run through [treefmt](https://devenv.sh/integrations/treefmt/); the residual checks stay on prek. See [Hooks and commits](#hooks).
- CI versions follow `supported.<lang>.min`, `max`, `unsupported`, and `versions`. When min or max omits a patch (`3.12`, `22`), `modules/languages/catalog.json` supplies the latest **non-EOL** patch of each cycle in range. `refresh-toolchain-latest` rebuilds that catalog from [endoflife.date](https://endoflife.date).
- `enterShell` automatically updates the managed `.gitignore` section when `stdlib.gitignore` is enabled and either `linters.lychee` is enabled or devenv generates the pre-commit configuration. For other git-tracked generated files, it dry-runs them, and the stdlib status report names the task when a file is stale: `ci:update-language-matrix`, `ci:update-anti-slop`, `ci:update-pr-metrics`, `ci:update-aletheore`, or `stdlib:update-generated` for all. devenv `files` still writes the gitignored `.debtmap.toml` and `mise.toml`; `.devcontainer/devcontainer.json` comes from devenv `devcontainer.enable` and is committed. [prek](https://prek.j178.dev/) manages `pre-commit` and `commit-msg` only, and the generated `.pre-commit-config.yaml` is gitignored.

## Project-scoped presets

Language tool presets (`presets/<lang>/<category>/*.nix`, loaded by `stdlib.devenv.load`) are project-scoped: they generate language git hooks from `languages.*`. They do not install editor extensions, write `.vscode` files, or configure MCP servers. Enable flags come from `languages.*.enable`.

## Docker image of this devenv

`modules/container` (dogfood-only, imported by `modules/devenv.nix`) packages this dev environment as a Docker image:

- `devenv tasks run container:build` generates the managed files first (`stdlib:update-generated`), then builds the image and loads it into Docker when the daemon is reachable. The image is `pkgs.dockerTools.buildLayeredImage` over `DEVENV_PROFILE`: nixpkgs' auto-layer heuristic splits the closure into layers (largest store paths in their own layers, shared dependencies in common ones), so an unchanged part of the closure usually keeps its layer digest. Nix substitutes the unchanged store paths, Docker reuses those layers, and a rebuild only transfers the layers that changed.
- The image label `org.opencontainers.image.revision` is the current commit (`git rev-parse HEAD`), and the tag defaults to it. Run the loaded image with `docker run -it -v "$PWD:/workspace" <container.imageName>:<commit>`.
- Set `container.registry` (for example `ghcr.io/devenv-stdlib`) and run `devenv tasks run container:push` to copy the image to `<registry>/<container.imageName>:<commit>` with `skopeo` (no Docker daemon needed; authenticate to the registry first with `docker login` or `skopeo login`). Because the label claims a commit, push refuses to run when `git status --porcelain` is non-empty, when a local override (`devenv.local.nix`, `devenv.local.yaml`, `modules/non-nix/catalog.local.toml`) is baked into the profile, or when the shell profile predates `HEAD` (a commit or pull in a running shell); a dirty build still succeeds but warns.

devenv's own `containers.*` support (`devenv container build/copy/run`) is not used here: it needs the `mk-shell-bin` input, which this lockfile does not pin.

## Release loop

Every commit follows Conventional Commits (`commitlint`). On pull requests and on push to `master`/`main`, `ci.yml` runs **Lint (prek)** first (`prek run --all-files`, including the `treefmt` hook; [pre-commit.ci lite](https://pre-commit.ci/lite.html) pushes autofixes on PRs, including forks), then the unit and integration suites, then the generated `test.yml` matrix. A push to `master`/`main` also runs [semantic-release](https://semantic-release.gitbook.io/semantic-release/), which versions and tags; consumers pin those tags by default once releases exist. When enabled, pull requests also run `pr-quality.yml` ([peakoss/anti-slop](https://github.com/marketplace/actions/anti-slop) on `pull_request`; this dogfood checkout enables it through its private bundle) and `aletheore.yml` ([Aletheore](https://www.aletheore.com) evidence-grounded PR diffs).

The tag guard blocks a local `git tag` when tests fail. Semantic-release runs in GitHub Actions with `CI` / `GITHUB_ACTIONS` set, so the hook is a no-op there.
