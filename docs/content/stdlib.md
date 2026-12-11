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

`stdlib/version.nix` holds `version`. `apiVersion` is that version's major component (`0` while the version is `0.y.z`).

On a release, semantic-release runs `includes/update/stdlib-version.sh` and commits the rewritten `version`. `@semantic-release/git` records `stdlib/version.nix`.

A breaking change to exported attribute paths needs a `!` before the colon in the subject (`feat(stdlib)!:`) or a `BREAKING CHANGE:` footer. semantic-release uses the conventionalcommits preset, which reads either one and bumps the major, so `apiVersion` follows. New attributes that keep the old paths use `feat(stdlib):`.

`tests/unit/stdlib/api.nix` snapshots every exported path. An API edit that does not update that list fails nix-unit.

The snapshot has two tiers. A path in `stablePaths` is kept through the major version. A path in `experimentalPaths` is exported and tested, and may change in a minor version with a line in the migration notes.

The policy modules of the pin are stable: the pure `stdlib.linters`, `stdlib.debtmap` and `stdlib.policy` helpers, and the option surface reached through `stdlib.devenv.load` (`linters.*`, `debtmap.*`, `stdlib.policy.*`). Repo-private material (`bundle/`, `modules/hooks/import-guard.nix`) is not part of the pin.

`tests/unit/surface.nix` snapshots the rest of what a consumer types: the option paths, task names and script names that loading the catalog declares.

## Helpers

The pure helpers live under `stdlib/`, including `stdlib/project.nix` and `stdlib/versions.nix`. `tests/integration/default.nix` copies the repository into the Nix store and evaluates those two files from the copy. No path under `modules/` re-exports a helper.

`stdlib.mkTool` is the tool schema from `stdlib/tool.nix`: `meta` checks one declaration and `specs` reads tool files.

`stdlib.toolchainCatalog` is the release-cycle catalog in `modules/languages/catalog.json`. Pass it to `stdlib.versions { catalog = stdlib.toolchainCatalog; }` to resolve a version policy against it.

## The `stdlib` argument

