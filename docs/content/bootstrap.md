# Bootstrap

Run one command to install Nix and flakes if missing, configure the devenv binary cache as root, install devenv at the locked revision, and build this environment:

```bash
./setup.sh
```

The script installs no user-global configuration. It prints a notice that it needs `sudo` for the Nix daemon, for flakes (if missing), for `cachix use devenv`, and, on AppArmor hosts, for Cursor Agent terminal sandbox profiles. It does **not** add your user to Nix `trusted-users`, and it does **not** install Docker.

This stack defaults to **rootless Docker** (`DOCKER_HOST=unix://$XDG_RUNTIME_DIR/docker.sock`) for local `act`. `devenv shell` sets that unless `CI` / `GITHUB_ACTIONS` is set; GitHub-hosted runners stay on the rootful daemon. If the user socket is missing after setup:

```bash
dockerd-rootless-setuptool.sh install
systemctl --user enable --now docker
loginctl enable-linger "$USER"
```

Override with `export DOCKER_HOST=unix:///var/run/docker.sock` before `devenv shell`.

Then enter the project toolchain:

```bash
devenv shell
```

The shell banner prints `devenv4monorepo ready: <user>@<hostname>` in this checkout; consumers set `name` in their `devenv.local.nix`. The shell puts `git`, `gh`, `jq`, `rg`, `fd`, `direnv`, `nixfmt`, `treefmt`, `bats`, `parallel`, `shellcheck`, `copier`, `debtmap`, `openspec`, and `specify` on `PATH`. `setup.sh` and every `devenv shell` entry also set this repository's local git config `rerere.enabled` and `rerere.autoupdate` to `true`, so git remembers and auto-stages recorded conflict resolutions.

## Codespaces / Dev Containers

`devcontainer.enable` writes `.devcontainer/devcontainer.json` (committed) from the [devenv Codespaces integration](https://devenv.sh/integrations/codespaces-devcontainer/). Open this repo in GitHub Codespaces, or in VS Code / Cursor via **Dev Containers: Reopen in Container**. The image is set by `devcontainer.settings.image` in `devenv.nix` to `ghcr.io/cachix/devenv/devcontainer:latest@sha256:124212f0c64aecdfd57acf10c959ae17708afeaf9bd1f7c823f39c5ade20b981`. This digest identifies a multi-platform image index for Linux amd64 and arm64. After create, the container runs `devenv shell -- true`, which materializes the shell only. The container is the devenv project toolchain.

To update the image, review a new digest from GHCR, change `devcontainer.settings.image`, run `devenv shell -- true`, and commit both `devenv.nix` and the regenerated `.devcontainer/devcontainer.json`. Consumers can set the same option in their own `devenv.nix`, whether they started from the Copier template or added the flake pin manually.

## Everyday commands

| Command | Purpose |
| --- | --- |
| `./setup.sh` | Install or update Nix, devenv, and Cachix |
| `devenv shell` | Enter the project toolchain. The status report dry-runs tracked generated files; it does not write them. |
| `devenv test` | Build the env, check the toolchain, and run BATS |
| `devenv update devenv-stdlib` | Bump the framework pin in `devenv.lock` (the canonical yaml input). To select another tag or SHA, edit the URL in `devenv.yaml` first. |
| `nix flake update devenv-stdlib` | Only with an optional separate flake (`consumer-flake.nix.example`); updates that `flake.lock`. |
| `devenv update` | devenv CLI: refresh flake inputs in `devenv.lock`, including `devenv-stdlib` when present. |
| `update` | Our devenv script: in a consumer tree, `devenv update`, then `catalog.local.toml` (Nix or mise), then `update.local.sh`; in this publisher checkout, refresh shipped non-Nix pins. |
| `non-nix:add-local` / `non-nix:remove-local` | Add or remove a team tool in `modules/non-nix/catalog.local.toml`; creates the file from root `catalog.local.toml.example` if missing. |
| `ci:update-language-matrix` | Write `.github/workflows/test.yml` (`devenv tasks run ci:update-language-matrix`; `--dry-run` compares only). |
| `ci:update-anti-slop` | Write `.github/workflows/pr-quality.yml` when `ci.github_actions.anti-slop` is enabled. |
| `ci:update-pr-metrics` | Write `.github/workflows/pr-metrics.yml` when `ci.github_actions.pr-metrics` is enabled. |
| `stdlib:update-generated` | Run the generation tasks above in order. |
| `navi` | Browse repo `cheats/` plus community [denisidoro/cheats](https://github.com/denisidoro/cheats). |

Run `update` from inside the shell, or with `devenv shell -- update`. Add a team tool with:

```bash
devenv tasks run non-nix:add-local -- \
  --name example-cli --kind cli --scope project --pin 1.0.0 \
  --mise ubi:owner/example-cli \
  --docs 'Example CLI. Docs: https://example.com'
```

## Auto-activation

- **devenv hook** (no extra tools): add `eval "$(devenv hook bash)"` to `~/.bashrc.d/99-devenv-hook.sh` (or your shell's rc file), then `devenv allow` in this repo.
- **direnv**: install direnv yourself and hook your shell. `direnv allow` here; `.envrc` is committed.
