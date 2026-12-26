# Feature Specification: Generated files (#222)

**Feature Branch**: `012-generated-files`

**Created**: 2026-12-11

**Status**: Draft (from #222; no Wiki PRD yet)

**Input**: #222 "PRD: generated files"; parent #203; related #213 (public surface), #217 (tasks), #223 (CI presets), #224 (report), #205 (migration).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Regenerate tracked files safely (Priority: P1)

As a pin consumer, I run one documented command to regenerate every tracked generated file, and a dry-run of the same command tells me whether anything is stale without writing.

**Why this priority**: the committed workflow files are the product; a writer that cannot run or silently corrupts them breaks CI.

**Independent Test**: run `stdlib:update-generated -- --dry-run` and the task on a scratch project; assert stale/written/up-to-date transitions.

**Acceptance Scenarios**:

1. **Given** a stale file, **When** the composite task runs with `--dry-run`, **Then** it exits non-zero and writes nothing (GEN-05).
2. **Given** the same file, **When** the task runs without flags twice, **Then** the first run writes and the second says `up to date` (GEN-07).
3. **Given** two entries for one path, **When** the loader evaluates, **Then** a named assertion fails (GEN-02).

### User Story 2 - The writer contract is explicit (Priority: P1)

As a preset author, the registry's shape (relative path, one entry per path, copy needs a source, modes, dry-run flags) is written down and enforced, so my generator cannot ship a broken entry.

**Why this priority**: every CI preset and the gitignore generator depend on it.

**Independent Test**: evaluate entries with absolute/`..`/empty paths, duplicates and a sourceless copy; run both writers with bad arguments.

**Acceptance Scenarios**:

1. **Given** `path = "/etc/passwd"` or `"../outside.txt"`, **Then** option checking rejects it (GEN-01).
2. **Given** a copy entry with no source, **Then** the writer fails naming the path (GEN-03).
3. **Given** a positional argument, **Then** the writer exits 2 before writing (GEN-06).

### User Story 3 - Files keep their mode and the shell stays read-only (Priority: P2)

As a consumer, a regenerated file is readable like before, and entering the shell never writes it.

**Why this priority**: mode 0600 is a regression that only shows up in CI; a writing enterShell would mutate the tree on every shell.

**Independent Test**: write over a 755 target and a new file; inspect `enterShell` text.

**Acceptance Scenarios**:

1. **Given** a 755 target, **When** a writer rewrites it, **Then** it stays 755 (GEN-09).
2. **Given** a new file, **Then** its mode is the umask mode, not 0600 (GEN-09).
3. **Given** a stale entry, **When** `enterShell` is built, **Then** it compares and names the task, and contains no write (GEN-12).

### Edge Cases

- Empty file in ensure-newline mode: up to date, no write (GEN-08).
- Missing file: `missing` in write mode, `stale` in dry-run (GEN-08).
- Newline-only difference in copy mode: drift (`cmp`).
- `--` alone: accepted, ignored.
- A new file whose parent directory does not exist: copy mode creates it.
- Duplicate path where one entry is `block` (#356) and one is `copy`: rejected the same way.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: `path` MUST be relative to `DEVENV_ROOT` (non-empty, no leading `/`, no `..` segment) (GEN-01).
- **FR-002**: The registry MUST hold one entry per path; a duplicate MUST be a failed assertion naming it (GEN-02).
- **FR-003**: A copy writer MUST fail when the source is empty (GEN-03).
- **FR-004**: `stdlib:update-generated` MUST run entries in order, forward arguments, and aggregate failure (GEN-04).
- **FR-005**: Writers MUST support `--dry-run` and `DEVENV_STDLIB_DRY_RUN=1`, comparing only (GEN-05).
- **FR-006**: Writers MUST reject other options and positional arguments with exit 2 (GEN-06).
- **FR-007**: The copy writer MUST be idempotent and byte-exact (GEN-07).
- **FR-008**: The newline writer MUST only append a missing newline, treat an empty file as up to date, and distinguish missing from stale (GEN-08).
- **FR-009**: Writers MUST preserve an existing target's mode and MUST NOT create 0600 files (GEN-09).
- **FR-010**: Writer scripts MUST be valid shell (GEN-10).
- **FR-011**: `mode` MUST be `copy` (default) or `ensure-newline` on this tree, with `block` reserved for #356; the inventory MUST normalize a missing mode to `copy` (GEN-11).
- **FR-012**: `enterShell` MUST NOT write generated files (GEN-12). Exception: the managed `.gitignore` section is written automatically when `stdlib.gitignore` is enabled and either `linters.lychee` is enabled or devenv generates the pre-commit configuration, unless `DEVENV_STDLIB_DRY_RUN=1`.
- **FR-013**: `stdlib.generate.*` MUST stay stable and the option surface experimental in v1 (GEN-13).

### Key Entities

- **Generated entry**: `{ path, task, script, source, mode }` - one tracked file and the two names that write/report it.
- **Writer script**: shell generated by `stdlib.generate.*`, honoring dry-run and returning 0/1/2.
- **Inventory**: the normalized entry list the status report prints.

## Success Criteria *(measurable outcomes)*

- `tests/generate-writers.bats` passes all 11 cases (parse, write, idempotence, dry-run, env override, argument rejection, mode, empty, missing, sourceless).
- `tests/unit/stdlib/generate.nix` gains seven tests; `presets-devenv.nix` gains three.
- The main nix-unit suite is green apart from `testSurfaceOptionPaths`, the pre-existing failure from uncommitted `vcs/weave` files in the main worktree.

## Assumptions

- `[⚠️ UNVERIFIED]` devenv provides `$DEVENV_ROOT` to task exec and resolves `script` names on the task PATH.
- `[⏳ ACK]` A new file's mode is `0666 & ~umask`, pinned by a BATS test under the suite's umask.

## Out of scope

Block mode (#356), CI preset workflow content (#223), status report text (#224), migration notes (#205), catalog pins (#225), task export helpers (#217).
