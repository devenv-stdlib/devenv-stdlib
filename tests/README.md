# Tests

## Convention

| Location | What it covers |
| --- | --- |
| `tests/unit/stdlib/` | stdlib API via **mock** tools/presets (`tests/fixtures/mock-framework/`) |
| `tests/unit/*.nix` | Other cross-cutting helpers, including `devenv-shell.nix` (production `defaultRoots` load used by `devenv shell`) and `surface.nix` (goldens for the option paths, task names and script names that load declares) |
| `tools/<…>/<name>/tests/{unit,integration}/` | That **real** tool only |
| `presets/<…>/<name>/tests/{unit,integration}/` | That **real** preset only |
| `tests/integration/` | Cross-cutting nixosTest in a systemd container / workflow fixtures |

The main suite must not load production `tools/` or `presets/` for API coverage. Use `tests/lib/mock-framework.nix` + `tests/fixtures/mock-framework/{tools,presets}/` instead. Real leaf behavior stays in owner suites. Two files are the exception, because they are about the production catalog itself: `tests/unit/devenv-shell.nix` evaluates production `defaultRoots` the way `modules/devenv.nix` does for `devenv shell`, and `tests/unit/surface.nix` snapshots what that load declares.

`tests/fixtures/tool-shapes/` holds single tool files in the shapes the loader accepts and rejects (a function of `lib` and `stdlib`, a devenv module, a non-attrset). They sit outside the mock tree so discovery does not pick them up.

Mocks are a **small representative set** of shapes/kinds (categories, install kinds, dependsOn, scopes, gates, …) — not a one-for-one mirror of every real linter or tool. Do not expand the fixture tree into a full production inventory.

Owner suites are discovered additively: any `tools/**/tests/unit/default.nix` or `presets/**/tests/unit/default.nix` is a separate nix-unit invocation. Integration uses the same pattern under `tests/integration/default.nix`.

`stdlib.discover` and devenv preset collection skip `tests/` directories so colocated suites are not loaded as tools or presets.

Shared loaders live in `tests/lib/` (`suite.nix`, `discover-suites.nix`, `harness.nix`, `mock-framework.nix`).

The harness contract (suite loading, owner discovery, the `stdlib.nixUnit` module, runner ownership, JUnit report names) is TH-01 to TH-20 in `openspec/specs/test-harness/spec.md`; the product view is `docs/prd-220-test-harness.md`. Runner ownership: BATS owns shell/install mechanics, nix-unit owns Nix evaluation and message/product rows, nixosTest + act own integration, and OpenSpec/Spec Kit own product e2e contracts.

## Core concept goldens

`tests/unit/default.nix` also loads `tests/ci/`, which holds CI generation assertions. The core concept test files name tests after the scenario IDs in `openspec/specs/`. See the table in `docs/content/contributing.md` under Test layout for the full mapping.

`tests/lib/e2e.nix` maps existing tests to scenario IDs. The main suite drops the original names listed in `e2eReused`, so each mapped test runs under its scenario name. Running an individual feature file still uses its original names.

`tests/skills.bats` and `tests/import-guard.bats` stay at their existing locations for script mechanics. Their MSG-* goldens live in nix-unit.
