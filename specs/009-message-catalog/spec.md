# Feature Specification: Locked MSG-* catalog

**Feature Branch**: `009-message-catalog`

**Created**: 2026-12-11

**Status**: Specced (from ACCEPTED megapack)

**Input**: ACCEPTED #203 message catalog; e2e MSG-* coverage.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Every MSG has a golden (Priority: P1)

As a framework author, every locked MSG-* with channel error/warn has ≥1 unit/BATS case matching the stable template.

**Why this priority**: Catalog is the contract for goldens.

**Independent Test**: messages-catalog.nix (or equivalent) asserts each template.

**Acceptance Scenarios**:

1. **Given** MSG-CFG-* family, **When** goldens run, **Then** each id matches locked string.
2. **Given** MSG-EXEC-DISABLED, **When** warn fires, **Then** exact docs URL is present.

### User Story 2 - Breaking string changes are explicit (Priority: P2)

As a maintainer, changing a locked string updates docs + goldens under `RELEASE_HOLD` as a breaking change.

**Why this priority**: Stable MSG-* strings for goldens.

**Independent Test**: Process/docs state that string edits are breaking.

**Acceptance Scenarios**:

1. **Given** a proposal to reword MSG-MINVER, **When** reviewed, **Then** it requires docs+golden breaking change.

### User Story 3 - Soft wrap uniqueness (Priority: P2)

As a consumer, soft obligations use a single MSG-OBLIG-OPEN wrap.

**Why this priority**: No dual narratives.

**Independent Test**: Soft path golden shows one wrap.

**Acceptance Scenarios**:

1. **Given** soft open obligations, **When** warn fires, **Then** exactly one wrap wording.

### Edge Cases

- Keep in-tree MSG-DEP text unchanged
- Optional soft wrapper for MSG-REQ only if unified

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Ship locked templates for CFG/EXEC/SKILL/CI/inventory/loader/OBLIG families.
- **FR-002**: `{docsUrl}` for MSG-EXEC-DISABLED is the exact published absolute URL.
- **FR-003**: MSG-DEP keeps `tools.{a}.enable requires tools.{b}.enable`.
- **FR-004**: Soft MSG-OBLIG-OPEN wraps once.
- **FR-005**: Each error/warn MSG has ≥1 golden.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- Coverage matrix in e2e §9 fully mapped to goldens.
- No silent reword of locked strings without breaking change.
