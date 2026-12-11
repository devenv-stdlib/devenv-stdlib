# Cross-layer composition

## Purpose

Orthogonal composition of categories, obligations, skills mandate, version gates, and config/exec asserts — failures and warns stay separate and do not merge concepts (e2e X-01–X-05).

## Requirements

### Requirement: Separate failure channels

When multiple layers fail or warn in one eval, the system SHALL emit each layer’s own MSG family without collapsing them into a single fused message.

#### Scenario: Categories and obligations both fire

- **GIVEN** a cardinality/exclusive failure and an open obligation
- **WHEN** load evaluates
- **THEN** both layer signals appear as distinct failures/messages (X-01)

#### Scenario: Skills and minVersion both fire

- **GIVEN** a missing required skill and an enabled tool below minVersion
- **WHEN** load evaluates
- **THEN** MSG-SKILL-* and MSG-MINVER both apply (X-02)
- **AND** no category MSG is required for those failures

### Requirement: Config error dominates configured-off exec

When a config assert fails and exec commands are only configured-but-off, the config error SHALL fail load; configured-off exec alone SHALL warn MSG-EXEC-DISABLED without running.

#### Scenario: Config fail with exec disabled

- **GIVEN** a failing config assert and non-empty exec commands with effective enable off
- **WHEN** load evaluates
- **THEN** load fails on the config MSG (X-03)
- **AND** exec commands do not run

### Requirement: Independent clash rules

Form B overlays and `load.obligations` extras SHALL append independently; path/policy-id clash rules and obligation-id clash rules SHALL not invent cross-layer ids.

#### Scenario: Overlay plus extra obligations compose

- **WHEN** a valid Form B overlay and a non-colliding extra obligation list are both applied
- **THEN** both take effect (X-04)
- **AND** neither invents the other’s identifiers

### Requirement: Happy-path megapack compose

A consumer with nested categories, met obligations, present skills, satisfied minVersion, passing config asserts, idle exec (off, empty or disabled), and valid CI generate asserts SHALL load successfully end-to-end.

#### Scenario: Happy path e2e

- **GIVEN** all core layers are configured correctly
- **WHEN** load and CI generate run
- **THEN** evaluation and generation pass without MSG-* failures (X-05)
