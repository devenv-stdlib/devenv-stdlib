# Feature Specification: Exec asserts (#306)

**Feature Branch**: `002-exec-asserts`

**Created**: 2026-12-11

**Status**: Specced (from ACCEPTED megapack)

**Input**: ACCEPTED #203 megapack exec asserts; e2e EXE-01–EXE-13; MSG-EXEC-*.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Tempered default off (Priority: P1)

As a tempered codebase owner, I commit command lists with `enable = false` so clones never exec until CI env or local.nix opts in.

**Why this priority**: Fail-closed default for IFD exec.

**Independent Test**: Commands configured, enable false, no `STDLIB_ASSERT_EXEC_ENABLE=1` → warn MSG-EXEC-DISABLED once, no execution.

**Acceptance Scenarios**:

1. **Given** commands listed and enable off, **When** load runs, **Then** MSG-EXEC-DISABLED warns once with docs URL and commands do not run.
2. **Given** `CI=true` only, **When** load runs, **Then** exec remains off.

### User Story 2 - CI env enable (Priority: P1)

As CI, I set `STDLIB_ASSERT_EXEC_ENABLE=1` on trusted jobs so argv checks run without committing `enable = true`.

**Why this priority**: Pattern A (command exists).

**Independent Test**: Env `=1` runs argv; non-zero fails with MSG-EXEC-FAIL.

**Acceptance Scenarios**:

1. **Given** env `STDLIB_ASSERT_EXEC_ENABLE=1`, **When** argv exits 0, **Then** load passes.
2. **Given** env `=1`, **When** argv exits non-zero, **Then** load fails MSG-EXEC-FAIL.

### User Story 3 - Local.nix enable (Priority: P2)

As a developer, I set `stdlib.assert.exec.enable = true` in gitignored `devenv.local.nix`.

**Why this priority**: Pattern B (exit code / stdout).

**Independent Test**: local.nix enable runs commands; no commit of enable true required.

**Acceptance Scenarios**:

1. **Given** local.nix enable true, **When** load runs, **Then** commands execute.

### Edge Cases

- Empty commands + enable on (idle)
- Env values other than `1`
- Shell strings rejected (argv only)
- Network in sandbox (forbidden v1)

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Effective enable MUST be `cfg.enable || (env == "1")` only.
- **FR-002**: No `enableInCI` option.
- **FR-003**: Configured-but-off MUST warn MSG-EXEC-DISABLED once with locked docs URL.
- **FR-004**: Commands MUST be argv; non-zero fails load when enabled.
- **FR-005**: v1 MUST NOT allow network in exec IFD.
- **FR-006**: Prefer documenting config asserts (#305) when parsers exist.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- Goldens for MSG-EXEC-DISABLED / MSG-EXEC-FAIL.
- `docs/content/asserts.md` ships tempered section matching `{docsUrl}`.
- enterTest / unit covers env exactness.
