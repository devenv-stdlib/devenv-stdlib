# Obligations

## Purpose

Fail-closed obligation capabilities with opt-in soft knobs: family modes, dated grace, consumer extra ids, providers/waivers, and public status helpers (#213, folded into #203). E2E variations OBL-01–OBL-19.

## Requirements

### Requirement: Strict by default

Obligations SHALL fail closed until each applicable id is met (`provides` / `providedBy`) or waived with a reason, unless soft knobs explicitly soften the outcome.

#### Scenario: Open obligation without soft knobs

- **GIVEN** an applicable obligation id is unmet and unwaved
- **WHEN** load evaluates with default strict settings
- **THEN** evaluation fails closed (OBL-01)

#### Scenario: Met via provides

- **WHEN** an enabled leaf `provides` the open id
- **THEN** evaluation passes (OBL-02)

#### Scenario: Met via providedBy

- **WHEN** options name a `providedBy` provider for the id
- **THEN** evaluation passes (OBL-03)

#### Scenario: Met via waiver with reason

- **WHEN** a waiver with reason is set for the id
- **THEN** evaluation passes (OBL-04)

### Requirement: Soft knob precedence

Soft resolution SHALL follow locked precedence: met → per-id `graceUntil` still valid → family `mode` → global `strict` / `graceUntil` → fail.

#### Scenario: Global strict false warns

- **GIVEN** open ids and `stdlib.policy.strict = false`
- **WHEN** load evaluates
- **THEN** evaluation warns via MSG-OBLIG-OPEN soft wrap and continues (OBL-05)

#### Scenario: Family mode warn under global strict

- **GIVEN** family `mode = "warn"` and global strict
- **WHEN** an id in that family is open
- **THEN** that family warns instead of failing (OBL-06 / OBL-15)

#### Scenario: Family mode off skips

- **GIVEN** family `mode = "off"`
- **WHEN** ids in that family are open
- **THEN** those ids neither fail nor warn (OBL-07)

#### Scenario: Family strict under global soft

- **GIVEN** global `strict = false` and family `mode = "strict"`
- **WHEN** family ids are open
- **THEN** those family ids fail closed (OBL-08)

#### Scenario: Per-id grace beats family strict

- **GIVEN** a future per-id `graceUntil` and family mode strict
- **WHEN** the id is otherwise open
- **THEN** evaluation passes via grace (OBL-09 / OBL-14)

#### Scenario: Past grace falls through

- **GIVEN** a past per-id or global `graceUntil`
- **WHEN** the id is open
- **THEN** resolution continues to family/global fail or warn (OBL-10 / OBL-12)

#### Scenario: Global graceUntil future passes

- **GIVEN** no per-id grace and a future global `graceUntil`
- **WHEN** the id is otherwise open
- **THEN** evaluation passes while the global grace remains valid (OBL-11)

#### Scenario: Met beats grace

- **GIVEN** a provider and a future grace on the same id
- **WHEN** load evaluates
- **THEN** the met path wins (OBL-13)

### Requirement: Grace date format

`graceUntil` SHALL accept only ISO `YYYY-MM-DD` dates (null/omit means none).

#### Scenario: Invalid grace date rejected

- **WHEN** a consumer sets `graceUntil` to a non-`YYYY-MM-DD` value
- **THEN** configuration fails or is rejected as invalid (OBL-18)

### Requirement: Consumer extra obligation ids

`lib.devenv.load { obligations = … }` SHALL append consumer ids to the pin table. Duplicate of a pin id SHALL fail load with MSG-LOAD-OBLIG.

#### Scenario: Extra id appends

- **WHEN** a consumer passes a new obligation id via `load.obligations`
- **THEN** the id joins the applicable set and can be provided or waived (OBL-16)

#### Scenario: Extra id clashes with pin

- **WHEN** a consumer extra id duplicates a pin obligation id
- **THEN** load fails with MSG-LOAD-OBLIG (OBL-17)

### Requirement: Public obligations helpers

Public lib SHALL expose `lib.obligations.{ids,all,applicable,status,providers}` for inspection and tests.

#### Scenario: Status helper reports unmet ids

- **WHEN** tests or tooling query obligation status
- **THEN** unmet applicable ids are observable through the public helpers

### Requirement: Soft open message wrapping

Soft-open messaging SHALL wrap `openMessage` once via locked **MSG-OBLIG-OPEN** (OBL-19).

#### Scenario: Soft open emits MSG-OBLIG-OPEN once

- **WHEN** soft knobs allow an open obligation to warn instead of fail
- **THEN** the emitted message uses MSG-OBLIG-OPEN wrapping exactly once
