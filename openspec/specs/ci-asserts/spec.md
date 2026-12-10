# CI asserts

## Purpose

Locked CI schema assert contracts (not generators) for GitHub Actions profiles: runs-on, OS/distro/arch via profile metadata, CPU/memory floors, matrix non-empty, and step-effect checks at generate-time (#298–#301 + inventory #6). E2E CI-01–CI-12. Park/soft rows stay parked (Q21).

## Requirements

### Requirement: Matrix non-empty

Inventory #6 / M1/M4: language matrix / MatrixPlan generation SHALL fail closed on empty matrix or empty runner expansion with MSG-CI-MATRIX-EMPTY (CI-01–03).

#### Scenario: Empty matrix fails

- **WHEN** enabled languages have no runner profile / empty expansion
- **THEN** generation or assert fails with MSG-CI-MATRIX-EMPTY (CI-02/03)

### Requirement: runs-on resolution

Assert J1: workflow jobs SHALL have `runs-on` present / resolvable from runner profile metadata (CI-11).

#### Scenario: Missing runs-on fails

- **WHEN** a generated or asserted job lacks resolvable `runs-on`
- **THEN** the CI assert fails closed

### Requirement: OS profile assert

Assert J2 (#300): OS / distro / release / arch SHALL be asserted via runner profile → `runs-on` because GHA has no native `os` key. Mismatch fails with MSG-CI-OS (CI-04/05).

#### Scenario: Profile OS mismatch fails

- **GIVEN** a profile declares an OS/distro/arch floor
- **WHEN** resolved `runs-on` does not satisfy it
- **THEN** the assert fails with MSG-CI-OS (CI-05)

### Requirement: CPU and memory floors

Assert J3 (#301): CPU / memory floors SHALL be asserted via profile metadata mapped to runners. Undersize fails with MSG-CI-SIZE (CI-06/07).

#### Scenario: Undersized runner fails

- **WHEN** the selected runner profile is below declared CPU or memory floors
- **THEN** the assert fails with MSG-CI-SIZE (CI-07)

### Requirement: Step effect at generate-time

Asserts S3/S4 (#298): step effect / not-always-skipped checks SHALL run at **generate-time** (Q9). Missing uses+run → MSG-CI-STEP-EMPTY; inert/always-skipped → MSG-CI-STEP-INERT (CI-08–10).

#### Scenario: Step missing uses and run

- **WHEN** a step lacks both `uses` and `run`
- **THEN** generate-time assert fails with MSG-CI-STEP-EMPTY (CI-09)

#### Scenario: No-op step rejected at generate-time

- **WHEN** a step is empty, no-op, or always skipped under locked rules
- **THEN** generate-time assert fails with MSG-CI-STEP-INERT (CI-10)

### Requirement: Parked soft rows stay parked

Park/soft catalog rows (J4–J10, M2–M3 soft, S1–S2/S5–S8, P1–P3, G1–G3) SHALL remain parked unless product explicitly unparks them (Q21 / CI-12).

#### Scenario: Parked row not enforced by default

- **WHEN** only locked rows are enabled
- **THEN** parked soft rows do not fail CI by default (CI-12)
