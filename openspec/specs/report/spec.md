# Report and status

## Purpose

The status surface a project sees after evaluation and on shell entry: the `stdlib status:` summary (applied/inert presets, enabled tools, treefmt linters, git hooks, unused categories, CI matrix, generated files), the unused-category warnings, and the obligation open-id message. The summary is emitted on both channels today (module `warnings` and `enterShell`); `stdlib.report.enable` and `stdlib.report.enterShell` decide each channel (REP-11).

## Requirements

### Requirement: One summary, fixed section order

`formatReport` SHALL emit, in order: `stdlib status:`, Applied presets, Inert presets (triggered, not applied), Enabled tools, the navi hint, Enabled linters (treefmt), Enabled git-hooks / pre-commit, Unused available categories, Build matrix, Generated files (REP-01).

#### Scenario: Every section in order

- **GIVEN** an inventory with presets, tools, hooks, treefmt entries, unused categories and no generated files
- **WHEN** `formatReport` runs
- **THEN** the text matches the section-order golden exactly (REP-01)

### Requirement: Empty sections

An empty section SHALL print `<Title>: (none)`; the Generated files section SHALL be omitted when empty; the navi hint SHALL always follow Enabled tools (REP-02).

#### Scenario: Empty inventory

- **WHEN** every inventory list is empty
- **THEN** each section reads `(none)` (except Generated files, absent) and the hint is present (REP-02)

### Requirement: Preset inventory

The preset inventory SHALL classify nested preset leaves as applied (`result.applied`), inert (`result.triggered && !result.applied`) or disabled (`!enable`), SHALL include children of hub presets, and SHALL never treat `strict` as a leaf (REP-03).

#### Scenario: Hub with children

- **GIVEN** a hub preset with `enable`/`result` and one child
- **WHEN** leaves are flattened
- **THEN** both `hub` and `hub.child` are leaves (REP-03)

#### Scenario: Disabled preset

- **GIVEN** a preset leaf with `enable = false`
- **WHEN** the inventory is built
- **THEN** it is listed in `presets.disabled` and not in applied or inert (REP-03)

### Requirement: Tool inventory

The tool inventory SHALL walk nested `tools.*` attrsets, SHALL treat any attrs with a bool `enable` as a leaf, SHALL stop at that leaf (module internals below it are not leaves), and SHALL sort enabled ids (REP-04).

#### Scenario: Namespaced tools

- **GIVEN** `tools.python.lint.ruff.enable = true` and a disabled sibling
- **WHEN** the inventory is built
- **THEN** `python.lint.ruff` is enabled and the sibling is not listed (REP-04)

#### Scenario: Module internals

- **GIVEN** an enabled tool whose attrset also holds `_module.args.config.tools.inner.enable = true`
- **WHEN** leaves are flattened
- **THEN** only the tool's own name is a leaf (REP-04)

### Requirement: treefmt inventory

The treefmt inventory SHALL list enabled `treefmt.config.programs` and the `treefmt.config.settings.formatter` entry names, sorted and unique, and SHALL skip the obsolete `programs.ruff` alias because reading it traces a renamed-option warning (REP-05).

#### Scenario: Formatter entry without a program

- **GIVEN** a formatter entry `biome-lint` and `programs.nixfmt.enable = true`
- **WHEN** the inventory is built
- **THEN** the list is `[ "biome-lint" "nixfmt" ]`, each once (REP-05)

### Requirement: Hook inventory

The hook inventory SHALL be the sorted names of `git-hooks.hooks.<name>` entries with `enable = true` (REP-06).

#### Scenario: Enabled and disabled hooks

- **GIVEN** `ruff.enable = true`, `lychee.enable = false`
- **WHEN** the inventory is built
- **THEN** only `ruff` is listed (REP-06)

### Requirement: Matrix section states

The matrix section SHALL distinguish three states: `null` prints `Build matrix: (not available in this evaluator)`; an empty plan prints `Build matrix: empty (no-language-matrix)` and the runners; otherwise it prints one sorted line per enabled language with `/`-joined cell fields or `(enabled, no version rows)`, then the runners. Disabled languages SHALL be omitted (REP-07).

#### Scenario: Enabled language with rows

- **GIVEN** a report with `python` enabled and two cells
- **WHEN** the text is formatted
- **THEN** the python line joins os/implementation/python_version/channel/version/runtime with `/` and lists both cells (REP-07)

#### Scenario: Enabled language without rows

- **GIVEN** a language with `enabled = true` and `rows = [ ]`
- **THEN** its line is `<lang>: (enabled, no version rows)` (REP-07)

#### Scenario: Disabled language

- **GIVEN** a language with `enabled = false` and rows
- **THEN** it has no line (REP-07)

### Requirement: Generated files inventory and summary

The generated inventory SHALL normalize `{ path, task, script ?, source ?, mode ? }` with defaults `script = null`, `source = ""`, `mode = "copy"` (`mode` is `copy`, `ensure-newline` or `block`), and the summary SHALL list `path ← task` only when the list is non-empty (REP-08).

#### Scenario: Defaults

- **GIVEN** an entry with only `path` and `task`
- **WHEN** the inventory is built
- **THEN** `script = null`, `source = ""`, `mode = "copy"` (REP-08)

### Requirement: Read-only enterShell dry-run

The enterShell generated check SHALL be read-only. Copy mode SHALL compare with `cmp -s <source> "$DEVENV_ROOT/<path>"`; ensure-newline mode SHALL check the last byte with `tail -c1` and SHALL NOT compare against a source; block mode SHALL run `<script> --dry-run` (the writer owns the splice, so read-only holds only if the writer honors `--dry-run`). It SHALL name the per-file task for a stale file, name the composite `stdlib:update-generated` once, and print up to date otherwise (REP-09).

