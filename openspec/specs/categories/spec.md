# Categories

## Purpose

Nested category contract for pin consumers, R&D overlays, and dogfood: Form A/B overlays, exclusive/must-pick cardinality, unused and unrelated warnings, registry knobs, and hybrid language/fixture discovery (#215 Shape M). E2E variations CAT-01–CAT-25.

## Requirements

### Requirement: Nested category surface

The system SHALL expose category APIs under `lib.categories.{policy,warnings}` and `stdlib.categories.*` (not flat legacy attrpaths).

#### Scenario: Consumer uses nested policy helpers

- **WHEN** a consumer configures category policy or warnings
- **THEN** options and helpers resolve under the nested `categories` attrpath
- **AND** flat legacy attrpaths are not part of the 2.0 public contract (CAT-01)

### Requirement: Form A and Form B overlays

The system SHALL support Form A (path tree overlay) and Form B (overlay-local policies with `mode` auto|on|off, nestable under `lang.<id>`). Path redefine or policy-id clash against the pin SHALL fail load with MSG-LOAD-OVERLAY.

#### Scenario: Form A adds private path

- **WHEN** an overlay adds a private nested path without redefining the pin
- **THEN** load succeeds (CAT-02)

#### Scenario: Path redefine fails load

- **GIVEN** a pin category path already defined
- **WHEN** an overlay redefines that path
- **THEN** load fails with MSG-LOAD-OVERLAY (CAT-03)

#### Scenario: Form B overlay policy

- **WHEN** an overlay declares a local policy with mode
- **THEN** availability respects that mode (CAT-04)

#### Scenario: Policy-id clash fails load

- **GIVEN** a policy id already present on the pin
- **WHEN** an overlay introduces the same policy id
- **THEN** load fails with MSG-LOAD-OVERLAY (CAT-05)

#### Scenario: Form B nest under lang id

- **WHEN** a private policy nests under `lang.<id>`
- **THEN** load succeeds (CAT-06)

#### Scenario: Form A and B compose without clash

- **WHEN** both overlay forms apply without path or id clash
- **THEN** load merges successfully (CAT-25)

### Requirement: Exclusive cardinality default

Category exclusive policies SHALL fail when more than one enabled leaf participates, and SHALL allow vacuous zero by default (CAT-07/08/12).

#### Scenario: Two exclusive tools enabled

- **WHEN** two tools under an exclusive policy are enabled
- **THEN** evaluation fails closed (CAT-07)

#### Scenario: Zero tools under exclusive policy

- **WHEN** no tool under an exclusive policy is enabled
- **THEN** evaluation succeeds (CAT-08)

### Requirement: Opt-in must-pick

Must-pick (empty fails) SHALL be opt-in via `stdlib.categories.mustPick` with scopes all | one | set for languages and fixtures (CAT-09–11). Default off keeps vacuous zero OK (CAT-12).

#### Scenario: Must-pick all langs empty

- **GIVEN** must-pick opted in for all languages
- **WHEN** no tool is enabled in scope
- **THEN** evaluation fails (CAT-09)

#### Scenario: Must-pick one lang

- **GIVEN** must-pick scoped to a single language
- **WHEN** that language has no enabled tool and siblings may be empty
- **THEN** only that language scope fails (CAT-10)

#### Scenario: Must-pick selected set

- **GIVEN** must-pick for a selected language/fixture set
- **WHEN** only listed empties are empty
- **THEN** only those empties fail (CAT-11)

### Requirement: Unused and unrelated warnings

Unused toolchain warnings SHALL honor warn/strict (CAT-13/14). Unrelated participation SHALL warn by default using a path-prefix/tree heuristic, with global and per-policy opt-out (CAT-15–17). Overlay-only unused SHALL be skipped in v1 (CAT-18).

#### Scenario: Unused warn default

- **GIVEN** unused paths and unused warnings enabled without `warnings.strict`
- **WHEN** load evaluates
- **THEN** the system warns and does not fail (CAT-13)

#### Scenario: Unused strict fails

- **GIVEN** unused paths and `warnings.strict = true`
- **WHEN** load evaluates
- **THEN** evaluation fails (CAT-14)

#### Scenario: Unrelated participation warn

- **GIVEN** an enabled tool under a policy whose path looks unrelated
- **WHEN** unrelated participation warnings are enabled
- **THEN** the system emits a warning (CAT-15)

#### Scenario: Per-policy unrelated opt-out

- **WHEN** `policies.<id>.unrelatedParticipation.warn = false`
- **THEN** that policy does not emit unrelated warnings (CAT-16)

#### Scenario: Unrelated global disable

- **WHEN** `warnings.unrelatedParticipation.enable = false`
- **THEN** unrelated participation warnings are not emitted (CAT-17)

#### Scenario: Overlay-only unused skipped

- **WHEN** only an overlay path is unused
- **THEN** it is not listed in unused warnings in v1 (CAT-18)

### Requirement: Registry knobs

Category registry SHALL default to sparse `tools = []` (CAT-19) and offer opt-in `autofill` / `requireCensus` (CAT-20/21).

#### Scenario: Default sparse registry

- **WHEN** a consumer does not opt into registry census knobs
- **THEN** empty `tools = []` remains valid (CAT-19)

#### Scenario: Registry autofill opt-in

- **GIVEN** `autofill = true`
- **WHEN** load evaluates
- **THEN** registry fill behaves per the product contract (CAT-20)

#### Scenario: requireCensus mismatch fails

- **GIVEN** `requireCensus` on and a census mismatch
- **WHEN** load evaluates
- **THEN** evaluation fails (CAT-21)

### Requirement: Hybrid discovery

Language and fixture ids SHALL use a pin snapshot for fast tests/goldens and live discovery at devenv load (CAT-22/23). Supporting a new language or fixture SHALL update `stdlib/devenv-supported.nix` and related wiring in the same change.

#### Scenario: Live discovery at devenv load

- **WHEN** `devenvModules` / live language modules are present at load
- **THEN** discovery uses live ids (CAT-22)

#### Scenario: Snapshot in unit tests

- **WHEN** unit/golden evaluation lacks live modules
- **THEN** discovery uses the supported snapshot (CAT-23)

### Requirement: Private helpers stay private

`cardinalityViolation` and `unusedPaths` / `unusedWarnings` SHALL remain private behind higher abstractions (CAT-24).

#### Scenario: Consumer cannot call private helpers as public lib

- **WHEN** a consumer inspects the public `lib.categories` surface
- **THEN** `cardinalityViolation` and `unusedPaths` are not stable public exports
