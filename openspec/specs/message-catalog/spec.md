# Message catalog

## Purpose

Locked stable **MSG-*** strings and fire conditions for goldens and dogfood across config, exec, skills, CI, inventory/loader, and soft obligations (#203). Changing a locked string is a breaking docs+golden change under `RELEASE_HOLD`.

## Requirements

### Requirement: Stable MSG templates

Assert and policy failures/warns SHALL emit locked catalog ids with stable non-placeholder text except documented `{brace}` substitutions. Channel error fails load/CI; channel warn continues eval unless noted.

#### Scenario: Golden matches locked template

- **WHEN** a unit/BATS golden asserts an error or warn message
- **THEN** it matches the locked template for that MSG id (substring or full equality)

### Requirement: Config MSG family

Config asserts SHALL use MSG-CFG-MISSING, MSG-CFG-FORMAT, MSG-CFG-PARSE, MSG-CFG-LENS, MSG-CFG-AUGEAS-ROOT, MSG-CFG-EXPECT, and MSG-CFG-PRED with the locked `stdlib.assert.config:` prefixes from the megapack catalog.

#### Scenario: Missing config file

- **WHEN** a listed config assert path is absent or unreadable
- **THEN** evaluation fails with MSG-CFG-MISSING

#### Scenario: Augeas without project root

- **WHEN** Augeas would run without project root or with root `/`
- **THEN** evaluation fails with MSG-CFG-AUGEAS-ROOT

### Requirement: Exec MSG family

Exec asserts SHALL use MSG-EXEC-DISABLED (warn, once per eval), MSG-EXEC-FAIL, and MSG-EXEC-ARGV with locked templates. MSG-EXEC-DISABLED `{docsUrl}` SHALL be exactly `https://devenv-stdlib.github.io/devenv-stdlib/#exec-asserts-and-tempered-codebases`.

#### Scenario: Configured-but-off lists sorted names once

- **GIVEN** multiple commands and effective enable off
- **WHEN** load evaluates
- **THEN** MSG-EXEC-DISABLED warns once with comma-separated sorted `{names}` and the locked docs URL

#### Scenario: Empty argv rejected

- **WHEN** an exec entry lacks a non-empty argv list
- **THEN** evaluation fails with MSG-EXEC-ARGV

### Requirement: Skills MSG family

Skills mandate SHALL use MSG-SKILL-MISSING and MSG-SKILL-PACK-MISSING with locked `stdlib.skills:` templates.

#### Scenario: Missing required skill

- **WHEN** `require` lists a skill absent under the skills root
- **THEN** evaluation fails with MSG-SKILL-MISSING naming `{skill}` and `{root}`

### Requirement: CI MSG family

CI asserts SHALL use MSG-CI-MATRIX-EMPTY, MSG-CI-OS, MSG-CI-SIZE, MSG-CI-STEP-EMPTY, and MSG-CI-STEP-INERT with locked `stdlib.ci` / `stdlib.assert.ci` templates.

#### Scenario: Empty matrix expansion

- **WHEN** enabled languages/fixtures expand to no runners
- **THEN** generation/assert fails with MSG-CI-MATRIX-EMPTY

### Requirement: Inventory and loader MSG family

Inventory/loader asserts SHALL keep locked in-tree texts where noted (MSG-DEP) and use catalog templates for MSG-MINVER, MSG-PKGS, MSG-LOAD-DUP, MSG-LOAD-INCLUDES, MSG-LOAD-OVERLAY, MSG-LOAD-OBLIG, MSG-IMPORT-GUARD, MSG-SKILLS-LOCK, MSG-REQ, MSG-SUPPORTED, and MSG-CATALOG-DUP.

#### Scenario: dependsOn keeps in-tree text

- **WHEN** `dependsOn` is unmet
- **THEN** the error uses `tools.{a}.enable requires tools.{b}.enable` (MSG-DEP) without renaming

#### Scenario: Overlay collision message

- **WHEN** a categories overlay redefines a pin path or policy id
- **THEN** load fails with MSG-LOAD-OVERLAY

### Requirement: Soft obligation wrap once

MSG-OBLIG-OPEN SHALL wrap `openMessage` / open ids once on soft paths (Q5) — no second wording.

#### Scenario: Soft open single wrap

- **WHEN** soft knobs warn on open obligations
- **THEN** exactly one soft wrap appears around the open-ids body
