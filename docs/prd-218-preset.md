# PRD: preset - the preset declaration contract (#218, part of #203)

Status: **DRAFT** - not reviewed. No decision is locked until Omer locks it. No finalized Wiki PRD
exists for #218 (the issue is a template-only stub), so this draft derives the contract from the
code, tests and docs it formalizes. Decisions are PROPOSED (implemented and backed by a named test)
unless marked OPEN; Omer has not reviewed them yet. OPEN items are not implemented.

Related specs: `openspec/specs/preset/spec.md` (PRE-01 to PRE-19), `specs/016-preset/spec.md`
(FR-001 to FR-019). Sibling slices: tasks (#217), language (#221), generated files (#222), report
(#224), categories (#215).

| Field | Value |
| --- | --- |
| Issue | [#218](https://github.com/devenv-stdlib/devenv-stdlib/issues/218) |
| Parent | [#203](https://github.com/devenv-stdlib/devenv-stdlib/issues/203) |
| Related | [#215](https://github.com/devenv-stdlib/devenv-stdlib/issues/215), [#217](https://github.com/devenv-stdlib/devenv-stdlib/issues/217), [#205](https://github.com/devenv-stdlib/devenv-stdlib/issues/205) |
| Status | **DRAFT** - not reviewed. No decision is locked until Omer locks it. |
| Trunk | `origin/main` @ `eea345d` |
| Versions in the tree | `version = "1.0.1"`, `apiVersion = "1"` (see `stdlib/version.nix`) |
| Wiki PRD | none yet; this draft is the first #218 text |

## 1. Consumer outcome and touchpoint

**Outcome.** A consumer writes preset files under their own `presets/` directory (or copies a
starter bundle), turns them on with `presets.<attrpath>.enable`, and gets exactly what the
declaration says: the listed tools enabled, the project payload applied, task/workflow edges
exported, category prerequisites inherited from the path, and a strict failure (or a warning) when
a requirement is unmet. Identity is the file location, so two presets cannot silently share a name,
and one preset cannot silently select two tools of a single-choice category.

**Touchpoint.** The only entry is the module `stdlib.devenv.load` returns, imported from
`devenv.nix` (the pin publishes `lib` only):

```nix
# devenv.nix
{ inputs, ... }:
{
  imports = [
    (inputs.devenv-stdlib.lib.devenv.load {
      presets = [ ./presets ];
      tools = [ ./tools ];
    })
  ];

  # presets/<category>/<name>.nix → presets.<category>.<name>
  presets.acme.baseline.enable = true;
  presets.python.lint.ruff.enable = true;       # included by the baseline, or directly
  presets.python.lint.pyright.strict = false;   # warn instead of failing
}
```

A preset file is a thin declaration:

```nix
# presets/acme/baseline.nix
{ presets, tools, ... }:
{
  description = "Acme baseline";
  includes = [ presets.python.lint.ruff ];
  tools = [ tools.python.lint.pyright ];
  requires = [
    {
      assertion = cfg: (cfg.acme or { }).token or null != null;
      message = "acme.baseline requires acme.token";
    }
  ];
}
```

## 2. Public contract

### Attrpaths and tiers

| Attrpath | Tier | Meaning |
| --- | --- | --- |
| `stdlib.devenv.load` | stable | The one preset/tool entry point. |
| `presets.<attrpath>.{enable,strict}` and `presets.strict` | experimental (devenv option surface, `tests/unit/surface.nix`) | Options every loaded preset declares. |
| `presets.<attrpath>.<extra option>` | experimental | Options a declaration adds beside `enable`/`strict`/`result` (`extraOptions`). |
| `presets.<attrpath>.result` | private (`internal = true`) | `applied`, `triggered`, `inert`, `warnings`, `includeTools`; read by `stdlib.report`. |
| `stdlib.categories.*` (including `policy` and `warnings`) | experimental | Category tree, availability and the preset binding. |
| `stdlib.tasks.*`, `stdlib.mkTool.*` | experimental | Task export/compose helpers and the tool schema presets reference. |
| `stdlib/preset.nix` helpers (`realize`, `normalizePath`, `mkRef`, `refsFromPaths`, `normalizeTool(s)`, `getPresetAttr`, `pathString`) | private | Not attributes of the published attrset. |
| Preset file fields | public file contract (not a `lib` attrpath) | See [Declaration fields](#declaration-fields). |

No new public attrpath is added in this slice.

### Declaration fields

The field set is closed (`presetFields` in `stdlib/devenv.nix`): `path`, `description`, `when`,
`requires`, `tools`, `includes`, `provides`, `project`, `module`, `exportTasks`, `workflows`,
`defaultEnable`, `categoryPolicy`, `extraOptions`, `gitignore`. Any other field is an error that names
the file and, for a near miss, the field meant.

| Field | Shape | Meaning |
| --- | --- | --- |
| `path` | segment list | Optional. Must equal the file location. |
| `description` | string | Appended to the enable option description. |
| `when` | bool or `cfg → bool` | Trigger; omitted inherits the category availability (else `true`). |
| `requires` | list of `{ assertion = bool or cfg → bool; message = string; }` | Checked only when triggered. |
| `tools` | list of tool refs | Enabled when the preset applies; string literals are rejected. |
| `includes` | list of preset refs | Turned on when this preset applies (priority 900). |
| `provides` | list of obligation ids | Covered while the preset applies. |
| `project` | attrset or `moduleArgs → attrset` | devenv config applied only when the preset applies. |
| `module` | devenv module | Imported whether or not the preset applies. |
| `exportTasks`, `workflows` | #217 shapes | Lowered only when applied on a host with `options.tasks`. |
| `defaultEnable` | bool | Default of the enable option (else `false`). |
| `categoryPolicy` | policy id, `false` or null | Category binding override. |
| `extraOptions` | attrset of options | Declared beside `enable`/`strict`/`result`. |
| `gitignore` | list of strings | Managed `.gitignore` entries while the preset applies (gitignore slice). |

### Numbered invariants (each names its test)

- **PRE-01** A preset's identity is its file location attrpath: `default.nix` names its directory,
  `_`-prefixed names and `tests/` directories are skipped, and a declared `path` must equal the
  location or load fails.
  `tests/unit/stdlib/presets-devenv.nix: testPresetPathIsOptional, testMockPythonLintRuffAttrpath,
  testMockRefsOfMatchesLoadedDeclPath`; `tests/unit/stdlib/load.nix: testLoadAddsTheCallersDirectories,
  testLoadRejectsWhatItCannotUse, testLoadProblemMessages`.
- **PRE-02** One attrpath segment is one level: segments are non-empty and hold no dot, for the file
  location and for a declared path.
  `tests/unit/stdlib/presets-contract.nix: testPresetPathSegmentsAreUnambiguous,
  testPresetDottedFileStemIsRejected, testPresetDeclaredPathIsNormalized`.
- **PRE-03** A declaration is an attrset or a function; a function always receives `lib` and `tools`,
  and `presets`/`stdlib` when it names them.
  `presets-devenv.nix: testMockLeafReceivesStdlib, testOrdinaryModuleReceivesStdlib`; `presets-devenv.nix:
  testPresetShapes` (`valid`, `not-a-declaration`).
- **PRE-04** The declaration field set is closed and unknown fields fail with a near-miss hint.
  `presets-devenv.nix: testPresetFields, testPresetShapes` (`unknown-field`).
- **PRE-05** `tools` takes tool refs only (never strings); a tool whose root is not loaded is not
  wired instead of erroring.
  `tests/unit/stdlib/presets.nix: testToolsRejectStringLiterals`; `presets-devenv.nix:
  testMockThinPresetEnablesLocalTool, testMockTypePresetUsesLintToolAttrpath`; `presets-contract.nix:
  testRegistryMultiCardinalityRelaxesExclusive` (`harnessOption`).
- **PRE-06** `includes` takes preset refs only; an unknown include or an include cycle fails at load
  naming the presets; an include sets `enable` at priority 900 so a project definition still wins.
  `presets-devenv.nix: testPresetIncludesTurnOnIncludedPresets, testPresetShapes` (`unknown-include`,
  `include-cycle`, `include-string`); `load.nix: testLoadAddsTheCallersDirectories`.
- **PRE-07** `when` is a bool or `cfg → bool`; omitting it inherits the category availability; a
  disabled preset evaluates none of `when`, `tools` or `requires`.
  `presets.nix: testPresetWhenFalseIsInertWithoutWarning`; `tests/unit/stdlib/category-policy.nix:
  testPythonPresetInheritsWhenInertWithoutPython`; `presets-contract.nix:
  testPresetDisabledEvaluatesNothing, testPresetBareDeclarationApplies`.
- **PRE-08** `requires` entries are `{ assertion = bool or cfg → bool; message = string; }`; a
  malformed entry is an error naming the preset, even when not strict.
  `presets-contract.nix: testPresetRequiresShapeIsValidated`; `presets.nix: testPresetStrictThrows,
  testPresetStrictFalseWarnsAndInert`.
- **PRE-09** An unmet requirement throws when strict; otherwise the preset warns and stays inert;
  `presets.strict` is the global default, a per-preset `strict` defaults from it, and a global
  `false` is a hard veto (an explicit per-preset `true` does not re-enable throwing).
  `presets-devenv.nix: testMockStrictGateThrows, testMockStrictGateWarnsWhenNotStrict,
  testMockGlobalStrictFalseWarns`; `presets-contract.nix: testPresetDefaultEnableAndStrictDefaults`.
- **PRE-10** `project` applies only when the preset applies; it is an attrset or a function of the
  module arguments (`config`, `lib`, `pkgs`, `options`, `stdlib`).
  `presets-devenv.nix: testMockPostgresExemplar, testMockFunctionProjectReceivesOptions`;
  `presets-contract.nix: testPresetProjectAppliesOnlyWhenApplied`.
- **PRE-11** `module` is imported whether or not the preset applies (it declares options or config),
  unlike `project`.
  `presets-devenv.nix: testPresetIncludesTurnOnIncludedPresets` (`optInModule`); `presets-contract.nix:
  testPresetModuleImportsRegardlessOfApplied`.
- **PRE-12** `exportTasks`/`workflows` are lowered only when the preset applies and the host declares
  `options.tasks`; their item contract belongs to #217.
  `presets-devenv.nix: testMockPresetExportsAndComposesTasks, testMockLocalToolAutoLowersTasks`;
  `tests/unit/stdlib/tasks.nix`.
- **PRE-13** `provides` lists obligation ids and an unknown id fails when the preset loads.
  `tests/unit/stdlib/obligations.nix: testProvidesRejectsUnknownIds`.
- **PRE-14** `extraOptions` become options beside `enable`/`strict`/`result`; `defaultEnable` is the
  enable default; `result` is internal.
  `presets-devenv.nix: testMockPresetExtraOptionIsDeclared, testPresetDescriptionReachesTheEnableOption`;
  `presets-contract.nix: testPresetDefaultEnableAndStrictDefaults, testPresetResultIsInternal`.
- **PRE-15** `categoryPolicy = false` unbinds, a string names an existing policy (an unknown id is an
  error), and an omitted value derives from the path head; category requires are appended even with
  an explicit `when`.
  `category-policy.nix: testCategoryPolicyPythonRegistered, testCategoryPolicyNonLanguagePresetUnbound,
  testJavascriptSharedPresetAppliesForTypescriptOnly, testPythonPresetExplicitWhenStillRequiresCategory`;
  `presets-contract.nix: testPresetUnknownCategoryPolicyIsRejected`.
- **PRE-16** One preset selecting more than one tool on an effectively exactly one / zero or one
  node fails its requirements (strict) or warns, goes inert and enables nothing (non-strict); the
  registry is the category tree plus every loaded tool, including the caller's.
  `presets-contract.nix: testRegistryRejectsTwoToolsInExclusiveCategory,
  testRegistryNonStrictWarnsAndEnablesNothing, testRegistryTakesRegisteredTools`.
- **PRE-17** A node's `multiCardinality` (one of the four cardinality names) relaxes its exclusive
  upper bound for preset selections and for the merged-set cardinality assertion.
  `presets-contract.nix: testRegistryMultiCardinalityRelaxesExclusive`; `api.nix:
  testStdlibExactlyOneViolation`.
- **PRE-18** Preset ids are unique across the loaded roots; a duplicate fails load.
  `load.nix: testLoadRejectsWhatItCannotUse` (`duplicateOfFramework`).
- **PRE-19** The tiers hold: `devenv.load` stable; the preset option surface and the category/task/
  tool helpers experimental; `stdlib/preset.nix` helpers private.
  `tests/unit/stdlib/api.nix: testStdlibApiPaths, testStdlibApiTiersAreDisjoint`;
  `presets-devenv.nix: testPresetLibExportsOnlyThinHelpers`; `tests/unit/surface.nix:
  testSurfaceOptionPaths`.

## 3. Trust boundary

| Boundary | This slice |
| --- | --- |
| Installs | Nothing at evaluation. A preset selects tools, and a tool installs only when it is enabled: a nixpkgs attribute (`install.kind = nix`), a catalog pin (`catalog`), or an in-repo binary recipe with hashes (`binary`). Pin type: the consumer's `devenv-stdlib` flake input at a GitHub tag/SHA, with `nixpkgs.follows`; there is no binary cache. |
| Executes | Evaluation only: `when`/`requires`/`tools`/`project` functions run in the Nix evaluator. A `project` payload adds devenv config (enterShell lines, tasks, files); those run at shell entry or task run, not at evaluation. No network at evaluation. |
| Writes | Repository: tracked generated files through tasks (`ci:update-*` → `.github/workflows/*.yml`, dry-run on enterShell) and the gitignored `.debtmap.toml` through `devenv:files`; the managed `.gitignore` section only when `stdlib.gitignore.enable` is on (off by default). `$HOME`: only through an enabled tool's shell hooks (for example mr-boxington's PATH shim and `mbx setup --local`); harness config paths are relative to `$HOME` but nothing here writes them at evaluation. Nothing writes `~/.cursor`. |
| Tokens / permissions | No token is read, stored or written at evaluation. CI presets generate workflows whose jobs use the CI provider's token at run time, and the advisories scan uses the network only in CI. Harness `secretEnv` entries are env var names; values never enter the store. |

## 4. Dogfood proof and deletions

- **Dogfood proof.** This repository loads the catalog exactly as a consumer does:
  `modules/devenv.nix` imports `stdlib.devenv.load` with its private bundle (`presets = [ ../bundle ]`)
  and the pinned devenv modules, and the private
  `bundle/` composition roots (`project/baseline.nix`, `languages/matrix-cells.nix`, `ci/dogfood.nix`,
  `quality/linters.nix`) include framework presets. The root `devenv.nix` enables the dogfood baseline
  bundle, which includes the CI presets the workflow files are generated from. The main suite covers the contract with the mock framework
  (`tests/fixtures/mock-framework/`), and 10 preset directories carry their own owner suites under
  `presets/**/tests/unit/`.
- **Deletions.** None in this slice. The `mkPreset` constructor was already removed in `1b42cee`
  (presets are thin declarations); this slice only writes the contract down.

## 5. Migration and apiVersion impact (notes for #205)

- No `stdlib.*` attrpath is removed, renamed or added, and no flake output changes (still `lib`
  only). `apiVersion` does not move for the attrpath surface.
- Behavior changes, all in the experimental preset layer, each fail-closed where the old behavior
  was silent:
  - An unknown explicit `categoryPolicy` id now fails instead of silently unbinding the preset
    (which disabled `when` inheritance and category requires). Migration: use an id from
    `stdlib.categories.policy.policyIds`, or `categoryPolicy = false` to unbind on purpose.
  - A `requires` entry that is not `{ assertion; message; }` now fails with a message naming the
    preset instead of becoming a generic failed requirement or a warning.
  - A preset path segment that is empty or holds a dot is rejected (a file named `ruff.extra.nix`
    now fails: rename it or nest `ruff/extra.nix`).
  - Preset cardinality now sees the caller's own tools, and `multiCardinality` relaxes an exclusive
    upper bound. A preset that selects two tools of one exactly one category now fails instead of
    silently enabling both.
- Sibling slices already use 010-tasks, 011-report, 013-language, 014-test-harness and 015-ci on
  `main` (012 generated files is in flight); this slice adds `016-preset`.

## 6. CI cost and non-goals

- **CI cost.** +17 nix-unit assertions in the main suite (`tests/unit/stdlib/presets-contract.nix`,
  one new file) and no new workflow job or runner; the added evaluation is a handful of small mock
  module evaluations. No generated workflow changes.
- **Non-goals.**
  - The merged-set exclusivity assertions, must-pick, the category registry knobs and the private
    cardinality predicate: `stdlib/category-cardinality.nix` and `stdlib/category-registry.nix`
    own them (#215). This slice only adds the per-preset early check and the multi relaxation.
  - Tier promotion of `categories` (with `policy` and `warnings`), `tasks` or `mkTool`: OPEN.
  - Category refs in `tools` (a ref to `tools.profilers.cpu`) are silently dropped; failing with the
    leaves to use is OPEN.
  - A docs prose rewrite: only the preset sections of `docs/content/stdlib.md` change here.
  - The same segment rule for `mkTool.normalizePath` (tool identity): OPEN for the tool slice.

## 7. Assumptions and open questions

- `[⏳ ACK]` A1: The filesystem location is the intended identity (documented and tested), not a
  flat name; a declared `path` exists only for hubs and migration.
- `[⏳ ACK]` A2: `module` is imported unconditionally on purpose (it declares options), while
  `project` is conditional. The asymmetry is documented, not removed.
- OPEN Q1: Keep the per-preset registry check now that the merged-set assertions catch the same
  mistake? It gives an earlier error that names the preset, but it is a second implementation of
  one rule.
- OPEN Q2: Is "selecting more than one tool is what switches `multiCardinality`" the right reading
  for harness, or should a preset declare the switch explicitly?
- OPEN Q3: Should a category ref in `tools` fail with the leaves to use (as `exportTasks` does)?
- OPEN Q4: Should `presets.<path>.result` become a public (documented) option instead of internal?
- OPEN Q5: Promote `categories` (with `policy` and `warnings`) / `tasks` / `mkTool` to stable, or
  keep them experimental through 2.0?
