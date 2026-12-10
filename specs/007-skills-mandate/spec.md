# Feature Specification: Skills mandate (#297 / #213)

**Feature Branch**: `007-skills-mandate`

**Created**: 2026-12-11

**Status**: Specced (from ACCEPTED megapack)

**Input**: ACCEPTED #203 megapack skills mandate; e2e SKL-01–SKL-10.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Require named skills (Priority: P1)

As a repo owner, I list skills under `stdlib.skills.require` so missing dirs fail closed.

**Why this priority**: Fail-closed mandate.

**Independent Test**: Empty idle; present pass; missing MSG-SKILL-MISSING.

**Acceptance Scenarios**:

1. **Given** empty require, **When** load runs, **Then** pass.
2. **Given** missing skill dir, **When** load runs, **Then** MSG-SKILL-MISSING.

### User Story 2 - Require packs with path escape (Priority: P1)

As a repo owner, I mandate pack folders under skills root or escaped paths; presence only, not skills-lock.

**Why this priority**: Pack path and require list contract.

**Independent Test**: Pack present/missing; path escape; lock drift still passes mandate.

**Acceptance Scenarios**:

1. **Given** pack dir present, **When** load runs, **Then** pass.
2. **Given** mandate pass + lock drift, **When** load runs, **Then** mandate passes; #9 fails separately.

### User Story 3 - Orthogonal to categories (Priority: P2)

As a consumer, skills failures do not invent category/obligation noise.

**Why this priority**: Orthogonal to categories and obligations.

**Independent Test**: Skills fail with categories OK → MSG-SKILL-* only.

**Acceptance Scenarios**:

1. **Given** skills missing and categories OK, **When** load runs, **Then** only skills MSG.

### Edge Cases

- Multiple requires names missing one
- Absolute/relative pack path missing

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: `stdlib.skills.require` / `requirePacks` default empty.
- **FR-002**: Missing skill → MSG-SKILL-MISSING; missing pack → MSG-SKILL-PACK-MISSING.
- **FR-003**: Pack = dir under skills root or path escape; ≠ skills-lock.
- **FR-004**: Orthogonal to categories and obligation ids.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- SKL-01–SKL-10 goldens or tracked IDs.
- Skills-lock tree integrity remains INV-09 (separate from SKL-*).
