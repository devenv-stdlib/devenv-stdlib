# Feature Specification: Tool version gates (#216)

**Feature Branch**: `003-tool-version-gates`

**Created**: 2026-12-11

**Status**: Specced (version gates locked; leaf shape deferred)

**Input**: ACCEPTED #203 megapack tool version gates; e2e VER-01–VER-08; MSG-MINVER, MSG-DEP, MSG-EXEC-DISABLED.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - minVersion fail-closed (Priority: P1)

As a tool author, I declare `minVersion` on a leaf so enabling the tool fails when the CLI the pin installs is too old.

**Why this priority**: Inventory item #4.

**Independent Test**: Fixture tool whose stubbed CLI reports a version below `minVersion` fails enable; equal/higher passes.

**Acceptance Scenarios**:

1. **Given** the CLI reports a version below `minVersion`, **When** the tool is enabled with exec asserts enabled, **Then** load fails with MSG-MINVER.
2. **Given** the CLI reports an equal or higher version, **When** enabled, **Then** load passes.
3. **Given** no `minVersion`, **When** enabled, **Then** no CLI runs and no gate applies.

### User Story 2 - Exec stays opt-in (Priority: P1)

As a consumer, I keep eval-time CLI execution off unless I opt in, because evaluating a tempered checkout must not run binaries.

**Why this priority**: Security default shared with #306 exec asserts.

**Independent Test**: `minVersion` declared, exec off → MSG-EXEC-DISABLED once, no CLI runs; `STDLIB_ASSERT_EXEC_ENABLE=1` or `stdlib.assert.exec.enable = true` → probe runs.

**Acceptance Scenarios**:

1. **Given** exec off, **When** load runs, **Then** MSG-EXEC-DISABLED warns once and no CLI runs.
2. **Given** `CI=true` only, **When** load runs, **Then** exec remains off.
3. **Given** env `STDLIB_ASSERT_EXEC_ENABLE=1`, **When** load runs, **Then** the probe runs.

### User Story 3 - Helpers for policy bind (Priority: P2)

As a framework author, I use `lib.tool.version.*` to compose checks into `available` without a category-node version DSL.

**Why this priority**: Composes with categories without merging.

**Independent Test**: Helper unit tests for `parse`/`satisfies`/`assertMin`.

**Acceptance Scenarios**:

1. **Given** version helpers, **When** bound into policy available, **Then** gates remain tool-scoped.

### User Story 4 - Leaf shape stays deferred (Priority: P3)

As product owner, broader mkTool/leaf shape (#3) stays under #216 body - not inventory-locked.

**Why this priority**: Broader leaf shape stays out of this slice.

**Independent Test**: Specs/docs explicitly exclude #3 from inventory lock.

**Acceptance Scenarios**:

1. **Given** megapack inventory table, **When** reviewed, **Then** #3 is absent / marked deferred.

### Edge Cases

- CLI missing, exits non-zero, or prints no version token → fail closed with `{actual}` = `<unknown>`.
- Pre-release compare (`1.2.0-rc1` < `1.2.0`) → does not satisfy; fail closed.
- Build metadata (`1.2.3+build.5`) → compared as `1.2.3`.
- `STDLIB_ASSERT_EXEC_ENABLE` is read through `builtins.getEnv`, which is impure: it enables only in impure evaluation (`--impure`); in pure evaluation it is `""` and only the option enables.
- `minVersion` that is not a parseable version (e.g. `"abc"`) → declaration error at read time.
- `minVersion` on `project` / `vscode-extension` / `docker-image` → declaration error (no CLI).
- A catalog tool that does not resolve to a Nix package (mise/docker/vsix served), or an unknown catalog name → fail closed with `{actual}` = `<unknown>`.
- The probe runs only when the tool is enabled, so a disabled gated tool never builds the probe derivation.
- Nix sandbox is assumed for "no network"; `runCommandLocal` alone does not remove network access.
- Warn knob requests → unsupported in v1.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Tool leaves MAY declare `minVersion` (non-empty string); enable-time compare MUST fail closed on mismatch with MSG-MINVER.
- **FR-002**: v1 MUST NOT ship a warn-only minVersion knob.
- **FR-003**: `lib.tool.version.{parse,satisfies,assertMin}` helpers MUST exist for compose/test.
- **FR-004**: Gates MUST live on tools, not category node DSL.
- **FR-005**: Leaf shape / broader mkTool remain out of this feature's done criteria.
- **FR-006**: Installed version MUST come from running the package's main program (`lib.getExe`) with `--version` in a derivation (sandbox assumed); no configurable argv in v1.
- **FR-007**: Effective exec enable MUST be `stdlib.assert.exec.enable || (env == "1")`, default off; no `enableInCI`; `CI=true` alone MUST NOT enable; the env path is only observable in impure evaluation.
- **FR-008**: Configured-but-off MUST warn MSG-EXEC-DISABLED once (from one module, not per tool) with sorted tool names and MUST NOT probe.
- **FR-009**: Unreadable version MUST fail closed with `{actual}` = `<unknown>`; the probe MUST exit 0 so the gate formats MSG-MINVER.
- **FR-010**: `minVersion` on an install kind without a CLI, or a value that does not parse, MUST be a declaration error.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- Unit coverage for compare edges and exec gating.
- Docs in tools reference fail-closed minVersion and the opt-in exec knob.
- E2E plan §4 variations green for version gates.
