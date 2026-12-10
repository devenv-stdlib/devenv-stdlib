# Feature Specification: Tool version gates (#216)

**Feature Branch**: `003-tool-version-gates`

**Created**: 2026-12-11

**Status**: Specced (version gates locked; leaf shape deferred)

**Input**: ACCEPTED #203 megapack tool version gates; e2e VER-01–VER-08.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - minVersion fail-closed (Priority: P1)

As a tool author, I declare `minVersion` on a leaf so enable fails when the installed pin package is too old.

**Why this priority**: Inventory item #4.

**Independent Test**: Fixture tool with minVersion above installed pin fails enable; equal/higher passes.

**Acceptance Scenarios**:

1. **Given** installed < minVersion, **When** tool enabled, **Then** fail closed.
2. **Given** installed ≥ minVersion, **When** tool enabled, **Then** pass.

### User Story 2 - Helpers for policy bind (Priority: P2)

As a framework author, I use `lib.tool.version.*` to compose checks into `available` without a category-node version DSL.

**Why this priority**: Composes with categories without merging.

**Independent Test**: Helper unit tests for satisfies/assertMin.

**Acceptance Scenarios**:

1. **Given** version helpers, **When** bound into policy available, **Then** gates remain tool-scoped.

### User Story 3 - Leaf shape stays deferred (Priority: P3)

As product owner, broader mkTool/leaf shape (#3) stays under #216 body — not inventory-locked.

**Why this priority**: Broader leaf shape stays out of this slice.

**Independent Test**: Specs/docs explicitly exclude #3 from inventory lock.

**Acceptance Scenarios**:

1. **Given** megapack inventory table, **When** reviewed, **Then** #3 is absent / marked deferred.

### Edge Cases

- Missing pin package version metadata
- Pre-release version compare
- Warn knob requests (must remain unsupported in v1)

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Tool leaves MAY declare `minVersion`; enable-time compare MUST fail closed on mismatch.
- **FR-002**: v1 MUST NOT ship a warn-only minVersion knob.
- **FR-003**: `lib.tool.version.*` helpers MUST exist for compose/test.
- **FR-004**: Gates MUST live on tools, not category node DSL.
- **FR-005**: Leaf shape / broader mkTool remain out of this feature’s done criteria.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- Unit coverage for compare edges.
- Docs in languages/tools or asserts reference fail-closed minVersion.
- E2E plan §4 variations green for version gates.
