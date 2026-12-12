# PRD: tasks

| Field | Value |
| --- | --- |
| Issue | [#217](https://github.com/devenv-stdlib/devenv-stdlib/issues/217) |
| Parent | [#203](https://github.com/devenv-stdlib/devenv-stdlib/issues/203) |
| Related | [#180](https://github.com/devenv-stdlib/devenv-stdlib/issues/180), [#184](https://github.com/devenv-stdlib/devenv-stdlib/issues/184) |
| Status | **DRAFT** - not reviewed. No decision is locked until Omer locks it. |
| Trunk | `main` @ `77ac7e3` |
| Version on the tree | `version = "1.0.1"`, `apiVersion = "1"` (see `stdlib/version.nix`) |
| Wiki PRD | none yet; the Wiki has 213/214/215/216/336. This draft is the first #217 text. |

Legend: **PROPOSED** = implemented in this slice and enforced by a test, still open for Omer to lock or change. **OPEN** = not decided, not implemented. No product decision is LOCKED yet.

## 1. Summary

Tasks and workflows that tools and presets export: a tool declares task leaves, a preset exports them into the devenv task graph and composes before/after edges around an anchor. This PRD fixes the contract, closes the two defects the code carries (#180 double definition, #184 nested-ref leak), and marks what stays open.

## 2. Background

- Tools declare `tasks` on the `mkTool` spec (`stdlib/tool.nix`), lowered as `<tool>:<leaf>` when the tool is enabled and the host has `options.tasks` (`stdlib/tasks.nix`, `applyLocal`).
- Presets may `exportTasks` (tool refs) and `workflows` (`{ around; before?; after? }`) - `applyPreset` in `stdlib/private/devenv-modules.nix` lowers both and merges them.
- #180: a preset that enables a tool **and** exports the same tool defines `tasks.<id>` twice; list edges (`before`/`after`) concatenate and duplicate.
- #184: `refsFromSpecs` merges nested refs with `lib.recursiveUpdate`; a child tool named `tasks` (or `name`, `path`) merges into the parent ref's payload, so exporting the parent lowers invalid task bodies. No shipped tool has such a child today.
- Dogfood: `presets/examples/rust-mbx-cache.nix` composes mr-boxington around `rust:build` and documents the #180 hazard. Cache presets include their tool and never export it (single definition).
- Tests: `tests/unit/stdlib/tasks.nix`, `tests/unit/stdlib/presets-devenv.nix`, `tests/unit/stdlib/tools.nix`; no surface golden changes (the ref shape stays inside the experimental payload).

## 3. Objective

One contract for tool/preset task export, two defects closed, and no new scope without a test.

Key results:

1. #184 has regression tests that fail on `main`; #180 has one (the conflicting override) and its edge-dedupe residual is OPEN Q1.
2. `exportTasks`/`workflows` have documented invariants, each naming its test.
3. `stdlib.tasks.*` tier is decided (stays experimental or is promoted).

## 4. Market segment(s)

- **Preset author**: composes a tool's tasks into a workflow (rust-mbx-cache shape).
- **Tool author**: declares task leaves once and gets them lowered on enable.
- **This repository**: dogfoods both.

## 5. Value proposition(s)

**Preset author**

- Who: writes thin presets that wire tools into workflows.
- Why: today a second definition of the same task silently duplicates edges (#180), and a nested ref can corrupt an export (#184).
- What before: read the code, avoid the trap by convention.
- How: one source per task body, a reserved ref payload, and tests.
- What after: export + enable is safe; nested refs cannot corrupt exports.
- Alternatives: document "don't do that" only. We win because a test enforces it.

## 6. Solution

### 6.1 Contract (PROPOSED, see section 2 of the template for the full table)

- Tool leaves: `tasks` on `mkTool`, lowered as `<tool>:<leaf>`.
- Preset export: `exportTasks` items and `workflows` entries as today.
- One body source: exported bodies are default priority; the enabled tool lowers at normal priority; exported and composed edges merge before the defaults are applied.

Taken in this slice (PROPOSED): the five contract pieces (ids and host gate; export item shapes; workflow merge; one body source; reserved `_ref` payload). Open: the #180 residual (cross-source edge dedupe), an opaque ref payload, tier promotion, path-based spec resolution, scope with #222/#223/#224, qualified `only`, dangling anchors/cycles (section 7).

## 7. Release

- v1 of this slice: contract + #180 + #184 fixes with tests.
- Later: open items in section 7 of the template.

---

## Issue template (required)

### 1. Consumer outcome and touchpoint

**Outcome:** a preset author exports a tool's tasks and composes edges around an anchor; the result is one definition per task body with no duplicated edges, even when the preset also enables the tool, and even when the tool tree has a nested tool named `tasks`.

**Touchpoint:** a preset file (`presets/<category>/<name>.nix`) loaded through `consumer-flake.nix.example`. From the example on `main`:

```nix
{
  description = "example-monorepo (devenv-stdlib consumer)";

  inputs = {
    devenv-stdlib.url = "github:devenv-stdlib/devenv-stdlib/<tag-or-sha>";
    nixpkgs.follows = "devenv-stdlib/nixpkgs";
  };

  outputs =
    inputs:
    let
      stdlib = inputs.devenv-stdlib.stdlib;
      framework = inputs.devenv-stdlib;
    in
    {
      devenvModules = stdlib.devenv.load {
        presets = [
          "${framework}/presets/python"
          "${framework}/presets/rust"
          "${framework}/presets/ci"
        ];
        tools = [ "${framework}/tools" ];
      };
    };
}
```

After (target shape, unchanged by this PRD except the existing #213 rename to `lib`):

```nix
# presets/acme/workflow.nix: the consumer's own preset
{ tools, ... }:
{
  tools = [ tools.cache.mr-boxington ];
  workflows = [
    {
      around = "rust:build";
      before = [ "mr-boxington:doctor" ];
      after = [ "mr-boxington:gc" ];
    }
  ];
}
```

```nix
# devenv.nix
{
  presets.acme.workflow.enable = true;
}
```

### 2. Public contract

#### Attrpaths and tiers

| Attrpath | Tier (PROPOSED) | Meaning |
| --- | --- | --- |
| `stdlib.tasks.*` | experimental (today; #213 rule) | Helpers in `stdlib/tasks.nix`; promote only by this PRD's later revision |
| `stdlib.mkTool.tasks` | experimental | Same helpers, reachable from `tool.nix` |
| Tool field `tasks` | experimental | Attrset or `moduleArgs -> attrset` of leaves |
| Preset field `exportTasks` | experimental | List of tool refs / `{ tool; only? }` / `{ name; only? }` / string |
| Preset field `workflows` | experimental | List of `{ around; before?; after? }` |
| `options.tasks` host gate | stable (devenv-owned) | Tasks are emitted only when the host declares the option |

#### Numbered invariants

| # | Invariant | Enforcing test |
| --- | --- | --- |
| T1 | A tool's leaves are `<tool>:<leaf>`, lowered only when enabled and the host has `options.tasks` | `tests/unit/stdlib/tasks.nix` → `testLowerQualifiesAndResolvesFunction`, `testApplyLocalSkipsTaskLowerWithoutHostTasks`, `testApplyLocalDisabledToolSkipsTasks` |
| T2 | A `tasks` declaration that is a function is resolved with the module args before leaves are listed | `testRefsFromSpecsResolvesFunction`, `testLowerQualifiesAndResolvesFunction` |
| T3 | Export accepts a tool-ref, `{ tool; only? }`, `{ name; only? }` and a string; an unknown tool is a load error | `testExportMockCpuTasks`, `testExportToolRefWithoutDiscoveredRoots`, `testExportUnknownToolIsRejected` |
| T4 | Workflow before/after edges merge across entries and with exported bodies, deduped within one preset | `testComposeBeforeAfterEdges`, `testWorkflowsMergesEdgesAcrossEntries`, `testMergeEdgesPreservesExportedOrdering` |
| T5 (#180) | A preset that enables a tool and exports it yields one body per task; the tool's body wins over the exported default | `tests/unit/stdlib/presets-devenv.nix` → `testMockExportAndEnableShareOneTaskBody` |
| T6 (#184) | A nested tool named `tasks`/`name`/`path` cannot corrupt a parent ref's exported tasks; `_ref` is reserved | `tests/unit/stdlib/tasks.nix` → `testRefsFromSpecsKeepsParentPayloadWithTasksChild`, `testRefsFromSpecsRejectsReservedRefSegment` |
| T7 | A category ref is rejected (the message names the leaves; checked by hand) | `testExportCategoryRefIsRejected` |
| T8 | Every accepted export item shape normalizes to the same record | `testNormalizeExportShapes` |
| T9 | An unknown tool is rejected; `only` without a match is empty; empty workflows are empty | `testExportUnknownToolIsRejected`, `testExportOnlyWithoutMatchIsEmpty`, `testWorkflowsEmptyIsEmpty` |

#### #180 behavior (PROPOSED, implemented and tested in this slice)

Exported task bodies are **default priority** (`lib.mkDefault` per field) and the enabled tool's auto-lowered body is **normal priority**. Workflow edges are merged with the exported body first (`mergeEdges`), so a workflow edge on an exported task unions with the exported edges rather than replacing them. Edges composed around a task the preset does not export keep normal priority, because they may target a devenv task whose own definition would drop a default edge. This needs no read of `config.tools.<name>.enable` inside `taskConfig`, so the cycle documented in `devenv-modules.nix` is not re-entered.

Residual (OPEN): when the enabled tool and a workflow both declare the same list field on the same task, the tool's normal definition still wins and the workflow edge is dropped for that field; and two presets that export the same task both define it at default priority, so list edges can still concatenate while `exec` (a string) is a hard merge conflict when the values differ, not concatenation. A post-merge dedupe or a devenv-side merge is needed. No issue filed yet.

Alternative rejected for now: make `exportTasks` contribute only edges when the same preset enables the tool. It needs a static "same preset enables it" check (`decl.tools`), which misses the cross-preset case.

#### #184 behavior (PROPOSED, implemented and tested in this slice)

`refsFromSpecs` attaches `_ref = { path; name; tasks; }` to each tool ref and nothing else: no top-level `name`, `tasks`, `path` or `_type` (a plain `mkRef`/`refsFromPaths` ref keeps `_type`/`path`). `normalizeExport` and `preset.normalizeTool` read `_ref`. A child named `tasks`, `name`, `path` or `_type` then lands beside the parent's payload while the payload stays intact at `prof…cpu._ref`. `_ref` is reserved: a tool path segment `_ref` is rejected. `_ref` is internal, not a public API.

A ref without `_ref` (plain `mkRef`/`refsFromPaths`) is still accepted as a leaf and normalized from its path. A ref that holds tool refs under it is a category, not a tool, and is rejected with a message naming its leaves.

Alternative (OPEN): an opaque ref type (a function or a `_type`-tagged attrset whose payload is not merged by `recursiveUpdate`). Bigger API change.

### 3. Trust boundary

| Axis | Today | After this PRD |
| --- | --- | --- |
| Installs (pin type) | A flake pin; tasks add no package. Tool packages install when the tool is enabled. | Same |
| Executes | Task bodies run only when a user runs `devenv tasks run`; `enterShell` edges may run on shell entry (`devenv:enterShell.after`) | Same; one body source, no duplicate edges |
| Writes | Generated-file tasks write tracked files when run (`stdlib:update-generated`); `ci:update-*` write `.github/workflows/*` when run | Same |
| `$HOME` | `mr-boxington:setup` runs `mbx setup --local` (user-level); `aletheore:install` reads mise's dir | Same |
| Network | None at evaluation; task bodies may fetch when run | Same |
| Tokens / permissions | None to evaluate; generated workflows declare their own | Same |

### 4. Dogfood proof and deletions

Call site in this repo: `modules/devenv.nix` loads the catalog; `presets/examples/rust-mbx-cache.nix` composes mr-boxington around `rust:build`. Cache presets include the tool and never export it, so the single-source rule holds by construction today.

Deletions: none required by this slice. `taskConfig` still calls `mergeEdges`, then applies per-field defaults to exported ids.

Net line change: code and tests +479/−32 across 9 tracked files (4 stdlib files, 3 test files, 2 fixture presets; `git diff --shortstat` against the merge-base). Docs and specs add 446 lines across 4 files (PRD 255, OpenSpec 96, Spec Kit 75, stdlib.md 20).

### 5. Migration and stability

| Topic | Rule |
| --- | --- |
| `apiVersion` | No break planned: `exportTasks`/`workflows` keep their shapes. Tool refs built by the loader carry only the reserved `_ref` payload now; the old top-level `name`/`tasks`/`path`/`_type` fields were experimental and undocumented. If the #180 fix changes an edge list a consumer observes, it is a fix, not a break. |
| Old path to new path | None for consumers; `stdlib.tasks.*` stays experimental. A preset that read `tools.<...>.path` or `.name`/`.tasks` on a loader ref must pass the ref to `exportTasks` instead; `_ref` stays internal and is not the migration path. A ref with no path now fails with a message that names the payload. |
| Notes for #205 | `_ref` stays internal, so the migration note says "pass the ref to `exportTasks`", not "read `_ref`"; mention the behavior fixes only. |

### 6. CI cost and non-goals

Added cost: unit tests only; same `unit-tests` matrix, no new cells or minutes.

Non-goals, deferred by number:

| Deferred | Issue |
| --- | --- |
| Generated files (`stdlib:update-generated`) | #222 |
| CI presets and their `ci:update-*` tasks | #223 |
| Status report | #224 |
| Cross-preset duplicate definitions, dangling anchors, cycles | OPEN, no issue yet |
| `specByName` path vs name; `only` with qualified leaves | OPEN, no issue yet |

## 7. Assumptions and open questions

ASSUMPTION A1 (`[⏳ ACK]`): devenv's `tasks` submodule merges equal `exec` strings and concatenates list edges. Verified by proxy (the fixture host uses the same submodule shape); the pinned devenv source is not available offline. Empirical check scheduled in the main chat with `devenv tasks`.

OPEN Q1: cross-source edge dedupe (#180 residual): when a tool body and a workflow declare the same list field, or two presets export the same task, edges can still duplicate or be dropped. Needs a post-merge normalization or a devenv-side answer.
OPEN Q2: an opaque tool-ref payload instead of the reserved `_ref`.
OPEN Q3: `stdlib.tasks.*` stays experimental or is promoted.
OPEN Q4: should `export` resolve specs by path instead of leaf name (`specByName`).
OPEN Q5: scope boundary with #222/#223/#224.
OPEN Q6: `only` with already-qualified leaves; a tool declaring `tasks."<other>:<leaf>"`.
OPEN Q7: dangling workflow anchors and before/after cycles are not detected.

## Review log

**2026-12-12, EGM adversarial review (Major findings)**

- Y1 `preset.normalizeTool` misclassified a ref node with children named `name` and `category` → accepted: `_ref` is now trusted first, before the meta heuristic; `testNormalizeToolPrefersRefPayload` adds that exact node.
- Y2 loader refs dropped top-level `path`/`name`/`tasks` with no compat → decided payload-only stays (restoring them would re-open #184), added a pointed error when a ref has no path and a migration note in `docs/content/apply.md`; `_ref` is not presented as the migration path.
- Y3 specs said `lib.tasks.*` → accepted: both specs now say `stdlib.tasks.*` / `stdlib.mkTool.tasks`.
- G1-G6 stale PRD stats, surface-golden reference, checklist reference, residual wording, edge-dedupe overstatement, example caution and the rust-mbx-cache comment → accepted and updated.
- G7 a category node with a child named `name` was coerced as an export item → accepted: a non-string `name` now reports the category; the message itself stays untestable in nix-unit.

**2026-12-11, Goldfish diff review (round 3, after the resolution)**

- P3 `path`/`_type` top-level collision order-dependent → accepted: loader refs now carry only `_ref`; the #184 test covers `tasks`, `name`, `path` and reads `_ref.path`.
- P3 double-wrapped `mkDefault` on module-property fields → accepted: `defaultField` leaves values that already have `_type` alone; pinned by the `stats.exec = lib.mkDefault …` case (fails without the guard with a leaked override attrset).
- P3 no test for the false branch (workflow edges on non-exported ids keep normal priority) → CONTEST: the fixture host's `tasks` type is `lazyAttrsOf anything` (`mergeEqualOption`), not devenv's real type, so the two priorities are only distinguishable as a conflict the test would have to expect; that behavior is covered by the `[⏳ ACK]` empirical check instead.

**2026-12-11, Goldfish diff review (round 2)**

- P2 `testMockExportAndEnableShareOneTaskBody` did not discriminate and enabled the tool directly → accepted: the fixture preset now enables the tool, overrides `exec`, and composes the edge; the test is one `tryEval` that fails pre-change (conflicting definition) and asserts the tool's `exec` plus the workflow edge.
- P3 category-ref test only asserts failure and passes on main → CONTEST: Nix cannot catch an error message in language; the rejection is the testable contract, the message is checked by hand. T7 narrowed.
- P3 T6 claims `name`/`path` children but tested only `tasks` → accepted: the test now covers `tasks`, `name` and `path` and asserts `_ref.path`.
- P3 no test for "a non-applied preset must not evaluate its exports" → accepted: fixture `demo/task-throw` + `testPresetNotAppliedSkipsExports`.
- P3 `[⏳ ACK]` on devenv merge semantics remains → no change: it is the reason for the ACK tag and the scheduled empirical check.
- P3 `specs/010-tasks` said `tools."<tool>:gc"` → accepted: `tasks."<tool>:gc"`.
- P3 `testNormalizeExportShapes` omitted the payload-ref and `{ tool = <ref>; }` shapes → accepted: both added.
- P3 `_ref` layout encoded in three modules with no shared accessor; `preset.nix` preference untested → partial: a shared accessor would make internal helpers public or create a module cycle (`tool.nix` imports `tasks.nix`), so the layouts keep cross-reference comments; `testNormalizeToolPrefersRefPayload` now pins the preference.

**2026-12-11, Goldfish spec review (round 1)**

- P1 `_ref` child collision → accepted: `_ref` is reserved (rejected as a path segment) and tested. With the name reserved, no child can write inside a parent's `_ref`.
- P1 merge order → accepted: `taskConfig` merges exported + composed edges before defaulting; `mergeEdges` stays on the production path.
- P2 #180 residual → mapped OPEN Q1.
- P2 TASK-08–10 undefined → specs narrowed to TASK-01–07.
- P2 runner repo default / owner-suite wording / untested edge cases → runner note fixed; edge cases tested (`only` without a match, empty workflows).
- P2 mock fixture isolation → the #184 fixture is inline (built specs) in `tasks.nix`; no mock tool added.
- P3 `_ref` public/internal → decided internal; documented in `docs/content/stdlib.md` as not a public API.
