# Feature Specification: CI schema asserts (#298–#301)

**Feature Branch**: `004-ci-schema-asserts`

**Created**: 2026-12-11

**Status**: Specced (locked rows only; park/soft stay parked)

**Input**: ACCEPTED #203 megapack CI schema asserts; e2e CI-01–CI-12.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - runs-on and OS via profile (Priority: P1)

As CI author, MatrixPlan/profile metadata asserts resolvable `runs-on` and OS/distro/arch floors even though GHA has no `os` key.

**Why this priority**: Runner profile / runs-on asserts.

**Independent Test**: Profile with OS floor vs mismatched runs-on fails assert.

**Acceptance Scenarios**:

1. **Given** missing runs-on, **When** assert runs, **Then** fail.
2. **Given** OS floor unmet by resolved runner, **When** assert runs, **Then** fail.

### User Story 2 - CPU/memory floors (Priority: P2)

As CI author, I declare CPU/memory floors on profiles mapped to runners (#301).

**Why this priority**: GHA has no native cpu/memory keys.

**Independent Test**: Undersized profile selection fails.

**Acceptance Scenarios**:

1. **Given** memory floor above runner profile, **When** assert runs, **Then** fail.

### User Story 3 - Step effect at generate-time (Priority: P1)

As generator owner, no-op / always-skipped steps fail at generate-time (#298).

**Why this priority**: Generate-time step-effect checks.

**Independent Test**: Workflow step without effect fails generate assert.

**Acceptance Scenarios**:

1. **Given** a step with no effective uses/run, **When** generate runs, **Then** assert fails.

### Edge Cases

- Parked rows (J4–J10, soft S*, P*, G*) must not fail by default
- Empty matrix already covered by inventory #6
- Reusable workflow allowlists remain parked

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Enforce locked rows J1, J2, J3, M1/M4, S3/S4.
- **FR-002**: Map OS/CPU/memory via runner profile metadata → `runs-on`.
- **FR-003**: Run step-effect checks at generate-time.
- **FR-004**: Leave park/soft rows unenforced until explicitly unparked.
- **FR-005**: Generators/backends remain owned by #223; this feature owns assert contracts.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- nix-unit / generate fixtures for each required row (CI-01–CI-12).
- Parked rows documented as parked in docs/ci.md or asserts docs.
- No accidental enable of park catalog in dogfood defaults.
