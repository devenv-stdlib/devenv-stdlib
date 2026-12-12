# PRD: test harness

| Field | Value |
| --- | --- |
| Issue | [#220](https://github.com/devenv-stdlib/devenv-stdlib/issues/220) |
| Parent | [#203](https://github.com/devenv-stdlib/devenv-stdlib/issues/203) |
| Related | [#213](https://github.com/devenv-stdlib/devenv-stdlib/issues/213) public surface · [#217](https://github.com/devenv-stdlib/devenv-stdlib/issues/217) tasks · [#222](https://github.com/devenv-stdlib/devenv-stdlib/issues/222) generated files · [#224](https://github.com/devenv-stdlib/devenv-stdlib/issues/224) report · [#205](https://github.com/devenv-stdlib/devenv-stdlib/issues/205) migration notes |
| Status | **DRAFT** - not reviewed. No decision is locked until Omer locks it. |
| Trunk | measured at `a1d62af` on `main`: 24 owner unit suites, 17 BATS files, 631 main-suite tests (`nix-unit tests/unit/default.nix`) |
| Version on the tree | `version = "1.0.1"`, `apiVersion = "1"` (`stdlib/version.nix`) |
| Wiki PRD | none yet; the Wiki has 203/213/214/215/216/336. This draft is the first #220 text. |
| Specs | `openspec/specs/test-harness/spec.md` · `specs/014-test-harness/spec.md` |

Legend: **PROPOSED** = implemented in this slice and pinned by a test, still open for Omer to lock or change. **OPEN** = not decided, not implemented. **LOCKED elsewhere** = decided by an accepted PRD ([#203](https://github.com/devenv-stdlib/devenv-stdlib/issues/203), [#213](https://github.com/devenv-stdlib/devenv-stdlib/issues/213)) or by shipped docs; this PRD does not reopen it.

## 1. Summary

The test harness: one main nix-unit suite (`tests/unit/`), per-owner nix-unit suites discovered under `tools/**/tests/` and `presets/**/tests/`, BATS for shell/install mechanics, and a nixosTest + act integration suite. This PRD writes down the contract they share - suite loading, owner discovery, the shared fixtures, the `stdlib.nixUnit` module and its `nix-unit:test` task, which runner owns which kind of test, and the JUnit report naming - pins each invariant with a test, and fixes the one defect the contract exposes (integration log slugs collided for `tools/a-b` and `tools/a/b`).

## 2. Background

**Today on `main`:**

- `tests/unit/default.nix` (13 lines): the main suite folds `tests/unit/.` and `tests/unit/stdlib/` through `tests/lib/suite.nix`. No hard-coded topic list.
- `tests/lib/suite.nix` (36 lines): `load` reads every regular `*.nix` in a directory except `default.nix` and `harness.nix`, sorted, imports each with the harness argument set and merges; `mergeTests` throws on a duplicate test name.
- `tests/lib/harness.nix` (28 lines): `lib`, `stdlib`, `ci`, `project`, `debtmap`, `versions`, `policy { min, max, versions, unsupported }`, `contains`. Shared by every topic file; not itself a suite.
- `tests/lib/devenv-host.nix` (49 lines): the devenv options the loader's modules write to (`assertions`, `warnings`, `enterShell`, `name`, `packages`, `env`, `scripts`, `files`, `git-hooks`, `treefmt`, `processes`, `tasks`, `languages.*`, `services.*`), so loader tests evaluate without devenv.
- `tests/lib/discover-suites.nix` (43 lines): `discoverUnder kind roots` walks `tools|presets`, prunes `_`-prefixed directories, stops at the first `tests/` directory and returns its `{unit,integration}/default.nix`. 24 owner unit suites on this tree; no owner integration suite.
- `stdlib/nix-unit.nix` (182 lines): `taskId = "nix-unit:test"`, `mkRunScript { nixPathRootName, junitDir, includeMain, binPath }` and the devenv `module` with `stdlib.nixUnit.{enable,includeMain,nixPathRootName}`. The task runs `nix-unit-test` (a script) when the host has `options.scripts`, the run body inline otherwise, and does nothing when the host has no `options.tasks`. The run body calls the private reporter (`stdlib/private/nix-unit-junit.py`) once for the main suite (`junit/nix-unit.xml`) and once per discovered owner suite (`junit/nix-unit-<slug>.xml`, `/` encoded as `--`), with `-I <root_name>=$DEVENV_ROOT`.
- `modules/test/{unit,integration,devenv}.nix`: the dogfood scripts `test-devenv-unit` (`nix-unit-test` then BATS), `test-devenv-bats` (BATS only), `test-devenv-integration` (nixosTest, actionlint, act, then owner integration suites) and `test-devenv` (unit, then integration only when unit passed). BATS runs serially: `bats --jobs 1 --formatter tap --report-formatter junit --output "$junit_dir" --print-output-on-failure --recursive "$DEVENV_ROOT/tests"`, then `tests/junit-report.py enrich-bats` writes `junit/bats.xml`.
- Goldens: `tests/unit/surface.nix` snapshots `stdlib.nixUnit.enable/includeMain/nixPathRootName`, the `nix-unit:test` task and the `nix-unit-test` script; `tests/unit/stdlib/api.nix` tiers `nixUnit.module` and `nixUnit.taskId` as experimental.
- BATS: 17 `*.bats` files under `tests/` (setup, update, skills, skills tasks, tag hook, import guard, JUnit helpers, toolchain catalog, act token, container, edit-catalog, shell helpers).
- Docs: `tests/README.md` (convention table), `docs/content/contributing.md` (Tests, Test layout), `docs/content/ci.md` (which workflow runs what).

**Why now:** the harness contract exists only as prose and scattered code, and the two discovery implementations (Nix in `discover-suites.nix`, shell in `nix-unit.nix` and `integration.nix`) are not checked against each other. `stdlib.nixUnit` has no nix-unit coverage of its own: its options, its task/script wiring, its `enable`/`includeMain`/`nixPathRootName` behavior and the JUnit naming are only pinned indirectly by the `surface.nix` golden. Writing the contract down and testing it found that integration logs encoded `/` as a single `-`, so `tools/a-b` and `tools/a/b` shared one log file.

## 3. Objective

One written contract for the harness, each invariant enforced by a named test, and the defect the contract exposes fixed.

Key results:

1. TH-01…TH-20 in `openspec/specs/test-harness/spec.md`, each naming its enforcing test; `specs/014-test-harness/spec.md` mirrors them.
2. New nix-unit coverage: `tests/unit/stdlib/suite.nix`, `tests/unit/stdlib/shared-fixtures.nix`, `tests/unit/stdlib/nix-unit-module.nix`, `tests/unit/test-modules.nix` (29 tests), plus pruning fixtures under `tests/fixtures/suite-discover/` and a load fixture under `tests/fixtures/suite-load/`.
3. The integration log slug uses the same `--` encoding as the nix-unit JUnit slug.
4. The main suite is green: 638/638 tests pass at this head, and 631/631 at the pinned `a1d62af` on `main`, including `testSurfaceOptionPaths`.

## 4. Market segments

- **Tool and preset authors** in this repo: they add `tests/unit/` beside a leaf and expect it to run without touching the main suite.
- **Framework maintainers**: they change `tests/lib/` or `stdlib/nix-unit.nix` and need to know what may not drift.
- **Pin consumers**: they run `nix-unit:test` in their own project and read the JUnit files; the task surface is theirs, the reporter is not.
- **This repository**: dogfoods every runner (nix-unit, BATS, nixosTest, act) on both Ubuntu LTS runners.

## 5. Value propositions

**Tool / preset author**

- Who: adds a leaf and a sibling `tests/unit/default.nix`.
- Why: a suite that is silently not discovered is worse than no suite.
- What before: discovery rules lived in prose and two implementations.
- How: TH-06 pins the walk (`_` pruned, stop at the first `tests/`) with fixtures that would fail if either rule broke.
- What after: `nix-unit -I nixpkgs=flake:nixpkgs -I devenv4monorepo=$PWD tools/<…>/tests/unit/default.nix` runs exactly what `nix-unit:test` runs.

**Framework maintainer**

- Who: edits `tests/lib/suite.nix`, `harness.nix`, `devenv-host.nix` or `stdlib/nix-unit.nix`.
- Why: these are the seams every test depends on; a lazy regression here shows up as a confusing failure elsewhere.
- How: TH-01…TH-05 and TH-07…TH-15 are unit tests of the seams themselves, including the host-shape guards (`options.tasks`/`options.scripts` present or absent).
- What after: the main suite fails at the seam, with the name of the invariant.

**Pin consumer**

- Who: enables the stdlib loader and runs `devenv tasks run nix-unit:test`.
- Why: the JUnit files feed `publish-unit-test-result-action`; a colliding file name hides one suite's failures.
- How: TH-14 pins the report names and the `--` slug encoding.
- What after: one XML file per suite, one suite per file.

**This repository**

Runs all four runners in CI; the contract is what keeps the dogfood scripts (`modules/test/`) honest.

## 6. Solution

### 6.1 What this slice changes

- `modules/test/integration.nix`: the owner-suite log slug encodes `/` as `--` (was a single `-`), the same rule as the nix-unit JUnit slug, so `tools/a-b` and `tools/a/b` cannot overwrite each other's log.
- `modules/hooks/import-guard-tests.txt`: lists the two new tests that import `stdlib/` by path (`tests/unit/stdlib/nix-unit-module.nix`, `tests/unit/stdlib/shared-fixtures.nix`).
- New tests: `tests/unit/stdlib/suite.nix` (6), `tests/unit/stdlib/shared-fixtures.nix` (5), `tests/unit/stdlib/nix-unit-module.nix` (10), `tests/unit/test-modules.nix` (8). `tests/unit/stdlib/discover-suites.nix` gains pruning fixtures (same expected lists, two files that would appear if the rules broke).
- Fixtures: `tests/fixtures/suite-load/` (throwing `default.nix`, `harness.nix` and nested topic; two real topics) and `tests/fixtures/suite-discover/tools/_ignored/`, `…/tools/demo/tests/unit/nested/tests/`.
- Docs: `tests/README.md` and `docs/content/contributing.md` name this spec as the harness contract.

### 6.2 What this slice does not decide

The stability tier of `stdlib.nixUnit.*` (Q1), parallel execution (Q3), the main-suite exceptions (Q4), the reporter's upstream migration (Q5), and `includeMain` semantics for consumers without a main suite (Q6). See the open questions.

## 7. Release

- v1 of this slice: PRD + specs + harness tests + the slug fix + docs.
- Later: Q1 and Q3-Q7 when Omer decides them; #205 carries any migration note.

---

## Issue template (required)

### 1. Consumer outcome and touchpoint

**Outcome:** an author adds a test next to a leaf (or to the main suite), knows which runner owns it, and sees it run in CI with a JUnit report that cannot collide with another suite's; a maintainer changing the harness sees the violated invariant by name.

**Touchpoint:** `devenv.nix` through the pin's `lib`, and the tasks in the shell. Copy-paste for a pin consumer:

```nix
# devenv.nix
{ inputs, ... }:
let
  stdlib = inputs.devenv-stdlib.lib;
in
{
  imports = [ (stdlib.devenv.load { }) ];

  # Optional: name the -I root owner suites import as <name>/…
  stdlib.nixUnit.nixPathRootName = "mono";
}
```

The tasks:

```bash
devenv tasks run nix-unit:test              # main + every tools|presets/**/tests/unit suite
devenv tasks run devenv:test-devenv-unit    # nix-unit:test then BATS
devenv tasks run devenv:test-devenv-bats    # BATS only (CI runs it as its own step)
devenv tasks run devenv:test-devenv-integration
devenv test                                # enterTest + BATS
```

An owner suite in this repo:

```nix
# tools/<…>/<name>/tests/unit/default.nix
let
  lib = import <nixpkgs/lib>;
  suite = import <devenv4monorepo/tests/lib/suite.nix> { inherit lib; };
in
suite.load ./.
```

### 2. Public contract

#### Attrpaths and tiers

| Attrpath | Tier (today) | Meaning |
| --- | --- | --- |
| `stdlib.nixUnit.module` | experimental | The devenv module declaring `stdlib.nixUnit.*` and wiring the task. |
| `stdlib.nixUnit.taskId` | experimental | `"nix-unit:test"`. |
| `stdlib.nixUnit.enable` / `includeMain` / `nixPathRootName` | option surface (tier Q1) | Snapshotted by `tests/unit/surface.nix`. |
| `nix-unit:test` task, `nix-unit-test` script | dogfood surface | Snapshotted by `tests/unit/surface.nix`. |
| `tests/lib/*.nix` | repo-private | Not an exported attrpath; owner suites reach them through the source tree. |
| `stdlib/private/nix-unit-junit.py` | private | Consumers run the task, never the script. |

#### Numbered invariants

| # | Invariant | Enforcing test |
| --- | --- | --- |
| TH-01 | `suite.load` loads every regular topic `*.nix` in a directory, and skips `default.nix`, `harness.nix` and subdirectories. | `tests/unit/stdlib/suite.nix` → `testSuiteLoadSkipsEntryHarnessAndNested` |
| TH-02 | Topics are imported with the harness argument set (`lib`, `stdlib`, `contains`, …). | `suite.nix` → `testSuiteLoadPassesHarnessArguments` |
| TH-03 | Two topics defining the same test name fail loudly; distinct names merge. | `suite.nix` → `testSuiteMergeRejectsDuplicate`, `testSuiteMergeKeepsDistinct` |
| TH-04 | `tests/lib/harness.nix` forwards `lib`, `stdlib`, `ci`, `project`, `debtmap`, `versions`, and provides `policy` (defaults `max = null`, `versions = []`, `unsupported = []`) and `contains`. | `tests/unit/stdlib/shared-fixtures.nix` → `testHarnessForwardsSharedFixtures`, `testHarnessPolicyDefaultsAndOverrides`, `testHarnessContains` |
| TH-05 | `tests/lib/devenv-host.nix` declares the devenv option surface the loader writes to, with every language/service disabled and no tasks by default. | `shared-fixtures.nix` → `testHostDeclaresDevenvSurface`, `testHostEnablesNothingByDefault` |
| TH-06 | Owner suites are exactly `tools|presets/**/tests/{unit, integration}/default.nix`: `_`-prefixed directories are pruned, and discovery stops at the first `tests/`. | `tests/unit/stdlib/discover-suites.nix` → `testDiscoverUnitSuitesFindsOwnerDefaults`, `testDiscoverIntegrationSuitesFindsOwnerDefaults` |
| TH-07 | The main suite imports only its own directory and `stdlib/`, never production `tools/` or `presets/`. | `suite.nix` → `testMainSuiteEntryImportsOnlyLocalRoots` |
| TH-08 | `stdlib.nixUnit` defaults are `enable = true`, `includeMain = true`, `nixPathRootName = null`. | `tests/unit/stdlib/nix-unit-module.nix` → `testNixUnitOptionsDefault` |
| TH-09 | With `options.scripts`, the `nix-unit:test` task runs the `nix-unit-test` script and sets `showOutput`; without it the run body is inline. | `nix-unit-module.nix` → `testNixUnitTaskWiring`, `testNixUnitTaskWithoutScriptsOption` |
| TH-10 | `enable = false` registers no task and no script. | `nix-unit-module.nix` → `testNixUnitDisabledRegistersNothing` |
| TH-11 | A host that declares neither `tasks` nor `scripts` evaluates without error and registers nothing. | `nix-unit-module.nix` → `testNixUnitHostWithoutHostOptions` |
| TH-12 | `includeMain = false` drops the main-suite invocation; owner suites still run. | `nix-unit-module.nix` → `testNixUnitIncludeMain`, `testNixUnitRunsMainThenOwnerSuites` |
| TH-13 | `root_name` is `nixPathRootName` when set, else `config.name`, passed as `-I <root_name>=$DEVENV_ROOT`. | `nix-unit-module.nix` → `testNixUnitRootName`, `testNixUnitRunsMainThenOwnerSuites` |
| TH-14 | One JUnit file per suite: `nix-unit.xml` for main, `nix-unit-<slug>.xml` per owner suite with `/` encoded as `--`; the task removes only its own stale files. A component containing a literal `--` can still collide (Q2). | `nix-unit-module.nix` → `testNixUnitReportNames` |
| TH-15 | The task PATH finds `nix-unit` and `python3` without adding them to the consumer shell. | `nix-unit-module.nix` → `testNixUnitFindsToolAndPython` |
| TH-16 | BATS owns shell/install mechanics: serial (`--jobs 1`), recursive over `tests/`, TAP on stdout with JUnit on disk, output on failure, enriched to `bats.xml`. | `tests/unit/test-modules.nix` → `testUnitScriptBatsIsSerialRecursive`, `testUnitScriptEnrichesBatsJunit` |
| TH-17 | `test-devenv-unit` runs `nix-unit:test` then BATS; `test-devenv-bats` does not run nix-unit again. | `test-modules.nix` → `testUnitScriptRunsNixUnitTask`, `testUnitTasks`, `testBatsOnlyScriptSkipsNixUnit` |
| TH-18 | Integration discovers owner suites with the same prune rule, builds each separately, and logs each under a unique `--` slug. | `test-modules.nix` → `testIntegrationScriptUsesOwnerDiscovery` |
| TH-19 | `test-devenv` runs unit then integration, and skips integration when unit failed; act is skipped inside act and on GitHub-hosted CI, and nixosTest is skipped inside act. | `test-modules.nix` → `testTestDevenvRunsUnitThenIntegration`, `testIntegrationScriptActGates` |

Also enforced by goldens (`tests/unit/stdlib/api.nix`, `tests/unit/surface.nix`): `nixUnit.module` and `nixUnit.taskId` stay experimental, the three options stay in the surface golden, and the task/script names do not change (TH-20, test `testStdlibApiPaths`, `testSurfaceOptionPaths`, `testSurfaceTaskNames`, `testSurfaceScriptNames`).

#### Defects fixed in this slice (PROPOSED)

1. **P3, integration log slug collision.** `modules/test/integration.nix` encoded `/` as `-`, so `tools/a-b/tests/integration` and `tools/a/b/tests/integration` wrote `integration-tools-a-b.log`. The slug now uses `--`, the same encoding as the nix-unit JUnit slug. Logs only; no JUnit name changes.

#### Decided

- **Q2 - slug contract.** `nix-unit-<slug>.xml` and `integration-<slug>.log` basenames are a consumer contract: CI may key on them, so they are stable. The encoding is pinned to `sed 's|/|--|g'` after dropping the `/tests/{unit,integration}/default.nix` suffix (TH-14, TH-18, `tests/unit/stdlib/nix-unit-module.nix`, `tests/unit/test-modules.nix`). It is not reversible: a path component containing `--` collides with a `/` separator (`tools/a--b` vs `tools/a/b`), and consumers must not parse the slug back into a path. Percent-encoding stays a future option only if the basename contract changes with it.

#### Open product questions (not implemented)

- **Q1 - tier.** `nixUnit.module` and `nixUnit.taskId` are experimental. Do `stdlib.nixUnit.*` and the task move to stable, and is the option surface tiered separately from the module? #213 owns the surface rule.
- **Q3 - parallelism.** BATS is serial (`--jobs 1`) and each nix-unit suite is single-process. Should owner suites run in parallel, or BATS at `--jobs >1`? Not verified under parallelism today.
- **Q4 - main-suite exceptions.** `tests/unit/devenv-shell.nix` and `surface.nix` evaluate the production catalog inside the main suite. Should they move to an owner-style suite so the main suite stays mock-only?
- **Q5 - reporter migration.** When nix-unit gains native JUnit output, the task implementation swaps and `stdlib/private/nix-unit-junit.py` is deleted. Who owns that change?
- **Q6 - `includeMain` without a main suite.** The task already skips main when `tests/unit/default.nix` is absent; `includeMain = false` is the explicit knob. Should absence imply it, or stay explicit?
- **Q7 - BATS network stubs.** `tests/update.bats` stubs `npx`; the rule is "no live registry in tests". Is a stubbed network call allowed everywhere, or only in update/skills tests?

### 3. Trust boundary

| Axis | Today | After this PRD |
| --- | --- | --- |
| Installs (pin type) | A flake pin; the dogfood shell installs `nix-unit`, `act`, `actionlint`, `python3` from `modules/test/devenv.nix` and `bats` (with GNU parallel) from `modules/packages/`. Consumers bring their own `nix-unit`/`python3`; the task PATH uses `pkgs.nix-unit`/`pkgs.python3` when present. | Same |
| Executes | `nix-unit` per suite through the private reporter; `bats` over `tests/`; `nix-build` for nixosTest and owner integration suites; `act` (skipped inside act and on GitHub-hosted CI); `actionlint`. `enterShell` executes none of them. | Same |
| Writes | `junit/` under `$DEVENV_ROOT` (XML + logs). The BATS backend creates `$HOME/.parallel/will-cite` and uses `$XDG_CACHE_HOME`; owner integration logs and act logs go to `junit/`. | Same |
| `$HOME` | `~/.parallel` (GNU parallel citation marker) and `$XDG_CACHE_HOME` (defaults to `~/.cache`) from the BATS script. | Same, documented |
| Network | Tests must not use a live registry (stubs only); `nix-build` may fetch when the store lacks a path; act pulls the local image only (`--pull=false`). | Same |
| Tokens / permissions | None to evaluate. Act passes a prepared GitHub token; the reporter emits GitHub annotations only when `GITHUB_ACTIONS=true`. | Same |

### 4. Dogfood proof and deletions

Call sites in this repo: `modules/devenv.nix` imports `modules/test`, so the dogfood shell has `nix-unit:test`, `devenv:test-devenv-unit`, `devenv:test-devenv-bats`, `devenv:test-devenv-integration` and `devenv:test-devenv`. CI runs `nix-unit:test` and `devenv:test-devenv-bats` as separate steps and `devenv:test-devenv-integration` in the integration job. This lane's run discovers 24 owner unit suites and runs 638 main-suite tests; the same command (`nix-unit tests/unit/default.nix`) runs 631 at `a1d62af` on `main`.

Deletions: none. This slice adds tests, fixtures and one line change in the integration script.

### 5. Migration and stability

| Topic | Rule |
| --- | --- |
| `apiVersion` | No break: no exported attrpath is removed or renamed; no option changes shape. |
| Old path to new path | None. The only observable change is the owner integration log file name (`integration-tools-x.log` → `integration-tools--x.log`), which is not a JUnit report. |
| Notes for #205 | Mention: the harness contract lives in `openspec/specs/test-harness/spec.md`; the JUnit file names are `nix-unit.xml` + `nix-unit-<slug>.xml`; `stdlib.nixUnit.*` options are the consumer knob. Also warn that the owner integration log basename changed once (`integration-<slug>.log`, now `--`-encoded): anything keying on the old `integration-tools-x.log` name must switch to `integration-tools--x.log`. |

### 6. CI cost and non-goals

Added cost: unit tests only. +29 nix-unit tests across 4 new test files inside the existing unit job; no new BATS file, matrix cell, runner or workflow minute. The slug fix changes no job.

Non-goals, deferred by number:

| Deferred | Issue |
| --- | --- |
| Public surface tiers and the `nixUnit` tier decision | #213 |
| Task helpers behind the test tasks | #217 |
| Generated-file writers used by CI presets | #222 |
| Status report | #224 |
| Tool catalog and non-Nix pins | #225 |
| Migration notes | #205 |
| Owner integration suites (none exist yet), act and nixosTest runs in this sandbox | #203 |

## 7. Assumptions and open questions

ASSUMPTION A1 (`[⚠️ UNVERIFIED]`): on GitHub-hosted CI the reporter's `-I nixpkgs=flake:nixpkgs` resolves through the runner's nixpkgs registry input (pinned by `install-nix-action` / the flake). Inferred from the green CI history and `docs/content/ci.md`; no offline source was read, and a fetch was not attempted here.

ASSUMPTION A2 (`[⏳ ACK]`): the BATS tag-hook failures seen on this host are git config (`tag.gpgsign = true`, no TTY editor), not a harness defect. A run with `GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null` passes 11/11.

ASSUMPTION A3 (`[⏳ ACK]`): spec number 014 is free because the parallel `language-prd` lane took 013; a different merge order does not change file contents.

OPEN Q1-Q7 above.
