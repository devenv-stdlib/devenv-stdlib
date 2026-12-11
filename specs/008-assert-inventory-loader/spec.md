# Feature Specification: Assert inventory + loader integrity

**Feature Branch**: `008-assert-inventory-loader`

**Created**: 2026-12-11

**Status**: Specced (from ACCEPTED megapack)

**Input**: ACCEPTED #203 assert inventory (items 1,2,4–9); e2e INV-01–INV-10; consumer catalog path (#225).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Consumer-path catalog/pkgs (Priority: P1)

As a pin consumer, catalog uniqueness and `linters.*.enable` ⇒ `pkgs.<tool>` fail on the consumer path (not dogfood-only).

**Why this priority**: Inventory #7 / #225.

**Independent Test**: Dup catalog name; enabled linter missing pkgs.

**Acceptance Scenarios**:

1. **Given** duplicate catalog tool name, **When** load runs, **Then** MSG-CATALOG-DUP.
2. **Given** linter enable without pkgs, **When** consumer load runs, **Then** MSG-PKGS.

### User Story 2 - Loader graph clashes (Priority: P1)

As a consumer, dup attrpaths, bad includes, and overlay/obligation clashes fail at load.

**Why this priority**: Inventory #8.

**Independent Test**: Cycle includes; dup leaf; overlay collision; extra obligation clash.

**Acceptance Scenarios**:

1. **Given** includes cycle, **When** load runs, **Then** MSG-LOAD-INCLUDES.
2. **Given** overlay path redefine, **When** load runs, **Then** MSG-LOAD-OVERLAY.

### User Story 3 - Repo CI integrity (Priority: P2)

As CI, import guard, skills-lock, and lib-only flake goldens fail when violated.

**Why this priority**: Inventory #9.

**Independent Test**: Forbidden import; skills-lock mismatch; flake outputs golden.

**Acceptance Scenarios**:

1. **Given** forbidden relative stdlib import, **When** import-guard runs, **Then** the script rejects and MSG-IMPORT-GUARD matches.
2. **Given** skills-lock ↔ tree mismatch, **When** integrity checks run, **Then** checks fail and MSG-SKILLS-LOCK matches.
3. **Given** non-lib flake output, **When** packaging golden runs, **Then** fail.

### Edge Cases

- Preset requires soft vs strict
- supported.* out of bounds
- Leaf shape #3 not in scope

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Inventory 1,2,4–9 enforced.
- **FR-002**: Catalog/pkgs on consumer path.
- **FR-003**: Loader dup/includes/overlay/oblig clash MSG-LOAD-*.
- **FR-004**: Import guard + skills-lock + lib-only goldens.
- **FR-005**: Inventory #3 out of scope.
- **FR-006**: BATS covers install/shell/CLI/hook script mechanics; nix-unit covers MSG-* and load-time product goldens.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- INV-01–INV-10 goldens or tracked IDs.
- Consumer-path pkgs failure proven outside dogfood-only wiring.
