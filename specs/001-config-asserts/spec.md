# Feature Specification: Config asserts (#305)

**Feature Branch**: `001-config-asserts`

**Created**: 2026-12-11

**Status**: Specced (from ACCEPTED megapack)

**Input**: Library `prd-203-core-concepts-megapack.md` § config asserts (#305); Q10–Q12, Q15.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Fail load on bad TOML policy file (Priority: P1)

As a pin consumer, I list a TOML path under `stdlib.assert.config` with `expect` so devenv load fails if the file drifts from required keys/values.

**Why this priority**: Core tempered devops check without shelling out.

**Independent Test**: Enable one TOML assert against a fixture; mutate value; `devenv` eval fails with file+path+expected/actual.

**Acceptance Scenarios**:

1. **Given** empty `stdlib.assert.config`, **When** load runs, **Then** no config asserts run.
2. **Given** a TOML assert `expect."server.port" = 8080`, **When** the file has `8081`, **Then** load fails with a clear message.

### User Story 2 - YAML and HCL via locked converters (Priority: P1)

As a consumer, I assert YAML via yq-go IFD and HCL via hcl2json without inventing Nix builtins.

**Why this priority**: Locked Q10/Q12; blocks incorrect pure-Nix YAML defaults.

**Independent Test**: Fixtures for yaml/hcl expect mismatch fail through converter path.

**Acceptance Scenarios**:

1. **Given** `format = "yaml"`, **When** parsed, **Then** path uses yq-go → JSON → fromJSON.
2. **Given** `format = "hcl"`, **When** parsed, **Then** path uses hcl2json → JSON.

### User Story 3 - Augeas with project root only (Priority: P2)

As a consumer, I assert nginx-like files with stock Augeas lenses rooted at `$DEVENV_ROOT`, never host `/`.

**Why this priority**: Security/tempered lock from Omer.

**Independent Test**: Goldens prove `-r` / `AUGEAS_ROOT` = project root; no devenv Augeas module exists.

**Acceptance Scenarios**:

1. **Given** `format = "augeas"` with stock `lens`, **When** assert runs, **Then** root is project root.
2. **Given** an attempt to use default `/`, **When** reviewed against goldens, **Then** it is rejected.

### Edge Cases

- Missing file path under project root
- Auto format detection vs explicit format
- Predicate vs expect xor
- Custom `.lns` files (deferred)

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: System MUST provide `stdlib.assert.config` list option (default empty).
- **FR-002**: System MUST fail load when parse or expect/pred fails.
- **FR-003**: System MUST parse JSON/TOML natively; YAML via yq-go IFD; HCL via hcl2json.
- **FR-004**: System MUST use nixpkgs augeas package/bindings only (no NixOS/devenv Augeas module).
- **FR-005**: System MUST force Augeas root to project root; forbid `/`.
- **FR-006**: System MUST require stock lens names only in v1.
- **FR-007**: Public helpers MUST include `lib.assert.parse.*` and `lib.assert.configFile` sketches from the megapack.

### Key Entities

- Config assert entry: `{ path, format, expect | pred, message, lens? }`
- Parse helpers under `lib.assert.parse`

## Success Criteria *(mandatory)*

### Measurable Outcomes

- Unit goldens cover JSON/TOML/YAML/HCL/Augeas root enforcement.
- Docs page `docs/content/asserts.md` documents config asserts alongside exec.
- No `services.augeas` module introduced.
