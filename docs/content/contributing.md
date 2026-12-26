# Contribution guide

This page is for people changing **this package**. To consume it from a monorepo, see [Consume the package](#apply) and [Bootstrap](#bootstrap).

Clone this repository to develop or dogfood devenv-stdlib. Consumers pin the flake; they do not need this full git history.

## Prerequisites

- Ubuntu 26.04 or 24.04 LTS (x86_64 or aarch64)
- `curl` and a user that can create `/nix`
- Host [prek](https://prek.j178.dev/), nixfmt, statix, and deadnix (Homebrew on the host). Commit on the host, not inside Docker — VMware user namespaces make `bwrap` flaky.

Languages stay **off** in this repo. Do not enable `languages.javascript` or `languages.typescript` to work on `docs/`; Node comes from `pkgs.nodejs` in `modules/packages/`. `devenv.local.nix` is gitignored here so a local experiment cannot leak into the published package.

## First-time setup

```bash
./setup.sh
devenv shell
```

`setup.sh` installs Nix, devenv, and Cachix (`cachix use devenv`). It does not install a user-global profile or editor.

## Daily loop

```bash
devenv shell                 # or direnv allow once
# edit modules/, docs/content/, …
devenv test                  # enterTest + BATS
test-devenv                  # unit then integration (nix-unit, BATS, nixosTest, actionlint, act)
test-devenv-unit             # nix-unit + BATS
test-devenv-integration      # nixosTest, actionlint, act
devenv update git-hooks      # refresh only the git-hooks lock input
```

`direnv allow` uses the committed `.envrc`. Alternatively `eval "$(devenv hook bash)"` plus `devenv allow`.

Do not edit `.devenv/` or other generated files. User-facing Nix is `devenv.nix`, `devenv.yaml`, `flake.nix`, `modules/`, `presets/`, `tools/`, `stdlib/`, `skills/` and `bundle/`.

Product behavior locks for the #203 megapack live as OpenSpec living specs under `openspec/specs/` (brownfield) and Spec Kit SDD feature specs under `specs/` plus `.specify/memory/constitution.md` (stricter gates). See [OpenSpec](#openspec) and [Spec Kit](#speckit).

`modules/` is topical: devenv (`hooks/`, `languages/`, `linters/`, `container/`, `debtmap/`, `mise/`, `non-nix/`, `openspec/`, `speckit/`, `packages/`, `update/`, `test/`). `modules/devenv.nix` is the devenv barrel (`devenv.yaml` imports it explicitly). Prefer small focused files over growing grab-bags; the Cursor rule `.cursor/rules/nix-module-split.mdc` requires a split when a module mixes concerns, grows past ~100 lines, or duplicates patterns in the same directory. Obvious cuts land in the same change; large ambiguous moves need a proposed tree first.

## Maintainer workflow

Clone this repo to change the package. Bumping a shipped pin here is how the **next tag** (semantic-release) gives consumers a newer tool when they bump the flake pin.

```bash
devenv shell
update                    # rewrite in-tree pins + hashes from GitHub/npm/PyPI/Docker
# review the diff, test, commit (feat/chore), push; do not mix with docs
devenv update git-hooks   # lock only; weekly CI already does this
# devenv update nixpkgs   # only when you intend to move nixpkgs-based hook binaries
refresh-toolchain-latest  # endoflife catalog; separate from update
```

`update` in this checkout does **not** run a full `devenv update`. Lock policy stays: `git-hooks` weekly; nixpkgs only when intended. Bump the `devenv` input (and matching `require_version` / CLI install pin / `devenv.latestVersion` in `devenv.nix`) only when intentionally moving to a new devenv release.

When bumping devenv, update the `devenv` input in `devenv.yaml`, run `devenv update devenv`, and install the CLI from the new locked revision in `devenv.lock`. Then read `src/modules/latest-version` at that same revision and compare it with the new CLI version:

```bash
rev="$(jq -r '.nodes.devenv.locked.rev' devenv.lock)"
gh api -H 'Accept: application/vnd.github.raw' \
  "repos/cachix/devenv/contents/src/modules/latest-version?ref=$rev"
devenv version
```

- If the upstream `latest-version` matches the new CLI, remove the `devenv.latestVersion` override from both `devenv.nix` and `consumer-devenv.nix.example`, along with the comments that explain the override.
- If the upstream value differs from the new CLI, set `devenv.latestVersion` in both files to the new CLI version and update those comments.

With `require_version: true`, a stale override makes devenv reject the new CLI. Update the consumer example and the version mentions in [Consume the package](#apply) and [CI and tests](#ci), and update `stdlib/devenv-supported.nix` if the new release changes the language or service snapshot. Enter `devenv shell` to check that the CLI and modules versions match.

When adding a non-Nix tool to the **package**: run `devenv tasks run non-nix:add -- …` (or edit `modules/non-nix/catalog.toml` by hand) so each `[[tool]]` has a one-line `#` comment (what it does + docs URL), keep install via mise or the existing Docker/Marketplace path, and let `includes/update/non-nix.sh` bump the pin. Document it. Remove with `non-nix:remove`. Monorepo teams use `non-nix:add-local` / `non-nix:remove-local` against `modules/non-nix/catalog.local.toml` instead (committed; `update` refreshes them). The author Cursor rule enforces the comment shape. Consumers still get shipped pin moves only after a release + bumping `devenv-stdlib`. Agent skills: add or edit a declaration under `skills/` (one file per source), list the source in `.agents/skills/README.md`, then run `devenv tasks run skills:update` (re-pins at upstream HEAD and rewrites `skills.lock.json`) and `skills:install` (materializes the namespaced tree). The install task reads the lock at run time; review the diff it writes.

## Generated files

When `stdlib.gitignore` is enabled and either `linters.lychee` is enabled or devenv generates the pre-commit configuration, `enterShell` automatically updates the managed `.gitignore` section. Other tracked generated files are **not** written on `enterShell`. Dry-run on shell entry reports stale paths; write them with devenv tasks (`--dry-run` compares only, including newline-only diffs). `DEVENV_STDLIB_DRY_RUN=1 devenv tasks run stdlib:update-generated` compares every generated file at once (see [Standard library](stdlib.md#generated-files)).

| File | Writer | Git | Update |
| --- | --- | --- | --- |
| `.github/workflows/test.yml` | `ci.github_actions.language-matrix` | committed | `devenv tasks run ci:update-language-matrix` |
| `.github/workflows/pr-quality.yml` | `ci.github_actions.anti-slop` | committed | `devenv tasks run ci:update-anti-slop` |
| `.github/workflows/pr-metrics.yml` | `ci.github_actions.pr-metrics` | committed | `devenv tasks run ci:update-pr-metrics` |
| `.github/workflows/aletheore.yml` | `ci.github_actions.aletheore` | committed | `devenv tasks run ci:update-aletheore` |
| `.gitignore` (managed section) | `stdlib.gitignore` | committed when enabled | automatic on shell entry with lychee or generated pre-commit configuration; `devenv tasks run stdlib:update-gitignore` |
| language-matrix + anti-slop + pr-metrics + aletheore above | `stdlib:update-generated` | — | `devenv tasks run stdlib:update-generated` |
| `.devcontainer/devcontainer.json` | devenv `devcontainer.enable` | committed | devenv built-in |
| `.debtmap.toml` | `modules/debtmap/` | gitignored | `devenv:files` |
| `mise.toml` | `modules/mise/` from `modules/non-nix/catalog.toml` (+ `catalog.local.toml`) | gitignored | `devenv:files` |
| `.pre-commit-config.yaml` | git-hooks.nix / prek | gitignored | git-hooks |
| `devenv.lock` | devenv CLI | committed | `devenv update` |


## Documentation site

Published at [devenv-stdlib.github.io/devenv-stdlib](https://devenv-stdlib.github.io/devenv-stdlib/). The app lives in `docs/` (Vite, React, Spectrum web components, markdown via `?raw`, fenced `bash`/`nix` blocks highlighted with [Shiki](https://shiki.style/)).

```bash
docs-dev                     # http://localhost:5173
docs-build                   # docs/dist
```

Edit `docs/content/*.md`. New top-level topics: add the file, import it in `docs/src/sections.ts`. Sidenav headings are the `##` lines. `pages.yml` builds with `VITE_BASE=/devenv-stdlib/` for the GitHub Pages project path.

The README is marketing. Do not mirror these pages into `README.md`.

## Toolchain catalog

```bash
refresh-toolchain-latest
```

Fetches [endoflife.date](https://endoflife.date) into `modules/languages/catalog.json` and `includes/toolchain-latest.yml`. `includes/` holds publisher pin-refresh scripts; the catalog JSON ships with the package tree consumers can copy patterns from.

## Tests

```bash
bats -r --jobs 1 tests   # serial until verified under --jobs >1
bats tests/setup
bats tests/shell
test-devenv                  # unit then integration; writes junit/*.xml
test-devenv-unit             # nix-unit + BATS
test-devenv-integration      # nixosTest, actionlint, act
build-act-image              # devenv-act:24.04 for local act
```

| Suite | Role |
| --- | --- |
| `tests/unit/` | Main nix-unit suite: `stdlib/` and cross-cutting topics (versions, hooks, matrices, non-nix, …) |
| `tools/**/tests/{unit,integration}/` | Per-tool suites (discovered; not imported into the main suite) |
| `presets/**/tests/{unit,integration}/` | Per-preset suites (discovered) |
| `tests/setup/setup.bats` | `setup.sh` (sources the script; `main` guard) |
| `tests/update.bats` | `update` publisher vs consumer; pin helpers; no live registry |
| `tests/skills.bats` | `.agents/skills/` ↔ `skills.lock.json` consistency (namespaced tree, folder hashes); every source attributed in `.agents/skills/README.md` |
| `tests/toolchain-latest.bats` | catalog alignment, no network |
| `tests/shell/docker-rootless.bats` | `DOCKER_HOST` defaults to the rootless socket; CI is a no-op |
| `tests/shell/ensure-git-rerere.bats` | `ensure-git-rerere.sh` enables git rerere and auto-cache |
| `tests/shell/weave-git-wiring.bats` | `stdlib.vcs.weave` enterShell runs `weave setup` (stub weave on PATH) |
| `tests/shell/jj-weave-wiring.bats` | `presets.vcs/jj-weave` jj config wiring |
| `tests/shell/nix-path.bats` | `nix-path.sh` flake fallback and missing search-path cleanup |
| `tests/tag-hook.bats` | failing suite blocks `git tag` |
| `tests/import-guard.bats` | `modules/hooks/import-guard.py`: who may name `stdlib/` by path, and leaves staying in their tree |
| `tests/flake-budget.bats` | `.github/scripts/flake-budget.py`: CI rerun-pass rate and pull request gate |
| `tests/pinned-actions.bats` | `modules/hooks/pinned-actions.py`: immutable GitHub Actions references |
| `tests/integration/` | nixosTest in a `systemd-nspawn` container (generated `test.yml` + eval asserts; see [CI and tests](#ci)) |

### Test layout

- **Main / cross-cutting:** `tests/unit/default.nix` loads topic files from `tests/unit/*.nix`, `tests/unit/stdlib/`, and `tests/ci/` via `tests/lib/suite.nix` (no hard-coded topic list). Stdlib loader/API tests use **`tests/fixtures/mock-framework/`** (mock tools + presets), not the production `tools/` / `presets/` trees. `tests/unit/devenv-shell.nix` evaluates those production trees the way `modules/devenv.nix` does, so `devenv shell` preset loading is covered. `tests/unit/surface.nix` snapshots what that load declares: option paths, task names and script names. Adding one is a line in the golden; removing or renaming one is a breaking change.
- **Per tool / preset:** keep the leaf as `tools/…/<name>.nix` or `presets/…/<name>.nix`. Add a sibling directory `<name>/tests/unit/` (and optionally `integration/`) with `default.nix` plus topic files for **real** leaf coverage. `stdlib.discover` and the devenv preset collector skip `tests/` so suites are never treated as tools or presets.
- **Shared helpers:** `tests/lib/harness.nix`, `tests/lib/suite.nix`, `tests/lib/discover-suites.nix`, `tests/lib/mock-framework.nix`.
- **Contract:** the harness invariants (suite loading, owner discovery, `stdlib.nixUnit` options and task, BATS ownership, JUnit report names) are TH-01 to TH-20 in `openspec/specs/test-harness/spec.md`, each mapped to its enforcing test.
- **Run one owner suite:** `nix-unit -I nixpkgs=flake:nixpkgs -I devenv4monorepo=$PWD tools/scanners/aletheore/tests/unit/default.nix`

`test-devenv-integration` `actionlint`s generated `test.yml` and fixtures, then `act workflow_call` on the Python fixture. Skip nested act when `ACT` is set. `.actrc` maps `ubuntu-24.04`, `ubuntu-26.04`, `ubuntu-24.04-arm`, and `ubuntu-26.04-arm` to `devenv-act:24.04` (no `act-26.04` image yet). `.github/actionlint.yaml` is generated by `ci.github_actions.language-matrix` (`devenv tasks run ci:update-actionlint`) and lists the matrix runner labels until actionlint's built-in runner list includes them.

## Core concept goldens

The core concept scenarios in `openspec/specs/` have nix-unit tests named after their scenario IDs, such as `testObl01DefaultStrict` and `testX01CategoriesAndObligationsFailSeparately`.

| Tests | Scenarios |
| --- | --- |
| `tests/unit/obligations-soft.nix` | OBL-01–OBL-19 |
| `tests/unit/skills-mandate.nix` | SKL-01–SKL-10 |
| `tests/unit/categories-form-ab.nix`, `tests/unit/categories-cardinality.nix` | CAT-01–CAT-25 |
| `tests/unit/tool-minVersion.nix` | VER-01–VER-08 |
| `tests/unit/assert-config.nix` | CFG-01–CFG-16 |
| `tests/unit/assert-exec.nix` | EXE-01–EXE-13 |
| `tests/ci/generate-assert-os.nix`, `tests/ci/generate-assert-size.nix`, `tests/ci/generate-assert-step.nix` | CI-01–CI-12 |
| `tests/unit/loader-inventory.nix` | INV-01–INV-10 |
| `tests/unit/cross-layer.nix` | X-01–X-05 |
| `tests/unit/messages-catalog.nix` | Every MSG-* template |

`tests/lib/e2e.nix` exposes existing feature tests under these IDs without copying their definitions. The main suite runs each reused test under its scenario ID and removes the original name. Obligation tests set `stdlib.policy.today` to a fixed date.

`tests/skills.bats` and `tests/import-guard.bats` remain at their existing paths and test script behavior. Their message goldens are in `tests/unit/loader-inventory.nix` and `tests/unit/messages-catalog.nix`. Add new message and load-time product tests to nix-unit; BATS covers installation and shell scripts.

## Import guard

The framework is reachable only through its published surface, and a hook keeps it that way. `stdlib-import-guard` runs `modules/hooks/import-guard.py` on every `*.nix` file, locally in `prek` and in the lint job.

- Only files under `stdlib/`, `flake.nix`, and the tests listed in `modules/hooks/import-guard-tests.txt` may name `stdlib/` by path. That covers a relative path to the directory or to a file in it, the `<…/stdlib>` search-path form, and `root + "/stdlib"`. Everything else takes the `stdlib` argument or the `lib` flake output.
- A file under `tools/` or `presets/` may name paths only inside its own tree. Tests beside a leaf are exempt.

The list of tests has no wildcards. A new test that imports `stdlib/` by path adds its own line. The hook rejects an entry that is out of order, is not a test, or no longer names `stdlib/`.

The hook reads Nix files. It does not look inside shell scripts.

## Product requirements (Wiki)

Locked PRDs live on the [GitHub Wiki](https://github.com/devenv-stdlib/devenv-stdlib/wiki), not in this docs site. The Wiki is the **human-facing product lock**. [OpenSpec](#openspec) living specs (`openspec/specs/`) and [Spec Kit](#speckit) feature specs (`specs/` + `.specify/memory/constitution.md`) are the **agent/engineering implementation view** of that same lock — requirements and e2e IDs for implementers, not a second PRD archive. Keep them aligned; do not paste Wiki prose or decision history into OpenSpec/Spec Kit context.

| Issue | Wiki page |
| --- | --- |
| [#213](https://github.com/devenv-stdlib/devenv-stdlib/issues/213) | [213. Public surface and versioning (2.0)](https://github.com/devenv-stdlib/devenv-stdlib/wiki/213.-Public-surface-and-versioning-(2.0)) |
| [#214](https://github.com/devenv-stdlib/devenv-stdlib/issues/214) | [214. Consumer entrypoints](https://github.com/devenv-stdlib/devenv-stdlib/wiki/214.-Consumer-entrypoints) |
| [#215](https://github.com/devenv-stdlib/devenv-stdlib/issues/215) | [215. Categories](https://github.com/devenv-stdlib/devenv-stdlib/wiki/215.-Categories) |

## Commits and tags

One topic per commit. Subjects must pass `commitlint` (`@commitlint/config-conventional`) so semantic-release can version from `master`/`main`.

```
<type>: <imperative summary>
```

Types: `feat`, `fix`, `docs`, `ci`, `test`, `chore`. A `!` before the colon (`feat!:`, `fix(stdlib)!:`) or a `BREAKING CHANGE:` footer makes a major release.

`ci.yml` runs the `Semantic release` job on a push to `master` or `main` after the integration tests and the fresh-consumer smoke job pass, unless the `RELEASE_HOLD` repository variable is `true`. While it is `true` the job is skipped: no tag, no GitHub Release, and no rewrite of `stdlib/version.nix`. The other jobs in `ci.yml` still run. With any other value, or no variable, the job runs on the next such push. semantic-release then reads every commit since the last tag, so the commits merged under the hold ship as one release, and the breaking ones among them make it a single major release.

`prek` runs `pre-commit` and `commit-msg`. `hooks/reference-transaction` (installed on `enterShell`) runs the suite when a tag is created or force-moved. `DEVENV_SKIP_TAG_TESTS=1 git tag …` bypasses it. The hook is a no-op when `CI` or `GITHUB_ACTIONS` is set.


## Repository layout

| Path | Role |
| --- | --- |
| `setup.sh` | Host bootstrap (Nix, devenv, Cachix) |
| `includes/` | Catalog refresh YAML and pin refreshers (`includes/update/non-nix.sh`) |
| `modules/non-nix/` | Shipped `catalog.toml`, `edit-catalog.sh`, optional `catalog.local.toml` (monorepo), resolve/TOML helpers |
| `modules/mise/` | Project `mise.toml` + `mise:install` |
| `.cursor/rules/worktrees-and-stacked-prs.mdc` | One worktree+branch per feature; stack related PRs with `gh stack` |
| `.cursor/rules/update.mdc` | Consumer rule: `update` vs devenv-stdlib pin |
| `.cursor/rules/nix-module-split.mdc` | Split long or duplicated Nix modules; topical `modules/` layout |
| `.cursor/rules/headroom-compress.mdc` | Call Headroom MCP only for large blobs |
| `.cursor/rules/navi-cheatsheets.mdc` | Prefer extending `cheats/*.cheat`; navi syntax |
| `.cursor/rules/non-nix-update.mdc` | Author pin/refresher rule |
| `.agents/skills/` / `skills.lock.json` | Installed agent skills, namespaced by source (`skills:install`; `skills:update` re-pins). Declarations live in `skills/` |
| `cheats/` | Repo-local navi sheets (`NAVI_PATH` via `devenv shell`; copied) |
| `modules/languages/catalog.json` | Cycle → latest patch and EOL |
| `modules/update/` | `update` script (publisher pins vs consumer lock) |
| `docs/` | Pages site |
| `devenv.nix` / `devenv.yaml` / `devenv.lock` | Shell, inputs, lock |
| `flake.nix` | Publisher flake. The output `lib` is the devenv-stdlib attrset |
| `consumer-devenv.yaml.example` / `consumer-devenv.nix.example` | Canonical consumer entry (pin in yaml; `lib.devenv.load` in nix) |
| `consumer-flake.nix.example` | Optional pin + `nixpkgs.follows` helper (not the shell wire) |
| `stdlib/` | `mkTool`, `devenv.load`, `version.nix`, categories, harness foundations. Import path is `stdlib`, not `lib/` |
| `includes/shell/` | Shared shell scripts sourced from `setup.sh`, `enterShell`, and tests |
| `modules/` | Barrel `devenv.nix` plus topical packages, languages, linters, hooks, debtmap, openspec, speckit, mise, non-nix, update, test |
| `hooks/reference-transaction` | Tag guard |
| `commitlint.config.mjs` / `.releaserc.json` | Commits and releases |
| `tests/` | nix-unit, BATS, nixosTest, act image |
| `devenv.local.nix.example` / `catalog.local.toml.example` | Extra options / team tools template |

## Local overrides

In **this** repo, `devenv.local.nix` stays gitignored. Do not commit language enables here.

In a **consumer** monorepo, commit `devenv.local.nix`, and add extras from `devenv.local.nix.example`.
