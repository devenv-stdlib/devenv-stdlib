# Obligations

## Purpose

Fail-closed obligation capabilities with opt-in soft knobs: family modes, dated grace, consumer extra ids, and public status helpers (#213, folded into #203).

## Requirements

### Requirement: Strict by default

Obligations SHALL fail closed until each applicable id is met (`provides` / `providedBy`) or waived with a reason, unless soft knobs explicitly soften the outcome.

#### Scenario: Open obligation without soft knobs

- **GIVEN** an applicable obligation id is unmet and unwaved
- **WHEN** load evaluates with default strict settings
- **THEN** evaluation fails closed

### Requirement: Soft knob precedence

Soft resolution SHALL follow locked precedence: met → per-id `graceUntil` still valid → family `mode` → global `strict` / `graceUntil` → fail.

#### Scenario: Per-id grace wins over family warn

- **GIVEN** an unmet id with a still-valid per-id `graceUntil`
- **WHEN** the family mode would otherwise warn or fail
- **THEN** the per-id grace path applies first

### Requirement: Grace date format

`graceUntil` SHALL accept only ISO `YYYY-MM-DD` dates (null/omit means none).

#### Scenario: Invalid grace date rejected

- **WHEN** a consumer sets `graceUntil` to a non-`YYYY-MM-DD` value
- **THEN** configuration fails or is rejected as invalid

### Requirement: Consumer extra obligation ids

`lib.devenv.load { obligations = … }` SHALL append consumer ids to the pin table. Duplicate of a pin id SHALL fail load.

#### Scenario: Extra id appends

- **WHEN** a consumer passes a new obligation id via `load.obligations`
- **THEN** the id joins the applicable set and can be provided or waived

#### Scenario: Extra id clashes with pin

- **WHEN** a consumer extra id duplicates a pin obligation id
- **THEN** load fails with a clear clash error

### Requirement: Public obligations helpers

Public lib SHALL expose `lib.obligations.{ids,all,applicable,status,providers}` for inspection and tests.

#### Scenario: Status helper reports unmet ids

- **WHEN** tests or tooling query obligation status
- **THEN** unmet applicable ids are observable through the public helpers

### Requirement: Soft open message wrapping

Soft-open messaging SHALL wrap `openMessage` once via locked **MSG-OBLIG-OPEN** (Q5).

#### Scenario: Soft open emits MSG-OBLIG-OPEN once

- **WHEN** soft knobs allow an open obligation to warn instead of fail
- **THEN** the emitted message uses MSG-OBLIG-OPEN wrapping exactly once
