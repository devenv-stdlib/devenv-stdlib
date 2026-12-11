# Feature Specification: Obligations soft knobs (#213)

**Feature Branch**: `006-obligations-soft-knobs`

**Created**: 2026-12-11

**Status**: Specced (from ACCEPTED megapack)

**Input**: ACCEPTED #203 megapack obligations / soft knobs; e2e OBL-01–OBL-19.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Fail closed until met (Priority: P1)

As a pin consumer, open obligations fail until `provides` / `providedBy` / `waiver` meet them under default strict.

**Why this priority**: Baseline obligations contract.

**Independent Test**: Open id fails; each met path passes.

**Acceptance Scenarios**:

1. **Given** open id default strict, **When** load runs, **Then** fail.
2. **Given** leaf provides id, **When** load runs, **Then** pass.

### User Story 2 - Soft precedence (Priority: P1)

As a consumer, I soften via family mode / graceUntil / global strict following locked precedence.

**Why this priority**: Soft resolution precedence.

**Independent Test**: Matrix of family warn/off/strict under global soft; per-id future grace beats family strict; past grace falls through.

**Acceptance Scenarios**:

1. **Given** family warn + global strict + open id, **When** load runs, **Then** warn MSG-OBLIG-OPEN soft.
2. **Given** future per-id grace + family strict, **When** load runs, **Then** pass.

### User Story 3 - Extra obligation ids (Priority: P2)

As a consumer, `load.obligations` appends ids; pin id clash fails MSG-LOAD-OBLIG.

**Why this priority**: Soft knobs use locked attrpaths.

**Independent Test**: New id registers; duplicate pin id fails load.

**Acceptance Scenarios**:

1. **Given** extra new id, **When** unmet, **Then** fails until met.
2. **Given** extra duplicates pin id, **When** load runs, **Then** MSG-LOAD-OBLIG.

### Edge Cases

- Invalid graceUntil non-date rejected
- Soft wrap once
- Met beats grace

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Default fail-closed; met via provides/providedBy/waiver.
- **FR-002**: Precedence met → per-id grace → family mode → global → fail.
- **FR-003**: `graceUntil` = `YYYY-MM-DD` only.
- **FR-004**: `load.obligations` append; pin clash → MSG-LOAD-OBLIG.
- **FR-005**: Public `lib.obligations.{ids,all,applicable,status,providers}`.
- **FR-006**: MSG-OBLIG-OPEN wraps once on soft paths.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- OBL-01–OBL-19 covered by goldens or tracked IDs.
- Soft string single-wording golden.
