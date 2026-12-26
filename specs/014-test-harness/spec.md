# Feature Specification: Test harness (#220)

**Feature Branch**: `014-test-harness`

**Created**: 2026-12-12

**Status**: Draft (from #220; no Wiki PRD yet)

**Input**: #220 "PRD: test harness"; parent #203; related #213 (public surface), #217 (tasks), #222 (generated files), #224 (report), #205 (migration).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - An owner suite runs where I put it (Priority: P1)

As a tool or preset author, I put `tests/unit/default.nix` beside my leaf and it runs in CI as its own nix-unit suite, without touching the main suite.

**Why this priority**: a suite that is silently not discovered is worse than no suite.

**Independent Test**: discover suites on a fixture tree with a `_`-prefixed owner and a tests/ nested under another tests/; run an owner suite by path.

**Acceptance Scenarios**:

1. **Given** `tools/demo/tests/unit/default.nix`, **When** unit suites are discovered, **Then** it is returned (TH-06).
2. **Given** `tools/_ignored/tests/unit/default.nix` and `tools/demo/tests/unit/nested/tests/unit/default.nix`, **When** discovery runs, **Then** neither is returned (TH-06).
3. **Given** the main suite entry, **When** it is read, **Then** it imports no production `tools/` or `presets/` (TH-07).

### User Story 2 - The harness seams are tested (Priority: P1)

As a framework maintainer, the suite loader, the shared fixtures and the host fixture are pinned by tests, so a change there fails with the invariant's name.

**Why this priority**: every test depends on these seams; a lazy regression shows up as a confusing failure elsewhere.

**Independent Test**: load a fixture suite whose entry, harness and nested files throw; merge a duplicate; evaluate the host alone.

**Acceptance Scenarios**:

1. **Given** a suite with throwing `default.nix`, `harness.nix` and `nested/topic.nix`, **When** loaded, **Then** only the real topics appear (TH-01).
2. **Given** two topics with one shared test name, **When** merged, **Then** the merge fails (TH-03).
3. **Given** the host fixture alone, **Then** every language and service is disabled and `tasks` is empty (TH-05).

### User Story 3 - The nixUnit task is pinned (Priority: P1)

As a pin consumer, `nix-unit:test` has documented defaults and behavior: options, task/script wiring, the enable switch, main vs owner suites, the root include and the JUnit names.

**Why this priority**: it is the one task consumers run; today only the surface golden touches it.

**Independent Test**: evaluate `stdlib.nixUnit.module` against the host fixture with each option combination and a host without `tasks`/`scripts`.

**Acceptance Scenarios**:

1. **Given** defaults, **Then** `enable = true`, `includeMain = true`, `nixPathRootName = null` (TH-08).
2. **Given** `enable = false`, **Then** no task and no script are registered (TH-10).
3. **Given** `includeMain = false`, **Then** the main invocation is gone and owner suites remain (TH-12).
4. **Given** the host fixture, **Then** `root_name` is `config.name`, overridden by `nixPathRootName` (TH-13).
5. **Given** `tools/a-b` and `tools/a/b`, **Then** their JUnit basenames differ (TH-14).
6. **Given** a host without `tasks` or `scripts`, **Then** evaluation succeeds and registers nothing (TH-11).

### User Story 4 - Runner ownership is explicit (Priority: P2)

As a contributor, I know which runner owns which test: BATS for shell/install mechanics, nix-unit for Nix evaluation and message/product rows, nixosTest + act for integration, and OpenSpec/Spec Kit for product e2e contracts.

**Why this priority**: the wrong runner makes a test slow, flaky, or unable to reach the code.

**Independent Test**: read the dogfood scripts in `modules/test/` and assert their runner invocation and gates.

**Acceptance Scenarios**:

1. **Given** the unit script, **Then** BATS is serial, recursive, TAP on stdout, JUnit on disk, and enriched (TH-16).
2. **Given** the BATS-only script, **Then** it does not run nix-unit again (TH-17).
3. **Given** the integration script, **Then** owner suites use the same prune rule and unique log slugs (TH-18).
4. **Given** `test-devenv`, **Then** integration is skipped when unit failed (TH-19).

### Edge Cases

- Host with `tasks` but no `scripts`: the run body is inline on the task (TH-09).
- Host with `scripts` but no `tasks`: nothing is registered, no error (TH-11).
- A suite directory with a non-`.nix` file or a subdirectory: ignored (TH-01).
- Two topics with the same test name: fail, not last-wins (TH-03).
- No `tests/unit/default.nix`: the task skips main and still runs owner suites (TH-12).
- Owner path containing `/` segments: slug uses `--`, never a bare `-` (TH-14, TH-18).

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: `suite.load` MUST load regular topic files only, skipping `default.nix`, `harness.nix` and subdirectories (TH-01).
- **FR-002**: Topics MUST receive the harness argument set (TH-02).
- **FR-003**: Duplicate test names across topics MUST fail; distinct names MUST merge (TH-03).
- **FR-004**: `tests/lib/harness.nix` MUST forward `lib`, `stdlib`, `ci`, `project`, `debtmap`, `versions` and provide `policy` and `contains` (TH-04).
- **FR-005**: `tests/lib/devenv-host.nix` MUST declare the loader's devenv option surface with nothing enabled (TH-05).
- **FR-006**: Owner discovery MUST prune `_`-prefixed directories and stop at the first `tests/`, in both the Nix and shell implementations (TH-06, TH-18).
- **FR-007**: The main suite MUST NOT import production `tools/` or `presets/` (TH-07).
- **FR-008**: `stdlib.nixUnit` MUST default to `enable = true`, `includeMain = true`, `nixPathRootName = null` (TH-08).
- **FR-009**: The task MUST run the `nix-unit-test` script when `scripts` exists, with `showOutput = true`, and inline otherwise (TH-09).
- **FR-010**: `enable = false` MUST register nothing (TH-10).
- **FR-011**: A host without `tasks`/`scripts` MUST evaluate without error and register nothing (TH-11).
- **FR-012**: The run script MUST run main first when included, then each owner suite separately; `includeMain = false` MUST drop only main (TH-12).
- **FR-013**: The script MUST pass `-I <root_name>=$DEVENV_ROOT`, defaulting to `config.name` (TH-13).
- **FR-014**: JUnit names MUST be `nix-unit.xml` (main) and `nix-unit-<slug>.xml` (owner), with `/` as `--`, and only stale own reports removed (TH-14). The nix-unit task MUST fail before running suites if two owner suites produce the same slug.
- **FR-015**: The task PATH MUST provide `nix-unit` and `python3` (TH-15).
- **FR-016**: BATS MUST be serial, recursive, TAP + JUnit, output on failure, enriched to `bats.xml` (TH-16).
- **FR-017**: `test-devenv-unit` MUST run nix-unit then BATS; the BATS-only script MUST NOT (TH-17).
- **FR-018**: Integration owner discovery MUST use the same prune rule, build each suite separately and use unique `--` log slugs (TH-18).
- **FR-019**: `test-devenv` MUST run unit then integration, skipping integration on unit failure; act/nixosTest gates MUST hold (TH-19).
- **FR-020**: `nixUnit.module`/`taskId` MUST stay experimental and the options/task/script names MUST stay in the surface golden (TH-20).

### Key Entities

- **Suite**: a directory of topic files loaded by `tests/lib/suite.nix` into one nix-unit attrset.
- **Owner suite**: `tools|presets/**/tests/{unit,integration}/default.nix`, one nix-unit (or nix-build) invocation each.
- **Harness**: the shared argument set from `tests/lib/harness.nix`.
- **Host fixture**: `tests/lib/devenv-host.nix`, the devenv options the loader writes to.
- **JUnit report**: `junit/nix-unit.xml` for main and `junit/nix-unit-<slug>.xml` per owner suite; `junit/bats.xml` for BATS.

## Success Criteria *(measurable outcomes)*

- 29 new nix-unit tests pass: `suite.nix` (6), `shared-fixtures.nix` (5), `nix-unit-module.nix` (10), `test-modules.nix` (8).
- The main nix-unit suite is green: 638/638 tests pass at this head, including `testSurfaceOptionPaths`.
- The integration owner log slug uses the same `--` encoding as the nix-unit JUnit slug.
- The import guard passes for every new file (allowlist entries added).

## Assumptions

- `[⚠️ UNVERIFIED]` On GitHub-hosted CI, `-I nixpkgs=flake:nixpkgs` resolves through the runner's nixpkgs registry input.
- `[⏳ ACK]` The tag-hook BATS failures on this host are git config (`tag.gpgsign`, TTY editor), proven green with an isolated git config.
- `[⏳ ACK]` Spec number 014 is used because the parallel language lane took 013.

## Out of scope

Public surface tiers (#213), task helpers (#217), generated files (#222), status report (#224), catalog pins (#225), migration notes (#205), owner integration suites (none exist yet), act and nixosTest runs in this sandbox.
