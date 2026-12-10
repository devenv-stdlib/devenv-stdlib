# Categories

## Purpose

Nested category contract for pin consumers, R&D overlays, and dogfood: Form A/B overlays, exclusive/must-pick cardinality, unused and unrelated warnings, registry knobs, and hybrid language/fixture discovery (#215 Shape M, folded into #203).

## Requirements

### Requirement: Nested category surface

The system SHALL expose category APIs under `lib.categories.{policy,warnings}` and `stdlib.categories.*` (not flat legacy attrpaths).

#### Scenario: Consumer uses nested policy helpers

- **WHEN** a consumer configures category policy or warnings
- **THEN** options and helpers resolve under the nested `categories` attrpath
- **AND** flat legacy attrpaths are not part of the 2.0 public contract

### Requirement: Form A and Form B overlays

The system SHALL support Form A (path tree overlay) and Form B (overlay-local policies with `mode` auto|on|off). Path redefine or policy-id clash against the pin SHALL fail load.

#### Scenario: Path redefine fails load

- **GIVEN** a pin category path already defined
- **WHEN** an overlay redefines that path
- **THEN** load fails with a clear clash error

#### Scenario: Policy-id clash fails load

- **GIVEN** a policy id already present on the pin
- **WHEN** an overlay introduces the same policy id
- **THEN** load fails with a clear clash error

### Requirement: Exclusive cardinality default

Category exclusive policies SHALL fail when more than one enabled leaf participates, and SHALL allow vacuous zero (no enabled leaf) by default.

#### Scenario: Two exclusive tools enabled

- **WHEN** two tools under an exclusive policy are enabled
- **THEN** evaluation fails closed

#### Scenario: Zero tools under exclusive policy

- **WHEN** no tool under an exclusive policy is enabled
- **THEN** evaluation succeeds (vacuous zero OK)

### Requirement: Opt-in must-pick

Must-pick (empty fails) SHALL be opt-in via `stdlib.categories.mustPick` with scopes all | one | set for languages and fixtures.

#### Scenario: Must-pick enabled with empty selection

- **GIVEN** must-pick is opted in for a language set
- **WHEN** no tool in that set is enabled
- **THEN** evaluation fails closed

### Requirement: Unused and unrelated warnings

Unused toolchain warnings SHALL honor warn/strict. Unrelated participation SHALL warn by default using a path-prefix/tree heuristic, with per-policy opt-out knobs.

#### Scenario: Unrelated participation warn

- **GIVEN** an enabled tool participates under a policy whose path looks unrelated
- **WHEN** that policy has unrelated participation warnings enabled
- **THEN** the system emits a warning
- **AND** per-policy opt-out suppresses that warning when set

### Requirement: Registry knobs

Category registry SHALL default to sparse `tools = []` and offer opt-in `autofill` / `requireCensus`.

#### Scenario: Default sparse registry

- **WHEN** a consumer does not opt into registry census knobs
- **THEN** empty `tools = []` remains valid

### Requirement: Hybrid discovery

Language and fixture ids SHALL use a pin snapshot for fast tests/goldens and live discovery at devenv load. Supporting a new language or fixture SHALL update `stdlib/devenv-supported.nix` and related wiring in the same change.

#### Scenario: New language support bump

- **WHEN** the project adds support for a new language or fixture
- **THEN** the supported snapshot and related category/policy wiring update together

### Requirement: Private helpers stay private

`cardinalityViolation` and `unusedPaths` / `unusedWarnings` SHALL remain private behind higher abstractions (options, reports, built-in asserts).

#### Scenario: Consumer cannot call private helpers as public lib

- **WHEN** a consumer inspects the public `lib.categories` surface
- **THEN** `cardinalityViolation` and `unusedPaths` are not stable public exports