The loader hands the published attrset to what it loads, as an argument named `stdlib`. Three places can name it:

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
  when = stdlib.categoryPolicy.policies.python.available;
  tools = [ tools.python.lint.pyright ];
}
```

A file that does not name `stdlib` is called with the arguments it got before. In a module, `stdlib` works like `pkgs`: use it in `config` and `options`, not in `imports`.

Presets, tools and modules do not import `stdlib/` by relative path. They take the argument. The import guard described in the [contribution guide](#contributing) rejects a file that does.

## Preset attrpaths

Building-block presets keep the hierarchy of their tools. Identity is a nested attrpath, not a flat string name, and it comes from the file location: `presets/python/lint/ruff.nix` is `presets.python.lint.ruff`. A file may also declare `path`; it then has to match the location. Compose with attrpath refs:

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

## Obligations

An obligation is something a project has to cover, written as `<family>.<capability>`. A leaf covers one by listing its id under `provides`: a tool while it is enabled, a preset while it applies, a catalog linter while it is on. An id that is not in the table is an error when the leaf loads.

| Applies | Obligations |
| --- | --- |
| Always | `ci.pipeline`, `ci.tests`, `nix.format`, `nix.lint`, `commit.message`, `secrets.scan`, `shell.lint`, `shell.format`, `data.yaml`, `data.toml`, `data.json`, `actions.lint`, `text.typos`, `text.prose`, `hygiene.trailing-whitespace`, `hygiene.eof-newline`, `hygiene.large-files`, `hygiene.case-conflicts`, `hygiene.merge-conflicts`, `docs.link-check` |
| `languages.python.enable` | `python.format`, `python.import-sort`, `python.upgrade`, `python.best-practices`, `python.types` |
| `languages.rust.enable` | `rust.format`, `rust.lint` |
| `languages.go.enable` | `go.format`, `go.lint` |
| `languages.javascript.enable` | `javascript.format`, `javascript.lint` |
| `languages.typescript.enable` | `typescript.format`, `typescript.lint`, `typescript.types` |
| Any of those five languages | `supply.advisories` |

A leaf lists only what it does. Ruff covers the four Python style obligations and not `python.types`. Prettier covers the two format obligations and no lint one. Biome, run as a linter, covers the two lint obligations and no format one. `tests/unit/stdlib/obligations.nix` holds the ids and what each framework leaf provides.

Every obligation has a framework leaf that covers it. Nothing auto-enables: catalog linters and presets default off. An applicable obligation that is not covered fails evaluation with one message that names each open id and the loaded leaves that can cover it.

An obligation holds when one of these is true:

1. A leaf that lists it under `provides` is on (preset applied, tool or catalog linter enabled).
2. `stdlib.policy.<family>.<capability>.providedBy = [ "…" ];` names what covers it outside devenv.
3. `stdlib.policy.<family>.<capability>.waiver = "…";` waives it with a non-empty reason.

A `graceUntil` date does not hold an obligation; it postpones the failure (see [Policy](#policy)).

| Obligations | Framework leaf (turn on explicitly) |
| --- | --- |
| `shell.format` | `linters.shfmt` |
| `docs.link-check` | `linters.lychee` |
| `javascript.lint`, `typescript.lint` | `presets.javascript.lint.biome` |
| `typescript.types` | `presets.typescript.type.tsc` |
| `supply.advisories` | `presets.ci.github_actions.advisories` |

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
| `stdlib.policy.today` | `YYYY-MM-DD` or null | null | Date grace is compared against. Defaults to `DEVENV_STDLIB_TODAY`, else the evaluator's current date when it exposes a clock, else none (grace inactive, still fail closed). |
| `stdlib.policy.<family>.mode` | `strict`, `warn`, `off` or null | null | Per-family override. `off` neither fails nor warns. |
| `stdlib.policy.<family>.strict` | bool or null | null | Shorthand when `mode` is unset: `false` = `warn`. |
| `stdlib.policy.<family>.<capability>.providedBy` | list of strings | `[ ]` | What covers the id outside devenv. |
| `stdlib.policy.<family>.<capability>.waiver` | string or null | null | Why it does not apply here. |
| `stdlib.policy.<family>.<capability>.graceUntil` | `YYYY-MM-DD` or null | null | Per-id grace date; it wins over the family mode. |

Dates are ISO `YYYY-MM-DD`; any other value fails option checking. Pure evaluation has no clock, so pin `stdlib.policy.today` there (or set `DEVENV_STDLIB_TODAY`). `stdlib.policy` also exports the pure helpers `families`, `policyOf`, `coveringLeaves`, `statusOf`, `suggestProviders`, `openMessage`, `resolve`, `graceActive` and `todayOf` for inspection and tests.

## Debtmap

`stdlib.devenv.load` ships the debtmap policy too: `debtmap.*` options (thresholds, ignore patterns, entropy, constructors, god-object limits, scoring, output format, `extra`) and the generated `.debtmap.toml` (gitignored; devenv writes it on `devenv:files`). `debtmap.extra` merges last into the generated TOML.

Debtmap is opt-in per supported language, like the opengrep scanner: `debtmap.enable` defaults to true only after a language's debtmap preset applied (`presets.<lang>.debtmap.enable = true` for rust, python, javascript, typescript or go). Until then neither the file nor the `debtmap` prek hook is active. Set `debtmap.enable` to force it either way. The hook reads the generated file; the `debtmap` binary comes from the non-Nix catalog (`modules/non-nix/catalog.toml`).

## Categories

`stdlib/categories.nix` is a tree. Each node has one cardinality. The names in the tree are hyphenated compounds: exactly one, any of, zero or one, and bundle. Resolve a node with a dotted path such as `lang.python.linters` or `harness`. Sibling exclusion, when presets grow it, stays inside that node.

Profilers are not one flat node. `profilers.cpu` and `profilers.memory` are separate. `valgrind` and `cargo-valgrind` are registered on `profilers.memory`. CPU names (`samply`, `py-spy`, `cargo-flamegraph`, `pprof`) sit on `profilers.cpu`. A name in the tree is not a tool module.

`harness` uses the exactly one cardinality. A multi-harness preset may switch that node to `any-of`. The registered names are `opencode`, `claude-code`, and `codex`.

`ai-gateways` is zero-or-one. `9router` and `litellm` are shelved and are not registered tools.

## Category policies

`stdlib/category-policy.nix` (exported as `stdlib.categoryPolicy`) declares **category-wide** prerequisites once per namespaced language or service category. Enabling any preset under `<lang>.*` or tool under `lang.<lang>.*` requires that category’s toolchain to be available — leaves do not copy the same `when` / `requires` clause. Service categories use the same pattern with policy id `services.<id>` against `services.<id>.enable`.

**Wired languages and services:** every devenv `languages.*` / `services.*` id from `stdlib/devenv-supported.nix` (cachix/devenv v2.4.0 modules) has a `lang.<id>` (with `linters` child) or `services.<id>` node and a matching policy. A language is available when `languages.<id>.enable` is true **or** `stdlib.categoryPolicies.<id>.available = true`. A service is available when `services.<id>.enable` is true **or** `stdlib.categoryPolicies."services.<id>".available = true`. Descendants inherit. Leaf-specific `requires` (for example `typescript.bundler`) stay on the leaf.

Empty directory scaffolds live under `tools/lang/<id>/`, `presets/<id>/`, and `presets/services/<id>/` (README markers only; loaders skip `_*.nix` and non-`.nix` files). Framework tool leaves exist only for languages that already ship presets (python, rust, go, javascript, typescript, …).

Shared JS/TS presets under `javascript.*` (`javascript.lint.prettier`) set `categoryPolicy = "javascript-or-typescript"` so they inherit when either language is available. JavaScript-only leaves (`javascript.debtmap`, `javascript.supported`) keep the plain `javascript` policy.

| Surface | Enforcement |
| --- | --- |
| Presets (`python.lint.ruff`, `rust.lint.clippy`, `go.lint.gofmt`, …) | Omit `when` → inherit category `available` as `when`. Category `requires` are always appended (strict throw / warn+inert via existing `realize`). Optional `categoryPolicy` on a leaf overrides the path-derived policy id. |
| Tools (`tools.ruff` under `lang.python.linters`, …) | When `tools.<name>.enable`, module `assertions` require category availability. |

To add another language after a devenv bump: append the id to `stdlib/devenv-supported.nix` and add the matching `tools/lang/<id>/` + `presets/<id>/` README scaffolds. Policies and `lang.<id>` nodes are generated from that list.

## Unused category warnings

`stdlib/category-warnings.nix` (exported as `stdlib.categoryWarnings`) warns when a language or service category is **available** but **unused**: no enabled tool under that category prefix and no applied preset under the matching attrpath.

| Category path | Preset attrpath | Availability |
| --- | --- | --- |
| `lang.<id>` | `<id>.*` | `languages.<id>.enable` or `categoryPolicies.<id>.available` |
| `lang.<id>.linters` | `<id>.lint.*` | same as `lang.<id>` |
| `services.<id>` | `services.<id>.*` | `services.<id>.enable` or `categoryPolicies."services.<id>".available` |

**Shared any-of groups:** languages in `categoryPolicy.anyOfLanguageGroups` (today `javascript` and `typescript`) share usage. An applied preset or enabled tool under one language also counts for the other, for both `lang.<id>` and `lang.<id>.linters`. For example, the docs site enables only TypeScript and is formatted by `javascript.lint.prettier`, so `lang.typescript.linters` is not reported as unused.

Warnings go through module `warnings`, `stdlib.log.warn'` during the status inventory, and the report section **Unused available categories**. Opt out with `stdlib.categoryWarnings.enable = false`. Optional tool inventory: `stdlib.categoryWarnings.toolIndex` (`[ { name, category, enable } ]`) so enabled tools count as usage.

