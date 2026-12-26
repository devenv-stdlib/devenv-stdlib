# Feature Specification: Report and status (#224)

**Feature Branch**: `011-report`

**Created**: 2026-12-11

**Status**: Draft (from #224; no Wiki PRD yet)

**Input**: #224 "PRD: report and status"; parent #203; related #213 (public surface), #215 (categories nesting), #222 (generated files), #223 (CI presets).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - One readable status summary (Priority: P1)

As a pin consumer, after evaluation and on shell entry I read one summary that says which presets applied, which went inert, which tools, linters and hooks are on, which categories are idle, what the CI matrix is, and which generated files are stale.

**Why this priority**: this is what every consumer sees on every shell entry.

**Independent Test**: format a hand-built inventory and compare the whole text to the golden; toggle `stdlib.report.enable` / `enterShell` and observe each channel.

**Acceptance Scenarios**:

1. **Given** an inventory with presets, tools, hooks, treefmt entries and no generated files, **When** `formatReport` runs, **Then** the section order and text match the golden (REP-01, REP-02).
2. **Given** `stdlib.report.enable = false`, **Then** neither `warnings` nor `enterShell` contains the summary (REP-11).
3. **Given** `stdlib.report.enterShell = false`, **Then** the warning stays and `enterShell` has no summary (REP-11).

### User Story 2 - The inventory tells the truth about what runs (Priority: P1)

As a consumer, the summary lists only what the configuration turned on, and the generated-file check never writes.

**Why this priority**: a status that lists non-running things is worse than none.

**Independent Test**: build inventories with nested preset/tool trees, matrix states, and generated entries in both modes; assert exact lists and read-only shell text.

**Acceptance Scenarios**:

1. **Given** a hub preset with a child, **Then** both are leaves and a disabled leaf is in `disabled` only (REP-03).
2. **Given** an enabled tool with module internals under it, **Then** only the tool name is a leaf (REP-04).
3. **Given** the obsolete treefmt `ruff` alias enabled, **Then** it is skipped (REP-05).
4. **Given** a matrix that is null, empty or populated, **Then** each state renders its own text and disabled languages are omitted (REP-07).
5. **Given** a generated file in copy or ensure-newline mode, **Then** the enterShell text compares but never writes, and names the task when stale (REP-08, REP-09).

### User Story 3 - Warnings and failure messages survive real ids (Priority: P1)

As an overlay author, a long obligation id still gives me a readable failure message, and a category warning is one clean line.

**Why this priority**: the message is the product when evaluation fails.

**Independent Test**: render `openMessage` with a consumer id longer than 32 characters and a 32-char id; evaluate `mkWarning`.

**Acceptance Scenarios**:

1. **Given** a consumer id longer than 32 characters, **Then** `openMessage` does not throw and keeps a space before the providers (REP-16).
2. **Given** one open id, **Then** the header is singular and the row aligns the id in its 32-column field (REP-15).
3. **Given** `mkWarning "lang.zig"`, **Then** it is exactly one line with no trailing newline (REP-13).

### User Story 4 - Category warnings only for available, unused categories (Priority: P2)

As a consumer enabling a language, I am warned only while nothing under it is used, and shared JS/TS usage counts for both.

**Why this priority**: existing behavior that must not regress while the options migrate to #215.

**Independent Test**: call `unusedPaths` / `unusedWarnings` with available languages, applied presets, tool inventory and siblings.

**Acceptance Scenarios**:

1. **Given** `languages.zig.enable = true` and nothing under it, **Then** `lang.zig` and `lang.zig.linters` warn (REP-12).
2. **Given** an applied `python.lint.ruff`, **Then** neither python path warns (REP-12).
3. **Given** `languages.typescript.enable = true` and applied `javascript.lint.prettier`, **Then** `lang.typescript.linters` is clear (REP-12).
4. **Given** `stdlib.categories.warnings.enable = false`, **Then** the module warnings are empty (REP-12).

### Edge Cases

- Prefix near misses: `lang.python` vs `lang.pythonx`, `python` vs `pythonista` (REP-14).
- A tool leaf whose attrs also hold `_module.args` (the walk stops at the leaf).
- A matrix language enabled with no rows: `(enabled, no version rows)`.
- A generated entry with defaults (`script = null`, `source = ""`, `mode = "copy"`).
- A summary containing a single quote (escaped in the enterShell printf).
- An obligation id longer than the 32-column padding.
- `stdlib.report` helpers stay experimental; the `stdlib.policy.*` options and `stdlib.log.*` stay; the `stdlib.policy` helpers are exported in the stable tier (`tests/unit/stdlib/api.nix`) and `unusedPaths` / `unusedWarnings` are private.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: `formatReport` SHALL emit the fixed section order and the navi hint after Enabled tools (REP-01, REP-02).
- **FR-002**: empty sections SHALL read `(none)`; Generated files SHALL be omitted when empty (REP-02).
- **FR-003**: preset inventory SHALL classify applied/inert/disabled, include hub children and skip `strict` (REP-03).
- **FR-004**: tool inventory SHALL walk nested trees, stop at a bool-`enable` leaf, and sort (REP-04).
- **FR-005**: treefmt inventory SHALL union enabled programs (minus the obsolete `ruff` alias) with formatter entry names (REP-05).
- **FR-006**: hook inventory SHALL list enabled hook names sorted (REP-06).
- **FR-007**: the matrix section SHALL render null, empty and populated states and omit disabled languages (REP-07).
- **FR-008**: generated entries SHALL normalize with documented defaults (`mode` is `copy`, `ensure-newline` or `block`) and list `path ← task` (REP-08).
- **FR-009**: the enterShell generated check SHALL be read-only and mode-aware: `cmp` for copy, the last byte for ensure-newline, and `<script> --dry-run` for block (REP-09).
- **FR-010**: the enterShell summary SHALL be single-quoted with `'\''` escapes (REP-10).
- **FR-011**: `stdlib.report.enable = false` SHALL remove both channels; `enterShell = false` only the shell text (REP-11).
- **FR-012**: category warnings SHALL fire only for available, unused categories, counting sibling usage only for presets and tools bound to the shared policy, and SHALL honor the opt-out (REP-12).
- **FR-013**: the warning SHALL be one exact line with no trailing newline (REP-13).
- **FR-014**: prefix matching SHALL be segment-wise (REP-14).
- **FR-015**: `openMessage` SHALL keep the locked MSG-OBLIG-OPEN body: singular/plural header, aligned rows, provider fallback, hints (REP-15). The soft variant is #203-locked, implemented in `stdlib/policy.nix`, and covered by the policy tests; the exactly once suffix assertion stays with the obligations spec.
- **FR-016**: `openMessage` SHALL be total over id lengths and keep a separator at 32 chars (REP-16).
- **FR-017**: `stdlib.log` SHALL stay the only logging API with the offline fallback surface (REP-17).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- REP-01-REP-17 are each covered by a named nix-unit test; the mapping is in `docs/prd-224-report-and-status.md`.
- The main suite passes: 631/631 at the branch head (`origin/main` @ `62d94f4` plus this slice; last verified 2026-12-12).
- No exported API path is added or removed (`tests/unit/stdlib/api.nix` unchanged), and no option path changes (`tests/unit/surface.nix` unchanged).
- The report path writes nothing at evaluation or shell entry (REP-09 pins the dry-run text).
