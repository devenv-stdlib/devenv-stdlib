# Tasks

## Purpose

Tool-declared devenv task leaves (`<tool>:<leaf>`) and preset task export/workflow composition (`exportTasks`, `workflows`), with helpers under `stdlib.tasks.*`, plus the two defects the code carries: #180 (a preset that enables and exports the same tool defines its tasks twice) and #184 (nested tool refs leak into a parent tool's exported tasks). #217 tasks in #203. TASK-01-TASK-07 are local to this draft: there is no megapack e2e plan for #217 yet.

## Requirements

### Requirement: Tool task leaves

A tool's `tasks` declaration SHALL be lowered as `<tool>:<leaf>` only when the tool is enabled and the host declares `options.tasks`. A function-valued declaration SHALL be resolved with the module arguments before its leaves are listed. A disabled tool's declaration SHALL NOT be evaluated (TASK-01/02).

#### Scenario: Enabled tool lowers its leaves

- **GIVEN** a tool declares `tasks.gc.exec`
- **WHEN** the tool is enabled on a host with `options.tasks`
- **THEN** `tasks."<tool>:gc"` exists (TASK-01)

#### Scenario: Disabled tool is not evaluated

- **GIVEN** a tool whose `tasks` throws
- **WHEN** the tool is disabled
- **THEN** evaluation passes and no task is defined (TASK-02)

#### Scenario: Host without tasks option

- **GIVEN** a host whose module system has no `options.tasks`
- **WHEN** a tool is enabled
- **THEN** nothing is emitted and the declaration is not evaluated

### Requirement: Export items

`exportTasks` SHALL accept a tool-ref, `{ tool = <ref|name>; only? }`, `{ name; only? }` or a string tool name. An unknown tool SHALL be a load error. `only` SHALL select unqualified leaf names (TASK-03).

#### Scenario: Tool ref exports all leaves

- **GIVEN** `exportTasks = [ tools.profilers.cpu.mock-cpu ]`
- **WHEN** the preset applies
- **THEN** every leaf of mock-cpu is defined (TASK-03)

#### Scenario: Unknown tool

- **GIVEN** `exportTasks = [ { name = "nope"; } ]`
- **WHEN** the preset applies
- **THEN** evaluation fails naming the tool

#### Scenario: Category ref

- **GIVEN** `exportTasks = [ tools.profilers.cpu ]` where `cpu` holds tools
- **WHEN** the preset applies
- **THEN** evaluation fails and the message names the leaves to export

### Requirement: Workflow composition

`workflows` entries `{ around; before?; after? }` SHALL produce `<satellite>.before = [ around ]` / `<satellite>.after = [ around ]`. Edges SHALL merge across entries and with exported bodies and SHALL be deduplicated within one preset (TASK-04).

#### Scenario: Two entries, same satellite

- **GIVEN** two workflow entries with the same satellite around different anchors
- **WHEN** the preset applies
- **THEN** the satellite lists both anchors once each (TASK-04)

### Requirement: Workflow graph warnings

The loader SHALL emit a warning, without failing evaluation, when an applied preset's workflow
names an `around` anchor that does not exist in the merged task graph. It SHALL also warn about
cycles in the merged `before` and `after` edges. Dependency state suffixes SHALL resolve to the
referenced task. Disabled presets SHALL NOT be checked.

#### Scenario: Dangling anchor

- **GIVEN** an applied preset has a workflow around an undefined task
- **WHEN** the configuration is evaluated
- **THEN** `warnings` names the preset and the missing anchor

#### Scenario: Cycle

- **GIVEN** the merged task graph contains a `before`/`after` cycle
- **WHEN** the configuration is evaluated
- **THEN** `warnings` describes the cycle

### Requirement: One body source (#180)

When a preset enables a tool and also exports it, or several applied presets export the same tool, each task body SHALL have one source of definitions. The enabled tool's lowered body SHALL take precedence; otherwise exported bodies SHALL be default priority (TASK-05). Workflow `before` and `after` edges SHALL be combined across sources without duplicates.

#### Scenario: Enable plus export

- **GIVEN** a preset that enables mock-cpu and exports it in `exportTasks`
- **WHEN** the preset applies
- **THEN** `mock-cpu:sample` has the tool's `exec` and the workflow edge appears once (TASK-05)

### Requirement: Nested ref payload (#184)

The fields task/edge lowering reads from a tool-ref SHALL live under a reserved payload that a nested tool cannot overwrite. A child tool named `tasks`, `name` or `path` SHALL NOT corrupt its parent's exported tasks, and the reserved attribute SHALL be rejected as a tool path segment (TASK-06).

#### Scenario: Parent with a tasks child

- **GIVEN** a parent tool `cpu` and a child tool `tasks` below it
- **WHEN** a preset exports `tools.<…>.cpu`
- **THEN** only cpu's declared leaves are lowered (TASK-06)

#### Scenario: Reserved segment

- **GIVEN** a tool declares the path segment `_ref`
- **WHEN** refs are built
- **THEN** evaluation fails

### Requirement: Helpers stay experimental

`stdlib.tasks.*` and `stdlib.mkTool.tasks` SHALL remain experimental until a later revision of this PRD promotes them (TASK-07).

#### Scenario: Tier golden

- **WHEN** `tests/unit/stdlib/api.nix` runs
- **THEN** every `tasks.*` helper is in `experimentalPaths` (TASK-07)
