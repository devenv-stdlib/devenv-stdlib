# Assert inventory

## Purpose

First-class assert surface locked as inventory items 1, 2, 4, 5, 6, 7, 8, and 9 — shared by pin consumers, overlays, and dogfood (#203).

## Requirements

### Requirement: Preset requires assert

Inventory **#1**: preset `requires` plus `presets.strict` / per-preset `strict` SHALL fail when strict and unmet, and soft-warn when configured for soft.

#### Scenario: Strict unmet requires fails

- **GIVEN** a preset requires another preset that is not enabled
- **WHEN** strict is on
- **THEN** evaluation fails

### Requirement: Tool dependsOn assert

Inventory **#2**: tool `dependsOn` SHALL fail closed when a dependency is missing at enable time.

#### Scenario: Missing dependency fails

- **WHEN** an enabled tool lists a `dependsOn` that is not satisfied
- **THEN** evaluation fails closed

### Requirement: supported language bounds

Inventory **#5**: `supported.<lang>` bounds and runtimes SHALL fail via language version wiring when invalid or empty where required.

#### Scenario: Empty required runtime rejected

- **WHEN** a language requires a non-empty runtime list that is empty
- **THEN** evaluation fails

### Requirement: CI matrix non-empty

Inventory **#6**: language matrix / MatrixPlan generation SHALL fail closed on empty matrix or empty runner expansion.

#### Scenario: Empty matrix fails

- **WHEN** CI matrix expansion would be empty
- **THEN** generation or assert fails closed

### Requirement: Catalog and pkgs presence

Inventory **#7**: catalog uniqueness and `linters.*.enable` ⇒ `pkgs.<tool>` SHALL hold on the **consumer** load path (not dogfood-only).

#### Scenario: Enabled linter without package fails on consumer path

- **GIVEN** a consumer enables a catalog linter
- **WHEN** the corresponding package is missing
- **THEN** evaluation fails closed on the consumer path

### Requirement: Loader graph integrity

Inventory **#8**: duplicate attrpaths, unknown/cyclic includes, and overlay/extra-id clashes SHALL fail at `load`.

#### Scenario: Includes cycle fails load

- **WHEN** preset/tool includes form a cycle
- **THEN** load fails with a clear graph error

### Requirement: Repo CI integrity

Inventory **#9**: import guard (I8), skills-lock ↔ `.agents/skills/`, and flake `lib`-only / `apiVersion` goldens SHALL fail in CI/unit when violated.

#### Scenario: Non-lib flake output fails golden

- **WHEN** the flake exports something other than `lib` as a public output
- **THEN** packaging goldens / CI integrity asserts fail
