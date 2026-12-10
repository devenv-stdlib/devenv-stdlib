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

Import guard SHALL restrict framework tree imports to the framework tree and named tests (I8 / inventory #9).

#### Scenario: Illegal import fails CI

- **WHEN** a consumer or dogfood file illegally imports framework internals outside allowed paths
- **THEN** import-guard CI fails

### Requirement: Orthogonal core concepts

Categories, obligations, unused warnings, skills mandate, and tool version gates SHALL compose without merging concepts (decision 9α).

#### Scenario: Overlay does not invent obligation ids

- **WHEN** a category overlay is applied
- **THEN** it does not create obligation ids or skills requirements by side effect
