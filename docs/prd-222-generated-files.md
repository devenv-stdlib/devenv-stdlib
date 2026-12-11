# PRD: generated files

| Field | Value |
| --- | --- |
| Issue | [#222](https://github.com/devenv-stdlib/devenv-stdlib/issues/222) |
| Parent | [#203](https://github.com/devenv-stdlib/devenv-stdlib/issues/203) |
| Related | [#213](https://github.com/devenv-stdlib/devenv-stdlib/issues/213) public surface · [#217](https://github.com/devenv-stdlib/devenv-stdlib/issues/217) tasks · [#223](https://github.com/devenv-stdlib/devenv-stdlib/issues/223) CI presets · [#224](https://github.com/devenv-stdlib/devenv-stdlib/issues/224) report · [#205](https://github.com/devenv-stdlib/devenv-stdlib/issues/205) migration notes |
| Status | **DRAFT** - not reviewed. No decision is locked until Omer locks it. |
| Trunk | `main` @ `9e5111c` |
| Version on tree | `version = "1.0.1"`, `apiVersion = "1"` (`stdlib/version.nix`) |
| Wiki PRD | none yet; the Wiki has 203/213/214/215/216/336. This draft is the first #222 text. |
| Specs | `openspec/specs/generated-files/spec.md` · `specs/012-generated-files/spec.md` |

Legend: **PROPOSED** = implemented in this slice and pinned by a test, still open for Omer to lock or change. **OPEN** = not decided, not implemented. **LOCKED elsewhere** = decided by an accepted PRD ([#203](https://github.com/devenv-stdlib/devenv-stdlib/issues/203), [#213](https://github.com/devenv-stdlib/devenv-stdlib/issues/213), [#215](https://github.com/devenv-stdlib/devenv-stdlib/issues/215)); this PRD does not reopen it.

## 1. Summary

The generated-file registry: `stdlib.generated`, the per-file writers (`stdlib.generate.mkSyncFileExec`, `mkEnsureTrailingNewlineExec`), the aggregate `stdlib:update-generated` task, and the read-only enterShell dry-run that the status report prints. CI presets (`ci.github_actions.*`), the gitignore generator (#356) and future generators register one entry each; this PRD writes down the contract they share, fixes the writer defects the contract exposes, and leaves the product choices explicitly open.

## 2. Background

**Today on `main`:**

- `stdlib/generate.nix` (86 lines): `ensureTrailingNewline`, `parseDryRun`, `mkSyncFileExec` (copy `source` over `$DEVENV_ROOT/<path>` when bytes differ, `--dry-run` compares only) and `mkEnsureTrailingNewlineExec` (keep contents, append a missing trailing newline). Exported as `stdlib.generate` (`stdlib/default.nix`), stable in `tests/unit/stdlib/api.nix`.
- `stdlib/devenv.nix`: the `generatedFileType` submodule (`path`, `task`, `script`, `source`, `mode = copy | ensure-newline`), the `stdlib.generated` option in `presetOptions`, `generatedTasksModule` (the `stdlib:update-generated` task runs each entry's `script "$@"` in order) and `reportModule` (inventory + enterShell dry-run). `generatedTasksModule` is registered by `modulesFor` beside the catalog modules.
- `stdlib/report.nix`: `inventory` normalizes each entry (`script` defaults to null, `source` to `""`, `mode` to `copy`), `formatGenerated` prints `path ← task`, `mkEnterShellGeneratedCheck` prints a stale hint per file and names `stdlib:update-generated`. Copy mode compares source bytes with `cmp`; ensure-newline mode checks the last byte. Block mode (the writer's own `--dry-run`) arrives with #356.
- Entries on `main`: `presets/ci/github_actions/{language-matrix,anti-slop,pr-metrics,aletheore,advisories}.nix`. The dogfood bundle (`bundle/ci/dogfood.nix`) enables all five, so this repo's own shell has five entries behind `stdlib:update-generated`.
- Tests: `tests/unit/stdlib/generate.nix` (string containment only), `tests/unit/stdlib/report.nix` (generated sections and modes), `tests/unit/surface.nix` (option paths, task name), `tests/unit/stdlib/api.nix` (tiers).
- Docs: `docs/content/stdlib.md` (status report), `docs/content/contributing.md` (generated-files table), `docs/content/{architecture,bootstrap,ci}.md`.

**Why now:** every CI preset and every future generator (#356, #223) depends on this registry, and the contract exists only as scattered code. Probing the writers in this slice found that the ensure-newline writer emits **invalid shell** (`]\n; then`; `bash -n` fails), so no consumer can run it; that a written file ends up mode 0600 because `mktemp` starts there; and that positional arguments are silently ignored.

## 3. Objective

One written contract for `stdlib.generated`, both writers correct and covered by executable tests, and every product choice either locked elsewhere or listed as an open question.

Key results:

1. GEN-01..GEN-13 in `openspec/specs/generated-files/spec.md`, each naming its enforcing test; `specs/012-generated-files/spec.md` mirrors them.
2. Both writers are valid shell and pass a BATS suite that runs them against a scratch root (write, idempotence, dry-run, mode, argument rejection).
3. Duplicate paths are rejected with a named assertion; the main suite is green apart from the pre-existing `testSurfaceOptionPaths` failure (uncommitted `vcs/weave` files in the main worktree, not carried into this lane).

## 4. Market segments

- **Pin consumers**: teams that enable a CI preset and run `stdlib:update-generated` (or read the stale hint).
- **Preset and tool authors**: generators that register an entry (CI presets, the gitignore generator, future debtmap/mise-style writers).
- **This repository**: dogfoods all five CI entries.

## 5. Value propositions

**Pin consumers**

- Who: enables `ci.github_actions.*` and commits the workflow files.
- Why: a stale workflow is silent until CI runs the old file; the writer is the only thing that keeps the committed file and the Nix-generated text in sync.
- What before: `ensure-newline` entries are broken (the script does not parse), a regenerated workflow loses its read bits, and `--dry-run` is undocumented.
- How: the writer contract is pinned (GEN-05..GEN-10) and the dry-run command is documented.
- What after: `devenv tasks run stdlib:update-generated -- --dry-run` is a safe check; the same task writes the same bytes back and a second run says `up to date`.
- Alternatives: per-preset `ci:update-*` tasks only. We keep both: the per-file task is the label the status report prints, the composite task is the documented "regenerate everything".

**Preset author**

- Who: writes a generator that owns one tracked file.
- Why: the registry's defaults are traps (a copy entry with no source is stale forever; a second entry for the same path races the first).
- How: the option shape and the validation are written (GEN-01..GEN-04) and tested.
- What after: a broken entry fails with a message that names the path, not a perpetual stale hint.

**This repository**

Follows the consumer path: `bundle/ci/dogfood.nix` enables the five CI presets, `modules/devenv.nix` loads the catalog, and `devenv shell` prints the same stale hints.

## 6. Solution

### 6.1 What this slice changes

- `stdlib/generate.nix`: the ensure-newline guard becomes a shell function (`dest_has_trailing_newline`), so the generated script parses; both writers preserve the target's mode (existing mode, or the umask mode for a new file) instead of `mktemp`'s 0600; both reject positional arguments with exit 2; an empty file counts as up to date in ensure-newline mode; a copy entry with no source fails with `no source for <path>` instead of reporting stale forever.
- `stdlib/devenv.nix`: `path` is checked to be relative (non-empty, no leading `/`, no `..` segment); a duplicate path is a named failed assertion in `stdlib:update-generated`'s module; the option description documents dry-run, one-entry-per-path and the copy/source rule.
- Tests: `tests/unit/stdlib/generate.nix` extended; new `tests/generate-writers.bats` runs both writers for real; `tests/unit/stdlib/presets-devenv.nix` covers the path check, duplicate path and argument forwarding.
- Docs: `docs/content/stdlib.md` gains a Generated files section; `docs/content/contributing.md` names the composite dry-run.

### 6.2 What this slice does not decide

Mode `block` (#356), the tier of the option surface (Q1), the enterShell staleness source per mode (Q2), whether `task` is derived from `script` (Q3), entry ordering as a contract (Q5), and ensure-newline on a missing file (Q6). See the open questions.

## 7. Release

- v1 of this slice: PRD + specs + writer fixes + option validation + tests + docs.
- Later: Q1-Q6 when Omer decides them; #356 owns block mode; #205 carries the migration note.

---

## Issue template (required)

### 1. Consumer outcome and touchpoint

**Outcome:** a consumer enables a CI preset (or any stdlib generator), sees exactly which tracked files are stale on shell entry, and regenerates them with one documented command that is safe to dry-run, writes only changed bytes, keeps file modes, and fails loudly on a misconfigured entry.

**Touchpoint:** `devenv.nix` through the pin's `lib`, and the shell it enters. Copy-paste:

```nix
# devenv.nix
{ inputs, ... }:
let
  stdlib = inputs.devenv-stdlib.lib;
in
{
  imports = [ (stdlib.devenv.load { presets = [ ./presets ]; tools = [ ./tools ]; }) ];

  presets.ci.github_actions.language-matrix.enable = true; # registers .github/workflows/test.yml
  # stdlib.report.enable / stdlib.report.enterShell are true by default.
}
```

What the shell prints when the file is stale (shape, abbreviated):

```text
Generated files (devenv tasks run stdlib:update-generated):
  - .github/workflows/test.yml ← ci:update-language-matrix
Generated files need update:
  - .github/workflows/test.yml is stale — run: devenv tasks run ci:update-language-matrix
Regenerate all with: devenv tasks run stdlib:update-generated
```

The safe check and the write:

```bash
devenv tasks run stdlib:update-generated -- --dry-run   # compares only, exits non-zero on stale
devenv tasks run stdlib:update-generated                # writes and commits
```

### 2. Public contract

#### Attrpaths and tiers

| Attrpath | Tier (PROPOSED) | Meaning |
| --- | --- | --- |
| `stdlib.generate.mkSyncFileExec` | stable (today) | Copy writer: `{ storePath, relPath } → shell`. |
| `stdlib.generate.mkEnsureTrailingNewlineExec` | stable (today) | Newline writer: `{ relPath } → shell`. |
| `stdlib.generate.ensureTrailingNewline` | stable (today) | Add `\n` unless empty or already terminated. |
| `stdlib.generated` (`stdlib.generated.*.{path,task,script,source,mode}`) | experimental (PROPOSED) | The registry, reached through `stdlib.devenv.load`. Same tier as `stdlib.report.*` (#224). |
| `stdlib:update-generated` task | experimental (PROPOSED) | The aggregate writer. |
| `mode = "block"` | reserved, owned by #356 | Not on this tree; the enum grows with that lane. |

#### Numbered invariants

| # | Invariant | Enforcing test |
| --- | --- | --- |
| GEN-01 | `path` is relative to `DEVENV_ROOT`: non-empty, no leading `/`, no `..` segment. | `presets-devenv.nix` → `testGeneratedPathStaysUnderTheRoot` |
| GEN-02 | One entry per path. A duplicate is a failed assertion `stdlib.generated: duplicate path <p>: one entry per file`. | `presets-devenv.nix` → `testGeneratedRejectsDuplicatePath` |
| GEN-03 | A copy entry needs a source. The copy writer fails with `no source for <path>` instead of reporting stale forever. | `generate-writers.bats` → "copy writer without a source fails instead of reporting stale forever" |
| GEN-04 | `stdlib:update-generated` runs each entry's script in order, forwards its arguments, and exits non-zero if any writer failed. | `presets-devenv.nix` → `testUpdateGeneratedTaskForwardsArguments`; `surface.nix` → `testSurfaceTaskNames` |
| GEN-05 | Writers accept `--dry-run` and `DEVENV_STDLIB_DRY_RUN=1`: compare only, exit 1 when stale, never write. | `generate.nix` → `testGenerateSyncFileExecHonorsDryRun`, `testGenerateEnsureNewlineExecHonorsDryRun`; `generate-writers.bats` → both dry-run tests |
| GEN-06 | Writers reject any other option or a positional argument with exit 2 before writing. | `generate.nix` → `testGenerateWritersRejectUnknownArguments`; `generate-writers.bats` → "rejects an unknown option and a positional argument" |
| GEN-07 | The copy writer is idempotent and compares bytes (newline-only differences are drift). | `generate-writers.bats` → "copy writer writes, then is idempotent"; `generate.nix` → `testGenerateSyncFileExecHonorsDryRun` (`cmp -s`) |
| GEN-08 | The newline writer only appends a missing trailing newline; an empty file is up to date; a missing file is `missing` in write mode and `stale` in dry-run. | `generate-writers.bats` → the three ensure-newline tests; `generate.nix` → `testGenerateEnsureNewlineEmptyFileIsUpToDate` |
| GEN-09 | Writers preserve the target's mode; a new file gets the umask mode, never `mktemp`'s 0600. | `generate-writers.bats` → both mode tests; `generate.nix` → `testGenerateWritersPreserveTargetMode` |
| GEN-10 | Both writer scripts are valid shell (no line starts with `;` from a spliced fragment). | `generate.nix` → `testGenerateWritersAreValidShell`; `generate-writers.bats` setup runs `bash -n` |
| GEN-11 | `mode` is `copy` (default) or `ensure-newline` on this tree; the inventory normalizes a missing mode to `copy`. `block` is added by #356. | `report.nix` → `testReportEnsureNewlineDryRunDoesNotCmpSource` |
| GEN-12 | `enterShell` never writes a generated file: it dry-runs and names the task. | `report.nix` → `testReportGeneratedFilesDryRunOnEnterShell`, `testMockCiLanguageMatrixPresetOwnsWorkflow` (`enterWritesMatrix = false`) |
| GEN-13 | `stdlib.generate.*` stays stable; the `stdlib.generated` option surface and `stdlib:update-generated` stay experimental in v1. | `api.nix` → `testStdlibApiPaths`; `surface.nix` → `testSurfaceOptionPaths` |

#### Defects fixed in this slice (PROPOSED)

1. **P0, ensure-newline emits invalid shell.** `destHasTrailingNewline` is a multi-line fragment ending in `]`; it was interpolated before `; then`, so the script is `]\n; then` and `bash -n` fails. It is now a shell function. No consumer could have run this writer, so no behavior regresses.
2. **P1, written files lose their mode.** `mktemp` creates 0600 and `mv` keeps it, so every regenerated workflow became 0600. Both writers now `chmod --reference` an existing target, or `chmod` the umask mode for a new one.
3. **P2, duplicate paths.** Two entries for one path made the composite task write the file twice with different bodies. A named failed assertion rejects it.
4. **P2, sourceless copy entries.** A copy entry with the default `source = ""` reported stale forever. The writer now fails with a message that names the entry.
5. **P3, silent positional arguments.** `parseDryRun` only rejected `-*`; `foo` was ignored. It now exits 2.

#### Open product questions (not implemented)

- **Q1 - tier.** Do `stdlib.generated` and `stdlib:update-generated` stay experimental after this PRD, or move to stable? #224 owns the same question for `stdlib.report.*`; #213 owns the surface rule. This PRD proposes experimental in v1.
- **Q2 - one staleness source.** Copy mode compares source bytes in `enterShell`, ensure-newline checks the last byte, block mode (#356) runs the writer's `--dry-run`. Should every mode run its writer with `--dry-run` instead? Today each mode does the cheapest correct check.
- **Q3 - `task` vs `script`.** `task` is a label the report prints and `script` is the command; both are required. Should `task` default to the script name (or `script` default to `task`)?
- **Q4 - block mode.** The contract of `mode = "block"` (markers, preservation, dry-run) belongs to #356. This PRD only reserves the enum value.
- **Q5 - ordering.** Entries run in the order the option merges them. Is that order a contract (so a preset can depend on another's writer running first), or should writers be independent?
- **Q6 - ensure-newline on a missing file.** Today it fails (`missing`). Should it create the file with one newline instead?
- **Q7 - source drift.** Copy mode compares against `source`, but `script` could write something else (the two are not checked to agree). Is that an author error to assert, or out of scope?

### 3. Trust boundary

| Axis | Today | After this PRD |
| --- | --- | --- |
| Installs (pin type) | A flake pin; generated entries add no package. Preset tools install when enabled. | Same |
| Executes | Writers run only when a user runs `devenv tasks run` (or a task edge runs them); `enterShell` runs them with `--dry-run` only. | Same; dry-run is documented and tested |
| Writes | Writers write tracked files under `$DEVENV_ROOT` (`path` is now checked to stay there); `enterShell` writes nothing | Same, with the path check |
| `$HOME` | Nothing | Nothing |
| Network | None at evaluation; a writer may fetch when run (advisories' scan is a separate script, not the writer) | Same |
| Tokens / permissions | None to evaluate; generated workflows declare their own | Same |

### 4. Dogfood proof and deletions

Call site in this repo: `modules/devenv.nix` loads the catalog through `lib.devenv.load { presets = [ ../bundle ]; }`; `bundle/ci/dogfood.nix` enables the five CI presets, so the dogfood shell registers `stdlib:update-generated` with five entries and the status report lists the five workflow files.

Deletions: none. This slice edits the writers and the option type; no file or preset is removed.

### 5. Migration and stability

| Topic | Rule |
| --- | --- |
| `apiVersion` | No break planned: no exported attrpath is removed or renamed. The tightened `path` check and the duplicate-path assertion can turn a previously accepted (but broken at task time) configuration into an evaluation error; that is a fix, not a break. |
| Old path to new path | None. `stdlib.generate.*` keeps its names; `stdlib.generated` keeps its fields. |
| Notes for #205 | Mention: `path` must be relative (no absolute path, no `..`), duplicate paths are rejected, copy entries need a source, written files keep their mode, and `--dry-run` is the documented check. |

### 6. CI cost and non-goals

Added cost: unit tests only. One new BATS file (11 tests) runs inside the existing `devenv:test-devenv-bats` job; no new matrix cells, runners or minutes. nix-unit gains seven tests in existing files.

Non-goals, deferred by number:

| Deferred | Issue |
| --- | --- |
| CI preset workflow content and their `ci:update-*` writers | #223 |
| Status report text and section contract | #224 |
| Migration notes | #205 |
| Tool catalog and non-Nix pins | #225 |
| Block mode and the gitignore generator's entry | #356 |
| Task export/compose helpers behind the per-file tasks | #217 |

## 7. Assumptions and open questions

ASSUMPTION A1 (`[⚠️ UNVERIFIED]`): a devenv task's `exec` runs with `$DEVENV_ROOT` set and `script` names resolve on the task PATH. Inferred from every shipped preset and from `docs/content`; no offline devenv source was read.

ASSUMPTION A2 (`[⏳ ACK]`): the new-file mode in a writer is `0666 & ~umask`, as a plain redirection would create it. Covered by a BATS test under the suite's umask; a runner with an exotic umask only changes the expected bits.

OPEN Q1-Q7 above.
