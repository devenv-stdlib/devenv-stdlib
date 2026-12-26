# Layout reference

Paths in **this package repository** (publisher / dogfood checkout). Consumer trees pin the flake and keep a thinner local layout — see [Consume the package](#apply).

| Path | Role |
| --- | --- |
| `setup.sh` | One-command host bootstrap (Nix, devenv, Cachix) |
| `devenv.nix` | Shell banner, tests, shell helpers on `enterShell` |
| `devenv.yaml` / `devenv.lock` | Inputs and pinned lock |
| `devenv.local.nix` | Local `name`, `languages.*`, `supported.*` (gitignored here; commit in consumers) |
| `devenv.local.nix.example` | Extra options to append (debtmap, policy, packages, `supported.*.max`) |
| `consumer-devenv.yaml.example` | Canonical consumer `devenv.yaml` (pin + inputs; imports `./devenv.nix`) |
| `consumer-devenv.nix.example` | Canonical consumer `devenv.nix` with `lib.devenv.load` and `devenv.latestVersion` |
| `consumer-flake.nix.example` | Optional consumer `flake.nix` — pin + `nixpkgs.follows` only (`lib` is the pin's sole output) |
| `examples/starter-presets/starter/` | Copyable starter composition that meets the 2.0 obligations |
| `update.local.sh` | Gitignored consumer hook; `update` runs it after local-catalog refresh |
| `catalog.local.toml.example` | Template for team tools; copy to `modules/non-nix/catalog.local.toml` |
| `modules/non-nix/catalog.local.toml` | Team tools (committed in consumers; copy from root `.example`) |
| `.cursor/rules/update.mdc` | `update` refreshes local lock/catalog; framework tools move with the flake pin |
| `.cursor/rules/nix-module-split.mdc` | Split long or duplicated Nix modules under `modules/` |
| `.cursor/rules/headroom-compress.mdc` | Call Headroom MCP only for large tool output or pastes |
| `.cursor/rules/navi-cheatsheets.mdc` | Prefer extending `cheats/*.cheat`; navi syntax; no community-sheet copies |
| `.agents/skills/` / `skills.lock.json` | Installed agent skills, namespaced by source owner (`<namespace>/<name>/`). Declarations live in `skills/`; `skills:install` / `skills:update` manage the tree. `README.md` there lists sources and licenses |
| `skills/` | Skill declarations (one file per source repository) read by `stdlib.devenv.load { skills = … }` |
| `stdlib/skills/` | Recommended skill declarations, shipped pins, and audit records included by `stdlib.devenv.load` |
| `.cursor/skills/speckit-*` | Spec Kit SDD skills for Cursor (same content as the `speckit-*` entries under `.agents/skills/`) |
| `.opencode/commands/speckit.*.md` | Spec Kit OpenCode commands (kept for a possible later migrate; Cursor remains primary) |
| `.agents/skills/.openspec-target` | OpenSpec tools marker: `cursor` + `opencode` |
| `cheats/` | Repo-local [navi](https://github.com/denisidoro/navi) sheets (`NAVI_PATH` in `devenv shell`) |
| `includes/shell/` | `nix-path.sh`, `docker-rootless.sh`, `ensure-git-rerere.sh` (setup, tests, `enterShell`) |
| `flake.nix` | Publisher flake: exposes the framework attrset as `lib` |
| `stdlib/` | Framework import (`version`, categories, harness foundations, `mkTool`, `devenv.load`) |
| `stdlib/version.nix` | `version` (`X.Y.Z`) and `apiVersion` (its major); a release rewrites `version` only |
| `tests/unit/stdlib/api.nix` | Tiered API snapshot: every exported leaf path as stable or experimental |
| `tests/unit/stdlib/packaging.nix` | Flake output names (`lib` only), what `lib.devenv` publishes, release preset |
| `modules/` | Languages, linters, hooks, container, debtmap, openspec, speckit, packages, mise, non-nix, `update`, `test` |
| `modules/languages/catalog.json` | Cycle → latest patch and EOL |
| `hooks/reference-transaction` | Tag guard, installed on `devenv shell` |
| `.github/workflows/ci.yml` | Lint (prek) first (treefmt + residual), then unit tests, integration tests, generated `test.yml`, semantic-release |
| `.github/workflows/pr-quality.yml` | peakoss/anti-slop on `pull_request`; refresh with `ci:update-anti-slop` when the preset is enabled |
| `.github/workflows/aletheore.yml` | [Aletheore](https://www.aletheore.com) evidence-grounded PR diffs on `pull_request`; refresh with `ci:update-aletheore` |
| `.github/workflows/update-lock.yml` | Weekly `devenv update git-hooks` pull request |
| `.github/workflows/test.yml` | Language matrix; refresh with `ci:update-language-matrix`; **commit** this file |
| `.devcontainer/devcontainer.json` | Written when `devcontainer.enable`; **commit** for Codespaces / Dev Containers |

Live docs: [devenv-stdlib.github.io/devenv-stdlib](https://devenv-stdlib.github.io/devenv-stdlib/).

Consumers read the framework from the `devenv-stdlib` input (`stdlib/`, publisher `flake.nix`). Details: [Standard library](#stdlib).
