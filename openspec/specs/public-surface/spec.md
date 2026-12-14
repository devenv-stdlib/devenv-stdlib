# Public surface

## Purpose

Public contract boundaries for devenv-stdlib 2.0: flake `lib` only, private loader helpers, import guard, and orthogonal composition of core concepts (#213 / #203).

## Requirements

### Requirement: Flake output lib only

The published flake SHALL expose only `lib` as a public output.

#### Scenario: Extra public outputs fail integrity

- **WHEN** a change adds a non-`lib` flake output intended as public API
- **THEN** repo integrity asserts / packaging goldens fail

### Requirement: Loader helpers private

Loader internals such as `defaultRoots` / `mkRef` SHALL remain private and SHALL NOT appear on public `lib`.

#### Scenario: Private helpers absent from public lib

- **WHEN** a consumer inspects `inputs.devenv-stdlib.lib`
- **THEN** private loader helpers are not stable exports

### Requirement: Import guard

The guard SHALL restrict framework tree imports to the framework tree and named tests (I8 / inventory #9).

#### Scenario: Illegal import fails CI

- **WHEN** a consumer or dogfood file illegally imports framework internals outside allowed paths
- **THEN** import-guard CI fails

### Requirement: Orthogonal core concepts

Categories, obligations, unused warnings, skills mandate, and tool version gates SHALL compose without merging concepts.

#### Scenario: Overlay does not invent obligation ids

- **WHEN** a category overlay is applied
- **THEN** it does not create obligation ids or skills requirements by side effect

### Requirement: Version shape

`lib.version` SHALL be `X.Y.Z` and `lib.apiVersion` SHALL be its major component as a string. A release rewrites `version` only, so `apiVersion` follows it.

#### Scenario: apiVersion follows version

- **WHEN** `stdlib/version.nix` holds `1.0.1`
- **THEN** `apiVersion` is `"1"`

### Requirement: Stability tiers

Every exported leaf path SHALL be in exactly one of two snapshotted tiers: stable (kept through the major version; a change needs a major version) or experimental (may change in a minor version with a migration note). A path no PRD names SHALL be experimental, unless it is kept stable for compatibility and recorded as an open item. The loader helpers (`defaultRoots`, `mkRef`, `realize`, `refsFromPaths`), `ideExt`, the `nix-log` input and `stdlib/private/*` SHALL NOT be on the attrset.

#### Scenario: Stable tier is named by a PRD

- **WHEN** a path is moved to the stable tier
- **THEN** a PRD's stable list names it

#### Scenario: Private helper is exported

- **WHEN** a loader helper appears on `lib`
- **THEN** the API snapshot test fails

### Requirement: Version rules

A break in any tested surface (attrset, option paths, task names, leaf fields, obligation ids) SHALL bump the major. Additions that keep every existing path SHALL be minor. A new obligation id SHALL be a break. A `!` subject or a `BREAKING CHANGE:` footer SHALL be read by the conventionalcommits preset that `.releaserc.json` configures.

#### Scenario: feat! yields a major

- **WHEN** a commit's only marker is `feat(stdlib)!:`
- **THEN** semantic-release bumps the major and `apiVersion` follows

#### Scenario: New obligation is a break

- **WHEN** an obligation id is added
- **THEN** the change is treated as breaking
