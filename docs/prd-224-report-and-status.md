# PRD: report and status

| Field | Value |
| --- | --- |
| Issue | [#224](https://github.com/devenv-stdlib/devenv-stdlib/issues/224) |
| Parent | [#203](https://github.com/devenv-stdlib/devenv-stdlib/issues/203) |
| Related | [#213](https://github.com/devenv-stdlib/devenv-stdlib/issues/213) public surface · [#215](https://github.com/devenv-stdlib/devenv-stdlib/issues/215) categories (warnings nesting) · [#217](https://github.com/devenv-stdlib/devenv-stdlib/issues/217) tasks · [#222](https://github.com/devenv-stdlib/devenv-stdlib/issues/222) generated files · [#223](https://github.com/devenv-stdlib/devenv-stdlib/issues/223) CI presets · [#225](https://github.com/devenv-stdlib/devenv-stdlib/issues/225) catalog · [#205](https://github.com/devenv-stdlib/devenv-stdlib/issues/205) migration notes |
| Status | **PROPOSED** - reviewed three times (see Review log), not locked. The product questions in section 2 are proposals; Omer locks them in #224. |
| Trunk | `main` @ `62d94f4` (merge-base of the branch and `origin/main`, 2026-12-12) |
| Version on the tree | `version = "1.0.1"`, `apiVersion = "1"` (`stdlib/version.nix`) |
| Wiki PRD | none yet; the Wiki has 203/213/214/215/216/336. This draft is the first #224 text. |
| Specs | `openspec/specs/report/spec.md` · `specs/011-report/spec.md` |

Legend: **PROPOSED** = written down and pinned by a test in this slice; still open for Omer to lock or change. **OPEN** = not decided, not implemented. **LOCKED elsewhere** = decided by an accepted PRD ([#203](https://github.com/devenv-stdlib/devenv-stdlib/issues/203), [#213](https://github.com/devenv-stdlib/devenv-stdlib/issues/213), [#215](https://github.com/devenv-stdlib/devenv-stdlib/issues/215)); this PRD does not reopen it.

## 1. Summary

The "status report" is the text a project sees after evaluation and on shell entry: the `stdlib status:` summary (presets, tools, linters, hooks, unused categories, CI matrix, generated files), the unused-category warnings, and the obligation failure/warning message. Today that surface has no written contract: there is no `report` spec, the summary is printed twice (an evaluation warning and an `enterShell` `printf`), the obligation message can crash on a long consumer id, and the category warning carries a trailing newline into the warning list.

This PRD writes the contract down (section order, inventory rules, matrix states, the read-only generated-file dry-run, the obligation message shape), pins it with numbered invariants each naming its test, fixes the two well-defined defects, and leaves the product choices (where the status prints, promotion of helpers) as explicitly numbered open questions.

## 2. Background

**Today on `main`:**

- `stdlib/report.nix` (350 lines) is pure formatting and sink building: `inventory`, `formatReport` (aliased `mkEvalWarning`), `mkEnterShellSnippet`, `enabledHookNames`, `enabledTreefmtPrograms`, `matrixInventory`, `flattenPresetLeaves`, `flattenToolLeaves`, `logInventory`, `toolsNaviHint`, `formatGenerated`, `mkEnterShellGeneratedCheck`.
- The options are declared by the loader: `stdlib.report.enable` / `stdlib.report.enterShell` (booleans, both default `true`) in `stdlib/private/devenv-modules.nix` (`presetOptions`); and `stdlib.categories.warnings.{enable, toolIndex, strict, unrelatedParticipation.enable}` in `stdlib/category-warnings.nix` (`optionsModule`, line 137). `reportModule` (`stdlib/private/devenv-modules.nix:412`) builds the inventory and writes `warnings = [ summary ]` and `enterShell = mkEnterShellSnippet inv`; `modulesFor` (`stdlib/devenv.nix:139`) registers `categories.policy.optionsModule`, `categoryWarnings.optionsModule`, `categoryWarnings.moduleFor`, `reportModule`.
- `stdlib/category-warnings.nix` decides which available language/service categories are unused (no enabled tool under the category prefix, no applied preset under the matching attrpath) and emits one warning string per path. `usageTools` counts the loader's enabled tools (`toolSpecs` read against `config.tools`) plus the optional `toolIndex`; `unusedPaths` / `unusedWarnings` are private (not on the published attrset).
- `stdlib/policy.nix` (414 lines) resolves obligations and renders the open-id message in `openMessage` (line 258) for the failing assertion. The module declares the `stdlib.policy.*` options; the helper attrset is exported as `stdlib.policy` in the stable tier (`tests/unit/stdlib/api.nix`). The megapack locks the soft wrap as **MSG-OBLIG-OPEN** ([#203](https://github.com/devenv-stdlib/devenv-stdlib/issues/203) Q5); it is implemented here (`soft` argument, family modes, grace) and covered by the policy tests on `main` (`testPolicyGlobalSoftWarns`, `testPolicyFamilyWarn`, `testPolicyPerIdGraceBeatsFamilyStrict`).
- `stdlib/log.nix` is the only logging API (`stdlib.log`), wrapping nix-log privately with an offline fallback. `NIX_LOG` gates the level. The function paths are in the stable tier, `log.usingNixLog` is experimental.
- Tests: the suites under `tests/unit/stdlib/` (`report.nix`, `category-warnings.nix`, `policy.nix`), the API tier snapshot `tests/unit/stdlib/api.nix` and the option golden `tests/unit/surface.nix`.
- The #213 PRD's trust-boundary table states the after-state for this issue: "The status prints once and lists only what runs (#224)". Nothing in the code implements "prints once" today: the summary is set both as a warning and as an `enterShell` line.

**Why now:** #224 is the last unowned piece of the #203 status surface. The report is what a consumer sees on every shell entry, so its shape is the public impression of the framework; today it is only tested in fragments.

## 3. Objective

One written status contract, enforced by tests, with the two defects closed and every product choice either locked elsewhere or listed as an open question.

Key results:

1. REP-01-REP-17 in `openspec/specs/report/spec.md` are covered by nix-unit tests; `specs/011-report/spec.md` mirrors them.
2. `policy.openMessage` never throws for any obligation id length, and a 32-char id keeps a separator before its providers.
3. The unused-category warning is one line (no trailing newline) and its text is pinned.
4. The main suite passes: 631/631 at the branch head (`origin/main` @ `62d94f4` plus this slice; last verified 2026-12-12).

## 4. Market segments

- **Pin consumers**: teams that import the flake and read the shell status to know what turned on.
- **Platform / R&D teams**: overlays that add obligations (extra ids) and expect the failure message to survive their longer id names.
- **This repository**: dogfoods the same loader and reads the same status.

## 5. Value propositions

### Pin consumers

- **Who:** a team importing the flake into `devenv.nix`.
- **Why:** the status is the only place that says what the framework turned on, in one glance.
- **What before:** the summary prints twice, the sections are untested prose, and an unused-category warning has a stray blank line.
- **How:** a pinned section order and inventory rules (REP-01-REP-11), and one line per warning (REP-13).
- **What after:** the same text every time for the same configuration, with a test behind each claim.
- **Alternatives:** none; the report is the framework's own output.

### Platform / R&D teams

- **Who:** overlays that append obligation ids (`load.obligations`).
- **Why:** a long id used to make the failure message itself throw, hiding the real failure.
- **How:** `openMessage` pads safely (REP-16).
- **What after:** every id renders, aligned when short, separated when long.

### This repository

Follows the same path: `modules/devenv.nix` calls `stdlib.devenv.load { presets = [ ../bundle ]; }` and the status is what contributors read on `devenv shell`.

**Statement:** the status surface is a contract, not debug output; it is pinned by tests and prints only what the inventory can prove.

## 6. Solution (overview)

- Pin the report contract (REP-01-REP-11), the category-warning rules (REP-12-REP-14), the policy message (REP-15-REP-16) and the logging layer (REP-17) in `openspec/specs/report/spec.md` and in tests.
- Fix `openMessage` padding (`stdlib/policy.nix`) and the warning newline (`stdlib/category-warnings.nix`).
- Leave the product choices as proposals (Q1-Q8, section 2 of the template): the specs and tests pin today's behavior, and a locked choice that changes it lands as a follow-up with its own spec and test changes.

## 7. Release

- v1 of this slice: the contract specs + tests + the two fixes.
- Later: the open questions as Omer decides them.

---

## Issue template (required)

### 1. Consumer outcome and touchpoint

**Outcome:** a consumer enables the framework loader and sees one status text that says what applied, what is enabled, what the CI matrix is, which generated files are stale, and which obligations or categories need attention - and an overlay author with a long obligation id still gets a readable failure message.

**Touchpoint:** `devenv.nix` (through the pin's `lib`), and the shell it enters. Copy-paste:

```nix
# devenv.nix
{ inputs, ... }:
let
  stdlib = inputs.devenv-stdlib.lib;
in
{
  imports = [ (stdlib.devenv.load { presets = [ ./presets ]; tools = [ ./tools ]; }) ];

  # Both on by default; shown for clarity.
  stdlib.report.enable = true;      # status summary after evaluation
  stdlib.report.enterShell = true;  # status summary + generated dry-run on shell entry
  stdlib.categories.warnings.enable = true;
}
```

What the shell prints (shape, abbreviated):

```text
stdlib status:
Applied presets:
  - python.lint.ruff
Enabled tools:
  - ruff
Use navi <tool name> to understand its usage.
Enabled linters (treefmt):
  - ruff-check
Enabled git-hooks / pre-commit: (none)
Unused available categories: (none)
Build matrix: (not available in this evaluator)
Generated files (devenv tasks run stdlib:update-generated):
  - .github/workflows/test.yml ← ci:update-language-matrix
Generated files need update:
  - .github/workflows/test.yml is stale — run: devenv tasks run ci:update-language-matrix
Regenerate all with: devenv tasks run stdlib:update-generated
```

### 2. Public contract

#### Attrpaths and tiers

| Attrpath | Tier (PROPOSED) | Meaning |
| --- | --- | --- |
| `stdlib.report.*` helpers | experimental (today; keep in v1, Q5) | Pure inventory/formatting helpers in `stdlib/report.nix` |
| option `stdlib.report.enable` | stable option name ([#213](https://github.com/devenv-stdlib/devenv-stdlib/issues/213) keeps `stdlib.*` option names) | Emit the status summary; default `true` |
| option `stdlib.report.enterShell` | stable option name | Print the summary + generated dry-run on shell entry; default `true` |
| `stdlib.categories.warnings.*` helpers | experimental | Walk/format helpers; `unusedPaths` / `unusedWarnings` / `usageTools` are private |
| options `stdlib.categories.warnings.{enable, toolIndex}` | #215's surface | Read by the report; this PRD does not own the nesting |
| `stdlib.policy.*` helpers and options | helpers stable (`tests/unit/stdlib/api.nix`), options kept | Exported policy helpers; `openMessage` renders the open-id message |
| `stdlib.log.*` | stable function paths, `log.usingNixLog` experimental | The only logging API |

#### Numbered invariants

Every id is a test in the main suite (`tests/unit/stdlib/...`) unless it names another file.

| # | Invariant | Enforcing test |
| --- | --- | --- |
| REP-01 | `formatReport` emits, in order: `stdlib status:`, Applied presets, Inert presets (triggered, not applied), Enabled tools, the navi hint, Enabled linters (treefmt), Enabled git-hooks / pre-commit, Unused available categories, Build matrix, Generated files. | `report.nix` → `testReportFormatSectionOrderGolden` |
| REP-02 | An empty section prints `<Title>: (none)`; the Generated files section is omitted when empty; the navi hint always follows Enabled tools. | `report.nix` → `testReportFormatSectionOrderGolden`, `testReportFormatEmptyInventoryGolden`, `testReportFormatOmitsEmptyGeneratedSection`, `testReportHintsNaviForToolUsage` |
| REP-03 | Preset inventory: applied = `result.applied`, inert = `triggered && !applied`, disabled = `!enable`; nested hub children are leaves; `strict` is never a leaf. | `report.nix` → `testReportInventoryListsHooksAndPresets`, `testFlattenPresetLeavesIncludesHubChildren`, `testReportInventoryPresetDisabled` |
| REP-04 | Tool inventory walks nested `tools.*`; a leaf is an attrset with a bool `enable`; the walk stops at a leaf (module internals under a leaf are never listed); enabled ids are sorted. | `report.nix` → `testReportInventoryWalksNamespacedToolTrees`, `testReportToolInventoryStopsAtEnableLeaf` |
| REP-05 | treefmt inventory = enabled `treefmt.config.programs` (skipping the obsolete `ruff` alias) ∪ `settings.formatter` entry names, sorted unique. | `linters.nix` → `testReportEnabledTreefmtPrograms`, `testReportEnabledTreefmtProgramsSkipsRuffAlias`, `testReportInventoryListsTreefmtFormatterEntries` |
| REP-06 | Hook inventory = sorted names of `git-hooks.hooks.<name>` with `enable = true`. | `report.nix` → `testReportFormatSectionOrderGolden` |
| REP-07 | Matrix: `null` → `Build matrix: (not available in this evaluator)`; empty → `Build matrix: empty (no-language-matrix)` + runners; otherwise one sorted line per **enabled** language with `/`-joined cell fields (os/implementation/python_version/channel/version/runtime) or `(enabled, no version rows)`, then runners. Disabled languages are omitted. | `report.nix` → `testReportFormatMatrixVariants` |
| REP-08 | Generated inventory normalizes `{path, task, script ?, source ?, mode ?}` with defaults `script = null`, `source = ""`, `mode = "copy"` (`mode` is `copy`, `ensure-newline` or `block`); the summary lists `path ← task` only when non-empty. | `report.nix` → `testReportInventoryGeneratedDefaults`, `testReportFormatSectionOrderGolden` |
| REP-09 | The enterShell generated check is read-only: copy mode compares with `cmp -s <source> "$DEVENV_ROOT/<path>"`, ensure-newline mode checks the last byte with `tail -c1` and never compares against a source, and block mode runs `<script> --dry-run` (the writer owns the splice; read-only holds only if the writer honors `--dry-run`). It names the per-file task when stale, the composite `stdlib:update-generated` once, and says up to date otherwise. | `report.nix` → `testReportGeneratedFilesDryRunOnEnterShell`, `testReportEnsureNewlineDryRunDoesNotCmpSource`, `testReportBlockModeDryRunsScript`, `testReportEnterShellDryRunIsReadOnly` |
| REP-10 | The enterShell snippet prints the summary inside single quotes and escapes every `'` as `'\''`. | `report.nix` → `testReportEnterShellEscapesSingleQuotes` |
| REP-11 | `stdlib.report.enable = false` removes the summary from both `warnings` and `enterShell`; `stdlib.report.enterShell = false` removes it from `enterShell` only. | `report.nix` → `testReportCanBeDisabled`, `testReportEnterShellCanBeDisabled` |
| REP-12 | Unused-category warnings: only available categories; cleared by an applied preset under the matching attrpath prefix or an enabled tool under the category prefix; any-of sibling usage counts; services use `services.<id>`; `stdlib.categories.warnings.enable = false` clears the module warnings. | `category-warnings.nix` → `testCategoryWarningsWhenLanguageAvailableUnused`, `testCategoryWarningsClearedByAppliedPreset`, `testCategoryWarningsClearedByEnabledTool`, `testCategoryWarningsSharedJsTsLintClearsTypescriptLinters`, `testCategoryWarningsServiceUnused`, `testCategoryWarningsOptOutModule` |
| REP-13 | The unused-category warning is exactly `category <path>: available but unused (no enabled tool or applied preset under this category)` - one line, no trailing newline. | `category-warnings.nix` → `testCategoryWarningsWarningText` |
| REP-14 | Prefix matching is segment-wise: `lang.python` matches `lang.python` and `lang.python.linters`, not `lang.pythonx`; `python` matches `python.lint.ruff`, not `pythonista`. | `category-warnings.nix` → `testCategoryWarningsPrefixesAreSegmentWise` |
| REP-15 | `openMessage` (hard body): header `devenv-stdlib: <n> obligation(s) is/are open.` (singular at 1); each row is two spaces, the id right-aligned in a 32-column field, then the providers (one separating space when the id is 32+ chars) or `(no framework provider)`; action hints follow. | `policy.nix` → `testPolicyOpenMessageShape`, `testPolicyOpenMessageAlignment` |
| REP-16 | `openMessage` never throws for any id length (consumer extra ids); a 32-char id keeps at least one space before its providers; short ids keep the 32-column alignment. | `policy.nix` → `testPolicyOpenMessageLongIdDoesNotThrow`, `testPolicyOpenMessageAlignment` |
| REP-17 | `stdlib.log` is the only logging API; in nix-unit it uses the offline fallback (`usingNixLog = false`) with the same function surface. | `report.nix` → `testStdlibLogApiSurface` |

The soft variant of the obligation message (the same body plus `(stdlib.policy is soft: warning, not error)` exactly once) is **LOCKED elsewhere** ([#203](https://github.com/devenv-stdlib/devenv-stdlib/issues/203) Q5, MSG-OBLIG-OPEN). `stdlib/policy.nix` implements it (`soft` argument, family modes, grace) and the policy tests on `main` cover the soft modes; this slice does not add the exactly once assertion for the suffix, which stays with the obligations spec.

#### Defects fixed in this slice (PROPOSED)

1. `policy.openMessage` used `lib.fixedWidthString 32 " " entry.id`, which throws for an id longer than 32 chars. Consumer extra obligation ids have no length limit, so the failure message itself failed. Fixed by padding only when the id is shorter and keeping one space otherwise. The longest pin id is 27 (`hygiene.trailing-whitespace`), so pin output is unchanged.
2. `categoryWarnings.mkWarning` ended with a newline, so every warning in the module `warnings` list carried a blank line. Fixed to one line.

#### Product questions (PROPOSED to Omer; none locked in this slice)

The specs and tests pin today's behavior (REP-11: both channels by default). A question marked "changes REP-11" or "changes the code" lands as a follow-up that updates the spec, the test and the code together.

- **Q1 = (a), proposed** - enterShell only; the eval warning is suppressed while `enterShell = true`, so the report prints once and keeps the generated dry-run. Changes REP-11 and the default-channel assertion (`testReportDefaultPrintsBothChannels`); not implemented.
- **Q2 = nest in #215** - the warning options stay under `stdlib.categories.warnings`; any remaining nesting cleanup is tracked in #215. Implemented.
- **Q3 = print, proposed** - `inventory.presets.disabled` gets a printed count line instead of staying dead data. Not implemented (`formatReport` does not print it yet).
- **Q4 = keep, proposed** - keep the `mkEvalWarning = formatReport` alias: it is an exported experimental path (`tests/unit/stdlib/api.nix`) with one internal caller (`stdlib/private/devenv-modules.nix`). Deleting it would need both call sites updated.
- **Q5 = no promotion** - all `stdlib.report.*` helpers stay experimental in v1. Implemented.
- **Q6 = defer to #215** - enabled-tool usage is filled by `usageTools` in #215; no duplication here. Implemented.
- **Q7 = keep `true`** - `stdlib.report.enable` keeps its default. Implemented.
- **Q8 = reject, proposed** - a `mode = "copy"` entry with empty `source` fails at option level with a clear message. Not implemented (copy with `source = ""` is accepted today).

### 3. Trust boundary

| Axis | Today | After this PRD |
| --- | --- | --- |
| Installs (pin type) | A flake pin (the `lib` output). The report adds no package. | Same |
| Executes | Nix evaluation. `enterShell` runs one Nix-built `printf` plus the generated dry-run (`cmp`, `tail`, `tr`, `wc` for copy/ensure-newline; `<script> --dry-run` for block mode); no wrapper script of its own, no network, no IFD. | Same; the dry-run stays read-only when the block writer honors `--dry-run` (REP-09) |
| Writes | Evaluation writes nothing; `enterShell` writes nothing (block mode runs the writer's `--dry-run`). Tasks write when the user runs them: `stdlib:update-generated` (all tracked generated files) and `ci:update-*` (`.github/workflows/*.yml`). | Same |
| `$HOME` | Nothing in the report path. | Same |
| Network | None at evaluation; the link checker and the scheduled advisory scan are other leaves. | Same |
| Tokens / permissions | None to evaluate or report. Generated workflows declare their own (#223). | Same |
| CI cost | The existing `unit-tests` cell. | More cases in the same cell; no new cell |

### 4. Dogfood proof and deletions

**Call site in this repository:** `modules/devenv.nix` imports `(stdlib.devenv.load { presets = [ ../bundle ]; })`; `bundle/project/baseline.nix` turns on the project composition, and the CI presets under `bundle/ci/` are the ones that set `stdlib.markers.ciMatrix` and `stdlib.generated`. The status is read from the same loader a consumer uses.

**Proof:** the report tests evaluate the published loader against the mock framework (`tests/lib/mock-framework.nix`), and this repo's own `devenv shell` prints the same sections. The generated dry-run is exercised by `presets/ci/github_actions/*/tests/unit/workflow.nix` on the generator side and by `tests/unit/stdlib/report.nix` on the formatter side.

**Deletions:** none required. Q3 proposes printing `presets.disabled` and Q4 proposes keeping `mkEvalWarning`; neither is a decision.

**Net line change:** +1182/−15 across 9 files against `origin/main` (`62d94f4`, `git diff --shortstat origin/main...HEAD`): code +9/−4 (`stdlib/policy.nix`, `stdlib/category-warnings.nix`), tests +553/−10, docs and specs +620/−1 (`docs/content/stdlib.md` edited; the PRD, the OpenSpec spec and the Spec Kit spec are new files).

### 5. Migration and stability

| Topic | Rule |
| --- | --- |
| `apiVersion` | No break: no exported path is removed and no option is renamed. The long-id padding and the warning newline are fixes to experimental output; the `openMessage` body is a locked message (MSG-OBLIG-OPEN) whose text is unchanged for every existing id. |
| Old path to new path | `stdlib.categoryWarnings.*` → `stdlib.categories.warnings.*` already happened on this trunk (#215); `unusedPaths` / `unusedWarnings` are private now. The `stdlib.policy` helpers stay exported in the stable tier (the `stdlib.policy.*` options remain; unit tests use `stdlib.policy` from the index). |
| Notes for #205 | No consumer action for `stdlib.report.*`. Mention that the report stays experimental and that the obligation message helper is experimental. If Q1 or Q3/Q4 are accepted later, the migration notes mention the removed duplicate print / alias. |

### 6. CI cost and non-goals

**Added cost:** nix-unit cases only, in the existing `unit-tests` matrix cell. No new runner, no new language cell, no generated workflow change (`stdlib.generated` untouched).

**Non-goals, deferred by number:**

| Deferred | Issue |
| --- | --- |
| Generated files contract (`stdlib.generated`, the tasks that write them) | #222 |
| CI presets and their `ci:update-*` tasks | #223 |
| Tasks and workflows | #217 |
| Categories Shape M (nesting, registry, unused/unrelated semantics) | #215 |
| Catalog / pkgs on the consumer path | #225 |
| Non-Nix catalog | #226 |
| Public-surface rename and tiers | #213 |
| Printing the status once, disabled-preset listing, alias deletion, helper promotion | proposed Q1, Q3-Q5, Q8 in this PRD |

## 7. Assumptions and open questions

- **A1** `[⏳ ACK]`: "prints once" is the intended after-state because the #213 PRD says so, but the channel (enterShell vs warning) is a product choice; not implemented. Scheduled: Omer decides Q1.
- **A2** `[⏳ ACK]`: the unit runner used here is a nix-unit-compatible evaluator, not the nix-unit binary; equality semantics match (deep equality of `expr` and `expected`).
- **Q1, Q3-Q5, Q7-Q8**: see section 2 of the template; they are proposals, not locked. Q2 and Q6 are settled by the rewritten trunk (nesting under `stdlib.categories.warnings`, `usageTools`).

## Review log

**2026-12-12, rebuild onto the rewritten main (`59740bc`)**

- `origin/main` was rewritten after this lane was cut. The old base `9e5111c` carried the obligations soft-knobs commit and the flat category-warning options; the new main nests the warning options under `stdlib.categories.warnings`, counts enabled tools (`usageTools`), keeps `unusedPaths` / `unusedWarnings` private, and exports the `stdlib.policy` helpers in the stable tier.
- Resolution: kept main's newer content in every conflicting file and replayed the six commits on top. The policy tests use `stdlib.policy` from the index; the category-warning option test reads `stdlib.categories.warnings`; `testPolicyOpenMessageSoftOnce` is not carried because the soft suffix assertion stays with the obligations spec (the implementation is in `stdlib/policy.nix` and main's policy tests cover the soft modes). The Background, tiers, REP-12/15, open questions and migration notes above were reconciled with the new trunk.
- The open-message docs paragraph no longer claims a public helper; one pre-existing harper lint in `docs/content/stdlib.md` (the pin cardinality wording) was fixed so the file could be committed.

**2026-12-11, Goldfish diff review (round 1)**

- P2 REP-11 tested only the `warnings` channel for `enable = false` → accepted: `testReportCanBeDisabled` now also asserts `enterShell` is clear.
- P2 REP-15 row grammar was wrong (`lib.fixedWidthString` right-aligns; there is no two-space separator) → accepted: the PRD, the OpenSpec spec and `specs/011-report` now describe two spaces, the id right-aligned in 32 columns, then the providers (one space when the id is 32+ chars).
- P2 REP-16 named a test that did not exist → accepted: the alignment assertion was split out as `testPolicyOpenMessageAlignment`.
- P3 the suite count was the pre-slice 397 and "green" contradicted the noted failure → accepted: 415 with the qualification (PRD and `specs/011-report`).
- P3 REP-01 did not pin the Generated files position → accepted: the golden inventory now includes a generated entry, so the expected text ends with that section.
- P3 REP-09 asserted the composite task only by presence → accepted: `enterHasCompositeOnce` counts the exact `Regenerate all with: …` line.
- P3 Q1 options were numbered `(a)`, `(b)`, `(3)` → accepted: `(a)`, `(b)`, or keep both channels (today).

**2026-12-12, EGM review (round 2)**

- B1 the "(LOCKED 2026-12-12 by Omer)" heading contradicted the DRAFT status, the "defer" sentence and REP-11 (which pins both channels) → accepted: the questions are PROPOSED again, each says whether it is implemented or would change REP-11/the code, and Q4 no longer claims the alias is callerless (it is pinned in `tests/unit/stdlib/api.nix` and called in `stdlib/private/devenv-modules.nix`).
- M2 stale trunk/evidence claims → accepted, but the numbers given here were wrong: the trunk, suite count and diff counts are corrected in the round-3 entry below.

**2026-12-12, EGM review (round 3)**

- M1 the `stdlib.policy` helpers are exported in the stable tier (`stdlib/default.nix`, `tests/unit/stdlib/api.nix`) and the tests use the index → corrected in the Background, tiers, migration row and the round-2 entry (the first correction said experimental; the second review showed `api.nix` lists them under `stablePaths`).
- M2 the soft wrap is implemented (`soft` argument, family modes, grace) and covered by main's policy tests → corrected in the Background, the REP-15 note and both specs; only the exactly once suffix assertion stays with the obligations spec.
- M3/M4 Background facts and the suite count re-measured at the branch head: merge-base `62d94f4`, `policy.nix` 414 lines (`openMessage` 258), `report.nix` 350, `reportModule` 412, `modulesFor` 139, suite 631/631.
- M5 `mode = "block"` runs `<script> --dry-run`: REP-08/REP-09, the trust boundary and `docs/content/stdlib.md` say so, and `testReportBlockModeDryRunsScript` pins it.
- m1-m5, m7 net-line counts re-measured; the matrix header is named; REP-02 maps to `testReportFormatOmitsEmptyGeneratedSection`; Q3/Q4/Q7 wording reconciled; Q1 names `testReportDefaultPrintsBothChannels`; the status says "reviewed three times".