## Coding harnesses

`stdlib/harness.nix` is the shared foundation from [issue #32](https://github.com/devenv-stdlib/devenv-stdlib/issues/32): option shapes, a config path under `$HOME`, install kinds (`nix`, `catalog`, `self`), and the devenv `project` payload tools use via `mkTool`.

`secretEnv` entries are environment variable names. A literal is rejected. Values are not written into the Nix store.

OpenCode, Claude Code, and Codex product modules are [issue #33](https://github.com/devenv-stdlib/devenv-stdlib/issues/33), [issue #34](https://github.com/devenv-stdlib/devenv-stdlib/issues/34), and [issue #35](https://github.com/devenv-stdlib/devenv-stdlib/issues/35). This file does not install them. Follow-up tools land at `tools/harness/<name>.nix`.

## Logging

`stdlib.log` is the only logging API for tools and presets (`trace` / `debug` / `info` / `warn` / `warnIf` and the `'` variants). It wraps [nix-log](https://github.com/rvolosatovs/nix-log) privately via `mkLog`. Do **not** import `inputs.nix-log` or the raw nix-log library — nix-log is an implementation detail of `stdlib/log.nix`. Level is gated by `NIX_LOG` (default `WARN`).

## Status report

`stdlib.report` builds an inventory of applied presets (nested attrpaths like `python.lint.ruff`), enabled tools, enabled `git-hooks` / pre-commit hooks, and the CI build matrix. Tool inventory walks nested `tools.*` trees and lists every attrs leaf with a bool `enable` (today `tools.<leaf>.enable`; dotted paths if enable ever nests). After **Enabled tools**, the summary prints `Use navi <tool name> to understand its usage.` — each stdlib tool leaf has a matching sheet in `cheats/<leaf>.cheat` (first tag = leaf name; `NAVI_PATH` prepends `cheats/` in `devenv shell`). The devenv loader forces that summary through module `warnings` and a Nix-built `enterShell` `printf` (no wrapper scripts). Toggle with `stdlib.report.enable` and `stdlib.report.enterShell`.

The language/OS `test.yml` matrix strategy is the composable preset `presets/ci/github_actions/language-matrix.nix` (attrpath `ci.github_actions.language-matrix`). Shared expansion lives in `stdlib.ci.matrix` (`expand` / `plan` / `forProfile` / `report`, plus `profilesForArches`, fixture/process catalogs, and `pr`/`schedule`/`push` expansion profiles); GHA YAML is `stdlib.ci.backends.github_actions.render` (the `versions.workflowText` and `versions.matrixReport` shims are removed). Optional **AttachmentPlan** extras (`stdlib.ci.attachments`) splice into GHA job step slots; empty plan is a no-op. The PR quality / AI-slop workflow is the **opt-in** preset `presets/ci/github_actions/anti-slop.nix` (attrpath `ci.github_actions.anti-slop` → `pr-quality.yml`; enable with `presets.ci.github_actions.anti-slop.enable = true`). The [Aletheore](https://www.aletheore.com) PR review workflow is the **opt-in** preset `presets/ci/github_actions/aletheore.nix` (attrpath `ci.github_actions.aletheore` → `aletheore.yml`; enable with `presets.ci.github_actions.aletheore.enable = true`).

## Gitignore

`stdlib.gitignore` (`stdlib/gitignore.nix`) keeps one managed section in `.gitignore`, between `# >>> devenv-stdlib >>>` and `# <<< devenv-stdlib <<<`. Everything outside the markers is preserved byte for byte, so hand-written entries stay. Inside the block:

1. Templates for **available** languages and services (`stdlib/gitignore/templates/`, vendored from [github/gitignore](https://github.com/github/gitignore), CC0). Availability is the category policy's: `languages.<id>.enable` or `stdlib.categoryPolicies.<id>.available` (same for `services.<id>`). An id without a template contributes nothing.
2. `gitignore` declarations of enabled tools and applied presets.
3. `stdlib.gitignore.extra`, verbatim last (git's last match wins, so a project line can override a generated one).

Plain patterns are sorted and de-duplicated; negations (`!…`) follow them in first-seen order so a re-include always wins; comments and extra lines come last. The section is a tracked generated file: `enterShell` dry-runs it and names the task when it is stale, and the task writes it.

| Option | Type | Default | Meaning |
| --- | --- | --- | --- |
| `stdlib.gitignore.enable` | bool | `false` | Manage the section. Nothing auto-enables (decision 12). |
| `stdlib.gitignore.path` | string | `.gitignore` | File the section is written to, relative to `DEVENV_ROOT`. |
| `stdlib.gitignore.extra` | list of strings | `[ ]` | Lines appended verbatim after the generated patterns. Multi-line entries are split; blank lines dropped. |
| `stdlib.gitignore.languages.<id>` | bool | unset | Set `false` to drop one language's template. |
| `stdlib.gitignore.services.<id>` | bool | unset | Set `false` to drop one service's template. |

The writer is `sync-gitignore`. Update the section with `devenv tasks run stdlib:update-gitignore` (or `stdlib:update-generated` with every other generated file), then commit `.gitignore`. The task leaves a file with no section alone when there is nothing to add, and fails when the marker pair is malformed (one marker) instead of guessing.

## Loaders

`stdlib.discover` lists `.nix` files under the directories you pass. It skips names that start with `_` and any `tests/` directory (colocated per-tool suites). The devenv preset collector applies the same `tests/` skip.

`stdlib.devenv.load { presets = [ ./presets ]; tools = [ ./tools ]; }` returns one devenv module: the framework catalog plus the caller's own directories. Both arguments are optional; with none, the module is the framework catalog.

The loader also carries the policy modules: `linters.*` (catalog formatters and residual prek hooks), `debtmap.*` (options and the generated `.debtmap.toml`) and `stdlib.policy.*` (fail-closed obligations). A consumer that imports only the loader gets all three; nothing is enabled by default.

- A `presets` directory holds one directory per category: `presets/acme/baseline.nix` is `presets.acme.baseline`, and `presets/acme/default.nix` is `presets.acme`. A preset file directly in a `presets` directory has no category and is an error — the same diagnostic when a category directory that contains such a file is passed where the presets directory belongs. A category directory that only has nested leaves (for example `presets/acme/type/pyright.nix` with no `path`) does not trip that check and loads under names that omit the category; pass `./presets`, not one category.
- A `tools` directory holds tool files at any depth.
- Names starting with `_` and `tests/` directories are skipped in both.
- A caller never passes the framework's own `presets/` or `tools/`. `load` rejects them, and it rejects the 1.x list form, with a message that shows the call to write.

This repository loads the catalog the same way. `modules/devenv.nix` reads the repository's own `lib` flake output (callable `outputs`) and imports `lib.devenv.load { presets = [ ../bundle ]; }`. Consumers put that load call in their own `devenv.nix` — see [Consume the package](#apply).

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
| `tasks` | devenv tasks, registered as `<name>:<task>` when the tool is enabled. |
| `dependsOn` | Names of tools that are enabled together with this one. |
| `provides` | Ids of the [obligations](#stdlib-obligations) the tool covers while it is enabled. |
| `gitignore` | Lines this tool adds to the managed `.gitignore` section while it is enabled (see [Gitignore](#gitignore)). |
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

A preset file under `presets/` returns a thin declaration: an attrset, or a function of `lib`, `tools`, `presets` and `stdlib` that returns one. Its fields are `path`, `description`, `when`, `requires`, `tools`, `includes`, `provides`, `project`, `module`, `exportTasks`, `workflows`, `defaultEnable`, `categoryPolicy`, `gitignore` and `extraOptions`. `provides` lists the ids of the [obligations](#stdlib-obligations) the preset covers while it applies. `gitignore` lists lines the preset adds to the managed `.gitignore` section while it applies (see [Gitignore](#gitignore)). Any other field is an error that names the file and, for a near miss, the field you probably meant. Default is one preset per tool; bundle only when tools must ship together. `includes` takes preset refs (`includes = [ presets.python.lint.ruff ]`) and `tools` takes tool refs (`tools = [ tools.python.lint.pyright ]`).

Language support is **not** a megapreset named Python/Rust/…. Local language leaves are tool declarations under `tools/lang/<lang>/…` (same public API as other tools: `tools.<name>.enable`). Thin framework presets under `presets/<lang>/<category>/` keep attrpath identity (`python.lint.ruff`, `rust.lint.rustfmt`, …) and declare `tools = [ tools.python.lint.ruff ]` (plus an explicit `when` when needed); language gating comes from the category policy, not a copied `when` on every leaf. When applied, thin presets set `tools.<name>.enable = true`. Non-tool presets (debtmap, supported, bundler, ci presets, fixtures, …) stay as presets. `languages.*.enable` in the consumer `devenv.local.nix` decides which languages are on; disable one building block with `presets.python.lint.ruff.enable = false`. Opinionated multi-tool stacks belong in the consumer repo (see `presets/examples/`).
