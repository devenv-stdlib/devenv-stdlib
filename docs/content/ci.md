# CI and tests

This page covers the CI workflows, the test suites behind them, and the commands that reproduce those suites locally. Run the commands from `devenv shell`.

[BATS](https://bats-core.readthedocs.io/) tests live in `tests/`:

```bash
bats -r --jobs 1 tests   # full suite (serial; git 2.55 + Nix fetcher races)
bats tests/setup         # setup.sh only
bats tests/shell         # nix-path, docker-rootless, ensure-git-rerere
```

## Test suites

`test-devenv-unit` runs `nix-unit:test` (all `tools/**` and `presets/**` unit suites, plus `tests/unit` when present) and then BATS. CI runs those as two steps: `nix-unit:test`, then `devenv:test-devenv-bats`. BATS TAP goes to `junit/bats.log`; the CI log shows a pass count, or the full log on failure. If the first run produces no JUnit report, BATS reruns with the JUnit formatter and writes that run's diagnostics to `junit/bats-junit-fallback.log`. On a fallback failure, the runner prints a bounded view of this log, including diagnostic lines, and the test failures recorded in the JUnit report. Both full logs remain on disk.

nix-unit runs several suites. The main suite covers stdlib and other cross-cutting topics under `tests/unit/`. The runner then discovers each `tools/**/tests/unit/default.nix` and `presets/**/tests/unit/default.nix` and runs it as a separate suite, producing `nix-unit.xml` plus `nix-unit-<slug>.xml`. The slug encodes `/` as `--`; if two suites produce the same slug, the task fails before running any suite and names both paths. See the [Test layout](#contributing-test-layout) section. The JUnit XML reporter is a private stdlib detail (`stdlib/private/nix-unit-junit.py`); the `nix-unit:test` task runs it for you. The harness contract is TH-01 to TH-20 in `openspec/specs/test-harness/spec.md`.

`test-devenv-integration` runs the main nixosTest in a `systemd-nspawn` container (`containers.machine` in `tests/integration/default.nix`) and actionlint, then builds every discovered `tools|presets/**/tests/integration/default.nix`. On GitHub-hosted runners (`GITHUB_ACTIONS`) it skips nested act, because the language matrix already runs through the reusable `test.yml`. Locally, integration still runs act with matrix cells pinned one at a time. Integration `nix-build` uses `-j "$(nproc)"`. The integration runner defaults `<nixpkgs>` to the nixpkgs used by the devenv shell, as locked in `devenv.lock`; an existing `nixpkgs=` entry in `NIX_PATH` takes precedence. Act step output is captured per job and printed only on failure.

The integration container requires a Linux Nix daemon configured as follows. The integration job in `.github/workflows/ci.yml` applies these settings through `cachix/install-nix-action`.

```nix
{
  nix.settings = {
    auto-allocate-uids = true;
    extra-system-features = [ "uid-range" ];
    experimental-features = [
      "nix-command"
      "flakes"
      "auto-allocate-uids"
      "cgroups"
    ];
  };
}
```

For a non-NixOS host, add the equivalent settings to `/etc/nix/nix.conf` and restart the Nix daemon. See the [NixOS test requirements](https://nixos.org/manual/nixos/unstable/#sec-running-nixos-tests-requirements).

Local `test-devenv` runs the unit suite and then the integration suite, skipping integration when unit failed. Each nix-unit suite stays single-process (no `--jobs`).

## Workflows

| Workflow | Trigger | Runs |
| --- | --- | --- |
| `ci.yml` | Push to `main`/`master` and every pull request | **Lint (prek)** first (fail-fast; treefmt + residual prek). On PRs, **Detect path changes** skips unit, integration, or language-matrix jobs when their paths are untouched; a push to `main`/`master` always runs the full suite. Unit cells run `nix-unit:test`, then `devenv:test-devenv-bats`. **Fresh-consumer smoke** runs on every pull request and trunk push. Path-skipped jobs report as skipped under the ruleset's real job names. |
| `test.yml` | Called from `ci.yml` | Per-language tests (`devenv test` without repeating git hooks) for each supported version, on Ubuntu 24.04 and 26.04. Job titles name the language and version. |
| `setup-tests.yml` | Changes to setup or tag-hook paths, every tag push, and every pull request | **setup.sh BATS** when setup paths change (path filter on PRs, `paths:` on pushes; skipped when untouched). |
| `pages.yml` | Push to `main`/`master`, pull requests, or manual | **Build docs site** when `docs/**` (or this workflow) changes on PRs; always on trunk push or `workflow_dispatch` so deploy has an artifact. |
| `pr-quality.yml` | `pull_request` (`opened` / `synchronize` / `reopened` / `ready_for_review`) | [peakoss/anti-slop](https://github.com/marketplace/actions/anti-slop) when `presets.ci.github_actions.anti-slop.enable` is set. Runs in parallel with **Lint (prek)** as its own workflow, with no `needs:` gate. The **`PR quality (anti-slop)`** check fails when the gate fails; add that context to the branch ruleset after merge to block merge. Drafts are exempt by default. |
| `pr-metrics.yml` | Pull request (`opened` / `synchronize` / `ready_for_review` / `edited` / …) | [microsoft/PR-Metrics](https://github.com/marketplace/actions/pr-metrics) when `presets.ci.github_actions.pr-metrics.enable` is set. Runs in parallel with **Lint (prek)** as its own workflow. The **`PR size (pr-metrics)`** check fails when reject-above-medium trips; add that context to the branch ruleset after merge to block merge. Drafts are skipped by default. |
| `aletheore.yml` | Pull request | [Aletheore](https://www.aletheore.com) ([Marketplace Action](https://github.com/marketplace/actions/aletheore)) evidence-grounded PR diff review, in parallel with **Lint (prek)** as its own workflow. The **`Security review (Aletheore)`** check fails when `fail-on-new-secrets` (default true) trips; add that context to the branch ruleset after merge to block merge. No draft exemption. |
| `advisories.yml` | Daily schedule and `workflow_dispatch`, when enabled | [osv-scanner](https://google.github.io/osv-scanner/) over the project's lockfiles when `presets.ci.github_actions.advisories.enable` is set. A known advisory fails the run. It is not a pull request check. |
| `flake-budget.yml` | Pull requests, daily schedule, or manual | Measures the CI rerun-pass rate and requires a flake fix when it exceeds 10%. |
| `skills-audit.yml` | Push to `main`/`master`, pull requests, or manual | Verifies recorded security reviews of recommended skills and runs [skills-evals](https://github.com/ahnafyy/skills-evals). See [Agent skills](#skills). |
| `update-lock.yml` | Weekly Monday and `workflow_dispatch` | `devenv update git-hooks` only; opens a PR when that input changes. |

CI and `setup.sh` install the devenv CLI from the **locked** `devenv` input revision in `devenv.lock` (`github:cachix/devenv/<rev>`), not from floating `nixpkgs#devenv`. That keeps the CLI aligned with `require_version: true` in `devenv.yaml`. The v2.4.0 modules tag still ships `latest-version=2.3.1`, so `devenv.nix` sets `devenv.latestVersion = "2.4.0"` to match the release CLI.

## CI flake budget

`.github/workflows/flake-budget.yml` runs `.github/scripts/flake-budget.py` on every pull request and once a day. It measures runs of `ci.yml` created during the last 14 days and writes the result to the workflow job summary. Each workflow run counts once, even if it was rerun several times.

A **rerun-pass** is a run that succeeds after an earlier attempt failed, timed out, or failed to start. The rate is the number of rerun-pass runs divided by the number of measured runs:

- Cancelled attempts, including those cancelled by concurrency, are ignored. A run with only cancelled attempts is excluded entirely.
- A run that succeeds after only cancelled attempts counts as a normal success.
- If a run failed and a later rerun was cancelled, the earlier failure remains in the measured runs.
- Runs still in progress and skipped runs are excluded.
- Runs that remain failed count in the denominator but not in the numerator.

If the rate is **greater than 10%**, the **CI flake budget** check fails pull requests unless they are dedicated flake fixes. Exactly 10% is within budget. To submit a flake fix:

1. Give the pull request a title starting with `fix(flake):`, `test(flake):`, or `ci(flake):`.
2. Add a line to its description such as `Flake fix: serialize concurrent cache restores.`
3. Leave feature commits (`feat: ...`) out of that pull request.

Reviewers verify that the change actually addresses the flakiness. Once a flake-fix pull request merges into the default branch, the measurement window starts again after that merge, so feature work can resume. The rate also recovers when older runs leave the 14-day window. If the GitHub API cannot provide the required data, the check fails.

To require this check before merging, add **CI flake budget** to the branch ruleset's required checks. Run the measurement locally with an authenticated GitHub CLI:

```bash
python3 .github/scripts/flake-budget.py --repo devenv-stdlib/devenv-stdlib
```

## Pinned CI and release dependencies

External `uses:` references in `.github/workflows/` are pinned to full commit SHAs, with the version tag in a trailing comment. Local reusable workflows such as `./.github/workflows/test.yml` use the current checkout. The `pinned-actions` prek hook runs `modules/hooks/pinned-actions.py` locally and in **Lint (prek)**. It also checks composite actions and the built-in workflow generators. Docker actions must use a `sha256` digest.

```bash
prek run pinned-actions --all-files
```

When updating a generated workflow, update its generator as well and run `devenv tasks run stdlib:update-generated`. The language-matrix pins live in `stdlib/ci/backends/github_actions.nix` and `stdlib/ci/private/github-actions-yaml.nix`; other CI presets define their own pins.

The release job installs semantic-release plugins with `npm ci` from `.github/release/package.json` and `.github/release/package-lock.json`, which lock the plugins and their transitive dependencies. To update a plugin, change its exact version in `.github/release/package.json`, run `npm install --prefix .github/release --package-lock-only --ignore-scripts`, and commit both files.

`renovate.json` configures weekly Renovate pull requests for GitHub Actions and the release plugins. Custom matchers update the Nix generators and golden tests together with the workflows. Enable the [Renovate GitHub App](https://github.com/apps/renovate) for the repository to run it. Review each update and regenerate workflows if the generated-file check reports a difference.

## Runners and act

### Runner catalog

`stdlib.ci.runners` (`stdlib/ci/runners.nix`) is the single source of runner labels and facts for the language-matrix/MatrixPlan path: the matrix profiles, the empty workflow, and the host policy reference a runner by id, so no `runs-on` string is declared twice there. The opt-in host workflows (anti-slop, pr-metrics, aletheore, advisories) keep their own static `runs-on: ubuntu-24.04` job. An entry is:

```nix
id -> {
  runsOn = [ "ubuntu-26.04" ];  # non-empty GHA label list
  os = "linux";
  arch = "x86_64";
  provider = "github_actions";  # or "depot", "runs-on", ...
  release = "26.04";           # optional
  distro = "ubuntu";           # optional
  cpu = 4;                     # optional cores
  memory = 16;                 # optional GiB
}
```

Generated workflows keep the runner label or label list in `matrix.os` for `runs-on`. Job names and Nix cache keys use the scalar `matrix.runner_name`: the label itself for a single-label runner, or the runner profile id for a multi-label runner.

GitHub-hosted ids name the facts (`ubuntu-2604-x86_64`); external-provider entries are provider-prefixed (`depot-ubuntu-2404-x86_64`). External GitHub Actions runner providers (Depot, RunsOn, …) are catalog entries only: their provider-specific labels live in the entry's `runsOn`, never at a matrix call site. `stdlib.ci.runners.select { os, arch, release, distro, provider, cpu, memory }` selects participating ids (omitted keys match everything; `cpu`/`memory` are minimum floors), `get` returns one entry (unknown id throws), `problems` reports malformed entries, and `profile` / `profilesFor` give the MatrixPlan profile shape. `cpu`/`memory` feed the CPU/memory size assert (`stdlib.assert.ci`, see [CI asserts](#ci-asserts)).


Host policy is the **current Ubuntu LTS and the previous one** (`stdlib/versions.nix` `ubuntuLts`: 26.04 and 24.04, read from the runner catalog). Language jobs and unit / integration / `setup-tests.yml` expand across those runners when their path filters match. Lint (`prek`), path-detect jobs, the docs build, `aletheore.yml`, `update-lock.yml`, and semantic-release stay on `ubuntu-24.04`.

Local `act` maps `ubuntu-24.04`, `ubuntu-26.04`, `ubuntu-24.04-arm`, and `ubuntu-26.04-arm` to `devenv-act:24.04` and uses **rootless Docker** (`DOCKER_HOST`). The ARM labels run on the host architecture of the local Docker engine. Act mounts a Docker volume at `/nix`; the "Own workspace under act" step chowns it to the runner user so `install-nix-action` can do a single-user install. Local `test-devenv-integration` runs each act job with `-j`, one matrix cell at a time: `--concurrent-jobs 1` alone still overlapped cells on the shared volume and hit ENOSPC. It passes `TMPDIR` / `RUNNER_TEMP` because `install-nix-action` expands `RUNNER_TEMP` under `set -u`.

GitHub-hosted runners skip nested act entirely (`GITHUB_ACTIONS`) and keep the rootful daemon for any other Docker use. `.github/actionlint.yaml` is generated by `ci.github_actions.language-matrix` (`devenv tasks run ci:update-actionlint`) and declares the matrix runner labels actionlint 1.7.12 does not know yet (`self-hosted-runner.labels`), so generated workflows lint clean.

## Nix cache and tokens

Host jobs restore `/nix` from the GitHub Actions cache (`cache-nix-action/restore`), then **always save** after the job (`cache-nix-action/save` with `if: always()`) so a failed run still seeds the next restore. The combined action's post step only runs on success, which left `test-devenv` with no cache keys. Act skips the Actions cache (`!env.ACT`); nested jobs reuse the Docker `/nix` volume for that host run only. `cachix use devenv` stays pull-only (no push token).

`ci.yml` and the generated `test.yml` set `MISE_GITHUB_TOKEN: ${{ github.token }}` at the workflow level. Every `devenv shell` and `devenv test` runs `mise install`, and `github:` tools such as debtmap call the GitHub API, which allows 60 unauthenticated requests per hour per runner IP. The built-in token needs no repository secret. Local nested `act` receives the token through protected temporary files passed with `--secret-file`, `--env-file`, and the container `--env-file` option. It preserves other entries from the project's `.env` and `.secrets` files and removes the temporary files after the act runs. The Lint job still clears `GITHUB_TOKEN` and `GH_TOKEN` for hooks, and its token is read-only (`contents: read`).

## Generated workflows

`devenv shell` does not write `.github/workflows/test.yml` or `.github/actionlint.yaml`. The stdlib status report dry-runs both files and names `devenv tasks run ci:update-language-matrix` / `ci:update-actionlint` (or `stdlib:update-generated`) when they are stale. The writer is the composable preset `ci.github_actions.language-matrix` (`presets/ci/github_actions/language-matrix.nix`).

This repository defines its Python and JavaScript matrix selection in `bundle/ci/dogfood.nix`, so a fresh checkout generates the committed `test.yml` without `devenv.local.nix`. The `check-language-matrix-workflow` job in `ci.yml` runs `ci:update-language-matrix` and `ci:update-actionlint` with `DEVENV_STDLIB_DRY_RUN=1`. It prints a diff and fails when either committed file differs from the generated output, before the language-matrix jobs run.

`devenv shell` does not write `.github/workflows/pr-quality.yml` or `.github/workflows/pr-metrics.yml` either. When you enable `ci.github_actions.anti-slop` or `ci.github_actions.pr-metrics`, the stdlib status report dry-runs those files and names `devenv tasks run ci:update-anti-slop` / `ci:update-pr-metrics` (or `stdlib:update-generated`) when they are stale.

The language matrix, advisory, and PR metrics workflows pin `actions/checkout` v6.1.0 by commit, which supports SHA-256 and SHA-1 repositories. Aletheore uses its own pinned checkout action, v7. After upgrading devenv-stdlib, run `devenv tasks run stdlib:update-generated` and commit the regenerated workflows.

## Matrix plan

The `presets.typescript.ci-matrix` preset adds TypeScript to the JavaScript CI matrix. When TypeScript is available only through a category policy override (`stdlib.categories.policies.typescript.available` or `mode = "on"`), the preset includes it if `supported.javascript.runtimes` is non-empty. Enabling `languages.typescript.enable` always includes TypeScript, and generation fails if no JavaScript runtime is configured.
The `ci.github_actions.language-matrix` preset declares `supported.python`, `supported.rust`, `supported.go`, and `supported.javascript`, including when only the CI presets are loaded. If a language's `presets.<lang>.supported` preset (or `presets.typescript.ci-matrix`) is not loaded, that language enters the matrix when `languages.<lang>.enable` is true, unless `stdlib.lang.<lang>.ciMatrix` is set explicitly. With the full loader, the language presets continue to control matrix membership.

The build matrix is a provider-agnostic **MatrixPlan** (`stdlib.ci.matrix`): named dimensions; cartesian or explicit allow lists; `exclude` filters; `include` cells appended after exclusion; and abstract **runner profiles** with a `providers.github_actions` bag (`runs-on`, …). Runner profile ids are runner catalog ids (`stdlib.ci.runners`, see [Runner catalog](#runner-catalog)). A declared job that expands to zero cells fails at plan construction instead of being silently omitted, and a dimension value cannot overwrite a reserved cell key (`runner`, `command`, `optional`, `providers`, `secrets`, `env`, `commandProfile`). Opt-in dimensions cover **fixtures** (for example `none` / `postgres`), **processes**, and **architecture** (`x86_64` / `aarch64` runner profile catalogs). Pass them through `versions.languageMatrixPlan` as `fixtures`, `processes`, and `arches`. Fixture and process values are resolved against their catalogs (`matrix.fixtureProvisioning`), an unknown value fails instead of running an inert cell, and fixture services become devenv options on the test command (each cell carries its own fixture's flags as `fixture_args`, interpolated as `devenv${{ matrix.fixture_args }}`). A `runnerProfiles` override is filtered by `arches` too.

Without those arguments the plan stays x86_64-only with no fixture or process dimension, so the generated `test.yml` is unchanged.

**Project configuration.** Set the same dimensions on `presets.ci.github_actions.language-matrix` in `devenv.nix`, then run `devenv tasks run stdlib:update-generated`:

```nix
presets.ci.github_actions.language-matrix = {
  enable = true;
  arches = [ "x86_64" "aarch64" ];
  fixtures = [ "none" "postgres" ];
  expansionProfile = null;
  strategy = {
    failFast = false;
    maxParallel = 4;
    maxCells = 64;
  };
};
```

The preset also accepts `runnerProfiles` and `fixtureProfiles` to replace the built-in catalogs. Runner profile ids must exist in `stdlib.ci.runners`; use `stdlib.ci.runners.profilesFor` to select them. A custom fixture has the form `cache.services.redis.enable = true`. The generated workflow and the status report use the same settings. Process provisioning for CI cells is planned for 2.1 and is not exposed by this preset.

**Python runtimes.** `supported.python.implementations` selects `cpython`, `pypy`, or both; repeated entries produce one set of cells. Each generated Python cell passes its implementation and version to the CI preset, which sets `languages.python.package`. CPython cells install the exact version from the locked `nixpkgs-python` input. PyPy cells install the corresponding `pkgs.pypy<major><minor>` package, for example `pkgs.pypy311` for Python 3.11. If the selected interpreter is unavailable, the cell fails with an error naming the missing version. The locked nixpkgs provides PyPy for Python 3.10 and 3.11, so choose a Python range that includes the PyPy versions you want to test.

**Lint and tests.** `presets.ci.github_actions.language-matrix.hooks` controls where the generated workflow runs git hooks:

| Value | Behavior |
| --- | --- |
| `"separate"` (default) | One `language-matrix-lint` job enables the matrix languages and runs `ci:language-matrix-lint`; matrix cells wait for it and run only `enterTest`. |
| `"external"` | The caller runs lint separately; matrix cells run only `enterTest`. This repository uses this value because `ci.yml` has **Lint (prek)**. |
| `"matrix"` | Every matrix cell runs the git hooks before `enterTest`. |

Local `devenv test` continues to run git hooks before `enterTest`.

**Expansion profiles** (`pr` / `schedule` / `push`) select a cell subset from the same plan. `pr` keeps only current-LTS runners by default. A job's `expansionProfiles.pr` overlay with a non-empty `match` or `matchAny` replaces that default; `schedule` and `push` keep every cell. To apply a profile, set `expansionProfile` on `languageMatrixPlan`, or call `matrix.forProfile plan "pr"` after `plan`.

The GHA backend (`stdlib.ci.backends.github_actions.render`) turns a plan into `test.yml`. GitLab CI, CircleCI, and Bitbucket Pipelines are out of scope for this phase (tracked separately). Cross-language matrices (Rust × Python) are not supported yet. The stdlib status report (eval warnings + `enterShell`) lists the resulting matrix alongside enabled git-hooks. Its runners and architectures come from the cells remaining after expansion-profile filtering, and each cell lists its `fixture` and `process` values when those dimensions are enabled. An empty plan lists the runners used by the no-language workflow.

## CI asserts

`stdlib."assert".ci` (`stdlib/assert/ci/`) checks a MatrixPlan at generate time against the locked CI schema rows (#298–#301). The language-matrix preset runs `checkPlan` on its plan before rendering, so a misconfigured matrix fails evaluation instead of writing a workflow that silently tests nothing. Every check throws the locked `MSG-CI-*` text on failure; the `*Problems` variants return the list instead, and `checkPlan` returns the plan unchanged on success so a caller can render the result.

| Function | Row | Rules |
| --- | --- | --- |
| `stepProblems` / `checkSteps` | S3/S4 (#298) | Every step sets a non-empty `uses` or `run` (`MSG-CI-STEP-EMPTY`) and is not inert (`MSG-CI-STEP-INERT`): it rejects a literal falsy `if` (`false`, `0`, `""`, wrapped in `${{ }}` or not) and a no-op run (every line blank, a comment, `true`, `:` or `exit 0`). Undecidable conditions are not inert, since they may run. |
| `runnerProblems` / `checkRunner` | J1/J2 (#300) | `runs-on` resolves to a runner id from the catalog. The catalog entry is the OS under test: declared `os` / `distro` / `arch` must match, `release` is a minimum, and a missing entry fails (`MSG-CI-OS`). |
| `runnerProblems` / `checkRunner` | J3 (#301) | `cpu` / `memory` floors must fit the catalog entry, in cores and GiB (`MSG-CI-SIZE`). Larger and external entries (Depot 16 / 64, RunsOn 8 / 32) satisfy bigger floors; absent metadata counts as zero. |
| `planSteps` / `planProblems` / `checkPlan` | all | Walks every job in order: a job with no cells fails (`MSG-CI-MATRIX-EMPTY`), then the steps the GHA backend renders for it (attachment slots around the Test command), then each cell's runner. `catalog` overrides the id → entry map (default: the shipped runner catalog). |

Floors come from the runner profile metadata merged with an optional per-job `requires = { os; distro; release; arch; cpu; memory; }` attrset (`requires` wins). Parked catalog rows (J4–J10, soft S\*, P\*, G\*) stay parked: only the locked rows above are enforced.

## Opt-in Actions presets

Marketplace Actions are off by default. Consumers enable the same presets this template dogfoods:

```nix
presets.ci.github_actions.anti-slop.enable = true;
presets.ci.github_actions.pr-metrics.enable = true;
```

Then run `devenv tasks run ci:update-anti-slop` / `ci:update-pr-metrics` (or `stdlib:update-generated`) and commit the workflow files.

### Anti-slop

The anti-slop workflow ([peakoss/anti-slop](https://github.com/peakoss/anti-slop)) runs on `pull_request` (`opened`, `synchronize`, `reopened`, `ready_for_review`): a forge-side PR quality gate that runs **in parallel** with Lint (prek) in `ci.yml` as a separate workflow. Unit and integration still use lint as their fail-fast `needs:` gate. A gate failure fails the **`PR quality (anti-slop)`** check run (job `name:`, same style as Lint); require that context on the branch ruleset after merge to stop merge when the gate fails. `exemptDraftPrs` (default true) skips scanning drafts: keep the ruleset's "do not require on drafts" aligned, or set `exemptDraftPrs = false` for always-on. `ready_for_review` is required because anti-slop reads draft status from the Actions event payload only; re-runs keep a frozen draft-era payload, so draft→ready must start a new run.

It intentionally uses `pull_request` so the workflow file on the PR head is eligible to run, which lets you dogfood it on the introducing PR and on any tip that has not landed on the default branch. `pull_request_target` would load the workflow from the repository's default branch instead of the PR's base. Tradeoff: for fork PRs GitHub often makes the `pull_request` token read-only, so `close-pr` may not close outsider PRs despite `pull-requests: write`. After `pr-quality.yml` is on the **default** branch, consumers who need privileged fork-close can change the committed workflow's `on:` to `pull_request_target` with `types: [opened, synchronize, reopened, ready_for_review]`, keeping the job API-only with no checkout of the PR head. On public repositories without an applicable Actions event policy that allows `pull_request_target`, GitHub's default event policy blocks those runs starting 2 November 2026 (private and internal repos are not covered); see [About Actions policies](https://docs.github.com/en/actions/concepts/about-actions-policies). It is not a treefmt or prek hook and cannot run locally.

Tune anti-slop with `action` (the default pins the v0.3.0 commit SHA; `actionComment` labels the `uses:` line), `maxFailures`, `closePr` (false by default: scan without auto-close; set true for close-on-fail), `exemptDraftPrs` (drafts exempt by default), `exemptAuthorAssociation` (empty by default, so no OWNER/MEMBER/COLLABORATOR skip; the marketplace default would exempt those), `requireCommitAuthorMatch` (false by default; set true to ban non-author commits and LLM tips), `requireMaintainerCanModify` (false by default: the marketplace check fails every same-repo PR because GitHub always reports `maintainer_can_modify: false` when head and base share a repo), or `extraWith` for further Action inputs. Disable with `enable = false` and remove the workflow file. See `presets/examples/ci-anti-slop.nix` and `presets/examples/ci-pr-metrics.nix`.

### Aletheore

The **opt-in** composable preset `ci.github_actions.aletheore` (`presets/ci/github_actions/aletheore.nix`) owns `.github/workflows/aletheore.yml`. This dogfood checkout enables it through its project baseline bundle. Community licensing is PolyForm Noncommercial; commercial or org use needs a separate Aletheore license.

The workflow runs the free [Aletheore](https://www.aletheore.com) Community Action ([`Aletheore/Aletheore`](https://github.com/Aletheore/Aletheore) on the [Marketplace](https://github.com/marketplace/actions/aletheore)) on `pull_request`. It reports secrets, dependency vulnerabilities, and layer-convention violations as a PR comment, annotations, and a Step Summary. It runs **in parallel** with Lint (prek) as a separate workflow, with no lint gate. It complements CodeRabbit and anti-slop, and it is not a treefmt or prek hook.

Setup steps:

1. Refresh the file with `devenv tasks run ci:update-aletheore` (or `stdlib:update-generated`). `devenv shell` does not write it; the stdlib status report names the task when the file is stale.
2. After merge, require the **`Security review (Aletheore)`** check on the branch ruleset so a failing gate blocks merge.

The same preset enables the local Aletheore CLI (`tools.scanners.aletheore` → non-Nix catalog `pipx:aletheore`), so `aletheore scan` is on PATH in the devenv shell. The pin defaults to the v0.9.22 release commit (`Aletheore/Aletheore@24f816e9297f87853b09fe514081863dc6604d30`, tag in `actionComment`), and `fail-on-new-secrets` defaults to true. Tune `failOnNewVulnerabilities`, `failOnNewLayerViolations`, `postPrComment`, or `action`, or pass further Action inputs via `extraWith`. Turning the preset back off drops `tools.aletheore`; remove the committed workflow file yourself. For hosted PR review, AIRview, and other paid features, see [aletheore.com](https://www.aletheore.com).

### Advisories

The **opt-in** composable preset `ci.github_actions.advisories` (`presets/ci/github_actions/advisories.nix`) owns `.github/workflows/advisories.yml` and covers the `supply.advisories` obligation. The workflow runs [osv-scanner](https://google.github.io/osv-scanner/) over every lockfile in the checkout, once a day and on `workflow_dispatch`. It does not run on pull requests or on commits: the scan needs the network, and its result changes when an advisory is published, not when the repository changes. A known advisory fails the run. A project with no lockfile passes.

```nix
presets.ci.github_actions.advisories = {
  enable = true;
  schedule = "23 4 * * *"; # cron in UTC; this is the default
  excludes = [ ".agents/skills" ]; # vendored directories the project does not maintain
};
```

Then run `devenv tasks run ci:update-advisories` (or `stdlib:update-generated`) and commit the workflow file. The preset also puts `osv-scanner` in the shell and adds a `scan-advisories` script, which is the command the workflow runs, so you can run the same scan locally. Each `excludes` entry is a directory, `g:<glob>`, or `r:<regex>`, in the form osv-scanner's `--experimental-exclude` takes. The scan skips files that `.gitignore` excludes. Turning the preset back off drops the tool and the script; remove the committed workflow file yourself.

## CI attachments

`stdlib.ci.attachments` (phase 1) is a sibling IR for extra job steps: build caches, coverage upload, and test reporters, placed in slots around the primary command (`pre-toolchain`, `pre-command`, `post-command`, `always`). The GHA backend merges an `attachments` attr on the MatrixPlan into those slots; an empty plan leaves `test.yml` unchanged. Attachment secrets render as `${{ secrets.NAME }}`, so the job that calls `test.yml` needs `secrets: inherit` (`ci.yml` sets it). Artifact uploads are named `<id>-<job>-<cell index>` so matrix cells do not collide. Real pins (mr-boxington-action, Codecov, EnricoMi) land in later phases.

## Fresh-consumer smoke

The **Fresh-consumer smoke** job in `ci.yml` runs on every pull request and every push to `main`/`master`. Semantic release waits for it to pass. It creates a separate git repository from `consumer-devenv.yaml.example`, `consumer-devenv.nix.example`, and `consumer-flake.nix.example`, points the pin at the checkout under test, copies `examples/starter-presets/starter/`, and enables Python. It runs `devenv shell` and `devenv test`, then adds the consumer acceptance examples in `tests/consumer-smoke/acceptance/` and runs both commands again. A second scratch consumer evaluates the Rust language example and the Form A category overlay.

Reproduce it with Nix and the devenv CLI installed:

```shell
bash tests/consumer-smoke/run.sh
CONSUMER_SMOKE_DIR=/tmp/fresh-consumer bash tests/consumer-smoke/run.sh  # keep the scratch files; directory must not exist
```

## JUnit

Unit and integration jobs write JUnit reports under `junit/` (gitignored). Logs stay summary-first: the private nix-unit JUnit reporter (`--quiet`) for nix-unit, and full BATS/act/nixosTest transcripts on disk and, on failure, in the job log. Tasks set `showOutput = true` (CI also passes `--show-output`) so those summaries are not swallowed. CI uploads the XML files and runs [publish-unit-test-result-action](https://github.com/EnricoMi/publish-unit-test-result-action).
