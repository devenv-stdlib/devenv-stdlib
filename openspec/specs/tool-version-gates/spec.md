# Tool version gates

## Purpose

Fail-closed tool `minVersion` gates comparing declared minimums to the pin-package installed version, with helpers under `lib.tool.version.*` (#216 version gates in #203; leaf shape #3 remains out of inventory lock).

## Requirements

### Requirement: minVersion fail-closed only

When a tool leaf declares `minVersion`, enable-time comparison against the installed pin package version SHALL fail closed on mismatch. v1 SHALL NOT offer a warn-only soft knob for minVersion.

#### Scenario: Installed version below minVersion

- **GIVEN** a tool declares `minVersion = "1.2.0"`
- **WHEN** the installed pin package version is lower
- **THEN** evaluation fails closed

#### Scenario: No warn knob for minVersion

- **WHEN** a consumer seeks a warn-only mode for minVersion in v1
- **THEN** no such soft knob exists in the locked contract

### Requirement: Version helpers

The system SHALL provide `lib.tool.version.*` helpers (e.g. satisfies / assertMin) that compose into category `available` / policy bind without placing gates on category node DSL.

#### Scenario: Gate lives on the tool

- **WHEN** version gates are configured
- **THEN** they attach to tool leaves
- **AND** category nodes do not own a parallel version DSL

### Requirement: Leaf shape deferred

Broader `mkTool` / install kinds / leaf declaration shape (inventory #3) SHALL remain owned by #216 body and SHALL NOT be treated as locked inventory in this megapack.

#### Scenario: Inventory lock excludes leaf shape

- **WHEN** implementers cite locked assert inventory
- **THEN** leaf shape (#3) is explicitly not product-locked here
