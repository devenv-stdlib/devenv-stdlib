# Skills mandate

## Purpose

Fail-closed mandate that named skills and/or skill pack directories installed by the skills CLI are present under the skills root (#213 / #297; not a categories feature). E2E variations SKL-01–SKL-10.

## Requirements

### Requirement: Require named skills

`stdlib.skills.require` SHALL default to empty. When listed, evaluation SHALL fail with MSG-SKILL-MISSING if any named skill directory is missing under the skills root.

#### Scenario: Empty require is idle

- **WHEN** `stdlib.skills.require` is empty or omitted
- **THEN** skills presence is not mandated (SKL-01)

#### Scenario: Required skill present

- **GIVEN** `require` lists `writing-plans` and `.agents/skills/obra/writing-plans/` exists
- **WHEN** load evaluates
- **THEN** evaluation passes (SKL-02)

#### Scenario: Missing required skill fails

- **GIVEN** `stdlib.skills.require` lists `writing-plans`
- **WHEN** `.agents/skills/obra/writing-plans/` is absent
- **THEN** evaluation fails with MSG-SKILL-MISSING (SKL-03)

#### Scenario: Multiple requires names the missing one

- **GIVEN** several required skills with one missing
- **WHEN** load evaluates
- **THEN** failure names the missing skill (SKL-09)

### Requirement: Require skill packs

`stdlib.skills.requirePacks` SHALL treat a pack as a directory under the skills root (path escape allowed) and assert presence only — not `skills.lock.json` agreement. Missing packs fail with MSG-SKILL-PACK-MISSING.

#### Scenario: Pack by name present

- **WHEN** `requirePacks` lists a pack directory that exists under the skills root
- **THEN** evaluation passes (SKL-04)

#### Scenario: Pack missing fails

- **GIVEN** `requirePacks` lists a pack directory name
- **WHEN** that directory is absent
- **THEN** evaluation fails with MSG-SKILL-PACK-MISSING (SKL-05)

#### Scenario: Pack path escape

- **WHEN** `requirePacks` lists an absolute or relative escape path that exists
- **THEN** evaluation passes (SKL-06)

#### Scenario: Pack path escape missing

- **WHEN** the escaped pack path is absent
- **THEN** evaluation fails with MSG-SKILL-PACK-MISSING (SKL-07)

#### Scenario: Pack is not skills-lock

- **WHEN** a pack directory exists but skills-lock entries disagree
- **THEN** the pack presence assert still passes (SKL-08)
- **AND** skills-lock integrity remains inventory #9 (MSG-SKILLS-LOCK)

### Requirement: Orthogonal to categories and obligations

Skills mandate SHALL NOT invent obligation ids from category overlays and SHALL remain a distinct public-surface assert from categories.

#### Scenario: Categories overlay does not create skill requirements

- **WHEN** a category overlay is applied
- **THEN** it does not populate `stdlib.skills.require` or `requirePacks`

#### Scenario: Skills failure without category noise

- **GIVEN** skills missing and categories OK
- **WHEN** load evaluates
- **THEN** only MSG-SKILL-* fires for the skills failure (SKL-10)
