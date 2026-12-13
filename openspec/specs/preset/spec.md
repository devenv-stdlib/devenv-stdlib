# Preset

## Purpose

The preset declaration contract for devenv-stdlib 2.0: identity from the file location, the closed
field set, trigger/requirement semantics, tool/include refs, project and module payloads, task
export, category binding, the preset registry and cardinality, and the tiers of the preset surface
(PRD #218, part of #203). PRE-01 to PRE-19 are local to this draft: there is no megapack e2e plan for
#218 yet.

## Requirements

### Requirement: Preset identity

A preset's id SHALL be its file location attrpath under the loaded presets directory:
`default.nix` SHALL name its directory, names starting with `_` and `tests/` directories SHALL be
skipped, and a declared `path` SHALL equal the location or load SHALL fail naming both. One segment
SHALL be one level: every segment SHALL be a non-empty string without `.`, for the location and for a
declared path (PRE-01, PRE-02).

#### Scenario: Location is the identity

- **WHEN** `presets/acme/type/pyright.nix` declares no `path`
- **THEN** it loads as `acme.type.pyright` (PRE-01)

#### Scenario: Declared path mismatch

- **GIVEN** a file at `shapes/a.nix`
- **WHEN** it declares `path = [ "elsewhere" "a" ]`
- **THEN** load fails and the message names both paths (PRE-01)

#### Scenario: Ambiguous segment

- **WHEN** a file is named `ruff.extra.nix`, or a path segment is `""`
- **THEN** load fails: a segment is one level and cannot be empty or hold a dot (PRE-02)

### Requirement: Declaration shape and fields

A preset file SHALL return an attrset, or a function that returns one; a function SHALL always
receive `lib` and `tools`, and `presets`/`stdlib` when it names them. The field set SHALL be exactly
`path`, `description`, `when`, `requires`, `tools`, `includes`, `provides`, `project`, `module`,
`exportTasks`, `workflows`, `defaultEnable`, `categoryPolicy`, `extraOptions`, `gitignore`; any other
field SHALL fail naming the file and, for a near miss, the field meant (PRE-03, PRE-04).

#### Scenario: Function declaration

- **WHEN** a preset is `{ tools, ... }: { tools = [ tools.python.lint.ruff ]; }`
- **THEN** it receives the tool refs and loads (PRE-03)

#### Scenario: Unknown field

- **WHEN** a preset declares `tool = [ ]`
- **THEN** load fails and the message suggests `tools` (PRE-04)

### Requirement: Tool selection

`tools` SHALL take tool refs (attrpath refs or `mkTool` specs), never string literals, and SHALL be
normalized to `{ path; name; }`. A selected tool whose root is not loaded SHALL NOT be wired, and
SHALL NOT fail the preset (PRE-05).

#### Scenario: String literal rejected

- **WHEN** `tools = [ "pyright" ]`
- **THEN** evaluation fails and the message shows the ref form (PRE-05)

#### Scenario: Unknown tool root

- **WHEN** a preset selects a tool ref whose root is not loaded (a ref built with `mkRef`, for
  example `[ "harness" "opencode" ]` while no harness tool file exists)
- **THEN** the preset may still apply and no `tools.opencode` option is enabled (PRE-05)

### Requirement: Includes

`includes` SHALL take preset refs only. An include of a preset that is not loaded, or a cycle of
includes, SHALL fail at load naming the presets. An applied preset SHALL turn its includes on at
priority 900, so a plain project definition can still turn an included preset off (PRE-06).

#### Scenario: Include turns the preset on

- **GIVEN** a bundle that includes an opt-in preset
- **WHEN** the bundle applies
- **THEN** the included preset is enabled (PRE-06)

#### Scenario: Include cycle

- **WHEN** `a` includes `b` and `b` includes `a`
- **THEN** load fails naming the cycle (PRE-06)

### Requirement: Trigger

`when` SHALL be a bool or `cfg → bool`; omitting it SHALL inherit the category availability when the
path is bound to a policy, else `true`. A disabled preset SHALL NOT evaluate `when`, `tools` or
`requires` (PRE-07).

#### Scenario: Disabled preset evaluates nothing

- **WHEN** `presets.<path>.enable = false` and `when`/`tools`/`requires` would throw
- **THEN** evaluation succeeds and the result is inert (PRE-07)

### Requirement: Requirements and strictness

`requires` entries SHALL be `{ assertion = bool or cfg → bool; message = string; }`, checked only
when triggered; a malformed entry SHALL be an error naming the preset even when not strict. An unmet
requirement SHALL throw when strict, and otherwise warn and leave the preset inert. `presets.strict`
(default `true`) is the global default of a per-preset `strict`, and a global `false` SHALL veto
throwing (PRE-08, PRE-09).

#### Scenario: Malformed requirement

- **WHEN** `requires = [ true ]` or `[ { message = "…"; } ]`
- **THEN** evaluation fails with a message naming the preset and the expected entry shape (PRE-08)

#### Scenario: Non-strict failure

- **GIVEN** an unmet requirement
- **WHEN** `presets.<path>.strict = false`
- **THEN** the preset is inert, a warning names the preset, and `result.applied = false` (PRE-09)

### Requirement: Project payload and module

`project` SHALL apply only when the preset applies, and SHALL be an attrset or a function of the
module arguments (`config`, `lib`, `pkgs`, `options`, `stdlib`). `module` SHALL be imported whether
or not the preset applies (PRE-10, PRE-11).

#### Scenario: Project gated on applied

- **GIVEN** a preset with an unmet requirement and `strict = false`
- **WHEN** its `project` sets a marker
- **THEN** the marker is absent (PRE-10)

#### Scenario: Module always imported

- **GIVEN** a preset whose `module` sets `enable = lib.mkDefault false`
- **WHEN** the preset is not applied
- **THEN** the module definition is still in the evaluation (PRE-11)

### Requirement: Task export and workflows

`exportTasks` and `workflows` SHALL be lowered only when the preset applies and the host declares
`options.tasks`; their item contract is the tasks contract (#217) (PRE-12).

#### Scenario: Exported task

- **GIVEN** `exportTasks = [ tools.profilers.cpu.mock-cpu ]` and an applied preset
- **WHEN** the host has `options.tasks`
- **THEN** the tool's leaves exist as `mock-cpu:<leaf>` (PRE-12)

### Requirement: Obligations

`provides` SHALL list obligation ids; an unknown id SHALL fail when the preset loads (PRE-13).

#### Scenario: Unknown obligation id

- **WHEN** `provides = [ "ci.pipelines" ]`
- **THEN** load fails naming the id (PRE-13)

### Requirement: Generated options

Every loaded preset SHALL declare `presets.<path>.enable` (default `defaultEnable`, else `false`),
`presets.<path>.strict` (default `presets.strict`) and an internal `presets.<path>.result`; a
declaration's `extraOptions` SHALL be declared beside them, and `description` SHALL reach the enable
option (PRE-14).

#### Scenario: extraOptions

- **WHEN** a preset declares `extraOptions.provider`
- **THEN** `presets.<path>.provider` is an option with its default (PRE-14)

#### Scenario: result is internal

- **WHEN** the option surface is inspected
- **THEN** `presets.<path>.result` is marked internal (PRE-14)

### Requirement: Category binding

`categoryPolicy` SHALL be `false` (unbound), an existing policy id, or omitted (derive from the path
head: `python.*` → `python`, `services.<id>.*` → `services.<id>`). An unknown string id SHALL fail.
The category's `when` (when the preset declares none) and its `requires` (always) SHALL be appended
(PRE-15).

#### Scenario: Unknown policy id

- **WHEN** `categoryPolicy = "pythn"`
- **THEN** evaluation fails naming the id (PRE-15)

#### Scenario: Explicit when still requires the category

- **GIVEN** a `python.*` preset with `when = _: true`
- **WHEN** Python is not available
- **THEN** the preset fails its category requirement (strict) or warns (PRE-15)

### Requirement: Registry and cardinality

The preset registry SHALL be the category tree's tool names plus every loaded tool spec, including
the caller's own tools. A preset selecting more than one tool on an effectively exactly one or
zero or one node SHALL fail its requirements (strict) or warn, go inert and enable none of them
(non-strict). A node's `multiCardinality` (one of the four cardinality names) SHALL relax its
exclusive upper bound for preset selections and for the merged-set cardinality assertion
(PRE-16, PRE-17).

#### Scenario: Two tools on an exactly one node

- **GIVEN** a preset selecting two tools of the `terminal` category
- **WHEN** the preset is enabled
- **THEN** evaluation fails naming the category and the tools (PRE-16)

#### Scenario: Non-strict cardinality failure

- **WHEN** `presets.<path>.strict = false`
- **THEN** the preset is inert, none of its tools is enabled and a warning names the category (PRE-16)

#### Scenario: Multi-harness

- **GIVEN** the harness node is exactly one with `multiCardinality = any-of`
- **WHEN** a preset selects two harness tools
- **THEN** the preset applies, and the merged-set cardinality assertion allows both (PRE-17)

### Requirement: Unique ids

Preset ids SHALL be unique across the loaded roots; a duplicate SHALL fail load (PRE-18).

#### Scenario: Consumer preset shadows a framework id

- **WHEN** a consumer preset loads at an attrpath the catalog already has
- **THEN** load fails instead of overriding (PRE-18)

### Requirement: Preset surface tiers

`stdlib.devenv.load` SHALL be stable. The `presets.*` option surface and `stdlib.categories.*`,
`stdlib.categories.policy.*`, `stdlib.tasks.*` and `stdlib.mkTool.*` SHALL be experimental.
`stdlib/preset.nix` helpers SHALL NOT be attributes of the published attrset (PRE-19).

#### Scenario: Helpers stay private

- **WHEN** a consumer inspects `inputs.devenv-stdlib.lib`
- **THEN** `realize`, `mkRef` and the other preset helpers are absent (PRE-19)
