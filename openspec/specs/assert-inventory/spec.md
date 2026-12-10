# Assert inventory

## Purpose

First-class assert surface locked as inventory items 1, 2, 4, 5, 6, 7, 8, and 9 — shared by pin consumers, overlays, and dogfood (#203). E2E INV-01–INV-10. Leaf shape (#3) remains deferred under #216.

## Requirements

### Requirement: Preset requires assert

Inventory **#1**: preset `requires` plus `presets.strict` / per-preset `strict` SHALL fail when strict and unmet (MSG-REQ), and soft-warn when configured for soft (INV-01/02).

#### Scenario: Strict unmet requires fails

- **GIVEN** a preset requires another preset that is not enabled
- **WHEN** strict is on
- **THEN** evaluation fails (INV-01)

### Requirement: Tool dependsOn assert

Inventory **#2**: tool `dependsOn` SHALL fail closed when a dependency is missing at enable time using locked MSG-DEP text `tools.{a}.enable requires tools.{b}.enable`.

#### Scenario: Missing dependency fails

- **WHEN** an enabled tool lists a `dependsOn` that is not satisfied
- **THEN** evaluation fails closed with MSG-DEP

### Requirement: supported language bounds

Inventory **#5**: `supported.<lang>` bounds and runtimes SHALL fail via language version wiring when invalid or empty where required (MSG-SUPPORTED / versions.nix) (INV-03).

#### Scenario: Empty required runtime rejected

- **WHEN** a language requires a non-empty runtime list that is empty
- **THEN** evaluation fails (INV-03)

### Requirement: CI matrix non-empty

Inventory **#6**: language matrix / MatrixPlan generation SHALL fail closed on empty matrix or empty runner expansion (see ci-asserts / MSG-CI-MATRIX-EMPTY).

#### Scenario: Empty matrix fails

- **WHEN** CI matrix expansion would be empty
- **THEN** generation or assert fails closed

### Requirement: Catalog and pkgs presence

Inventory **#7**: catalog uniqueness and `linters.*.enable` ⇒ `pkgs.<tool>` SHALL hold on the **consumer** load path (MSG-CATALOG-DUP / MSG-PKGS) (INV-04/05).

#### Scenario: Duplicate catalog name fails

- **WHEN** two non-nix catalog tools share a name
- **THEN** evaluation fails with MSG-CATALOG-DUP (INV-04)

#### Scenario: Enabled linter without package fails on consumer path

- **GIVEN** a consumer enables a catalog linter
- **WHEN** the corresponding package is missing
- **THEN** evaluation fails with MSG-PKGS (INV-05)

### Requirement: Loader graph integrity

Inventory **#8**: duplicate attrpaths (MSG-LOAD-DUP), unknown/cyclic includes (MSG-LOAD-INCLUDES), and overlay/extra-id clashes (MSG-LOAD-OVERLAY / MSG-LOAD-OBLIG) SHALL fail at `load` (INV-06/07).

#### Scenario: Includes cycle fails load

- **WHEN** preset/tool includes form a cycle
- **THEN** load fails with MSG-LOAD-INCLUDES (INV-07)

#### Scenario: Duplicate leaf attrpath fails

- **WHEN** two leaves share an attrpath
- **THEN** load fails with MSG-LOAD-DUP (INV-06)

### Requirement: Repo CI integrity

Inventory **#9**: import guard (I8 / MSG-IMPORT-GUARD), skills-lock ↔ `.agents/skills/` (MSG-SKILLS-LOCK), and flake `lib`-only / `apiVersion` goldens SHALL fail in CI/unit when violated (INV-08–10).

#### Scenario: Forbidden relative import fails CI

- **WHEN** a relative `stdlib` import is outside the allowlist
- **THEN** import-guard fails with MSG-IMPORT-GUARD (INV-08)

#### Scenario: Skills-lock mismatch fails

- **WHEN** `skills-lock.json` disagrees with `.agents/skills/`
- **THEN** CI/BATS fails with MSG-SKILLS-LOCK (INV-09)

#### Scenario: Non-lib flake output fails golden

- **WHEN** the flake exports something other than `lib` as a public output
- **THEN** packaging goldens / CI integrity asserts fail (INV-10)
