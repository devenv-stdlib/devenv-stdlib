# CI asserts

## Purpose

Locked CI schema assert contracts (not generators) for GitHub Actions profiles: runs-on, OS/distro/arch via profile metadata, CPU/memory floors, matrix non-empty, and step-effect checks at generate-time (#298–#301 + inventory #6; park/soft rows stay parked).

## Requirements

### Requirement: runs-on resolution

Assert **J1**: workflow jobs SHALL have `runs-on` present / resolvable from runner profile metadata.

#### Scenario: Missing runs-on fails

- **WHEN** a generated or asserted job lacks resolvable `runs-on`
- **THEN** the CI assert fails closed

### Requirement: OS profile assert

Assert **J2** (#300): OS / distro / release / arch SHALL be asserted via runner profile → `runs-on` because GHA has no native `os` key.

#### Scenario: Profile OS mismatch fails

- **GIVEN** a profile declares an OS/distro/arch floor
- **WHEN** resolved `runs-on` does not satisfy it
- **THEN** the assert fails

### Requirement: CPU and memory floors

Assert **J3** (#301): CPU / memory floors SHALL be asserted via profile metadata mapped to runners (GHA has no `cpu`/`memory` keys).

#### Scenario: Undersized runner fails

- **WHEN** the selected runner profile is below declared CPU or memory floors
- **THEN** the assert fails

### Requirement: Step effect at generate-time

Asserts **S3/S4** (#298): step effect / not-always-skipped checks SHALL run at **generate-time** (Q9), not only as post-hoc soft hygiene.

#### Scenario: No-op step rejected at generate-time

- **WHEN** a step has no effective `uses`/`run` effect under the locked rules
- **THEN** generation-time assert fails

### Requirement: Parked soft rows stay parked

Park/soft catalog rows (J4–J10, M2–M3 soft, S1–S2/S5–S8, P1–P3, G1–G3) SHALL remain parked unless product explicitly unparks them (Q21).

#### Scenario: Parked row not enforced by default

- **WHEN** only locked rows are enabled
- **THEN** parked soft rows do not fail CI by default
