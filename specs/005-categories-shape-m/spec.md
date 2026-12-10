# Feature Specification: Categories Shape M (#215)

**Feature Branch**: `005-categories-shape-m`

**Created**: 2026-12-11

**Status**: Specced (from ACCEPTED megapack)

**Input**: Library `prd-215-categories.md` + `prd-203` § categories; e2e CAT-01–CAT-25; Q16/Q17.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Nested Form A/B overlays (Priority: P1)

As a pin consumer, I overlay Form A paths and Form B local policies without clashing with pin paths/ids; clashes fail load with MSG-LOAD-OVERLAY.

**Why this priority**: Core Shape M contract.

**Independent Test**: Mini consumer with Form A add (pass), path redefine (fail), Form B policy-id clash (fail).

**Acceptance Scenarios**:

1. **Given** nested `lib.categories.*`, **When** consumer configures policy, **Then** flat atrpaths are absent.
2. **Given** overlay redefines pin path, **When** load runs, **Then** MSG-LOAD-OVERLAY fails.

### User Story 2 - Exclusive and must-pick (Priority: P1)

As a consumer, exclusive at-most-one fails on >1; vacuous zero OK; must-pick is opt-in with all|one|set scopes.

**Why this priority**: Cardinality lock.

**Independent Test**: Two exclusive tools fail; zero pass; must-pick empty fails only when opted in.

**Acceptance Scenarios**:

1. **Given** two exclusive tools enabled, **When** load runs, **Then** fail.
2. **Given** must-pick off and zero enabled, **When** load runs, **Then** pass.

### User Story 3 - Unused / unrelated / registry / discovery (Priority: P2)

As a consumer, unused warn/strict and unrelated participation warn with opt-outs; registry sparse by default; hybrid discovery snapshot+live.

**Why this priority**: Warnings and discovery locks.

**Independent Test**: Unused strict fails; unrelated opt-out silences; snapshot unit path uses supported list.

**Acceptance Scenarios**:

1. **Given** unused + strict, **When** load runs, **Then** fail.
2. **Given** unrelated warn opted out per policy, **When** load runs, **Then** no unrelated warn.

### Edge Cases

- Overlay-only unused skipped v1
- Private helpers not on public lib
- Form A+B compose without clash

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Nest under `lib.categories` / `stdlib.categories`.
- **FR-002**: Support Form A and Form B; clash → MSG-LOAD-OVERLAY.
- **FR-003**: Exclusive >1 fail; zero OK; must-pick opt-in scopes.
- **FR-004**: Unused warn/strict; unrelated path-prefix heuristic + opt-outs.
- **FR-005**: Registry `tools=[]` default; opt-in autofill/requireCensus.
- **FR-006**: Hybrid discovery; bump `devenv-supported.nix` on new support.
- **FR-007**: Keep `cardinalityViolation` / `unusedPaths` private.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- CAT-01–CAT-25 goldens exist or are tracked to e2e plan IDs.
- Public lib surface golden excludes private helpers.
