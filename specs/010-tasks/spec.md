# Feature Specification: Tasks (#217)

**Feature Branch**: `010-tasks`

**Created**: 2026-12-11

**Status**: Draft (from #217; no Wiki PRD yet)

**Input**: #217 "Tasks and workflows exported by tools and presets"; related #180, #184.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Tool task leaves (Priority: P1)

As a tool author, I declare `tasks` once and get `<tool>:<leaf>` tasks when the tool is enabled on a host with `options.tasks`.

**Why this priority**: The base contract every other story uses.

**Independent Test**: A mock tool with a function-valued declaration lowers with module args; a disabled tool and a host without `options.tasks` emit nothing.

**Acceptance Scenarios**:

1. **Given** an enabled tool with `tasks.gc`, **When** load runs, **Then** `tasks."<tool>:gc"` exists.
2. **Given** a disabled tool whose `tasks` throws, **When** load runs, **Then** evaluation passes.

### User Story 2 - Preset export and workflows (Priority: P1)

As a preset author, I export tool refs and compose before/after edges around an anchor.

**Why this priority**: The reason tools declare tasks at all.

**Independent Test**: Export a tool-ref, `{ tool; only }`, `{ name; only }` and a string; compose two workflow entries and see merged edges.

**Acceptance Scenarios**:

1. **Given** `exportTasks = [ tools.profilers.cpu.mock-cpu ]`, **When** the preset applies, **Then** all leaves are defined.
2. **Given** two workflow entries for one satellite, **When** the preset applies, **Then** both anchors are listed once each.

### User Story 3 - One body source and safe refs (Priority: P1)

As a preset author, enabling and exporting the same tool does not double-define it (#180), and a nested tool named `tasks` does not corrupt a parent export (#184).

**Why this priority**: Two open defects in the shipped code.

**Independent Test**: Enable + export one mock tool and diff the edge lists against the enable-only case; build a fixture parent with a `tasks` child and export the parent.

**Acceptance Scenarios**:

1. **Given** a preset that enables and exports mock-cpu, **When** it applies, **Then** each edge appears once.
2. **Given** a parent tool with a child named `tasks`, **When** the parent is exported, **Then** only the parent's leaves are lowered.

### Edge Cases

- Export item unknown tool -> load error.
- `only` with no matching leaf -> empty task set, no error.
- `workflows` with an empty list -> no edges.
- Already-qualified leaf keys pass through `qualify` (OPEN whether allowed).

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: `tasks` lowers `<tool>:<leaf>` only when enabled and the host has `options.tasks`; function-valued declarations resolve with module args.
- **FR-002**: `exportTasks` accepts tool-ref, `{ tool; only? }`, `{ name; only? }`, string; unknown tool is an error.
- **FR-003**: `workflows` composes `before`/`after` around an anchor; edges merge and dedupe within one preset.
- **FR-004**: #180: one body source per task across the enabled tool and all applied exporting presets (exported body default priority, enabled tool normal priority); workflow edges are combined without duplicates.
- **FR-005**: #184: ref payload fields live under a reserved attr a nested tool cannot overwrite.
- **FR-006**: `stdlib.tasks.*` and `stdlib.mkTool.tasks` stay experimental.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- TASK-01-TASK-07 covered by unit tests; anything beyond them is OPEN in the PRD. The ids are local to this draft (no megapack e2e plan for #217 yet).
- Main suite green; `tests/unit/stdlib/{tasks,presets-devenv}.nix` green.
