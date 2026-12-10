# Bootstrap

One command installs Nix and flakes if missing, configures the devenv binary cache as root, installs devenv at the locked revision, and builds this environment. It installs no user-global configuration:

```bash
./setup.sh
```

The script prints a notice that it needs `sudo` for the Nix daemon, flakes (if missing), `cachix use devenv`, and (on AppArmor hosts) Cursor Agent terminal sandbox profiles. It does **not** add your user to Nix `trusted-users`. It does **not** install Docker. This stack defaults to **rootless Docker** (`DOCKER_HOST=unix://$XDG_RUNTIME_DIR/docker.sock`) for local `act`. `devenv shell` sets that unless `CI` / `GITHUB_ACTIONS` is set (GitHub-hosted runners stay on the rootful daemon). If the user socket is missing after setup:

```bash
dockerd-rootless-setuptool.sh install
systemctl --user enable --now docker
loginctl enable-linger "$USER"
```

Override by exporting `DOCKER_HOST=unix:///var/run/docker.sock` before `devenv shell`.

Then enter the project toolchain:

```bash
devenv shell
```

The shell banner prints `devenv4monorepo ready: <user>@<hostname>` in this checkout (consumers set `name` in their `devenv.local.nix`). After that, `git`, `gh`, `jq`, `rg`, `fd`, `direnv`, `nixfmt`, `bats`, `shellcheck`, `copier`, `debtmap`, `openspec`, and `specify` are on `PATH`. `setup.sh` and every `devenv shell` entry set this repository's local git config `rerere.enabled` and `rerere.autoupdate` to `true` (remember and auto-stage recorded conflict resolutions).

## Codespaces / Dev Containers

`devcontainer.enable` writes [`.devcontainer/devcontainer.json`](../../.devcontainer/devcontainer.json) (committed) from the [devenv Codespaces integration](https://devenv.sh/integrations/codespaces-devcontainer/). Open this repo in GitHub Codespaces, or in VS Code / Cursor via **Dev Containers: Reopen in Container**. The image is `ghcr.io/cachix/devenv/devcontainer:latest`; after create it runs `devenv shell -- true` (not the full `devenv test` suite). The container is the devenv project toolchain.

## Everyday commands

| Command | Purpose |
| --- | --- |
| `./setup.sh` | Install or update Nix, devenv, and Cachix |
| `devenv update devenv-stdlib` | Bump the framework pin in `devenv.lock` (canonical yaml input; edit the URL in `devenv.yaml` first for a new tag/SHA) |
| `nix flake update devenv-stdlib` | Only with an optional separate flake (`consumer-flake.nix.example`); updates that `flake.lock` |
| `update` | Our devenv script (`devenv run update`): in a consumer tree, `devenv update`, then `catalog.local.toml` (Nix or mise), then `update.local.sh`; in this publisher checkout, refresh shipped non-Nix pins. Not the devenv CLI. |
| `non-nix:add-local` / `non-nix:remove-local` | Add or remove a team tool in `modules/non-nix/catalog.local.toml` (creates the file from root `catalog.local.toml.example` if missing). Example: `devenv tasks run non-nix:add-local -- --name example-cli --kind cli --scope project --pin 1.0.0 --mise ubi:owner/example-cli --docs 'Example CLI. Docs: https://example.com'`. |
| `devenv update` | devenv CLI: flake inputs in `devenv.lock` (including `devenv-stdlib` when present) |
| `devenv shell` | Enter the project toolchain. Status report dry-runs tracked generated files; it does not write them. |
| `ci:update-language-matrix` | Write `.github/workflows/test.yml` (`devenv tasks run ci:update-language-matrix`; `--dry-run` compares only). |
| `ci:update-anti-slop` | Write `.github/workflows/pr-quality.yml` when `ci.github_actions.anti-slop` is enabled. |
| `ci:update-pr-metrics` | Write `.github/workflows/pr-metrics.yml` when `ci.github_actions.pr-metrics` is enabled. |
| `stdlib:update-generated` | Run the generation tasks above in order. |
| `navi` | Browse repo `cheats/` plus community [denisidoro/cheats](https://github.com/denisidoro/cheats) |
| `devenv test` | Build the env, check the toolchain, and run BATS |

Optional auto-activation:

- **devenv hook** (no extra tools): add `eval "$(devenv hook bash)"` to `~/.bashrc.d/99-devenv-hook.sh` (or your shell's rc file), then `devenv allow` in this repo.
- **direnv**: install direnv yourself and hook your shell. `direnv allow` here (`.envrc` is committed).
