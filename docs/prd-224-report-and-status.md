# PRD: report and status

| Field | Value |
| --- | --- |
| Issue | [#224](https://github.com/devenv-stdlib/devenv-stdlib/issues/224) |
| Parent | [#203](https://github.com/devenv-stdlib/devenv-stdlib/issues/203) |
| Related | [#213](https://github.com/devenv-stdlib/devenv-stdlib/issues/213) public surface · [#215](https://github.com/devenv-stdlib/devenv-stdlib/issues/215) categories (warnings nesting) · [#217](https://github.com/devenv-stdlib/devenv-stdlib/issues/217) tasks · [#222](https://github.com/devenv-stdlib/devenv-stdlib/issues/222) generated files · [#223](https://github.com/devenv-stdlib/devenv-stdlib/issues/223) CI presets · [#225](https://github.com/devenv-stdlib/devenv-stdlib/issues/225) catalog · [#205](https://github.com/devenv-stdlib/devenv-stdlib/issues/205) migration notes |
| Status | **DRAFT** - not reviewed. No decision is locked until Omer locks it. |
| Trunk | `main` @ `9e5111c` |
| Version on the tree | `version = "1.0.1"`, `apiVersion = "1"` (`stdlib/version.nix`) |
| Wiki PRD | none yet; the Wiki has 203/213/214/215/216/336. This draft is the first #224 text. |
| Specs | `openspec/specs/report/spec.md` · `specs/011-report/spec.md` |

Legend: **PROPOSED** = written down and pinned by a test in this slice; still open for Omer to lock or change. **OPEN** = not decided, not implemented. **LOCKED elsewhere** = decided by an accepted PRD ([#203](https://github.com/devenv-stdlib/devenv-stdlib/issues/203), [#213](https://github.com/devenv-stdlib/devenv-stdlib/issues/213), [#215](https://github.com/devenv-stdlib/devenv-stdlib/issues/215)); this PRD does not reopen it.

## 1. Summary

The "status report" is the text a project sees after evaluation and on shell entry: the `stdlib status:` summary (presets, tools, linters, hooks, unused categories, CI matrix, generated files), the unused-category warnings, and the obligation failure/warning message. Today that surface has no written contract: there is no `report` spec, the summary is printed twice (an evaluation warning and an `enterShell` `printf`), the obligation message can crash on a long consumer id, and the category warning carries a trailing newline into the warning list.

This PRD writes the contract down (section order, inventory rules, matrix states, the read-only generated-file dry-run, the obligation message shape), pins it with numbered invariants each naming its test, fixes the two well-defined defects, and leaves the product choices (where the status prints, nesting of the warning options, promotion of helpers) as explicitly numbered open questions.

## 2. Background

**Today on `main`:**

- `stdlib/report.nix` (344 lines) is pure formatting and sink building: `inventory`, `formatReport` (aliased `mkEvalWarning`), `mkEnterShellSnippet`, `enabledHookNames`, `enabledTreefmtPrograms`, `matrixInventory`, `flattenPresetLeaves`, `flattenToolLeaves`, `logInventory`, `toolsNaviHint`, `formatGenerated`, `mkEnterShellGeneratedCheck`.
- The options are declared by the loader: `stdlib.report.enable` / `stdlib.report.enterShell` (booleans, both default `true`) in `stdlib/devenv.nix` (`presetOptions`, around line 357), and `stdlib.categoryWarnings.enable` / `stdlib.categoryWarnings.toolIndex` in `stdlib/category-warnings.nix` (`optionsModule`, line 123). `reportModule` (`stdlib/devenv.nix:602`) builds the inventory and writes `warnings = [ summary ]` and `enterShell = mkEnterShellSnippet inv`; `modulesFor` (line 681) registers `categoryWarnings.optionsModule`, `categoryWarnings.module`, `reportModule`.
- `stdlib/category-warnings.nix` (192 lines) decides which available language/service categories are unused (no enabled tool under the category prefix, no applied preset under the matching attrpath) and emits one warning string per path. It reads tools from `stdlib.categoryWarnings.toolIndex`, not from `config.tools`.
- `stdlib/policy.nix` (410 lines) resolves obligations and renders the open-id message in `openMessage` (line 258) for both the failing assertion and the soft warning. The megapack locks the soft wrap as **MSG-OBLIG-OPEN** ([#203](https://github.com/devenv-stdlib/devenv-stdlib/issues/203) Q5): reuse `openMessage`, wrap once, no second wording.
- `stdlib/log.nix` (81 lines) is the only logging API (`stdlib.log`), wrapping nix-log privately with an offline fallback. `NIX_LOG` gates the level.
- Tests: `tests/unit/stdlib/report.nix` (450 lines), `tests/unit/stdlib/category-warnings.nix` (311), `tests/unit/stdlib/policy.nix` (430), the API tier snapshot `tests/unit/stdlib/api.nix` and the option golden `tests/unit/surface.nix`.
- The #213 PRD's trust-boundary table states the after-state for this issue: "The status prints once and lists only what runs (#224)". Nothing in the code implements "prints once" today.

**Why now:** #224 is the last unowned piece of the #203 status surface. The report is what a consumer sees on every shell entry, so its shape is the public impression of the framework; today it is only tested in fragments.

## 3. Objective

One written status contract, enforced by tests, with the two defects closed and every product choice either locked elsewhere or listed as an open question.

Key results:

1. REP-01-REP-17 in `openspec/specs/report/spec.md` are covered by nix-unit tests; `specs/011-report/spec.md` mirrors them.
2. `policy.openMessage` never throws for any obligation id length, and a 32-char id keeps a separator before its providers.
3. The unused-category warning is one line (no trailing newline) and its text is pinned.
4. The main suite is green (397 tests; the lane's one pre-existing `testSurfaceOptionPaths` failure comes from the uncommitted `vcs/weave` files in the main worktree, not from this slice).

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
- Defer the product choices: printing once (Q1), warning-option nesting under `stdlib.categories.warnings` (Q2, owned by #215), listing disabled presets (Q3), the `mkEvalWarning` alias (Q4), helper promotion (Q5), enabled-tool usage (Q6), the `enable` default (Q7), and a copy-mode generated entry without `source` (Q8).

## 7. Release

- v1 of this slice: the contract specs + tests + the two fixes.
- Later: Q1-Q8 as Omer decides them; #215 owns the option nesting and the privacy of `unusedPaths` / `unusedWarnings`.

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
  stdlib.categoryWarnings.enable = true;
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
| `stdlib.categoryWarnings.*` helpers | experimental | Today flat; #215 moves them under `stdlib.categories.warnings` |
| options `stdlib.categoryWarnings.enable`, `.toolIndex` | experimental, migrating with #215 | Opt-out and optional tool inventory |
| `stdlib.policy.*` helpers | stable ([#213](https://github.com/devenv-stdlib/devenv-stdlib/issues/213)) | `openMessage` text is the locked **MSG-OBLIG-OPEN** body |
| `stdlib.log.*` | stable ([#213](https://github.com/devenv-stdlib/devenv-stdlib/issues/213)) | The only logging API |

#### Numbered invariants

Every id is a test in the main suite (`tests/unit/stdlib/...`) unless it names another file.

| # | Invariant | Enforcing test |
| --- | --- | --- |
| REP-01 | `formatReport` emits, in order: `stdlib status:`, Applied presets, Inert presets (triggered, not applied), Enabled tools, the navi hint, Enabled linters (treefmt), Enabled git-hooks / pre-commit, Unused available categories, Build matrix, Generated files. | `report.nix` → `testReportFormatSectionOrderGolden` |
| REP-02 | An empty section prints `<Title>: (none)`; the Generated files section is omitted when empty; the navi hint always follows Enabled tools. | `report.nix` → `testReportFormatSectionOrderGolden`, `testReportHintsNaviForToolUsage` |
| REP-03 | Preset inventory: applied = `result.applied`, inert = `triggered && !applied`, disabled = `!enable`; nested hub children are leaves; `strict` is never a leaf. | `report.nix` → `testReportInventoryListsHooksAndPresets`, `testFlattenPresetLeavesIncludesHubChildren`, `testReportInventoryPresetDisabled` |
| REP-04 | Tool inventory walks nested `tools.*`; a leaf is any attrs with a bool `enable`; the walk stops at a leaf (module internals under it are never listed); enabled ids are sorted. | `report.nix` → `testReportInventoryWalksNamespacedToolTrees`, `testReportToolInventoryStopsAtEnableLeaf` |
| REP-05 | Treefmt inventory = enabled `treefmt.config.programs` (skipping the obsolete `ruff` alias) ∪ `settings.formatter` entry names, sorted unique. | `linters.nix` → `testReportEnabledTreefmtPrograms`, `testReportEnabledTreefmtProgramsSkipsRuffAlias`, `testReportInventoryListsTreefmtFormatterEntries` |
| REP-06 | Hook inventory = sorted names of `git-hooks.hooks.<name>` with `enable = true`. | `report.nix` → `testReportFormatSectionOrderGolden` |
| REP-07 | Matrix: `null` → `Build matrix: (not available in this evaluator)`; empty → `Build matrix: empty (no-language-matrix)` + runners; otherwise one sorted line per **enabled** language with `/`-joined cell fields (os/implementation/python_version/channel/version/runtime) or `(enabled, no version rows)`, then runners. Disabled languages are omitted. | `report.nix` → `testReportFormatMatrixVariants` |
| REP-08 | Generated inventory normalizes `{path, task, script ?, source ?, mode ?}` with defaults `script = null`, `source = ""`, `mode = "copy"`; the summary lists `path ← task` only when non-empty. | `report.nix` → `testReportInventoryGeneratedDefaults`, `testReportFormatSectionOrderGolden` |
| REP-09 | The enterShell generated check is read-only: copy mode compares with `cmp -s <source> "$DEVENV_ROOT/<path>"`, ensure-newline mode checks the last byte with `tail -c1` and never compares against a source; it names the per-file task when stale, the composite `stdlib:update-generated` once, and says up to date otherwise. | `report.nix` → `testReportGeneratedFilesDryRunOnEnterShell`, `testReportEnsureNewlineDryRunDoesNotCmpSource`, `testReportEnterShellDryRunIsReadOnly` |
| REP-10 | The enterShell snippet prints the summary inside single quotes and escapes every `'` as `'\''`. | `report.nix` → `testReportEnterShellEscapesSingleQuotes` |
| REP-11 | `stdlib.report.enable = false` removes the summary from both `warnings` and `enterShell`; `stdlib.report.enterShell = false` removes it from `enterShell` only. | `report.nix` → `testReportCanBeDisabled`, `testReportEnterShellCanBeDisabled` |
| REP-12 | Unused-category warnings: only available categories; cleared by an applied preset under the matching attrpath prefix or an enabled tool under the category prefix; any-of sibling usage counts; services use `services.<id>`; `stdlib.categoryWarnings.enable = false` clears the module warnings. | `category-warnings.nix` → `testCategoryWarningsWhenLanguageAvailableUnused`, `testCategoryWarningsClearedByAppliedPreset`, `testCategoryWarningsClearedByEnabledTool`, `testCategoryWarningsSharedJsTsLintClearsTypescriptLinters`, `testCategoryWarningsServiceUnused`, `testCategoryWarningsOptOutModule` |
| REP-13 | The unused-category warning is exactly `category <path>: available but unused (no enabled tool or applied preset under this category)` - one line, no trailing newline. | `category-warnings.nix` → `testCategoryWarningsWarningText` |
| REP-14 | Prefix matching is segment-wise: `lang.python` matches `lang.python` and `lang.python.linters`, not `lang.pythonx`; `python` matches `python.lint.ruff`, not `pythonista`. | `category-warnings.nix` → `testCategoryWarningsPrefixesAreSegmentWise` |
| REP-15 | `openMessage`: header `devenv-stdlib: <n> obligation(s) is/are open.` (singular at 1); the soft suffix `(stdlib.policy is soft: warning, not error)` appears once; each row is `  <id padded>  <providers>` or `(no framework provider)`; action hints follow. | `policy.nix` → `testPolicyOpenMessageShape`, `testPolicyOpenMessageSoftOnce` |
| REP-16 | `openMessage` never throws for any id length (consumer extra ids); a 32-char id keeps at least one space before its providers; short ids keep the 32-column alignment. | `policy.nix` → `testPolicyOpenMessageLongIdDoesNotThrow`, `testPolicyOpenMessageAlignment` |
| REP-17 | `stdlib.log` is the only logging API; in nix-unit it uses the offline fallback (`usingNixLog = false`) with the same function surface. | `report.nix` → `testStdlibLogApiSurface` |

#### Defects fixed in this slice (PROPOSED)

1. `policy.openMessage` used `lib.fixedWidthString 32 " " entry.id`, which throws for an id longer than 32 chars. Consumer extra obligation ids have no length limit, so the failure message itself failed. Fixed by padding only when the id is shorter and keeping one space otherwise. The longest pin id is 27 (`hygiene.trailing-whitespace`), so pin output is unchanged.
2. `categoryWarnings.mkWarning` ended with a newline, so every warning in the module `warnings` list carried a blank line. Fixed to one line.

#### Open product questions (not implemented)

- **Q1 - print once.** The #213 PRD names "prints once" as the after-state. Options: (a) enterShell only, warning suppressed while `enterShell = true` (keeps the generated dry-run; recommended); (b) evaluation warning only (visible to `devenv eval`/CI, but loses the enterShell dry-run); (3) keep both channels. No choice is locked.
- **Q2 - nesting.** `stdlib.categoryWarnings.*` vs `stdlib.categories.warnings.*` is #215's (LOCKED there: nest). This PRD keeps the flat name until #215 lands.
- **Q3 - disabled presets.** `inventory.presets.disabled` is computed and never printed. Print it or delete the field?
- **Q4 - `mkEvalWarning`.** It is an alias of `formatReport`; delete it (experimental path) or keep it for callers?
- **Q5 - promotion.** Should any `stdlib.report.*` helper move to the stable tier? Proposed: no in v1 (no consumer caller).
- **Q6 - enabled-tool usage.** `stdlib.categoryWarnings.toolIndex` is not filled by the loader, so `tools.ruff.enable = true` alone does not clear an unused-category warning today. #215's `usageTools` owns the fix; this PRD does not duplicate it.
- **Q7 - default.** `stdlib.report.enable` stays `true` by default?
- **Q8 - generated entry without source.** A `mode = "copy"` entry with the default `source = ""` always reports stale. Reject it at option level or skip it?

### 3. Trust boundary

| Axis | Today | After this PRD |
| --- | --- | --- |
| Installs (pin type) | A flake pin (the `lib` output). The report adds no package. | Same |
| Executes | Nix evaluation. `enterShell` runs one Nix-built `printf` plus the generated dry-run (`cmp`, `tail`, `tr`, `wc`); no wrapper script, no network, no IFD. | Same; the dry-run stays read-only (REP-09) |
| Writes | Evaluation and `enterShell` write nothing. Tasks write when the user runs them: `stdlib:update-generated` (all tracked generated files) and `ci:update-*` (`.github/workflows/*.yml`). | Same |
| `$HOME` | Nothing in the report path. | Same |
| Network | None at evaluation; the link checker and the scheduled advisory scan are other leaves. | Same |
| Tokens / permissions | None to evaluate or report. Generated workflows declare their own (#223). | Same |
| CI cost | The existing `unit-tests` cell. | More cases in the same cell; no new cell |

### 4. Dogfood proof and deletions

**Call site in this repository:** `modules/devenv.nix` imports `(stdlib.devenv.load { presets = [ ../bundle ]; })`; `bundle/project/baseline.nix` turns on the project composition, and the CI presets under `bundle/ci/` are the ones that set `stdlib.markers.ciMatrix` and `stdlib.generated`. The status is read from the same loader a consumer uses.

**Proof:** the report tests evaluate the published loader against the mock framework (`tests/lib/mock-framework.nix`), and this repo's own `devenv shell` prints the same sections. The generated dry-run is exercised by `presets/ci/github_actions/*/tests/unit/workflow.nix` on the generator side and by `tests/unit/stdlib/report.nix` on the formatter side.

**Deletions:** none required. Candidates are Q3 (`presets.disabled`) and Q4 (`mkEvalWarning`), both OPEN.

**Net line change:** code and tests +450/−4 across 5 tracked files (`git diff --shortstat` at the time of writing: 441 test lines, 9 code lines). Docs add 4 lines in `docs/content/stdlib.md`; the PRD, the OpenSpec spec and the Spec Kit spec are new files.

### 5. Migration and stability

| Topic | Rule |
| --- | --- |
| `apiVersion` | No break: no exported path is removed and no option is renamed. The long-id padding and the warning newline are fixes to experimental output; the `openMessage` body is a locked message (MSG-OBLIG-OPEN) whose text is unchanged for every existing id. |
| Old path to new path | None for `stdlib.report.*` and `stdlib.policy.*`. `stdlib.categoryWarnings.*` moves under `stdlib.categories.warnings.*` when #215 lands (LOCKED there); `unusedPaths` / `unusedWarnings` leave the public attrset then (#215 decision 5a). |
| Notes for #205 | No consumer action. Mention that the report remains experimental and that the categories warning options are migrating with #215. If Q1 or Q3/Q4 are accepted later, the migration notes mention the removed duplicate print / alias. |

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
| Printing the status once, option nesting, disabled-preset listing, alias deletion, helper promotion | OPEN Q1-Q8 in this PRD |

## 7. Assumptions and open questions

- **A1** `[⏳ ACK]`: "prints once" is the intended after-state because the #213 PRD says so, but the channel (enterShell vs warning) is a product choice; not implemented. Scheduled: Omer decides Q1.
- **A2** `[⏳ ACK]`: the unit runner used here is a nix-unit-compatible evaluator, not the nix-unit binary; equality semantics match (deep equality of `expr` and `expected`).
- **Q1-Q8**: see section 2 of the template.

## Review log

**2026-12-11, initial draft (this slice)**

- No Goldfish review yet at the time of writing; the review is appended after the diff review.
