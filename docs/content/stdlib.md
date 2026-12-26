# Standard library

`stdlib/` is the framework tools and presets import. The directory name stays `stdlib`. A top-level `lib/` directory is not the public import path. The flake publishes the attrset as its one output, `lib`.

## Import path

Nix in this repo imports `stdlib/default.nix`, or a shim that re-exports it. `flake.nix` builds the attrset from `stdlib/default.nix` and publishes it as `lib`:

```nix
inputs.devenv-stdlib.url = "github:devenv-stdlib/devenv-stdlib/<commit>";
# inputs.devenv-stdlib.lib.version
# inputs.devenv-stdlib.lib.apiVersion
# inputs.devenv-stdlib.lib.mkTool
# inputs.devenv-stdlib.lib.devenv.load
```

Preset helpers (`realize`, `mkRef`, `refsFromPaths`, …) live in `stdlib/preset.nix`. They are not attributes of the published attrset.

Consumers pin that GitHub input and read the attrset from `inputs.devenv-stdlib.lib` (they do not vendor the tree by copying this repo).

## Version and stability

`stdlib/version.nix` holds `version` (`X.Y.Z`). `apiVersion` is its major component as a string (`"0"` while the version is `0.y.z`, `"1"` for `1.0.1`).

On a release, semantic-release runs `includes/update/stdlib-version.sh` and commits the rewritten `version`. `@semantic-release/git` records `stdlib/version.nix`. Only `version` is rewritten; `apiVersion` is derived from it, so it follows.

A break in any tested surface needs a major bump: the exported attrset, the module option paths, task names, leaf fields or obligation ids. A new obligation id is a break, because it can fail a project that evaluated before. A breaking change carries a `!` before the colon in the subject (`feat(stdlib)!:`) or a `BREAKING CHANGE:` footer. semantic-release uses the conventionalcommits preset, which reads either one and bumps the major. Additions that keep every existing path use `feat(stdlib):` and bump the minor. `RELEASE_HOLD` keeps breaking work accumulating until one major release ships it.

`tests/unit/stdlib/api.nix` snapshots every exported leaf path in one of two tiers. An API edit that does not update the snapshot fails nix-unit.

| Tier | Meaning | Names |
| --- | --- | --- |
| Stable (`stablePaths`) | Kept through the major version. A change needs a major bump. | `version`, `apiVersion`, `devenv.load`, `log.trace`, `log.debug`, `log.info`, `log.warn`, `log.warnIf` and their `'` variants, `generate.*`, `binary.fromGithubRelease`, `binary.fromZipRelease`, and the `policy.*` helpers exported for inspection |
| Experimental (`experimentalPaths`) | Exported and tested. May change in a minor version with a line in the migration notes. | Everything else exported, including `ci`, `versions`, `tasks`, `report`, `categories`, `categoryPolicy`, `categoryWarnings`, `catalog`, `debtmap`, `linters`, `project`, `nixUnit`, `harness`, `devenvSupported`, `discover`, `log.usingNixLog`, `toolchainCatalog`, `binary.githubStylePlatform` and `mkTool.*` |

A path is experimental until a PRD promotes it. In the preset layer the only stable attrpath is `devenv.load`. The `presets.*` option surface, `stdlib.categories.*`, `stdlib.categories.policy.*`, `stdlib.tasks.*` and `stdlib.mkTool.*` are experimental; `mkTool.*` is the tool constructor and stays experimental until #216 settles its shape. The helpers in `stdlib/preset.nix` are private: they are not attributes of the published attrset.

