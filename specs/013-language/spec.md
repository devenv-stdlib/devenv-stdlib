# Feature Specification: Language contract (#221, part of #203)

**Feature Branch**: `013-language`

**Created**: 2026-12-11

**Status**: Drafted (no finalized PRD; derived from the current code, tests and docs)

**Input**: #221 language megapack slice; e2e rows LAN-01 to LAN-14; PRD `docs/prd-221-language.md`;
living spec `openspec/specs/language/spec.md`.

**Numbering**: 013 is the next free feature number (main has 001–009; 010–012 are in flight in
sibling lanes).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - One place per knob (Priority: P1)

As a consumer, I enable a language with `languages.<id>.enable`, select framework behavior with
`presets.*`, bound versions with `supported.*`, override availability with
`stdlib.categories.policies.*`, and enable one tool with `tools.*`, without guessing where a setting
lives.

**Why this priority**: The language contract is the rule for every other language slice.

**Independent Test**: Enable each supported language in the loader; with no other setting,
`lang.<id>` is available, presets are inert, and no `supported.<id>` bound is required.

**Acceptance Scenarios**:

1. **Given** a supported language, **When** only `languages.<id>.enable = true`, **Then** its category is available and its presets stay unapplied.
2. **Given** a language outside the version-policy set, **When** it is enabled, **Then** no `supported.<id>` option is required.
3. **Given** `stdlib.categories.policies.<id>.available = true`, **When** the language is disabled, **Then** its presets may still apply.

### User Story 2 - Version policy only where it exists (Priority: P1)

As a consumer, I set `supported.<lang>.min`/`max`/`unsupported`/`versions` for the languages CI tests, and I know exactly which languages those are.

**Why this priority**: The supported matrix is the most visible language behavior.

**Independent Test**: The set of languages with a `supported.<id>` option equals the set that ships `presets/<lang>/supported.nix` (`go`, `javascript`, `python`, `rust`), and the catalog resolves each of their newest cycles.

**Acceptance Scenarios**:

1. **Given** the loader, **When** the option surface is listed, **Then** `supported.<id>` exists for exactly go, javascript, python and rust.
2. **Given** `stdlib.versions { catalog = stdlib.toolchainCatalog; }`, **When** a policy's min is a product's newest cycle, **Then** it resolves to that cycle's latest patch.
3. **Given** an enabled matrix language with no `supported.<lang>.min`, **When** the language-matrix preset evaluates, **Then** evaluation fails naming the missing bound.

### User Story 3 - The pin declares what its presets read (Priority: P1)

As a consumer importing only `lib.devenv.load`, I can set `pythonTypeChecker`, `typescript.bundler` and `python.extensionToolchain`.

**Why this priority**: A preset that reads an option the pin does not declare is unusable for consumers.

**Independent Test**: A loader-only eval sets each option and observes the selecting leaf apply (or the extension packages appear).

**Acceptance Scenarios**:

1. **Given** TypeScript available and the bundler leaf enabled, **When** `typescript.bundler = "vite"`, **Then** the leaf applies; **When** it is null, **Then** evaluation fails with the bundler message.
2. **Given** `pythonTypeChecker = "ty"`, **When** both type presets are enabled, **Then** ty applies and pyright does not.
3. **Given** `python.extensionToolchain = true`, **When** the shell evaluates, **Then** `cc`, `make`, `pkg-config`, `rustc` and `cargo` are added.

### User Story 4 - Reports describe the plan (Priority: P2)

As a maintainer, I read a language matrix report whose runners match the plan I asked for, including aarch64.

**Why this priority**: The report drives the status summary and must not contradict the plan.

**Independent Test**: Build reports for the default and aarch64 plans and compare runners with the plan's GHA labels.

**Acceptance Scenarios**:

1. **Given** default settings, **When** the report is built, **Then** runners are the two x86_64 LTS labels.
2. **Given** `arches = [ "aarch64" ]`, **When** the report is built, **Then** runners are the two aarch64 LTS labels.

### Edge Cases

- A supported id added to the snapshot without scaffold dirs: LAN-02 fails instead of silently loading nothing.
- A catalog product without a policy surface (or the reverse): LAN-06 fails.
- An all-EOL product: the catalog contract reads the newest row as fallback; resolution tests use the newest cycle.
- Duplicate values in the selectable lists (`runtimes`, `implementations`, `channels`, `compilers`) collapse in first-seen order through `uniqueListOf`.
- A `runnerProfiles` override that selects no profile for enabled languages: `languageMatrixPlan` throws instead of rendering a green no-language workflow.
- `[⏳ ACK]` The 58/43 snapshot is a manual copy of devenv v2.4.0 ids until the input is reachable offline.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: `stdlib/devenv-supported.nix` MUST be the single snapshot: sorted, unique, non-empty strings.
- **FR-002**: Every supported id MUST have a category policy and scaffold directories; counts change only with a devenv bump.
- **FR-003**: Availability MUST be enable-or-override, default off, inherited by descendants; `stdlib.categories.policies.<id>.mode` (`auto` / `on` / `off`) overrides the result.
- **FR-004**: Every language MUST resolve `lang.<id>` and `lang.<id>.linters` bound to policy `<id>`.
- **FR-005**: Version policy MUST exist for exactly the languages shipping `presets/<lang>/supported.nix`; `supported.<id>` options are declared for exactly those. No other language declares its own, and TypeScript/JavaScript share `supported.javascript.*`.
- **FR-006**: Catalog products MUST equal the version-policy products, and `stdlib.toolchainCatalog` MUST be `catalog.json`.
- **FR-007**: Catalog rows MUST carry cycle/latest/eol with unique cycles, a newest non-EOL top-level latest, and `toolchain-latest.yml` MUST list the same products.
- **FR-008**: Every catalog product MUST resolve its newest cycle through the catalog-backed version policy.
- **FR-009**: `stdlib.devenv.load` MUST ship `modules/languages`; the pin MUST declare `pythonTypeChecker` (`pyright` default), `typescript.bundler` (null default) and `python.extensionToolchain` (false default).
- **FR-010**: `pythonTypeChecker` MUST select exactly one type preset; the bundler leaf MUST fail closed when the bundler is null.
- **FR-011**: `python.extensionToolchain` MUST add `cc`, `make`, `pkg-config`, `rustc`, `cargo` only when enabled.
- **FR-012**: Enabling a language MUST NOT enable its presets or tools.
- **FR-013**: `languageMatrixReport.runners` MUST be the plan's GHA runner labels, sorted.

### Key Entities

- Language snapshot entry: one devenv `languages.<id>` id (58) or `services.<id>` id (43).
- Category policy: `{ id, presetRoot, toolCategoryPrefix, available, message }`.
- Version policy: `{ min, max, unsupported, versions }` plus per-language extras (`implementations`, `channels`, `compilers`, `edition`, JS `runtimes`).
- Toolchain catalog product: `{ latest, releases = [ { cycle, latest, eol } ] }`.
- Matrix plan: dimensions (runner, fixture, process) × language seed rows → cells; the report summarizes them.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- LAN-01 to LAN-14 have a named nix-unit test each, and the main suite is green.
- A consumer importing only the loader can set every option the framework language presets read.
- Default generated `test.yml` output is unchanged.
- No `stdlib.*` attrpath is removed; the major does not move (`apiVersion` stays 1).
