# Message catalog

## Purpose

Locked stable **MSG-*** strings for goldens and dogfood covering obligations soft-open, skills, config/exec asserts, CI asserts, and inventory failures (#203).

## Requirements

### Requirement: Stable MSG ids

Assert and policy failures/warns SHALL emit locked catalog ids (MSG-*) with stable non-placeholder text except documented `{brace}` substitutions.

#### Scenario: Golden matches locked string

- **WHEN** a golden asserts an error/warn message
- **THEN** it matches the locked catalog string for that MSG id

### Requirement: MSG-EXEC-DISABLED docs URL

MSG-EXEC-DISABLED SHALL include the locked docs URL placeholder targeting `docs/content/asserts.md` on the published site (`#exec-asserts-and-tempered-codebases`).

#### Scenario: Disabled exec warn carries docs URL

- **WHEN** configured-but-off exec asserts warn
- **THEN** the message includes `https://devenv-stdlib.github.io/devenv-stdlib/#exec-asserts-and-tempered-codebases`

### Requirement: Soft obligation wrap once

MSG-OBLIG-OPEN SHALL wrap `openMessage` once for soft-open obligation warnings.

#### Scenario: Soft open does not double-wrap

- **WHEN** soft knobs warn on an open obligation
- **THEN** MSG-OBLIG-OPEN appears as a single wrap around openMessage
