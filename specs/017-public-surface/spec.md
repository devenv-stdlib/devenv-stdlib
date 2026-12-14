# Feature Specification: Public surface and versioning (#213, part of #203)

**Feature Branch**: `017-public-surface`

**Created**: 2026-12-12

**Status**: Specced (from LOCKED PRD 213)

**Input**: LOCKED PRD "213. Public surface and versioning (2.0)"; invariants I1-I16; living spec
`openspec/specs/public-surface/spec.md`.

**Numbering**: 017 is the next free feature number (main carries 001–009; sibling lanes hold
010–015; the preset lane holds 016).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - One flake output and one version (Priority: P1)

As a pin consumer, I read `inputs.devenv-stdlib.lib`, and `lib.apiVersion` is the major of
`lib.version`, so a break is visible in the number I check.

**Why this priority**: the output name and the version are the first contract.

**Independent Test**: Assert the flake outputs are exactly `["lib"]` and that `apiVersion`
equals the major of `version`.

**Acceptance Scenarios**:

1. **Given** the flake, **When** its outputs are read, **Then** only `lib` exists.
2. **Given** `version = "1.0.1"`, **When** `apiVersion` is read, **Then** it is `"1"`.

### User Story 2 - A tier for every path (Priority: P1)

As a platform team, I know whether a path I use can change in a minor version: stable paths
hold through the major, experimental ones get a migration note.

**Why this priority**: an untiered export is an untested promise.

**Independent Test**: Compare the exported leaf set with the stable and experimental
goldens; they partition it.

**Acceptance Scenarios**:

1. **Given** the attrset, **When** the snapshot runs, **Then** every leaf is in exactly one tier.
2. **Given** a path with no PRD, **When** it is tiered, **Then** it is experimental.
3. **Given** `mkTool.mkRef` or `ideExt`, **When** the attrset is read, **Then** it is absent.

### User Story 3 - Version rules (Priority: P2)

As a maintainer, a `feat!:` commit produces a major release and a new obligation counts as a
break.

**Why this priority**: the release process must follow the contract.

**Independent Test**: Read `.releaserc.json` and the docs; the conventionalcommits preset
is set and the rules are stated.

**Acceptance Scenarios**:

1. **Given** a `feat(stdlib)!:` subject, **When** semantic-release analyzes, **Then** the major bumps.
2. **Given** a new obligation id, **When** it is reviewed, **Then** it is treated as breaking.

### Edge Cases

- A namespace path (a path with children) is not a leaf and is not tiered.
- A path may move between tiers only with a PRD that names it.
- `project.vscode*` has no caller and no decision; it stays exported and OPEN.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The flake SHALL publish `lib` and no other output.
- **FR-002**: `version` SHALL match `X.Y.Z`; `apiVersion` SHALL be its major component as a string.
- **FR-003**: The API snapshot SHALL split every exported leaf path into a stable golden and an experimental golden.
- **FR-004**: The stable golden SHALL be a subset of the PRD's stable list plus the paths kept for compatibility.
- **FR-005**: Every PRD-named experimental namespace SHALL be represented in the experimental golden.
- **FR-006**: `defaultRoots`, `mkRef`, `realize`, `refsFromPaths`, `ideExt` and `nix-log` SHALL NOT be on `lib`.
- **FR-007**: The published `lib.devenv` SHALL expose `load` only.
- **FR-008**: A break in any tested surface SHALL bump the major; a new obligation id SHALL be a break.

### Key Entities

- **Tier**: stable or experimental; every exported leaf path has exactly one.
- **`apiVersion`**: the major of `version`, as a string.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- `tests/unit/stdlib/api.nix` and `tests/unit/stdlib/packaging.nix` hold the invariants.
- The full main suite passes.

## Open

- The PRD's rule "a path with no caller outside `stdlib/` and tests leaves the attrset"
  would drop `policy.*` (stable since #225), `toolchainCatalog`, `log.usingNixLog`,
  `binary.githubStylePlatform` and `project.vscode*`. They are kept, stable or experimental
  as today, until a PRD decides.
- `mkTool.*` stays experimental until #216 settles the tool constructor (it proposes
  `lib.tool`).