#### Scenario: Copy mode stale hint

- **GIVEN** a generated file in copy mode
- **WHEN** the enterShell snippet is built
- **THEN** it contains `cmp -s`, the stale line with the file's task, and the composite task line (REP-09)

#### Scenario: Ensure-newline mode

- **GIVEN** a generated file in ensure-newline mode with no source
- **WHEN** the snippet is built
- **THEN** it uses `tail -c1` and does not compare against an empty source (REP-09)

#### Scenario: Block mode

- **GIVEN** a generated file in block mode with a writer script
- **WHEN** the snippet is built
- **THEN** it runs `<script> --dry-run`, emits no `cmp`, and names the file when stale (REP-09)

### Requirement: EnterShell quoting

The enterShell snippet SHALL print the summary inside single quotes and escape every `'` as `'\''` (REP-10).

#### Scenario: Quote in the summary

- **GIVEN** an inventory whose text contains `o'brien`
- **WHEN** the snippet is built
- **THEN** it contains `o'\''brien` (REP-10)

### Requirement: Report options

`stdlib.report.enable = false` SHALL remove the summary from both `warnings` and `enterShell`; `stdlib.report.enterShell = false` SHALL remove it from `enterShell` only (REP-11).

#### Scenario: Enable off

- **GIVEN** `stdlib.report.enable = false`
- **THEN** no warning contains `stdlib status:` and `enterShell` does not either (REP-11)

#### Scenario: enterShell off

- **GIVEN** `stdlib.report.enterShell = false`
- **THEN** the warning is present and `enterShell` has no summary (REP-11)

### Requirement: Unused-category warnings

A category warning SHALL be emitted only for an available language/service category that has no enabled tool under its category prefix and no applied preset under the matching attrpath prefix. Any-of language siblings SHALL count as usage only when the preset or tool is bound to that group's shared policy. `stdlib.categories.warnings.enable = false` SHALL clear the module warnings (REP-12). A language enabled only by another language's devenv module SHALL NOT count as available here; an explicit project `languages.<id>.enable`, `stdlib.categories.policies.<id>.available = true` or `mode = "on"` SHALL count. When definition provenance is unavailable the enable SHALL count as before.

#### Scenario: Available and unused

- **GIVEN** `languages.zig.enable = true` and nothing under it
- **THEN** `lang.zig` and `lang.zig.linters` warn (REP-12)

#### Scenario: Default-implied language

- **GIVEN** `languages.rust.enable = true`, whose devenv module sets `languages.c.enable = lib.mkDefault true`, and no C tool or preset
- **THEN** `lang.c` and `lang.c.linters` do not warn (REP-12)
- **AND** a plain `languages.c.enable = true` warns again

#### Scenario: Cleared by a nested preset

- **GIVEN** `languages.python.enable = true` and an applied preset at `python.lint.ruff`
- **THEN** neither `lang.python` nor `lang.python.linters` warns (REP-12)

#### Scenario: Shared JS/TS lint usage

- **GIVEN** `languages.typescript.enable = true` and applied `javascript.lint.prettier`
- **THEN** `lang.typescript.linters` does not warn (REP-12)

### Requirement: Warning text

The warning SHALL be exactly `category <path>: available but unused (no enabled tool or applied preset under this category)` as one line with no trailing newline (REP-13).

#### Scenario: Exact text

- **WHEN** `mkWarning "lang.zig"` is evaluated
- **THEN** it equals the exact string and does not end with `\n` (REP-13)

### Requirement: Segment-wise prefixes

Prefix matching SHALL be segment-wise: `lang.python` matches `lang.python` and `lang.python.linters`, not `lang.pythonx`; `python` matches `python.lint.ruff`, not `pythonista` (REP-14).

#### Scenario: Near-miss prefix

- **WHEN** `pathHasPrefix [ "python" ] [ "pythonista" ]` is evaluated
- **THEN** it is false (REP-14)

### Requirement: Obligation open message

`openMessage` SHALL render the header `devenv-stdlib: <n> obligation(s) is/are open.` (singular at 1), one row per open id (two spaces, the id right-aligned in a 32-column field, then the providers - one separating space when the id is 32+ chars - or `(no framework provider)`), and the action hints (REP-15). The soft variant is locked by #203 (MSG-OBLIG-OPEN); `stdlib/policy.nix` implements it and the policy tests cover the soft modes, while the exactly once suffix assertion stays with the obligations spec.

#### Scenario: One open id

- **WHEN** one id is open
- **THEN** the header says `1 obligation is open` (REP-15)

#### Scenario: Provider list

- **GIVEN** `suggest` returns the loaded leaves
- **THEN** each row lists them after the aligned id field (REP-15)

#### Scenario: No provider

- **GIVEN** `suggest` returns `[ ]`
- **THEN** the row says `(no framework provider)` (REP-15)

### Requirement: Open message is total

`openMessage` SHALL NOT throw for any obligation id length, SHALL keep at least one space between a 32-char id and its providers, and SHALL keep the 32-column alignment for shorter ids (REP-16).

#### Scenario: Long consumer id

- **GIVEN** a consumer extra id longer than 32 characters
- **WHEN** the message is rendered
- **THEN** evaluation succeeds and the id is followed by a space (REP-16)

### Requirement: Logging layer

`stdlib.log` SHALL remain the only logging API. In nix-unit it SHALL use the offline fallback (`usingNixLog = false`) with the same function surface (`trace`/`debug`/`info`/`warn`/`warnIf` and the `'` variants) (REP-17).

#### Scenario: API surface

- **WHEN** `tests/unit/stdlib/report.nix` runs
- **THEN** `usingNixLog` is false and the `'` variants are functions (REP-17)
