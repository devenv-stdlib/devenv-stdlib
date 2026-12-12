# Language

## Purpose

The language contract for devenv-stdlib 2.0: the pin snapshot of devenv `languages.*` /
`services.*` ids, category availability, the per-language version policy and toolchain catalog,
the preset/tool scaffolds, and the language options the published loader ships (PRD #221, part of
#203). E2E rows LAN-01 to LAN-14.

## Requirements

### Requirement: Supported snapshot and scaffolds

The system SHALL ship `stdlib/devenv-supported.nix` as the base snapshot of devenv language and
service ids: two sorted, unique lists of non-empty strings. `stdlib.devenv.load` MAY union live
ids from its `devenvModules` argument; unit tests read the snapshot. Every id in the snapshot SHALL
have a category node, a category policy, and its scaffold directories (`presets/<id>/`,
`tools/lang/<id>/` for a language; `presets/services/<id>/` for a service). Snapshot counts SHALL
change only with a devenv input bump. (LAN-01, LAN-02)

#### Scenario: Snapshot lists are well formed

- **WHEN** the language contract tests read `stdlib.devenvSupported`
- **THEN** each list equals its sorted unique form and holds only non-empty strings (LAN-01)

#### Scenario: Every id is wired

- **WHEN** a language or service id is in the snapshot
- **THEN** it has a category policy and its scaffold directories exist (LAN-02)

### Requirement: Language availability

A language SHALL be available when `languages.<id>.enable` is true or
`stdlib.categories.policies.<id>.available = true`; a service when `services.<id>.enable` is true or
`stdlib.categories.policies."services.<id>".available = true`. Availability SHALL be false by
default, descendants SHALL inherit it, and `stdlib.categories.policies.<id>.mode`
(`auto` / `on` / `off`) SHALL override the result. Every language SHALL resolve as `lang.<id>` with a
`lang.<id>.linters` child, annotated with policy `<id>`, and preset/tool paths under it SHALL bind
to that policy, except the shared JavaScript/TypeScript leaves which bind
`javascript-or-typescript`. (LAN-03, LAN-04)

#### Scenario: Enable or override

- **GIVEN** a supported language
- **WHEN** neither its enable flag nor its policy override is set
- **THEN** its presets are inert
- **AND** either setting makes it available (LAN-04)

#### Scenario: Path binds to the language policy

- **WHEN** a preset path or tool category is under a language
- **THEN** it resolves the same policy id as the language node (LAN-03)

### Requirement: Version-policy scope

Per-language version policy SHALL be opt-in and SHALL exist for exactly the languages that ship
`presets/<lang>/supported.nix`: `go`, `javascript`, `python`, `rust`. `supported.<id>` options
SHALL be declared for exactly those languages. No other language SHALL declare a
`supported.<id>` of its own or require one to enable: TypeScript and the JavaScript runtimes share
`supported.javascript.*`. (LAN-05)

#### Scenario: Only matrix languages have a policy

- **WHEN** the loader's option surface is inspected
- **THEN** `supported.<id>` exists for go, javascript, python and rust only (LAN-05)

#### Scenario: Availability-only language enables without a bound

- **GIVEN** a language outside the version-policy set
- **WHEN** `languages.<id>.enable = true`
- **THEN** evaluation does not require `supported.<id>.min` (LAN-05)

### Requirement: Toolchain catalog

`modules/languages/catalog.json` SHALL be the only release-cycle source, exposed as
`stdlib.toolchainCatalog`. Its products SHALL be exactly the version-policy products (`bun`,
`deno`, `go`, `nodejs`, `python`, `rust`). Each product SHALL have a top-level `latest` and a
non-empty `releases` list; each release SHALL have `cycle`, `latest` and a boolean `eol`, cycles
SHALL be unique, and the top-level `latest` SHALL be the newest non-EOL release's latest.
`includes/toolchain-latest.yml` SHALL list exactly the catalog products.
`stdlib.versions { catalog = stdlib.toolchainCatalog; }` SHALL resolve every product's newest
cycle to that cycle's latest patch. (LAN-06, LAN-07, LAN-08)

#### Scenario: Product set matches the policy set

- **WHEN** the catalog keys are compared with the runtimes that have a policy
- **THEN** both are `bun deno go nodejs python rust` (LAN-06)

#### Scenario: Catalog shape

- **WHEN** a product's releases are read
- **THEN** each row carries cycle, latest and eol, cycles do not repeat, and the product latest is
  the newest non-EOL latest (LAN-07)

#### Scenario: Newest cycle resolves

- **GIVEN** the real catalog
- **WHEN** a policy sets `min` to a product's newest cycle
- **THEN** it resolves to exactly that cycle's latest patch (LAN-08)

### Requirement: Language options ship through the loader

`stdlib.devenv.load` SHALL carry `modules/languages` beside the linter, hook and debtmap modules.
The pin SHALL declare `pythonTypeChecker` (enum `pyright` | `ty`, default `pyright`),
`typescript.bundler` (nullable enum of the known bundlers, default null) and
`python.extensionToolchain` (bool, default false). (LAN-09)

#### Scenario: Consumer sets the options

- **GIVEN** a consumer importing only the loader's module
- **WHEN** it sets `typescript.bundler = "vite"` or `pythonTypeChecker = "ty"`
- **THEN** the corresponding leaf applies instead of failing on an undeclared option (LAN-09,
  LAN-10, LAN-11)

#### Scenario: Bundler missing fails closed

- **GIVEN** TypeScript available and the bundler leaf enabled
- **WHEN** `typescript.bundler` is null
- **THEN** evaluation fails with the bundler message (LAN-11)

#### Scenario: Extension toolchain opt-in

- **WHEN** `python.extensionToolchain = true`
- **THEN** `cc`, `make`, `pkg-config`, `rustc` and `cargo` are added to the shell (LAN-12)

### Requirement: Nothing auto-enables

Enabling a language SHALL NOT enable its framework presets or tools; each preset and tool keeps
its own enable flag, default false (decision 12). (LAN-13)

#### Scenario: Python on, presets off

- **WHEN** `languages.python.enable = true`
- **THEN** `presets.python.supported` and `presets.python.lint.ruff` stay unapplied and
  `tools.ruff.enable` stays false (LAN-13)

### Requirement: Language matrix report follows the plan

`stdlib.versions.languageMatrixReport.runners` SHALL be the GHA runner-profile labels of the plan
it reports (`stdlib.ci.matrix.report`), sorted: not a fixed x86_64 list, so `arches` and
`runnerProfiles` are reflected. Whether the list is the profile catalog or only the runners the
expanded cells use is an OPEN question owned by `stdlib.ci.matrix.report`. (LAN-14)

#### Scenario: aarch64 plan

- **WHEN** the report is built with `arches = [ "aarch64" ]`
- **THEN** runners are the aarch64 LTS labels (LAN-14)
