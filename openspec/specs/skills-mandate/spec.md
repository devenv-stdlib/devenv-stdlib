# Skills mandate

## Purpose

Fail-closed mandate that named skills and/or skill pack directories installed by the skills CLI are present under the skills root (#213 / #297; not a categories feature).

## Requirements

### Requirement: Require named skills

`stdlib.skills.require` SHALL default to empty. When listed, evaluation SHALL fail if any named skill directory is missing under the skills root.

#### Scenario: Missing required skill fails

- **GIVEN** `stdlib.skills.require` lists `writing-plans`
- **WHEN** `.agents/skills/writing-plans/` is absent
- **THEN** evaluation fails closed with a skills-mandate message

#### Scenario: Empty require is idle

- **WHEN** `stdlib.skills.require` is empty or omitted
- **THEN** skills presence is not mandated

### Requirement: Require skill packs

`stdlib.skills.requirePacks` SHALL treat a pack as a directory under the skills root (path escape allowed) and assert presence only — not `skills-lock.json` agreement.

#### Scenario: Missing pack fails

- **GIVEN** `requirePacks` lists a pack directory name
- **WHEN** that directory is absent under the skills root
- **THEN** evaluation fails closed

#### Scenario: Pack is not skills-lock

- **WHEN** a pack directory exists but skills-lock entries disagree
- **THEN** the pack presence assert still passes
- **AND** skills-lock integrity remains a separate inventory #9 concern

### Requirement: Orthogonal to categories and obligations

Skills mandate SHALL NOT invent obligation ids from category overlays and SHALL remain a distinct public-surface assert from categories.

#### Scenario: Categories overlay does not create skill requirements

- **WHEN** a category overlay is applied
- **THEN** it does not populate `stdlib.skills.require` or `requirePacks`
