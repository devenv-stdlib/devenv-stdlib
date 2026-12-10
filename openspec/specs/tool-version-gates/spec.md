# Tool version gates

## Purpose

Fail-closed tool `minVersion` gates comparing declared minimums to the pin-package installed version, with helpers under `lib.tool.version.*`, plus `dependsOn` inventory #2 (#216 version gates in #203). E2E VER-01–VER-08. Leaf shape #3 remains out of inventory lock.

## Requirements

### Requirement: minVersion fail-closed only

When a tool leaf declares `minVersion`, enable-time comparison against the installed pin package version SHALL fail closed on mismatch with MSG-MINVER. v1 SHALL NOT offer a warn-only soft knob for minVersion (Q6 / VER-02/04). Tools without `minVersion` SHALL not be gated (VER-03).

#### Scenario: Installed version at or above minVersion

- **GIVEN** a tool declares `minVersion` and installed ≥ required
- **WHEN** the tool is enabled
- **THEN** evaluation passes (VER-01)

#### Scenario: Installed version below minVersion

- **GIVEN** a tool declares `minVersion = "1.2.0"`
- **WHEN** the installed pin package version is lower
- **THEN** evaluation fails with MSG-MINVER (VER-02)

#### Scenario: No minVersion field

- **WHEN** a tool leaf omits `minVersion`
- **THEN** no version gate applies (VER-03)

#### Scenario: No warn knob for minVersion

- **WHEN** a consumer seeks a warn-only mode for minVersion in v1
- **THEN** no such soft knob exists in the locked contract (VER-04)

### Requirement: Version helpers

The system SHALL provide `lib.tool.version.*` helpers (e.g. satisfies / assertMin) that compose into category `available` / policy bind without placing gates on category node DSL (VER-05/06).

#### Scenario: Helper unit goldens

- **WHEN** unit tests call `lib.tool.version.satisfies`
- **THEN** true/false results match expected compares (VER-05)

#### Scenario: Gate lives on the tool

- **WHEN** version gates are configured
- **THEN** they attach to tool leaves
- **AND** category nodes do not own a parallel version DSL (VER-06)

### Requirement: dependsOn fail-closed

Tool `dependsOn` SHALL fail closed when unmet using locked MSG-DEP text (VER-07/08).

#### Scenario: dependsOn unmet

- **GIVEN** tool A enabled and dependency B disabled
- **WHEN** load evaluates
- **THEN** evaluation fails with MSG-DEP (VER-07)

#### Scenario: dependsOn met

- **WHEN** A and B are both enabled
- **THEN** evaluation passes (VER-08)

### Requirement: Leaf shape deferred

Broader `mkTool` / install kinds / leaf declaration shape (inventory #3) SHALL remain owned by #216 body and SHALL NOT be treated as locked inventory in this megapack (Q8).

#### Scenario: Inventory lock excludes leaf shape

- **WHEN** implementers cite locked assert inventory
- **THEN** leaf shape (#3) is explicitly not product-locked here
