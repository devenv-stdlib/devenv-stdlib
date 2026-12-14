# PRD: CI - the CI support contract (#223, part of #203)

Status: DRAFT. No finalized Wiki PRD exists for #223; this draft derives the contract from the
CI product meeting notes (2026-12-12), Omer's locks, the CI policy, and the code, tests, and docs
it formalizes. Decisions marked LOCKED come from Omer's locks in the meeting synthesis (or, where
noted, from current tested behavior) and name the reason; OPEN items are not implemented.
Every new decision this draft proposes is marked PROPOSED.

Related specs: `openspec/specs/ci/spec.md` (living spec), `specs/015-ci/spec.md` (FR ids),
`openspec/specs/ci-asserts/spec.md` (assert contracts, issues #298-#301), sibling slices
tasks (#217), language (#221), generated files (#222), report (#224), preset (#218).

| Field | Value |
| --- | --- |
| Issue | [#223](https://github.com/devenv-stdlib/devenv-stdlib/issues/223) |
| Parent | [#203](https://github.com/devenv-stdlib/devenv-stdlib/issues/203) |
| Related | [#298](https://github.com/devenv-stdlib/devenv-stdlib/issues/298)-[#301](https://github.com/devenv-stdlib/devenv-stdlib/issues/301) (asserts), [#359](https://github.com/devenv-stdlib/devenv-stdlib/issues/359) (sharding), [#360](https://github.com/devenv-stdlib/devenv-stdlib/issues/360) (staged fan-out) |
| Trunk | `main` @ `62d94f4` |
| Version in the tree | `version = "1.0.1"`, `apiVersion = "1"` (see `stdlib/version.nix`) |
| Wiki PRD | none yet; this draft is the first #223 text |

## 1. Consumer outcome and touchpoint

**Outcome.** A consumer declares runner, OS, architecture, language, fixture, process, and
service policy once, and both the shell and CI read that one declaration. The rendered workflow
is deterministic, reviewable YAML that is byte-stable when a feature is unused. PRs are cheap by
default while trunk runs the full matrix. A misconfiguration fails loudly at evaluation time and
never renders as a green no-op.

**Touchpoint.** The MatrixPlan/AttachmentPlan IRs are consumed through `stdlib.ci` from
`devenv.nix` (the pin publishes `lib` only); the language-matrix preset writes the workflow:

```nix
# devenv.nix
{ inputs, ... }:
{
  imports = [
    (inputs.devenv-stdlib.lib.devenv.load { presets = [ ./presets ]; tools = [ ./tools ]; })
  ];

  presets.ci.github_actions.language-matrix.enable = true;
}
```

```nix
# Inspect the IR in the shell:
stdlib.ci.runners.select { arch = "aarch64"; }   # runner ids from the catalog
stdlib.ci.matrix.report (versions.languageMatrixPlan { pythonOn = true; ... })
```

The workflow writer stays a committed artifact: `devenv shell` never writes
`.github/workflows/test.yml`; the status report names
`devenv tasks run ci:update-language-matrix` when it is stale
(`docs/content/ci.md`).

## 2. Public contract

### Attrpaths and tiers

| Attrpath | Tier | Meaning |
| --- | --- | --- |
| `stdlib.ci.matrix.{plan,expand,forProfile,report,...}` | experimental | MatrixPlan IR (dimensions, expansion, profiles) |
| `stdlib.ci.runners.{entries,ids,select,get,profile,profilesFor,problems,problemsFor}` | experimental (PROPOSED) | Runner catalog: the single source of runner facts |
| `stdlib.ci.attachments.*` | experimental | AttachmentPlan IR (caches, coverage, reporting slots) |
| `stdlib.ci.backends.github_actions.*` | experimental | GHA renderer |
| `stdlib.versions { }.languageMatrixPlan` / `languageMatrixReport` | experimental | Language-shaped plan/report built from `supported.*` |
| `presets.ci.github_actions.<name>.enable` | experimental (devenv surface) | Opt-in CI presets (language-matrix, anti-slop, pr-metrics, aletheore, advisories) |

CI asserts (`MSG-CI-*`) are a separate feature owned by #298-#301
(`openspec/specs/ci-asserts/spec.md`); this PRD owns the generators and backends and does not
duplicate their enforcement.

### Numbered invariants

Every invariant below is enforced by a named test unless it is marked NOT IMPLEMENTED (a locked
decision this slice documents but does not build), OWNED (another issue owns it), DEFERRED, or
DOCUMENTED (a policy with no unit test in this slice).

- **CI-01 LOCKED, implemented for the language-matrix/MatrixPlan path** The runner catalog is
  the single source of runner labels and facts on that path: MatrixPlan profiles, the empty
  workflow, host policy, and docs resolve to catalog ids. The opt-in preset workflows
  (anti-slop, pr-metrics, aletheore, advisories) keep their own static `runs-on: ubuntu-24.04`
  host job; migrating them is not part of this slice. `.github/workflows/*.yml` and
  `.github/actionlint.yaml` remain consumers of labels.
  `tests/unit/ci-runners.nix: testRunnersCatalogShape`, `testMatrixProfilesComeFromCatalog`,
  `testDefaultRunnerLabelsAreCatalogEntries`, `testRunnerReleaseFeedsHostPolicy`,
  `testMatrixReportRunnerOrder`
- **CI-02 LOCKED, implemented** The catalog entry schema is `{ runsOn = [ labels ]; os; arch;
  provider; release?; distro?; cpu?; memory? }`; `runsOn` is a non-empty list; `cpu`/`memory`
  are size metadata read by the CI asserts (`stdlib.assert.ci`, #301); `problemsFor` names
  every malformed entry (the shipped catalog has none); `get` on an unknown id throws.
  `testRunnersCatalogShape`, `testRunnersSelectByDimensions`, `testRunnersUnknownIdThrows`,
  `testRunnersProblemsForReportsMalformedEntries`
- **CI-03 LOCKED, implemented** External providers (Depot, RunsOn, …) are catalog entries only:
  their provider-specific labels live in the entry and the backend reads only `runsOn`.
  `testRunnersExternalProvidersAreEntries`
- **CI-04 LOCKED, partly implemented** `runners.select` selects participating ids by OS,
  architecture, provider and cpu/memory floors (omitted keys match everything; cpu/memory are
  minimum floors). The matrix path wires only architecture filtering (`languageMatrixPlan.arches`)
  plus a `runnerProfiles` override; OS/release/provider/cpu/memory selection is composed by the
  caller (`runnerProfiles = runners.profilesFor (runners.select { ... })`). The default MatrixPlan
  profiles stay the current Ubuntu LTS pair on x86_64 (ids in `stdlib/ci/matrix.nix`), so the
  default generated workflow is byte-identical.
  `testRunnersSelectByDimensions`, `testMatrixProfilesForArches`
- **CI-05 LOCKED, implemented (middle ground)** If every language is disabled, the matrix is
  legitimately empty and `gha.render` emits the explicit skip workflow. If a language is
  enabled (unless explicitly turned off), zero cells fail loudly.
  `testLanguagePlanAllDisabledIsSkipWorkflow`, `testLanguagePlanEnabledEmptyCellsThrows`,
  `testWorkflowNoLanguagesIsReusable`
- **CI-06 PROPOSED (mechanism for lock 2), implemented** A declared job that expands to zero
  cells fails at plan construction instead of being silently omitted by the renderer. The
  owner's lock is the empty-matrix rule (CI-05); this is the proposed enforcement point.
  `testMatrixDeclaredJobWithZeroCellsThrows`, `testMatrixZeroCellJobAmongHealthyJobsThrows`,
  `testMatrixExplicitAllowEmptyThrows`, `testMatrixPlanZeroCellCheckIsEager`
- **CI-07 LOCKED, implemented for fixture services** Fixture and process dimension values are
  consumed, never inert: they resolve against their catalogs (`matrix.fixtureProvisioning`),
  an unknown value fails, and fixture services become devenv options on the test command.
  Each cell carries its own fixture's flags as a `fixture_args` matrix value, and the command
  interpolates them (`devenv${{ matrix.fixture_args }}`), so a mixed job never applies one
  fixture's options to another cell. Process profiles carry no CI provisioning shape yet
  (metadata only; the default process profile is empty).
  `testFixtureProcessValuesAreProvisioned`, `testLanguagePlanUnknownFixtureThrows`,
  `testLanguagePlanFixtureProvisionsService`, `testLanguagePlanFixtureNonBooleanOption`
- **CI-08 LOCKED, NOT IMPLEMENTED** There is no default expansion policy: a plan either names
  an expansion profile (`pr` / `schedule` / `push` / inline) or explicitly turns expansion off.
  Today `languageMatrixPlan` still defaults to no expansion (full matrix); the change requires
  every call site to state its choice.
- **CI-09 LOCKED, NOT IMPLEMENTED** The services axis lets a consumer test against several
  database (or other service) versions: fixture profiles name a service and a version, and
  cells carry the version the command reads. The fixture catalog carries service metadata
  today (`postgres`), no version dimension yet.
- **CI-10 LOCKED, implemented in the repository CI** The order is linters, then nix tests for
  devenv-std code, then code tests once the devenv is verified; every enabled language
  participates for all supported versions; build caches are per language; only pinned GHA
  actions are used and other build steps are devenv tasks; tests always run; the Codecov upload
  is optional. DOCUMENTED: enforced by review of `.github/workflows/ci.yml` (Lint is the
  fail-fast gate before unit/integration/matrix); no unit test asserts the job order.
- **CI-11 LOCKED, NOT IMPLEMENTED** Permissions are user-specifiable: generated workflows take
  a `permissions` declaration with `contents: read` as the default and write scopes only where
  PR code does not execute. `test.yml` currently declares no permissions.
- **CI-12 LOCKED, OWNED** Assert contracts stay separate: this slice does not implement
  `MSG-CI-*` asserts; #298-#301 own them (`openspec/specs/ci-asserts/spec.md`).
- **CI-13 LOCKED, DEFERRED** Sharding (#359) and staged fan-out (#360) are not in v1.
- **CI-14 LOCKED, DOCUMENTED** Ubuntu 26.04 and ARM runners are available; runner pricing is
  not a design constraint. The catalog carries them (`ubuntu-2604-*`, `*-aarch64`); availability
  itself is `[⏳ ACK]` offline (no test can assert a hosted runner exists).

### Locked vs open

| Decision | State | Implemented in this slice |
| --- | --- | --- |
| GHA is the only v1 backend; the IR stays provider-shaped | LOCKED | yes (unchanged) |
| Committed workflow artifacts; the task writes, the shell does not | LOCKED | yes (unchanged) |
| Runner catalog is the single source of truth, referenced by id | LOCKED | yes (`stdlib/ci/runners.nix`) |
| External providers are catalog entries | LOCKED | yes (Depot/RunsOn entries) |
| User selects OS / arch / cpu / memory | LOCKED | partly (`runners.select`; only `arches` is wired into the matrix, other dimensions via a `runnerProfiles` override) |
| Empty matrix: all languages off is fine, enabled with zero cells fails | LOCKED | yes |
| A declared zero-cell job fails (PROPOSED mechanism for lock 2) | PROPOSED | yes |
| Fixtures/processes are used, never inert | LOCKED | fixture services rendered per cell as `fixture_args` devenv options; process provisioning still metadata |
| Services axis for database-version testing | LOCKED | partly: fixture services wire; a version dimension is OPEN |
| No default expansion policy | LOCKED | no (every call site must state its choice) |
| Permissions are user-specifiable | LOCKED | no (OPEN shape) |
| 26.04 + ARM available; pricing irrelevant | LOCKED | catalog entries |
| Assert contracts split to #298-#301 | LOCKED | n/a (owner boundary) |
| Sharding / staged fan-out | DEFERRED (#359, #360) | no |
| Fail closed on empty matrix, bad fixture | LOCKED | yes |
| Reserved cell keys cannot be overwritten | PROPOSED | yes |
| Exact fixture/service provisioning syntax | LOCKED | yes (per-cell `fixture_args`, `devenv${{ matrix.fixture_args }}`) |
| Permissions option shape | OPEN | no |
| Runner catalog entry ids | PROPOSED | yes (`ubuntu-2604-x86_64`, …) |
| `stdlib.ci.runners` tier | PROPOSED experimental | yes (api snapshot) |

## 3. Trust boundary

| Boundary | This slice |
| --- | --- |
| Installs | Nothing at evaluation. The catalog is pure data. |
| Executes | Nothing at evaluation. Generated workflows run on runners; PR code already executes in CI, so the question is the token/secret context, not code execution. |
| Writes | `.github/workflows/*.yml` only through the committed generation tasks (`ci:update-language-matrix`, `stdlib:update-generated`); the shell is dry-run. |
| Tokens / secrets | The generated `test.yml` sets `MISE_GITHUB_TOKEN: ${{ github.token }}` (workflow level). Attachment secrets expand only in `with:`/`env:` as `${{ secrets.NAME }}` and never in `run:`. `test.yml` declares no `permissions:` block yet; CI-11 (user-specifiable permissions) is not implemented. |

## 4. Dogfood proof and deletions

- **Dogfood.** This repository imports `stdlib.devenv.load` from `modules/devenv.nix` like a
  consumer, enables the CI presets it ships (`language-matrix`, anti-slop, pr-metrics,
  aletheore, advisories), and commits the generated `.github/workflows/test.yml`. Its own `ci.yml` runs the
  order CI-10 names: Lint (prek) first, then unit, integration, and the language matrix.
- **Deletions.** Duplicate runner-label lists (the renderer's hard-coded preferred list, the
  versions `ubuntuRunners` string interpolation, the profile catalog literals) collapse into
  the catalog. Nothing is deleted from the opt-in preset workflow texts; they stay separate
  host workflows with their own static `runs-on`.

## 5. Migration and apiVersion impact

- Adding `stdlib.ci.runners` is additive: a minor release; `apiVersion` stays `1` (no
  `stdlib.*` path is removed or renamed).
- Moving the default runner profiles onto catalog-derived ids keeps the same GHA labels
  (`ubuntu-24.04`, `ubuntu-26.04`), so generated `test.yml` is byte-identical (verified for the
  empty, python, all-language, both-arch and fixture shapes).
- Experimental runner-profile ids are renamed: `ubuntu-lts-prev` -> `ubuntu-2404-x86_64`,
  `ubuntu-lts-curr` -> `ubuntu-2604-x86_64`, `ubuntu-lts-prev-aarch64` -> `ubuntu-2404-aarch64`,
  `ubuntu-lts-curr-aarch64` -> `ubuntu-2604-aarch64`. No alias is kept (pre-release, no
  released API); a consumer that passed those ids as `runnerProfiles` keys or `dimensions.runner`
  values renames them. `stdlib.ci.matrix` is experimental, so this ships with a line in the
  migration notes.
- `stdlib.ci.matrix.report.runners` now lists labels in the stable runner order (preferred ids
  first) instead of attribute-name order, so the default plan reports
  `[ "ubuntu-24.04" "ubuntu-26.04" ]`.
- Consumers that set `runnerProfiles` directly keep working: the override is still an
  id-keyed profile attrset.

## 6. CI cost and non-goals

- **CI cost.** Nix-unit assertions in the main suite only; no new workflow job or runner. The
  default language matrix YAML stays byte-identical.
- **Non-goals.**
  - GitLab CI, CircleCI, Bitbucket Pipelines backends.
  - Real marketplace attachments and `autoEnable` heuristics.
  - Sharding (#359), staged fan-out (#360), cross-language matrices.
  - CPU/memory *enforcement* (metadata lands now; the size assert is #301).
  - Assert contracts (`MSG-CI-*`), which stay #298-#301.

## 7. Open items and proposed shapes

These are open or only partly implemented; most still need a decision before code.

1. **Fixture/service provisioning (CI-07, CI-09).** GitHub Actions `services:` is static per
   job, so a per-cell fixture value cannot toggle services directly. IMPLEMENTED for services:
   append devenv options to the Test command through a per-cell `fixture_args` matrix value
   (`devenv${{ matrix.fixture_args }}`), so each cell gets exactly its own fixture's options
   (works for today's boolean `enable` payloads, and for typed values such as
   `--option services.postgres.version:string 15`). A service version dimension is still OPEN.
   The alternative (one job per fixture value, `python-postgres`) is not implemented. Process
   profiles still have no provisioning shape.
2. **Expansion policy (CI-08).** PROPOSED: make `expansionProfile` required (a default that
   throws with the valid choices), and have the dogfood preset pass `null` explicitly until it
   chooses `pr`.
3. **Permissions (CI-11).** PROPOSED: `presets.ci.github_actions.language-matrix.permissions`
   (attrs of `{ contents, pull-requests, ... }` -> `read|write|none`) rendered as a
   `permissions:` block in `test.yml`, default `{ contents = "read"; }`; `secrets: inherit`
   dropped from the language-matrix job unless a named attachment needs it.
4. **Services axis data shape (CI-09).** PROPOSED: `fixtureProfiles.<name>.services.<svc>` may
   carry `version` and the dimension seeds a `<svc>_version` cell key the command interpolates.
5. **Runner catalog ids and tiers.** GitHub-hosted ids follow `distro-release-arch`
   (`ubuntu-2604-x86_64`); external-provider entries are provider-prefixed
   (`depot-ubuntu-2404-x86_64`, `runs-on-ubuntu-2404-aarch64`). The `provider` field is metadata
   because every `runsOn` is a GHA label list. `stdlib.ci.runners` stays experimental until its
   surface stabilizes; promotion is a later PRD revision.
6. **CPU/memory metadata values.** The catalog's `cpu`/`memory` numbers are placeholders for
   GitHub-hosted sizes. The #301 size assert (`stdlib.assert.ci`) checks declared floors
   against them, so a floor above the catalog value fails closed.
