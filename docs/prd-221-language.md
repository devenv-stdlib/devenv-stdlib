# PRD: language - the language contract (#221, part of #203)

Status: DRAFT. No finalized Wiki PRD exists for #221 (the issue is a template-only stub), so
this draft derives the contract from the code, tests, and docs it formalizes. Decisions marked
LOCKED are proposed locks backed by current behavior and a named test; Omer has not reviewed
them yet. OPEN items are not implemented.

Related specs: `openspec/specs/language/spec.md` (LAN-01 to LAN-14), `specs/013-language/spec.md`
(FR-001 to FR-013). Sibling slices: categories (#215), obligations (#213), report (#224), tasks
(#217), generated files (#222), CI (#223, deferred).

## 1. Consumer outcome and touchpoint

**Outcome.** A consumer can turn on any devenv language, get the framework presets that belong to
it, and pin exactly which versions CI tests - with one documented rule for where each knob lives
(`languages.*` enables, `presets.*` selects framework behavior, `supported.*` bounds versions,
`stdlib.categories.policies.*` overrides availability, `tools.*` enables one tool).

**Touchpoint.** The only entry is the module `stdlib.devenv.load` returns, imported from
`devenv.nix`:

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

  # Enable (devenv), select (framework), bound (version policy), override (availability):
  languages.rust.enable = true;
  supported.rust.min = "1.85.0";
  supported.rust.edition = "2024";
  presets.rust.lint.clippy.enable = true;

  # The options the pin now declares for the language presets it ships:
  typescript.bundler = "vite"; # when languages.typescript.enable
  pythonTypeChecker = "ty"; # picks presets.python.type.ty over pyright
  python.extensionToolchain = true; # compilers for pip/uv source builds
}
```

Enabling a language does not turn on its git hooks: devenv's own language module may install that
language's hooks, but the stdlib presets (including the hook presets) and tools never auto-enable
(decision 12, LAN-13). A missing presets path fails evaluation; a missing tools path is skipped.

## 2. Public contract

### Attrpaths and tiers

| Attrpath | Tier | Meaning |
| --- | --- | --- |
| `stdlib.devenvSupported.{languages,services}` | experimental | Pin snapshot of devenv ids (58 languages, 43 services). |
| `stdlib.categories.policy.{policies,policyIds,languageAvailable,…}` | experimental | Availability: `languages.<id>.enable` or `stdlib.categories.policies.<id>.available`. |
| `stdlib.categories.{tree,paths,resolve,supported,…}` | experimental | `lang.<id>` / `lang.<id>.linters` / `services.<id>` nodes. |
| `stdlib.versions { }` (`jsRuntimes`, `pythonImpls`, `rustChannels`, `rustCompilers`, `rustEditions`, `problems`, `resolvedVersionsFor`, `languageMatrixPlan`, `languageMatrixReport`, …) | experimental | Version policy and the CI matrix IR. |
| `stdlib.toolchainCatalog` | experimental | `modules/languages/catalog.json` as data. |
| `modules/languages` options: `pythonTypeChecker`, `typescript.bundler`, `python.extensionToolchain` | experimental (devenv option surface, `tests/unit/surface.nix`) | Shipped by the loader since this slice. |

No language attrpath is stable yet: tier promotion of `versions`, `stdlib.categories.policy` and
`devenvSupported` is OPEN. Private (not on the published attrset): `stdlib/load.nix`'s
`defaultRoots`, the `stdlib/preset.nix` and `stdlib/tool.nix` helpers outside `mkTool`, and the
internals of `stdlib/devenv.nix` (only `devenv.load` is exported; `declsOf` / `refsOf` are not).
`stdlib.discover` and every `stdlib.categories.policy` helper in the table are experimental public.

### Numbered invariants (each names its test)

Every invariant below is **LOCKED (proposed)**: it describes current, tested behavior and Omer
has not reviewed it yet. Items in section 7 are **OPEN** and are not implemented.

- **LAN-01 LOCKED (proposed)** The language/service snapshot is sorted, unique, and made of non-empty strings.
  `tests/unit/stdlib/languages.nix: testDevenvSupportedListsSortedUnique`
- **LAN-02 LOCKED (proposed)** Every id in the pinned snapshot has a category policy and its scaffold
  directories (`presets/<id>/`, `tools/lang/<id>/`, `presets/services/<id>/`). Snapshot counts move
  only with a devenv bump; `devenv.load { devenvModules = …; }` may union live ids on top, and unit
  tests read the snapshot. `testEverySupportedIdHasCategoryPolicyAndScaffold`
- **LAN-03 LOCKED (proposed)** Every language resolves to `lang.<id>` plus `lang.<id>.linters`, annotated with policy
  `<id>`; preset and tool paths bind to the same policy. `testEveryLanguageHasNodeAndPolicy`
- **LAN-04 LOCKED (proposed)** Availability is `languages.<id>.enable` or the override, off by default (services use
  `services.<id>.enable`); `stdlib.categories.policies.<id>.mode` (`auto` / `on` / `off`) overrides
  the result. `testLanguageAvailabilityEnableOverrideMode`
- **LAN-05 LOCKED (proposed)** Version policy exists for exactly `go`, `javascript`, `python`, `rust` (the languages
  that ship `presets/<lang>/supported.nix`), and the loader declares `supported.<id>` for exactly
  those. No other language declares a `supported.<id>` of its own; TypeScript and the JavaScript
  runtimes share `supported.javascript.*` (A2).
  `testVersionPolicyLanguagesAreExactlyTheMatrixLanguages`
- **LAN-06 LOCKED (proposed)** Catalog products are exactly the version-policy products
  (`bun deno go nodejs python rust`), and `stdlib.toolchainCatalog` is `catalog.json`.
  `testToolchainCatalogProductsAreThePolicyProducts`
- **LAN-07 LOCKED (proposed)** Each catalog product has releases (newest cycle first); each release has `cycle`,
  `latest`, bool `eol`; cycles are unique; the top-level `latest` is the newest non-EOL latest; the
  keys at the top level of `toolchain-latest.yml` are exactly the catalog products. `testToolchainCatalogShape`
- **LAN-08 LOCKED (proposed)** Every catalog product resolves its newest cycle to that cycle's latest patch through
  `stdlib.versions { catalog = stdlib.toolchainCatalog; }`.
  `testToolchainCatalogResolvesNewestCycle`
- **LAN-09 LOCKED (proposed)** The loader declares `pythonTypeChecker` (default `pyright`), `typescript.bundler`
  (default null) and `python.extensionToolchain` (default false).
  `testLoaderShipsLanguageOptions`
- **LAN-10 LOCKED (proposed)** `pythonTypeChecker = "ty"` applies the ty preset and not pyright; the default applies
  pyright. `testTypeCheckerSelectsExactlyOneTypePreset`
- **LAN-11 LOCKED (proposed)** Setting `typescript.bundler` satisfies the bundler leaf; leaving it null throws
  the bundler message at default strictness instead of dead-ending on an undeclared option (with
  `presets.typescript.bundler.strict = false` it is inert and warns instead).
  `testTypescriptBundlerOptionSatisfiesLeaf`, `testTypescriptBundlerMissingFailsClosed`
- **LAN-12 LOCKED (proposed)** `python.extensionToolchain` adds `cc`, `make`, `pkg-config`, `rustc`, `cargo` to the
  shell only when on. `testPythonExtensionToolchainAddsCompilers`
- **LAN-13 LOCKED (proposed)** Enabling a language does not enable its presets or tools.
  `testEnablingLanguageDoesNotAutoEnablePresets`
- **LAN-14 LOCKED (proposed)** The language matrix report's `runners` are the plan's runner-profile GHA labels,
  sorted (so aarch64 and runner overrides are reflected), consistent with `stdlib.ci.matrix.report`.
  `testLanguageMatrixReportRunnersFollowPlan`

Adjacent invariants owned elsewhere: version-policy problems (`tests/unit/problems.nix`), matrix
rows (`tests/unit/matrices.nix`), resolved versions (`tests/unit/versions.nix`), option surface
(`tests/unit/surface.nix`), shared JS/TS policy (`tests/unit/stdlib/category-policy.nix`).

## 3. Trust boundary

| Boundary | This slice |
| --- | --- |
| Installs | Nothing at eval. Presets select tool packages (nixpkgs attribute, catalog pin, binary recipe) only when a preset or tool is enabled. `python.extensionToolchain` adds nixpkgs compilers only when opted in. |
| Executes | Nothing at eval time. `refresh-toolchain-latest` (`includes/toolchain-latest.py refresh`) is the only network step; it is developer-run and never part of evaluation. Tool `minVersion` CLI probes belong to #216, not here. |
| Writes | `.github/workflows/test.yml` (git-tracked, written by `ci:update-language-matrix`, dry-run on enterShell) and the gitignored `.debtmap.toml` when a debtmap language preset applies. |
| Tokens / secrets | None read, stored, or written. |

The catalog is pure data read from the store; no path in the language layer fetches at evaluation.

## 4. Dogfood proof and deletions

- **Dogfood proof.** This repository imports `stdlib.devenv.load` from `modules/devenv.nix` the way a
  consumer does; `bundle/languages/matrix-cells.nix` includes the python/javascript supported
  presets; `devenv.nix` pins `supported.javascript.runtimes = [ "nodejs" ]` and generates the
  committed `.github/workflows/test.yml`. The main nix-unit suite runs the contract above.
- **Deletions.** Dogfood dropped its private `./languages` import (`modules/devenv.nix`): the
  language options now ship through the loader beside `modules/linters`, `modules/hooks/common.nix`
  and `modules/debtmap`. No other file was deleted.
- **Not deleted (OPEN).** `includes/toolchain-latest.yml` consumers are the refresh script
  (`includes/toolchain-latest.py`), its bats test, this PR's `tests/unit/stdlib/languages.nix`
  (`testToolchainCatalogShape` reads its keys), and the prose in `docs/content/languages.md`; whether
  it is legacy Copier output is OPEN. Deleting the file would break that unit test.

## 5. Migration and apiVersion impact (notes for #205)

- No `stdlib.*` attrpath is removed or renamed. Three devenv option paths are added to the pin's
  surface (`python.extensionToolchain`, `pythonTypeChecker`, `typescript.bundler`), which is
  additive: a minor release, and the major does not move (`apiVersion` stays `1`; no
  `stdlib.*` path is removed or renamed).
- `stdlib.versions.languageMatrixReport.runners` now follows the plan instead of the fixed x86_64
  LTS pair. Same value and order for default settings; different for `arches = [ "aarch64" ]` or a
  `runnerProfiles` override. It is experimental, so this ships with one migration line.
- Consumers that declared these three options themselves must remove or align the declaration: a
  different default is a conflicting definition, not a merge. Consumers that set
  `typescript.bundler` or `pythonTypeChecker` today can now do so without importing the publisher
  tree.
- No flake output change: still `lib` only.

## 6. CI cost and non-goals

- **CI cost.** +14 nix-unit assertions in the main suite (several small module evaluations; no new
  workflow job, no new runner). Default language matrix YAML is byte-identical. The refresh task's
  network use stays developer-only.
- **Non-goals.**
  - No new `stdlib.*` attribute and no tier promotion in this slice.
  - No `supported.<id>` of their own for the other 54 languages (OPEN, not implemented).
  - No change to how devenv itself installs a language toolchain.
  - No docs prose rewrite: `docs/content/languages.md` and `docs/content/stdlib.md` belong to the
    docs slice.
  - No CI workflow change (#223, deferred).
  - No regeneration of `devenv-supported.nix` from the pinned devenv input (OPEN; the snapshot is
    `[⏳ ACK]` until the input is reachable).

## 7. Assumptions and open questions

- `[⏳ ACK]` A1: the base `stdlib/devenv-supported.nix` snapshot matches cachix/devenv v2.4.0.
  Upstream source is not available offline; the snapshot is locked by LAN-01/LAN-02 and regenerated
  on bump, and `devenvModules` can union live ids at load.
- `[⏳ ACK]` A2: `supported.javascript.*` is shared by JavaScript and TypeScript by design.
- OPEN: should all 58 languages eventually carry a version policy, or only the four with `supported.<id>` today?
- OPEN: should `languages.deno` participate in the JS matrix without `languages.javascript`?
- OPEN: should catalog EOL/unknown checks apply when a bound carries a patch?
- OPEN: should an explicit `versions` entry dropped by the catalog be a problem instead of a
  silent drop?
- ANSWERED on main: hybrid discovery (`devenv.load { devenvModules = …; }` unions the pinned
  snapshot with live devenv ids). Regenerating the base snapshot itself stays OPEN.
- OPEN: promote `versions` / `categories.policy` / `devenvSupported` to stable?
- OPEN: is `includes/toolchain-latest.yml` still needed? If it is deleted, drop `tests/unit/stdlib/languages.nix`'s
  YAML key check (`testToolchainCatalogShape`) in the same change.
- OPEN: should `languageMatrixReport.runners` list the runner catalog or only the runners its
  cells use (an expansion profile such as `pr` filters cells but not the catalog)? `stdlib.ci.matrix.report`
  owns that decision.
