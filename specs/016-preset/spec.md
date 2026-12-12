# Feature Specification: Preset declaration contract (#218, part of #203)

**Feature Branch**: `016-preset`

**Created**: 2026-12-12

**Status**: Drafted (no finalized PRD; derived from the current code, tests and docs)

**Input**: #218 preset megapack slice; PRE-01 to PRE-19; PRD `docs/prd-218-preset.md`; living spec
`openspec/specs/preset/spec.md`.

**Numbering**: 016 is the next free feature number (main carries 010-tasks, 011-report,
013-language, 014-test-harness and 015-ci; 012 is the generated-files slice in a sibling lane).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - The file location is the preset (Priority: P1)

As a preset author, I put a file under `presets/<category>/…` and get exactly that attrpath, with no
name registry to update; a declared `path` is checked against it, and an ambiguous segment fails.

**Why this priority**: identity drives the option paths, includes, tools and the report.

**Independent Test**: Load a fixture tree with a hub `default.nix`, a nested leaf, a mismatching
declared path, and a dotted file stem; compare ids and failures.

**Acceptance Scenarios**:

1. **Given** `presets/acme/type/pyright.nix` with no `path`, **When** it loads, **Then** its id is `acme.type.pyright`.
2. **Given** a declared path different from the location, **When** it loads, **Then** load fails naming both.
3. **Given** a file named `ruff.extra.nix`, **When** it loads, **Then** load fails: one segment is one level.

### User Story 2 - A declaration says what it does (Priority: P1)

As a preset author, I declare `when`, `requires`, `tools`, `includes`, `project`, `module`,
`exportTasks`, `workflows`, `provides`, `defaultEnable`, `categoryPolicy`, `extraOptions` and
`gitignore` with a known shape, and a mistake is an error that names my preset.

**Why this priority**: the field contract is the whole public surface of a preset file.

**Independent Test**: For each field, load a valid declaration and a malformed one; assert the
valid case resolves and the malformed case fails with a message naming the preset.

**Acceptance Scenarios**:

1. **Given** `requires = [ true ]`, **When** the preset is enabled, **Then** evaluation fails naming the preset and the entry shape.
2. **Given** `categoryPolicy = "pythn"`, **When** the preset is enabled, **Then** evaluation fails naming the id.
3. **Given** `project` with a marker and an unmet requirement under `strict = false`, **Then** the marker is absent.
4. **Given** a `module` that sets a default, **When** the preset is not applied, **Then** the module is still imported.
5. **Given** `tools = [ "pyright" ]`, **Then** evaluation fails with the ref form.

### User Story 3 - Strict or warn, never silent (Priority: P1)

As a consumer, an unmet requirement fails evaluation by default, or warns and leaves the preset inert
when I set `strict = false`; a disabled preset evaluates nothing.

**Why this priority**: fail-closed is the framework default.

**Independent Test**: Toggle enable/strict on a mock preset whose `when`/`tools`/`requires` throw;
observe throw, warning or quiet.

**Acceptance Scenarios**:

1. **Given** a disabled preset whose fields throw, **When** it evaluates, **Then** nothing is forced.
2. **Given** an unmet requirement and `strict = false`, **Then** the preset is inert with a warning and no tools enabled.
3. **Given** `presets.strict = false` and a per-preset `strict = true`, **Then** the preset warns and stays inert: the global knob is a veto.

### User Story 4 - One choice per single-choice category (Priority: P2)

As a consumer, a preset cannot silently select two tools of an exactly one category, including my
own tools, while a node that declares a multi cardinality still allows a multi-tool preset.

**Why this priority**: the cardinality contract is the reason the registry exists.

**Independent Test**: A mock preset selects two terminal tools (exactly one) with and without the
caller's tools registered; a harness preset selects two harness tools (multi any-of).

**Acceptance Scenarios**:

1. **Given** two terminal tools selected, **When** strict, **Then** evaluation fails naming the category.
2. **Given** the same preset non-strict, **Then** it is inert and enables neither tool.
3. **Given** two harness tools, **Then** the preset applies.
4. **Given** tools the module does not know and no registered entries, **Then** no cardinality failure.

## Edge Cases

- A presets directory holding preset files directly (no category) fails with the call to write.
- A category directory passed where the presets directory belongs fails with a hint.
- A consumer preset at a framework attrpath fails as a duplicate, not an override.
- An include of an unloaded preset or an include cycle fails naming the presets.
- A selected tool root that is not loaded is skipped, not an error.
- `categoryPolicy = false` unbinds even when the path would derive a policy.
- `project = { }` applies nothing; a function payload receives the module arguments.
- `path` is optional only because the location already names the preset.

## Requirements *(mandatory)*

- **FR-001**: Identity MUST be the file location attrpath; `default.nix` names its directory; `_` names and `tests/` are skipped; a declared `path` MUST equal the location.
- **FR-002**: Segments MUST be non-empty strings without `.`, for the location and a declared path.
- **FR-003**: A declaration MUST be an attrset or a function receiving `lib`/`tools` (and `presets`/`stdlib` when named).
- **FR-004**: The field set MUST be closed to `presetFields`; unknown fields MUST fail with a near-miss hint.
- **FR-005**: `tools` MUST take refs only; a tool root that is not loaded MUST be skipped.
- **FR-006**: `includes` MUST take preset refs only; unknown includes and cycles MUST fail; includes MUST enable at priority 900.
- **FR-007**: `when` MUST be a bool or `cfg → bool`, MUST inherit category availability when omitted, and a disabled preset MUST evaluate nothing.
- **FR-008**: `requires` entries MUST be `{ assertion = bool or cfg → bool; message = string; }`; a malformed entry MUST fail naming the preset.
- **FR-009**: Strict failure MUST throw; non-strict MUST warn and leave the preset inert; `presets.strict` is the default of per-preset `strict`, and a global `false` vetoes throwing.
- **FR-010**: `project` MUST apply only when the preset applies and MUST accept an attrset or a module-args function.
- **FR-011**: `module` MUST be imported whether or not the preset applies.
- **FR-012**: `exportTasks`/`workflows` MUST lower only when applied on a host with `options.tasks` (#217 contract).
- **FR-013**: `provides` MUST be validated obligation ids at load.
- **FR-014**: Every preset MUST declare `enable` (default `defaultEnable` or false), `strict` and an internal `result`; `extraOptions` MUST be declared beside them.
- **FR-015**: `categoryPolicy` MUST be `false`, an existing policy id (unknown id fails) or omitted (path head); the category availability MUST be the `when` when the preset declares none, and its `requires` MUST always be appended.
- **FR-016**: The registry MUST be the category tree plus every loaded tool; one preset selecting more than one tool on an effectively exclusive node MUST fail (strict) or warn and enable none (non-strict).
- **FR-017**: `multiCardinality` MUST be one of the four cardinality names and MUST relax the exclusive upper bound for preset selections and for the merged-set cardinality assertion.
- **FR-018**: Preset ids MUST be unique across loaded roots.
- **FR-019**: Tiers MUST hold: `devenv.load` stable; preset options and category/task/tool helpers experimental; `stdlib/preset.nix` helpers private.

## Success Criteria *(mandatory)*

- `tests/unit/stdlib/presets-contract.nix` passes with the fixed tree and fails on the unfixed tree for each invariant it pins.
- The main suite has no new failure (the lane's pre-existing `testSurfaceOptionPaths` aside).
- `docs/content/stdlib.md` states the declaration contract, the cardinality rule and the tiers.