The policy modules of the pin are stable: the pure `stdlib.linters`, `stdlib.debtmap` and `stdlib.policy` helpers (stable since the #225 work, exported so tests and consumers can inspect them), and the option surface reached through `stdlib.devenv.load` (`linters.*`, `debtmap.*`, `stdlib.policy.*`).

Not on the attrset: the loader helpers `defaultRoots`, `mkRef`, `realize` and `refsFromPaths` (nor `mkTool.mkRef` / `mkTool.refsFromPaths`), `ideExt`, the Serena project helpers, `stdlib/private/*`, the `nix-log` input (use `stdlib.log`) and `modules/*`. Repo-private material (`bundle/`, `modules/hooks/import-guard.nix`) is not part of the pin either.

`tests/unit/surface.nix` snapshots the rest of what a consumer types: the option paths, task names and script names that loading the catalog declares.


## Helpers

The pure helpers live under `stdlib/`, including `stdlib/project.nix` and `stdlib/versions.nix`. `tests/integration/default.nix` copies the repository into the Nix store and evaluates those two files from the copy. No path under `modules/` re-exports a helper.

`stdlib.mkTool` is the tool schema from `stdlib/tool.nix`: `meta` checks one declaration and `specs` reads tool files.

`stdlib.skills` is the skill entity library from `stdlib/skills.nix`: `meta` checks one declaration, `specs` reads a catalog, `refsFromSpecs` builds the refs tools require, `checkLock` compares a lock with the declarations, and `installScript` / `updateScript` generate the `skills:install` / `skills:update` task shell. The loader turns `skills = [ ./skills ]` into `skills.<name>.enable` options and those tasks. See [Agent skills](#skills).

`stdlib.toolchainCatalog` is the release-cycle catalog in `modules/languages/catalog.json`. Pass it to `stdlib.versions { catalog = stdlib.toolchainCatalog; }` to resolve a version policy against it.

## The `stdlib` argument

The loader hands the published attrset to what it loads, as an argument named `stdlib`. Five places can name it:

| Where | Beside |
| --- | --- |
| A preset file | `lib`, `tools`, `presets` |
| A preset's `project` payload | `config`, `lib`, `pkgs`, `options` |
| A tool file | `lib` |
| A tool's `project` and `tasks` functions | `config`, `lib`, `pkgs`, `options` |
| Any module evaluated with the loaded catalog | `config`, `lib`, `pkgs`, … |

```nix
# presets/acme/type/pyright.nix
{ stdlib, tools, ... }:
{
  path = [ "acme" "type" "pyright" ];
  when = stdlib.categories.policy.policies.python.available;
  tools = [ tools.python.lint.pyright ];
}
```

A file that does not name `stdlib` is called with the arguments it got before. In a module, `stdlib` works like `pkgs`: use it in `config` and `options`, not in `imports`.

Presets, tools and modules do not import `stdlib/` by relative path. They take the argument. The import guard described in the [contribution guide](#contributing) rejects a file that does.

## Preset attrpaths

Building-block presets keep the hierarchy of their tools. Identity is a nested attrpath, not a flat string name, and it comes from the file location: `presets/python/lint/ruff.nix` is `presets.python.lint.ruff`. A file may also declare `path`; it then has to match the location. One segment is one level: segments are non-empty and hold no dot, so `presets/acme/ruff.extra.nix` is rejected (rename it, or nest `ruff/extra.nix`). Compose with attrpath refs:

```nix
# presets/acme/baseline.nix
{ presets, tools, ... }:
{
  description = "Acme baseline";
  includes = [ presets.python.lint.ruff ];
  tools = [ tools.python.lint.pyright ];
}
```

When a preset applies, each preset it includes is turned on. A project can still turn an included preset off with `presets.<attrpath>.enable = false`. An include of a preset that is not loaded, or a cycle of includes, fails when the presets load, and the message names the presets.

`includes` and `tools` take refs, not string literals. Prefer explicit `tools.<attrpath>` over `with tools;` when a binding would shadow the registry.

## Preset declarations

A preset file returns a thin declaration: an attrset, or a function of `lib`, `tools`, `presets` and `stdlib` that returns one. Its fields:

| Field | Shape | Meaning |
| --- | --- | --- |
| `path` | segment list | Optional. Must equal the file location, which is the identity. |
| `description` | string | Appended to the description of the enable option. |
| `when` | bool or `cfg → bool` | Trigger. Omitted: the category's availability when the path is bound to a policy, else `true`. |
| `requires` | list of `{ assertion = bool or cfg → bool; message = string; }` | Conditions checked only when the preset is triggered. |
| `tools` | list of tool refs | Tools to enable when the preset applies. String literals are rejected. |
| `includes` | list of preset refs | Presets turned on when this one applies. |
| `provides` | list of obligation ids | Obligations covered while the preset applies. |
| `project` | attrset or `moduleArgs → attrset` | devenv config applied only when the preset applies. |
| `module` | devenv module | Imported whether or not the preset applies; declare options here. |
| `exportTasks`, `workflows` | see the tasks contract (#217) | Lowered only when the preset applies on a host with `options.tasks`. |
| `defaultEnable` | bool | Default of `presets.<path>.enable` (else `false`). |
| `categoryPolicy` | policy id, `false` or null | Category binding override. |
| `extraOptions` | attrset of options | Declared beside `enable`, `strict` and `result`. |
| `gitignore` | list of strings | Paths the managed `.gitignore` section adds while the preset applies; the gitignore generator validates it. |

Every preset gets `presets.<path>.enable`, `presets.<path>.strict` and an internal `presets.<path>.result` (`applied`, `triggered`, `inert`, `warnings`, `includeTools`). `presets.strict` (default `true`) makes an unmet requirement fail evaluation; `presets.<path>.strict = false` warns and leaves the preset inert instead. A per-preset `strict` only defaults from the global knob: a global `presets.strict = false` downgrades every preset to a warning, even one that sets `strict = true`, while a per-preset `false` never re-enables throwing. A `requires` entry that is not an attrset with an `assertion`, a non-string `message`, or an assertion that is not a bool is an error either way.

`categoryPolicy = false` unbinds the preset from its category. A string selects that policy id and must be one that exists. Omitted, the policy comes from the path head (`python.*` → `python`, `services.postgres.*` → `services.postgres`): its availability becomes the `when` when the preset declares none, and its `requires` are always appended, even when the preset sets an explicit `when`.

A preset that selects more than one tool on an exactly one or zero or one node fails its requirements (or warns and goes inert when not strict); this is the per-preset early check beside the merged-set assertions in [Category cardinality](#stdlib-category-cardinality). A node's `multiCardinality` relaxes that upper bound in both places: the harness node is exactly one with `any-of`, so a multi-harness setup may select more than one. The registry is the category tree plus every loaded tool, so the caller's own tools count too.

## Obligations

An obligation is something a project has to cover, written as `<family>.<capability>`. A leaf covers one by listing its id under `provides`: a tool while it is enabled, a preset while it applies, a catalog linter while it is on. An id that is not in the table is an error when the leaf loads.

| Applies | Obligations |
| --- | --- |
| Always | `ci.pipeline`, `ci.tests`, `nix.format`, `nix.lint`, `commit.message`, `secrets.scan`, `shell.lint`, `shell.format`, `data.yaml`, `data.toml`, `data.json`, `actions.lint`, `text.typos`, `text.prose`, `hygiene.trailing-whitespace`, `hygiene.eof-newline`, `hygiene.large-files`, `hygiene.case-conflicts`, `hygiene.merge-conflicts`, `docs.link-check` |
| Both `presets.rust.tuist` and `presets.cache.mr-boxington` applied | `cache.tuist-mr-boxington-exclusive` |
| `languages.python.enable` | `python.format`, `python.import-sort`, `python.upgrade`, `python.best-practices`, `python.types` |
| `languages.rust.enable` | `rust.format`, `rust.lint` |
| `languages.go.enable` | `go.format`, `go.lint` |
| `languages.javascript.enable` | `javascript.format`, `javascript.lint` |
| `languages.typescript.enable` | `typescript.format`, `typescript.lint`, `typescript.types` |
| Any of those five languages | `supply.advisories` |
| `tools.opengrep.enable` | `scanners.opengrep` |

A leaf lists only what it does. Ruff covers the four Python style obligations and not `python.types`. Prettier covers the two format obligations and no lint one. Biome, run as a linter, covers the two lint obligations and no format one. `tests/unit/stdlib/obligations.nix` holds the ids and what each framework leaf provides.

Consumers add their own ids with `lib.devenv.load { obligations = [ … ]; }` (#309). A declaration is `{ id = "<family>.<capability>"; applies ? cfg: true; description ? ""; }`. The id joins that load call's table only: consumer presets and tools may list it under `provides`, and `stdlib.policy` gains the `<family>` and `<capability>` knobs for it (see [Policy](#stdlib-policy)). A declaration that repeats a pin id fails load with MSG-LOAD-OBLIG; a malformed id, an unknown field or the same extra id twice is an error naming the declaration. Without the registration, a leaf that provides the id still fails to load.

Every obligation has a framework leaf that covers it. Nothing auto-enables: catalog linters and presets default off unless the declaration sets `defaultEnable = true`. An applicable obligation that is not covered fails evaluation with one message that names each open id and the loaded leaves that can cover it.

An obligation holds when one of these is true:

1. A leaf that lists it under `provides` is on (preset applied, tool or catalog linter enabled).
2. `stdlib.policy.<family>.<capability>.providedBy = [ "…" ];` names what covers it outside devenv.
3. `stdlib.policy.<family>.<capability>.waiver = "…";` waives it with a non-empty reason.

A `graceUntil` date does not hold an obligation; it postpones the failure (see [Policy](#stdlib-policy)).

| Obligations | Framework leaf (turn on explicitly) |
| --- | --- |
| `shell.format` | `linters.shfmt` |
| `docs.link-check` | `linters.lychee` |
| `javascript.lint`, `typescript.lint` | `presets.javascript.lint.biome` |
| `typescript.types` | `presets.typescript.type.tsc` |
| `supply.advisories` | `presets.ci.github_actions.advisories` |
| `scanners.opengrep` | `presets.scanners.opengrep` |

`cache.tuist-mr-boxington-exclusive` has **no** framework provider on purpose: enabling both presets applies the conflict, and evaluation stays fail-closed until you disable one preset or waive with `stdlib.policy.cache.tuist-mr-boxington-exclusive.waiver = "…";`. mr-boxington prepends a user-level `cargo` shim that shadows Tuist’s `TUIST_CARGO_EXECUTABLE` routing.

Copy `examples/starter-presets/starter/` to your `presets/starter/` for a composition that meets every id when the matching languages are on. See [Consume the package](#apply).

## Policy

`stdlib/policy.nix` (exported as `stdlib.policy`) is the fail-closed obligation policy loaded by `stdlib.devenv.load`. Each applicable obligation resolves in this order:

1. **Met** - a covering leaf is on, `providedBy` is non-empty, or a waiver with a reason is set.
2. **Grace** - the id's `graceUntil` date is today or later.
3. **Family mode** - `stdlib.policy.<family>.mode` (`strict`, `warn`, `off`), else `stdlib.policy.<family>.strict` (`false` = `warn`), else the global mode.
4. **Global** - `stdlib.policy.strict` (default `true`) decides between failing and warning; a valid global `stdlib.policy.graceUntil` passes instead of failing.

| Option | Type | Default | Meaning |
| --- | --- | --- | --- |
| `stdlib.policy.strict` | bool | `true` | `false` warns instead of failing for open obligations. |
| `stdlib.policy.graceUntil` | `YYYY-MM-DD` or null | null | Global grace date. |
| `stdlib.policy.today` | `YYYY-MM-DD` or null | null | Date grace is compared against. Defaults to `DEVENV_STDLIB_TODAY` when it is `YYYY-MM-DD`, else the evaluator's current date when it exposes a clock, else none (grace inactive, still fail closed). |
| `stdlib.policy.<family>.mode` | `strict`, `warn`, `off` or null | null | Per-family override. `off` neither fails nor warns. |
| `stdlib.policy.<family>.strict` | bool or null | null | Shorthand when `mode` is unset: `false` = `warn`. |
| `stdlib.policy.<family>.<capability>.providedBy` | list of strings | `[ ]` | What covers the id outside devenv. |
| `stdlib.policy.<family>.<capability>.waiver` | string or null | null | Why it does not apply here. |
| `stdlib.policy.<family>.<capability>.graceUntil` | `YYYY-MM-DD` or null | null | Per-id grace date; it wins over the family mode. |

A consumer extra id from `load.obligations` adds its family and capability to this tree, so the family and per-id rows apply to it too.

Dates are `YYYY-MM-DD`; the options check that shape, not the calendar (an impossible day such as `2026-02-31` is not rejected). Pure evaluation has no clock and an empty environment, so pin `stdlib.policy.today` there. `stdlib.policy` also exports the helpers `families`, `policyOf`, `coveringLeaves`, `statusOf`, `suggestProviders`, `openMessage`, `resolve`, `graceActive` and `todayOf` for inspection and tests; `todayOf` reads the pinned `today`, `DEVENV_STDLIB_TODAY` or the clock, so it is not pure.

The open-obligation message names each unmet id, the loaded leaves that can provide it (or `(no framework provider)`), and the `providedBy` / `waiver` hint lines. Ids are aligned in a 32-column field; a consumer extra id longer than that renders with one separating space instead of failing the message.

## Debtmap

`stdlib.devenv.load` ships the debtmap policy too: `debtmap.*` options (thresholds, ignore patterns, entropy, constructors, god-object limits, scoring, output format, `extra`) and the generated `.debtmap.toml` (gitignored; devenv writes it on `devenv:files`). `debtmap.extra` merges last into the generated TOML.

Debtmap is opt-in per supported language, like the opengrep scanner: `debtmap.enable` defaults to true only after a language's debtmap preset applied (`presets.<lang>.debtmap.enable = true` for rust, python, javascript, typescript or go). Until then neither the file nor the `debtmap` prek hook is active. Set `debtmap.enable = false` to force it off; forcing it on still requires at least one language preset (evaluation fails otherwise). Upgrading from a version where debtmap was always-on: set `presets.<lang>.debtmap.enable = true` for each language to keep the hook. The hook reads the generated file; the `debtmap` binary comes from the non-Nix catalog (`modules/non-nix/catalog.toml`).

## Categories

`stdlib/categories.nix` is a tree. Each node has one cardinality. The names in the tree are hyphenated compounds: exactly one, any of, zero or one, and bundle. Resolve a node with a dotted path such as `lang.python.linters` or `harness`. Sibling exclusion, when presets grow it, stays inside that node.

Profilers are not one flat node. `profilers.cpu` and `profilers.memory` are separate. `valgrind` and `cargo-valgrind` are registered on `profilers.memory`. CPU names (`samply`, `py-spy`, `cargo-flamegraph`, `pprof`) sit on `profilers.cpu`. A name in the tree is not a tool module.

`harness` uses the exactly one cardinality. Its `multiCardinality` is `any-of`, which relaxes only the upper bound, so a multi-harness setup may enable more than one. The registered names are `opencode`, `claude-code`, and `codex`.

`ai-gateways` is zero-or-one. `9router` and `litellm` are shelved and are not registered tools.

## Category cardinality

`stdlib.devenv.load` enforces the two exclusive cardinalities through module `assertions`. A node with the exactly one or the zero or one cardinality fails when more than one loaded tool whose `category` is that exact path is enabled. Tools on child nodes count for the child, not the parent. Any of and bundle nodes never fail. A node's `multiCardinality` relaxes only the upper bound: it is the effective cardinality for the "at most one" check, while must-pick stays on the declared exactly one. So the harness node (exactly one, multi `any-of`) allows more than one enabled harness tool, and still requires one under must-pick.

```text
stdlib.categories: category shell.prompt: zero-or-one node allows at most one enabled tool (got 2: oh-my-posh, starship)
```

Zero enabled tools is valid for every node by default. **Must-pick** makes zero fail on exactly one nodes under the languages and fixtures you name. Fixtures are devenv `services.*` ids.

```nix
stdlib.categories.mustPick.languages = [ "python" ]; # or "all", or "python"
stdlib.categories.mustPick.fixtures = "all";
```

Must-pick covers every exactly one node under `lang.<id>` (or `services.<id>`), and only while that language (or service) is available under its category policy. A scoped language that is off does not fail. The pin tree has no exactly one node under `lang.*` or `services.*`, so must-pick acts on nodes you add with a [category overlay](#stdlib-category-overlays). An unknown id fails load (`stdlib.categories.mustPick.languages: unknown language id(s): …`).

## Category registry

A category node's `tools` list names the tools registered on it, and may stay empty. Overlay nodes accept `tools` as well. Two knobs, both off by default, under `stdlib.categories.categoryRegistry`:

| Option | Effect |
| --- | --- |
| `autofill` | Adds every loaded tool's name to its category node, after the hand-listed names. |
| `requireCensus` | Fails load when a loaded tool's name is missing from its node's list, hand-listed or autofilled. |

The read-only `stdlib.categories.categoryRegistry.nodes` holds the effective lists: an attrset from category path to tool names, for every node with at least one.

The census covers every loaded tool, framework catalog included. Most catalog tools (for example `ruff` on `lang.python.linters`) are not hand-listed on their pin nodes, and an overlay cannot add `tools` to a pin node, so `requireCensus` alone fails under `stdlib.devenv.load`. Turn on both knobs together:

```nix
stdlib.categories.categoryRegistry = {
  autofill = true;
  requireCensus = true;
};
```

## Category policies

`stdlib/category-policy.nix` (exported as `stdlib.categories.policy`) declares **category-wide** prerequisites once per namespaced language or service category. Enabling any preset under `<lang>.*` or tool under `lang.<lang>.*` requires that category’s toolchain to be available — leaves do not copy the same `when` / `requires` clause. Service categories use the same pattern with policy id `services.<id>` against `services.<id>.enable`.

**Wired languages and services:** every devenv `languages.*` / `services.*` id from `stdlib/devenv-supported.nix` (cachix/devenv v2.4.0 modules) has a `lang.<id>` (with `linters` child) or `services.<id>` node and a matching policy. A language is available when `languages.<id>.enable` is true **or** `stdlib.categories.policies.<id>.available = true`. A service is available when `services.<id>.enable` is true **or** `stdlib.categories.policies."services.<id>".available = true`. Descendants inherit. Leaf-specific `requires` (for example `typescript.bundler`) stay on the leaf. For the unused-category warnings and the gitignore templates, a language enabled only by another language's devenv module does not count as available: opt it back in with an explicit `languages.<id>.enable = true`, `stdlib.categories.policies.<id>.available = true` or `stdlib.categories.policies.<id>.mode = "on"`. When definition provenance is unavailable, the enable counts as before. A project that compiles C artifacts (for example a Ruby or Crystal project whose native extensions produce `*.o`) must enable C explicitly, or declare its own ignore lines, because using a C tool or preset does not restore the C template.

Empty directory scaffolds live under `tools/lang/<id>/`, `presets/<id>/`, and `presets/services/<id>/` (README markers only; loaders skip `_*.nix` and non-`.nix` files). Framework tool leaves exist only for languages that already ship presets (python, rust, go, javascript, typescript, …).

Shared JS/TS presets under `javascript.*` (`javascript.lint.prettier`) set `categoryPolicy = "javascript-or-typescript"` so they inherit when either language is available. JavaScript-only leaves (`javascript.debtmap`, `javascript.supported`) keep the plain `javascript` policy.

| Surface | Enforcement |
| --- | --- |
| Presets (`python.lint.ruff`, `rust.lint.clippy`, `go.lint.gofmt`, …) | Omit `when` → inherit category `available` as `when`. Category `requires` are always appended (strict throw / warn+inert via existing `realize`). Optional `categoryPolicy` on a leaf overrides the path-derived policy id. |
| Tools (`tools.ruff` under `lang.python.linters`, …) | When `tools.<name>.enable`, module `assertions` require category availability. |

To add another language after a devenv bump: append the id to `stdlib/devenv-supported.nix` and add the matching `tools/lang/<id>/` + `presets/<id>/` README scaffolds. Policies and `lang.<id>` nodes are generated from that list. A loader given `devenvModules` also picks up new ids from that devenv tree before the snapshot is bumped — see [Loaders](#stdlib-loaders).

**Mode:** every policy id, pin or overlay, has `stdlib.categories.policies.<id>.mode`. `"auto"` (the default) follows the availability rules above. `"on"` forces the policy available and `"off"` forces it unavailable, for presets, tools and `languageAvailable` / `serviceAvailable` alike. `stdlib.categories.policy.effectiveAvailable id auto cfg` applies the same rule to your own predicate, and `mkPolicy` builds a policy record whose `available` honors mode.

```nix
stdlib.categories.policies.python.mode = "off"; # python leaves fail even with languages.python.enable
```

## Category overlays

The pin tree is closed. A repository adds its own paths and policies with the `categories` argument of `stdlib.devenv.load`: a path to a `.nix` file (a function receives `lib` and `stdlib`), or an attrset.

**Form A** is a tree. It adds private paths under the pin. A path under `lang.<id>` inherits that language's policy.

```nix
# categories-overlay.nix
{
  lang.python.spikes.lab.description = "Python spike tools.";
}
```

A tool with `category = "lang.python.spikes.lab"` loads, and needs python available like any other `lang.python.*` tool.

**Form B** is `{ tree, policies }`. It also adds overlay-local policy ids, built with `stdlib.categories.policy.mkOverlayPolicy`, and attaches them to nodes with `categoryPolicy`:

```nix
{ stdlib }:
{
  tree.rnd.lab.categoryPolicy = "rl-training";
  policies.rl-training = stdlib.categories.policy.mkOverlayPolicy {
    message = "RL training env required";
    available = cfg: cfg.myProject.rlLab.enable or false;
  };
}
```

An overlay policy is available when its `available` predicate holds (omitted means never) or `stdlib.categories.policies.<id>.available = true`. `mode` applies on top: `stdlib.categories.policies.rl-training.mode = "on";`. Overlay policy ids cannot contain a dot.

| Overlay node | Meaning |
| --- | --- |
| `cardinality` | A pin cardinality. Default `bundle`. |
| `description` | Free text. |
| `categoryPolicy` | A pin or overlay policy id. |
| `tools` | Tool names registered on the node. Default `[ ]`. See [Category registry](#stdlib-category-registry). |
| any other attribute | A child node. |

A tool binds every `categoryPolicy` on its category path. A Form B policy nested under `lang.<id>` (for example `tree.lang.python.lab.categoryPolicy = "py-lab"`) therefore needs both python and `py-lab`. A tool's own `categoryPolicy` still wins, and `categoryPolicy = false` leaves it unbound. Presets may name an overlay id in `categoryPolicy`.

**Collisions fail load.** An overlay passes through pin nodes only to add children. A path that ends at a pin node (`lang.python = { };`) or sets a field on one (`harness.cardinality = "any-of";`), and a policy id the pin already defines (`policies.python`), throw:

```text
stdlib.assert.loader: categories overlay collision: path lang.python is a pin category; an overlay may only add child paths under it
stdlib.assert.loader: categories overlay collision: policy id python is a pin policy
```

An unknown `categoryPolicy` id, a bad cardinality, or a `policies` value not built by `mkOverlayPolicy` also fail load. A Form A root named `tree` or `policies` must be written as Form B. Overlay-only paths are not reported as unused categories. Leaf files still receive the pin `stdlib.categories`; only the loader resolves against the merged tree.

## Unused category warnings

`stdlib/category-warnings.nix` (exported as `stdlib.categories.warnings`) warns when a language or service category is **available** but **unused**: no enabled tool under that category prefix and no applied preset under the matching attrpath.

| Category path | Preset attrpath | Availability |
| --- | --- | --- |
| `lang.<id>` | `<id>.*` | `languages.<id>.enable` or `categories.policies.<id>.available` |
| `lang.<id>.linters` | `<id>.lint.*` | same as `lang.<id>` |
| `services.<id>` | `services.<id>.*` | `services.<id>.enable` or `categories.policies."services.<id>".available` |

A language enabled only by another language's devenv module is not available here; an explicit `languages.<id>.enable`, `stdlib.categories.policies.<id>.available = true` or `mode = "on"` opts it back in.

**Shared any-of groups:** languages in `stdlib.categories.policy.anyOfLanguageGroups` (today `javascript` and `typescript`) share usage only through presets and tools bound to the shared policy, such as `categoryPolicy = "javascript-or-typescript"`. Such an applied preset or enabled tool counts for both languages, for `lang.<id>` and, when it is a linter, `lang.<id>.linters`. For example, the docs site enables only TypeScript and is formatted by `javascript.lint.prettier`, so `lang.typescript.linters` is not reported as unused. With both languages enabled, applying only the JavaScript-only `javascript.debtmap` leaves `lang.typescript` reported as unused.

Warnings go through module `warnings`, `stdlib.log.warn'` during the status inventory, and the report section **Unused available categories**. Opt out with `stdlib.categories.warnings.enable = false`. Under `stdlib.devenv.load`, every loaded tool that is enabled counts as usage. Outside the loader, pass the inventory as `stdlib.categories.warnings.toolIndex` (`[ { name, category, enable } ]`). An entry may also set `categoryPolicy`, for example `categoryPolicy = "javascript-or-typescript"`, to count as shared usage.

`stdlib.categories.warnings.strict = true` turns each unused-category warning into a failed assertion. `enable = false` still wins: nothing warns or fails.

### Unrelated participation

A tool or preset that sets `categoryPolicy` explicitly takes part in that policy from outside its usual paths. The loader warns when that leaf's own path looks unrelated to the policy:

| Policy | Related tool categories | Related preset attrpaths |
| --- | --- | --- |
| `<lang>` | `lang.<lang>.*` | `<lang>.*` |
| `services.<id>` | `services.<id>.*` | `services.<id>.*` |
| any-of group (`javascript-or-typescript`) | any member language's | any member language's |
| overlay id | overlay paths whose node sets that `categoryPolicy` | the same paths, with `lang.` dropped and `linters` as `lint` |

```text
category policy python: tool py-shell participates via categoryPolicy but its category shell looks unrelated (expected under lang.python); set stdlib.categories.policies.python.unrelatedParticipation.warn = false to silence
```

Only enabled tools and applied presets are checked. Silence one policy with `stdlib.categories.policies.<id>.unrelatedParticipation.warn = false`, or all of them with `stdlib.categories.warnings.unrelatedParticipation.enable = false`. These stay warnings under `strict`.

## Coding harnesses

`stdlib/harness.nix` is the shared foundation from [issue #32](https://github.com/devenv-stdlib/devenv-stdlib/issues/32): option shapes, a config path under `$HOME`, install kinds (`nix`, `catalog`), and the devenv `project` payload tools use via `mkTool`.

`secretEnv` entries are environment variable names. A literal is rejected. Values are not written into the Nix store.

OpenCode, Claude Code, and Codex product modules are [issue #33](https://github.com/devenv-stdlib/devenv-stdlib/issues/33), [issue #34](https://github.com/devenv-stdlib/devenv-stdlib/issues/34), and [issue #35](https://github.com/devenv-stdlib/devenv-stdlib/issues/35). This file does not install them. Follow-up tools land at `tools/harness/<name>.nix`.

### Add a community harness

Tool and preset files loaded by `stdlib.devenv.load` receive the same helpers as the `stdlib` argument. Outside the loader, read them from the flake input as `inputs.devenv-stdlib.lib.harness`. Both the Copier template and a hand-pinned tree use the loader described in [Consume the package](#apply).

| Helper | Result |
| --- | --- |
| `stdlib.harness.category` | `"harness"`, the category for coding harness tools |
| `stdlib.harness.installKinds` | `[ "nix" "catalog" ]`. A harness that updates itself uses `upgrade = "self"` |
| `stdlib.harness.options name` | Options `enable`, `package`, `configDir`, `model`, `provider`, and `secretEnv`. The loader already declares `enable`, so remove it before adding the rest to a tool |
| `stdlib.harness.configPath vendor file` | `.config/<vendor>/<file>`, relative to `$HOME` |
| `stdlib.harness.toolPath name`, `stdlib.harness.presetPath name` | Conventional paths `tools/harness/<name>.nix` and `presets/harness/<name>.nix` |
| `stdlib.harness.payloads { name, secretEnv?, project? }` | `{ project = …; }`, containing the given project configuration plus `name`, which sets devenv's project `name`. Rejects `secretEnv` entries that are not environment variable names |

Create `tools/harness/acme-agent.nix`. Replace `hello` with the harness package:

```nix
{ lib, stdlib, ... }:
let
  harness = stdlib.harness;
  name = "acme-agent";
in
{
  inherit name;
  category = harness.category;
  install = {
    kind = "nix";
    attr = "hello";
  };
  options.tools.${name} = removeAttrs (harness.options name) [ "enable" ];
  project =
    { config, pkgs, ... }:
    let
      cfg = config.tools.${name};
    in
    {
      packages = [ (if cfg.package != null then cfg.package else pkgs.hello) ];
      env.ACME_AGENT_CONFIG = "${cfg.configDir}/config.json";
    };
}
```

Create an optional preset at `presets/harness/acme-agent.nix`:

```nix
{ tools, ... }:
{
  description = "Enable the Acme coding harness.";
  categoryPolicy = false;
  tools = [ tools.harness.acme-agent ];
}
```

Load both directories and enable the preset in `devenv.nix`:

```nix
{ inputs, ... }:
{
  imports = [
    (inputs.devenv-stdlib.lib.devenv.load {
      tools = [ ./tools ];
      presets = [ ./presets ];
    })
  ];

  presets.harness.acme-agent.enable = true;
  tools.acme-agent.model = "example-model";
  tools.acme-agent.secretEnv = [ "ACME_API_KEY" ];
}
```

The default `configDir` is the path returned by `stdlib.harness.configPath "acme-agent" "config.json"` without the file name.

To enable only the tool, set `tools.acme-agent.enable = true`. Tools contributed to this repository under `tools/harness/` are included automatically. The framework's default preset roots do not include `presets/harness/`, so keep optional harness presets in the consumer project and pass its `presets` directory to the loader.

## Logging

`stdlib.log` is the only logging API for tools and presets (`trace` / `debug` / `info` / `warn` / `warnIf` and the `'` variants). It wraps [nix-log](https://github.com/rvolosatovs/nix-log) privately via `mkLog`. Do **not** import `inputs.nix-log` or the raw nix-log library — nix-log is an implementation detail of `stdlib/log.nix`. Level is gated by `NIX_LOG` (default `WARN`).

## Status report

`stdlib.report` builds an inventory of applied presets (nested attrpaths like `python.lint.ruff`), enabled tools, enabled `git-hooks` / pre-commit hooks, and the CI build matrix. Tool inventory walks nested `tools.*` trees and lists every attrs leaf with a bool `enable` (today `tools.<leaf>.enable`; dotted paths if enable ever nests). After **Enabled tools**, the summary prints `Use navi <tool name> to understand its usage.` — each stdlib tool leaf has a matching sheet in `cheats/<leaf>.cheat` (first tag = leaf name; `NAVI_PATH` prepends `cheats/` in `devenv shell`). The devenv loader forces that summary through module `warnings` and a Nix-built `enterShell` `printf` (no wrapper scripts). Toggle with `stdlib.report.enable` and `stdlib.report.enterShell`.

`stdlib.report.formatReport` renders the sections in a fixed order: `Applied presets`, `Inert presets (triggered, not applied)`, `Enabled tools` plus the navi hint, `Enabled linters (treefmt)`, `Enabled git-hooks / pre-commit`, `Unused available categories`, `Build matrix` (populated form: `Build matrix (test.yml strategy):`), `Generated files` (omitted when empty). An empty section reads `(none)`. The matrix section says `(not available in this evaluator)` when no matrix is produced, `empty (no-language-matrix)` for an empty plan, and otherwise one line per enabled language with its `/`-joined cells and the runner list. `enterShell` only dry-runs generated files: `cmp` against the source for `mode = "copy"`, the last byte for `mode = "ensure-newline"`, and `<script> --dry-run` for `mode = "block"` (the writer owns the splice; read-only holds only if it honors `--dry-run`). The `stdlib:update-generated` and `ci:update-*` tasks do the writes. `tests/unit/stdlib/report.nix` pins this contract.

The language/OS `test.yml` matrix strategy is the composable preset `presets/ci/github_actions/language-matrix.nix` (attrpath `ci.github_actions.language-matrix`). Shared expansion lives in `stdlib.ci.matrix` (`expand` / `plan` / `forProfile` / `report`, plus `profilesForArches`, fixture/process catalogs, and `pr`/`schedule`/`push` expansion profiles); runner labels and facts (GitHub-hosted and external providers such as Depot/RunsOn) live in `stdlib.ci.runners`, the single source of truth for the matrix path, and profiles are referenced by catalog id; GHA YAML is `stdlib.ci.backends.github_actions.render` (the `versions.workflowText` and `versions.matrixReport` shims are removed; `stdlib.versions` exposes `languageMatrixPlan` and `languageMatrixReport`), and `stdlib.assert.ci` checks the plan at generate time (step effect, runner OS, CPU/memory floors; see [CI asserts](#ci)). Optional **AttachmentPlan** extras (`stdlib.ci.attachments`) splice into GHA job step slots; empty plan is a no-op. The PR quality / AI-slop workflow is the **opt-in** preset `presets/ci/github_actions/anti-slop.nix` (attrpath `ci.github_actions.anti-slop` → `pr-quality.yml`; enable with `presets.ci.github_actions.anti-slop.enable = true`). The [Aletheore](https://www.aletheore.com) PR review workflow is the **opt-in** preset `presets/ci/github_actions/aletheore.nix` (attrpath `ci.github_actions.aletheore` → `aletheore.yml`; enable with `presets.ci.github_actions.aletheore.enable = true`).
## Exec asserts and tempered codebases

Some asserts need to run a program during evaluation: the `minVersion` probe on a tool leaf, and the commands a project lists in `stdlib.assert.exec.commands`. This repository may not be trusted, so running programs at evaluation time is **off by default**. `stdlib.assert.exec.enable = true`, `devenv.local.nix`, or `STDLIB_ASSERT_EXEC_ENABLE=1` (impure evaluation only, and only the exact value `1`) turns it on; there is no `enableInCI`, and `CI=true` alone does nothing. A configured check that is disabled warns once with the affected names instead of failing.

`stdlib.assert.exec.commands` is a list of `{ name; argv; packages ? [ ]; }` entries (a bare argv list is named after its first word). `argv` is a non-empty list of strings and never a shell string: a shell string or empty argv fails with `MSG-EXEC-ARGV`. `packages` are the command's build inputs, since the sandbox starts bare. When exec asserts are enabled, a non-zero exit fails load with `MSG-EXEC-FAIL`; exit 0 passes. When they are off, configured commands only produce the one `MSG-EXEC-DISABLED` warning. Commands and probes run in the Nix sandbox, which grants no network in v1. Prefer a config assert when a parser exists.

```nix
# devenv.local.nix
{
  stdlib.assert.exec.enable = true;
  stdlib.assert.exec.commands = [
    {
      name = "jq-version";
      argv = [ "jq" "--version" ];
      packages = [ pkgs.jq ];
    }
  ];
}
```
## Config asserts

`stdlib.assert.config` is a list of fail-loud checks over project files, empty by default: listing an entry is the opt-in. Each entry is `{ path, format ? "auto", expect ? { }, pred ? null, message ? "", lens ? null, lenses ? [ ] }` and is checked during load against the project root (`DEVENV_ROOT`):

| Field | Meaning |
| --- | --- |
| `path` | File relative to the project root (absolute allowed for non-Augeas formats). |
| `format` | `auto` (extension: `.json`, `.toml`, `.yaml`/`.yml`, `.hcl`/`.tf`/`.tfvars`), `json`, `toml`, `yaml`, `hcl` or `augeas`. Augeas always needs an explicit format. |
| `expect` | Dotted key paths (lists address literal dots) mapped to the value they must hold, e.g. `expect."server.port" = 8080`. Numeric segments index JSON arrays. |
| `pred` | Parsed value → bool. Set `expect` or `pred`, not both. |
| `message` | Consumer suffix appended to a failed `pred`, in parentheses. |
| `lens` | Augeas lens module name for `format = "augeas"` (e.g. `Nginx.lns`). A lens listed in `lenses` uses its module name too. |
| `lenses` | Extra Augeas lens files or directories, searched after the stock lenses. Opt-in: empty (the default) is stock lenses only. |

JSON and TOML parse natively (`fromJSON` / `fromTOML`); YAML converts through `yq-go` and HCL through `hcl2json` (import-from-derivation, sandboxed, no network). Augeas uses the nixpkgs `augeas`/`augtool` package rooted at the project (`-r` / `AUGEAS_ROOT`; the host `/` is refused). Stock lenses are always searched first, and `lenses` adds custom ones after them, so a custom file can add a lens Augeas does not ship but never replace one it does; each `.aug` / `.lns` file is read as module `<lowercase stem>.aug`. Checks fail closed: a missing file (`MSG-CFG-MISSING`), unknown format (`MSG-CFG-FORMAT`), broken converter input (`MSG-CFG-PARSE`), bad lens or Augeas root (`MSG-CFG-LENS` / `MSG-CFG-AUGEAS-ROOT`), mismatched value (`MSG-CFG-EXPECT`) or false predicate (`MSG-CFG-PRED`) fails the load. The pure helpers are public too: `stdlib.assert.parse.*`, `stdlib.assert.augeas.*` and `stdlib.assert.configFile`.

```nix
stdlib.assert.config = [
  {
    path = "pyproject.toml";
    expect."project.requires-python" = ">=3.12";
  }
  {
    path = "nginx.conf";
    format = "augeas";
    lens = "Nginx.lns";
    expect."http.server.listen" = "80";
  }
  {
    path = "vendor/app.conf";
    format = "augeas";
    lens = "Appconf.lns";
    lenses = [ ./augeas ];
    expect."port.port" = "9000";
  }
];
```

Prefer a config assert over an exec command whenever a parser exists (CFG-16): it is pure where it can be, never needs shell strings, and reports the file and key.

## Generated files

`stdlib.generated` is the registry of git-tracked files that stdlib writers own. Each entry is `{ path; task; script; source ? ""; mode ? "copy"; }`:

| Field | Meaning |
| --- | --- |
| `path` | File relative to `DEVENV_ROOT`. Absolute paths, `..` segments and `""` are rejected. |
| `task` | The devenv task that writes it (`ci:update-language-matrix`, `stdlib:update-gitignore`, …). |
| `script` | PATH command that writes it. The composite task runs it with its own arguments. |
| `source` | Desired contents for `mode = "copy"` (a store path). The copy writer fails without one instead of reporting stale forever. |
| `mode` | `copy` (default): replace the file with `source` bytes. `ensure-newline`: keep the contents, add only the missing trailing newline (an empty file is up to date). `block` (from #356): splice a managed section, preserving everything outside it. |

One entry per path: a duplicate is a failed assertion (`stdlib.generated: duplicate path <p>`) rather than two writers racing the same file.

The writers are `stdlib.generate.mkSyncFileExec` (copy) and `stdlib.generate.mkEnsureTrailingNewlineExec` (newline); both take `--dry-run` or `DEVENV_STDLIB_DRY_RUN=1` to compare only (exit 1 when stale), reject any other argument, and keep the target's mode (a new file gets the umask mode, not `mktemp`'s 0600).

`devenv tasks run stdlib:update-generated` runs every entry in order and exits non-zero if any writer failed; `DEVENV_STDLIB_DRY_RUN=1 devenv tasks run stdlib:update-generated` compares all of them without writing. When `stdlib.gitignore` is enabled and either `linters.lychee` is enabled or devenv generates the pre-commit configuration, `enterShell` automatically updates the managed `.gitignore` section, unless `DEVENV_STDLIB_DRY_RUN=1`. For other generated files, `enterShell` dry-runs them and the status report names the stale ones.

## Loaders

`stdlib.discover` lists `.nix` files under the directories you pass. It skips names that start with `_` and any `tests/` directory (colocated per-tool suites). The devenv preset collector applies the same `tests/` skip.

`stdlib.devenv.load { presets = [ ./presets ]; tools = [ ./tools ]; skills = [ ./skills ]; }` returns one devenv module: the framework catalog plus the caller's own directories. All arguments are optional; with none, the module is the framework catalog. An optional `categories` argument adds a Form A or Form B overlay to the category tree — see [Category overlays](#stdlib-category-overlays). `obligations = [ … ]` appends consumer obligation ids for this call (see [Obligations](#stdlib-obligations)).

An optional `devenvModules` argument is the devenv modules tree: the devenv input, or a path to its `src/modules` (a checkout root also works). The loader reads the language and service ids in its `languages/` and `services/` directories (`<id>.nix`, or `<id>/default.nix`) and adds any the `stdlib/devenv-supported.nix` snapshot lacks, with their `lang.<id>` / `services.<id>` nodes and policies. Snapshot ids always stay. Without `devenvModules`, the snapshot is the whole list.

```nix
stdlib.devenv.load {
  presets = [ ./presets ];
  devenvModules = inputs.devenv;
}
```

The loader also carries the policy modules: `linters.*` (catalog formatters and residual prek hooks), `debtmap.*` (options and the generated `.debtmap.toml`) and `stdlib.policy.*` (fail-closed obligations). A consumer that imports only the loader gets all three; nothing is enabled by default.

- A `presets` directory holds one directory per category: `presets/acme/baseline.nix` is `presets.acme.baseline`, and `presets/acme/default.nix` is `presets.acme`. A preset file directly in a `presets` directory has no category and is an error — the same diagnostic when a category directory that contains such a file is passed where the presets directory belongs. A category directory that only has nested leaves (for example `presets/acme/type/pyright.nix` with no `path`) does not trip that check and loads under names that omit the category; pass `./presets`, not one category.
- A `tools` directory holds tool files at any depth.
- A `skills` directory holds skill declaration files at any depth (each file may declare several skills).
- Names starting with `_` and `tests/` directories are skipped in all of them.
- A caller never passes the framework's own `presets/` or `tools/`. `load` rejects them, and it rejects the 1.x list form, with a message that shows the call to write.

This repository loads the catalog the same way. `modules/devenv.nix` reads the repository's own `lib` flake output (callable `outputs`) and imports `lib.devenv.load { presets = [ ../bundle ]; devenvModules = inputs.devenv or null; }`. Consumers put that load call in their own `devenv.nix` — see [Consume the package](#apply).

## Skills

A skill is a first-class entity beside tools and presets: an agent skill installed from an external git repository into `<root>/<namespace>/<name>`. A `skills` directory holds one declaration file per source (a list of `{ name, source, path, namespace?, description?, defaultEnable? }`); pass it to the loader:

```nix
stdlib.devenv.load {
  presets = [ ./presets ];
  skills = [ ./skills ];
}
```

The published loader also provides the [recommended skills](#skills-recommended-skills), enabled together with `stdlib.skills.recommended.enable`. The loader declares `skills.<name>.enable` (default `defaultEnable`, else `false`) and two tasks: `skills:install` materializes the enabled skills from their pinned sources, and `skills:update` re-pins every source at upstream HEAD and refreshes the lock. `stdlib.skills.root` (default `.agents/skills`) and `stdlib.skills.lockFile` (default `skills.lock.json`) tune the paths; the lock is read at task run time, so `update` then `install` sees the new pins. `stdlib.skills` also exposes the building blocks (`specs`, `checkLock`, `installScript`, `updateScript`, `taskIds`), and `mkTool` accepts `requiresSkills = [ skills.<name> ]` to enable and require a skill alongside a tool.

## No compat shims (pre-release)

There is no released public API yet, so empty re-export shims for old
`modules/hooks/*.nix`, `modules/ides/{cursor,vscode}`, and
`modules/languages/serena.nix` paths are **not** kept. Callers use
`presets/<lang>/<category>/*.nix` via `stdlib.devenv.load`. Do not reintroduce
dead shim files for paths that never shipped.

## What consumers pin

The pin's only flake output is `lib`. Wire it from `devenv.nix` (primary) after declaring the input in `devenv.yaml` — `consumer-devenv.yaml.example` and `consumer-devenv.nix.example`. An optional separate flake that only pins and follows nixpkgs is `consumer-flake.nix.example`:

```nix
devenv-stdlib.url = "github:devenv-stdlib/devenv-stdlib/<tag-or-sha>";
# follows = lockfile reuse of the pin's inputs (not a binary cache)
nixpkgs.follows = "devenv-stdlib/nixpkgs";
```

Bump the input (and lock) when you want a newer framework revision. `mkTool` and preset helpers come from the pin; import them with `stdlib.devenv.load` from `devenv.nix`.

## Community tools and presets

A tool file under `tools/` returns a declaration: an attrset, or a function of `lib` and `stdlib` that returns one. Enabling `tools.<name>.enable` applies its `project` payload to the shell.

```nix
# tools/profilers/cpu/samply.nix
{
  name = "samply";
  category = "profilers.cpu";
  install = {
    kind = "nix";
    attr = "samply";
  };
}
```

| Field | Meaning |
| --- | --- |
| `name`, `category` | Required. The enable option is `tools.<name>.enable`. Presets refer to the tool by its category path, such as `tools.profilers.cpu.samply`. |
| `install` | Required. `install.kind` is `nix`, `catalog`, `vscode-extension`, `docker-image`, `binary` or `project`. |
| `upgrade` | `flake`, `catalog`, `self` or `none`. |
| `project` | devenv config applied when the tool is enabled: an attrset, or a function of the module arguments (`pkgs`, `config`, `options`, `lib`, `stdlib`). |
| `tasks` | devenv tasks, registered as `<name>:<task>` when the tool is enabled and the host declares `options.tasks`. An attrset, or a function of the module arguments. |
| `dependsOn` | Names of tools that are enabled together with this one. |
| `requiresSkills` | Skill refs (`skills.<name>`) or names that are enabled and asserted with this tool. |
| `provides` | Ids of the [obligations](#stdlib-obligations) the tool covers while it is enabled. |
| `minVersion` | Fail-closed version gate: the installed CLI must report at least this version when exec asserts are enabled. Only for `nix`, `binary` and `catalog` install kinds. |
| `description` | Text added to the description of the enable option. |
| `categoryPolicy`, `options`, `imports`, `defaultEnable` | Less common. `stdlib/tool.nix` documents them. |

`install.kind` supplies what a declaration leaves out:

| `install.kind` | `upgrade` | `project` |
| --- | --- | --- |
| `nix` | `flake` | Adds `pkgs.<install.attr>` to the shell |
| `binary` | `self` | Adds `install.package pkgs` to the shell |
| `project` | `none` | Nothing |

A `project` in the declaration replaces the default one. The other kinds need `upgrade` written out.

A field that is not in the table is an error. The message names the file and, for a near miss, the field you probably meant. A tool file written as a devenv module, the 1.x shape, is rejected with a message that says how to convert it.

For binaries not in nixpkgs, use `install.kind = "binary"` with `install.package` as a `pkgs → derivation` function. The shared fetch helpers are `stdlib.binary.fromGithubRelease` and `stdlib.binary.fromZipRelease`; the tool file owns version pins and hashes — do not add one-off package modules under `stdlib/`.

A preset file under `presets/` returns a thin declaration: an attrset, or a function of `lib`, `tools`, `presets` and `stdlib` that returns one. Its fields are the [Preset declarations](#stdlib-preset-declarations) table; `provides` lists the ids of the [obligations](#stdlib-obligations) the preset covers while it applies. Any other field is an error that names the file and, for a near miss, the field you probably meant. Default is one preset per tool; bundle only when tools must ship together. `includes` takes preset refs (`includes = [ presets.python.lint.ruff ]`) and `tools` takes tool refs (`tools = [ tools.python.lint.pyright ]`).

`exportTasks` lowers tool-declared tasks into the devenv task graph; `workflows` composes edges around an anchor:

```nix
{ tools, ... }:
{
  tools = [ tools.cache.mr-boxington ];
  exportTasks = [ { tool = tools.cache.mr-boxington; only = [ "doctor" ]; } ];
  workflows = [
    {
      around = "rust:build";
      before = [ "mr-boxington:doctor" ];
      after = [ "mr-boxington:gc" ];
    }
  ];
}
```

When a tool is enabled and one or more presets export it, or several presets export the same tool, the loader defines each task body once. Workflow `before` and `after` edges from all of these sources are combined, and each edge appears once.

An `exportTasks` item is a tool ref, `{ tool = <ref|name>; only = [ "<leaf>" ]; }`, `{ name = "<tool>"; only = [ "<leaf>" ]; }` or a tool name. `only` keeps unqualified leaf names. Exporting a category (a ref with tools under it) is an error that names its leaves. A task body has one source: when the tool is enabled, its own lowered body supplies the fields it declares. Otherwise the first applied preset that exports a field supplies it, and identical exports from other presets are omitted. Conflicting exports still fail evaluation. Exported bodies are default definitions, so consumer definitions can override them.

The loader emits a warning when an applied preset's workflow names an `around` anchor that is not defined in the merged task graph. It also warns about cycles formed by `before` and `after` edges, including cycles that combine tool, preset, and consumer tasks. Dependency suffixes such as `@completed` refer to the same task. These warnings do not stop evaluation.

Tool refs carry their export payload under the reserved `_ref` attribute, which nested tools cannot overwrite; `_ref` is not a public API and is rejected as a tool path segment (#184).

Language support is **not** a megapreset named Python/Rust/…. Local language leaves are tool declarations under `tools/lang/<lang>/…` (same public API as other tools: `tools.<name>.enable`). Thin framework presets under `presets/<lang>/<category>/` keep attrpath identity (`python.lint.ruff`, `rust.lint.rustfmt`, …) and declare `tools = [ tools.python.lint.ruff ]` (plus an explicit `when` when needed); language gating comes from the category policy, not a copied `when` on every leaf. When applied, thin presets set `tools.<name>.enable = true`. Non-tool presets (debtmap, supported, bundler, ci presets, fixtures, …) stay as presets. `languages.*.enable` in the consumer `devenv.local.nix` decides which languages are on; disable one building block with `presets.python.lint.ruff.enable = false`. Opinionated multi-tool stacks belong in the consumer repo (see `presets/examples/`).

### Build cache without mise

`presets.cache.mr-boxington` works in a repository that has no mise. Its
`mr-boxington:setup` task runs `mbx setup --local`, which exits 0 and only
warns that mise is required for its `[wrappers]` integration; the Cargo shim
is installed and the action cache is usable without it. With mise, run
`mbx setup` after shell entry if the mise Cargo wrapper is wanted; setup is no
longer ordered after `mise:install` (reasoned, not measured in a mise tree).

With defaults the second checkout of a pure-Rust crate is served by target
seeding (`mbx[target]: copied …`) and no compilation unit is bypassed; the
only bypass is the final native link, `unportable-native-link`, because the
selected linker cannot be identified. A crate with native dependencies also
bypasses each native link (measured: `3 bypassed`, all
`unportable-native-link`). Real cache hits are measured only with seeding and
incremental compilation off: run
`mbx settings set target.seed false`, `mbx clean`, then
`CARGO_INCREMENTAL=0 cargo build`. These settings are global to mbx; restore
seeding with `mbx settings set target.seed true`. The preset does not change
them.

In a repository without mise (the measured case), `mbx setup --local` writes
outside the repository: the Cargo shim in
`$HOME/.local/share/mbx/bin` on Linux (on macOS
`$HOME/Library/Application Support/mbx/bin`, upstream's documented path,
untested here), a rust-analyzer `check.overrideCommand` in
`$HOME/.config/rust-analyzer/rust-analyzer.toml`, and the cache under
`$HOME/.cache/mbx`. With mise, setup also writes project-scoped Cargo wrapper
configuration into the generated `mise.toml`, which `devenv:files`
regenerates; re-run `mbx setup` after shell entry. It never edits shell
startup files (checked before and after setup in a throwaway home on Linux).
To undo it, run `mbx setup --uninstall` for the selected scope (it keeps the
Cargo shim), then remove the shim directory and the rust-analyzer override
(or file), and run `mbx gc` or remove the cache directory.
