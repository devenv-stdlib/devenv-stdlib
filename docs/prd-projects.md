# PRD: projects

| Field | Value |
| --- | --- |
| Issue | none yet (this PRD starts the text) |
| Parent | [#203](https://github.com/devenv-stdlib/devenv-stdlib/issues/203) |
| Related | [#217](https://github.com/devenv-stdlib/devenv-stdlib/issues/217) tasks · [#222](https://github.com/devenv-stdlib/devenv-stdlib/issues/222) generated files · [#205](https://github.com/devenv-stdlib/devenv-stdlib/issues/205) migration notes · [#354](https://github.com/devenv-stdlib/devenv-stdlib/pull/354) skills entity |
| Status | **DRAFT** - reviewed once; not locked by Omer. L1-L7 are locked from Omer's request (see 6.1); every other decision is PROPOSED or OPEN. |
| Trunk | `main` @ `9e5111c` (lane base; local `main` may be older than `origin/main`) |
| Version on tree | `version = "1.0.1"`, `apiVersion = "1"` (`stdlib/version.nix`) |
| Copier groundwork | `devenv-stdlib/devenv-stdlib-template` (local checkout `/tmp/opencode/devenv-stdlib-template` at commit `a3ae06b`, no tags yet); docs commit `e993f4c` on lane `docs-copier` (stacked on PR #357) |
| Copier version | 9.17.1 (`~/.nix-profile/bin/copier`) |
| Specs | none yet; `openspec/specs/projects/spec.md` is deliberately not written (no behavior is implemented) |

Legend: **LOCKED** = stated by Omer (L1-L7). **PROPOSED** = written in this PRD, enforced later by a named test, still open for Omer to lock or change. **OPEN** = not decided, not implemented.

## 1. Summary

Projects make the Copier template a first-class stdlib entity: a project is a Copier-rendered tree (created and updated by `copier`), pinned to a template version, rendered for one runtime, and carrying a fixed set of devenv tasks (test, build, publish) that the stdlib lowers from the declaration (P9; a template-owned variant is the alternative). A new project is created with a devenv task, not by writing files in `enterShell`. Updating a project is `copier update` (partial merge) wrapped by a devenv task that never commits and never publishes without explicit user intent.

This PRD fixes the entity shape, the template contract, the task surface, the registry-publishing boundary, and the trust boundary. It leaves the runtime meaning, the template repo layout and credential sources OPEN.

## 2. Background

The pieces exist but are not connected:

- **Copier is already in the shell**: `modules/packages/default.nix` ships `pkgs.copier`; `docs/content/tools.md` calls it "a general scaffolding CLI (reserved for a future projects feature)", and `docs/content/apply.md` says it "remains in the devenv shell for a future projects feature".
- **A template exists**: `devenv-stdlib/devenv-stdlib-template` renders a consumer project that pins devenv-stdlib as a flake input, writes `.copier-answers.yml`, and asks about Python/Rust/Go/JavaScript plus CI, starter presets, agent docs and a devcontainer. It has no runtime question, no library/CLI question and no publish tasks.
- **The docs half landed**: commit `e993f4c` (lane `docs-copier`) recommends `copier copy gh:devenv-stdlib/devenv-stdlib-template my-project`, `copier update` and `copier check-update`, and warns to keep the working tree clean.
- **The stdlib entities a project uses exist**: presets (`presets/<lang>/...`), tools (`mkTool`), tasks (`<tool>:<leaf>` lowered by `stdlib/tasks.nix`), generated files (`stdlib.generated` + `stdlib:update-generated`), the loader (`stdlib.devenv.load`), and on PR #354 the skills entity (declaration dir + loader arg + lock file + `<entity>:install/update` tasks).
- **The runtime data exists**: `stdlib/devenv-supported.nix` lists 58 devenv languages and 43 services; `modules/languages/catalog.json` has release cycles for rust, go, python, nodejs, bun and deno; `presets/<lang>/supported.nix` declares `supported.*` version policies.
- **The registry reality exists only as tooling**: `cargo publish`, `twine upload` / `uv publish`, and Artifactory's generic HTTP upload with credentials. The only registry push in the repo is `container:push` (OCI) on the container lane, not in this checkout. There is no publish task for a language project today.

What is missing is the contract: what a project is, how it is declared, how it is created and updated, what its tasks are called, and what is allowed to touch a registry.

## 3. Objective

One project entity that a consumer declares, scaffolds and updates from a Copier template, with test/build/publish tasks that are safe by default. Key results:

1. `stdlib.projects` exists with a closed schema, a tier in `tests/unit/stdlib/api.nix`, and the tasks `projects:new`, `projects:update`, `<slug>:test`, `<slug>:build`, `<slug>:publish` in `tests/unit/surface.nix`.
2. `projects:new` and `projects:update` are the only writers of a project tree; `enterShell` dry-runs and names the task, never writes.
3. `copier update` conflicts are detected and reported by the task (exit non-zero), never silently accepted; no update task commits.
4. `publish` fails closed: it refuses without an explicit flag and registry configuration, and it prints the exact command before running it.
5. At least one template repo renders a Rust library, a Rust CLI, a Python library and a Python CLI, and `copier update` from `vN` to `vN+1` is exercised in a BATS test.

## 4. Market segment(s)

- **Library author**: publishes a crate or wheel from a repo that started as a template.
- **CLI author**: same, but the artifact is a binary (or a wheel with an entry point).
- **Monorepo consumer**: keeps several projects in one repo, each with its own runtime and tasks.
- **Template maintainer** (this repository): evolves the template once and every project pulls the change with `copier update`.

## 5. Value proposition(s)

**Library author**

- Who: writes a small Rust or Python library and wants the devenv-stdlib presets without hand-copying boilerplate.
- Why: today the only path is `copier copy` by hand plus manual devenv edits; nothing tracks the template version, nothing runs the tests or the publish step.
- What before: copy the template, edit `devenv.nix` by hand, wire CI and `cargo publish` yourself, and never learn that the template changed.
- How: declare the project, run `projects:new`, and get `<slug>:test`, `<slug>:build`, `<slug>:publish` backed by the template.
- What after: one task per lifecycle step, a pinned template version, and `projects:update` that merges template changes without losing local edits.
- Alternatives: raw `copier` plus manual devenv work, or `cargo new` / `uv init`. We win because the tasks and the stdlib presets come attached and updateable.

**Monorepo consumer**

- Who: keeps several projects in one repo.
- Why: each project needs its own runtime, tasks and publish target, and a shared template update should be one command.
- How: `projects.<slug>.*` declarations in one directory; each renders under its own subdirectory; update is per project and never commits.
- What after: `devenv tasks run projects:update` walks every project, merges template changes and stops non-zero on the first conflict.

**Template maintainer**

- Who: changes the template.
- Why: every generated file is also a merge base, so anything generated at render time (timestamps, random ids) poisons future merges.
- How: the template contract forbids non-deterministic render output and pins the partial-merge policy.

## 6. Solution

### 6.1 Decisions

| # | Decision | Status | Statement |
| --- | --- | --- | --- |
| L1 | Projects are Copier templates | LOCKED | A project tree is rendered by `copier` from a template repo. |
| L2 | Partial-merge updates | LOCKED | `copier update` (three-way merge against `.copier-answers.yml`) is the update mechanism. |
| L3 | A runtime per project | LOCKED | Each project declares a runtime. |
| L4 | Test/compile tasks | LOCKED | A project exposes tasks to run its tests and its compilation where applicable. |
| L5 | Registry publishing | LOCKED | Artifacts can be pushed to a registry, "such as cargo or pypi or even artifactory" (Omer's examples, not a closed set; v1 supports these three, P7). |
| L6 | Template per language | LOCKED | "We will create a template repo for our supported languages for a libraries and CLIs" - a template covering the supported languages, for libraries and CLIs. The repo layout (one repo with subtrees or one per language) is Q3. |
| L7 | Creation is a devenv task | LOCKED | A new project is created with a devenv task. |
| P1 | Entity name | PROPOSED | `projects.<slug>` (the `stdlib.projects` namespace). `stdlib.project` is already taken by pure language helpers. |
| P2 | Declaration | PROPOSED | Closed schema declared in a `projects/` directory passed to `stdlib.devenv.load { projects = [ ./projects ]; }`. |
| P3 | Task ids | PROPOSED | `projects:new`, `projects:update`, `<slug>:test`, `<slug>:build`, `<slug>:publish`. |
| P4 | Writers | PROPOSED | Only `projects:new`/`projects:update` write the tree; `enterShell` dry-runs. |
| P5 | Trust | PROPOSED | Copier runs without `--trust` unless the user opts in; update never commits; conflicts fail the task. |
| P6 | Publish | PROPOSED | `publish` is dry-run by default and needs `--yes` and registry configuration. |
| P7 | Registry shape | PROPOSED | `registry = { ecosystem; endpoint?; repository?; }` with `ecosystem = cargo | pypi | artifactory`. |
| P8 | v1 runtimes | PROPOSED | The runtimes with a template cell in v1: python and rust (6.7); go and javascript follow when their cells exist. A declaration with a runtime that has no cell fails `projects:new` with a message naming the missing cell. |
| P9 | Task ownership | PROPOSED | v1: the stdlib lowers `<slug>:test`, `<slug>:build` and `<slug>:publish` from the declaration (so the task graph is testable in `tests/unit/stdlib/projects.nix`); the template supplies the scripts and binaries those tasks call. A template-owned variant is the alternative, not v1. |
| P10 | Template pin | PROPOSED | `.copier-answers.yml` `_commit` is the pin; the declaration may set `templateRef` to force a tag. |
| P11 | Creation answers | PROPOSED | The declaration maps onto template answers as in 6.2's table; every template question has a source (declaration field or fixed default). |
| Q1 | Runtime meaning | OPEN | A devenv language id (`languages.<id>`), a process runtime (`supported.javascript.runtimes`: nodejs/bun/deno), or both (`runtime = "javascript"; runtimeImpl = "bun"`)? |
| Q2 | Entity location | OPEN | Workspace-hosted (`projects.<slug>` set from the loader, like `presets.*`) vs a self-describing declaration file that also owns its directory? |
| Q3 | Template repo layout | OPEN | One repo with per-language subtrees (experiment: `_subdirectory: "template/{{ language }}"` works) vs one repo per language. |
| Q4 | Credential source | OPEN | Environment (`CARGO_REGISTRY_TOKEN`, `TWINE_*`, `UV_PUBLISH_*`, `ARTIFACTORY_*`) vs devenv secrets vs `~/.cargo/credentials.toml` and `~/.pypirc`. |
| Q5 | Artifactory layout | OPEN | Repository layout, path convention under `endpoint/repository`, and whether to require the `jf` CLI. |

### 6.2 Project entity (PROPOSED)

```nix
# projects/demo.nix
{
  # Required
  slug = "demo";                       # one path segment; identity and task prefix
  runtime = "rust";                    # P8/Q1: a devenv language id in v1
  kind = "library";                    # library | cli
  template = "gh:devenv-stdlib/devenv-stdlib-template";  # Copier source: gh: shorthand or https URL
  # templateRef = "v1.0.0";             # optional; pin to a tag instead of latest

  # Optional
  path = "apps/demo";                  # default: <slug>; relative to DEVENV_ROOT, outside projects/
  description = "Demo library.";
  registry = {
    ecosystem = "cargo";               # cargo | pypi | artifactory
    # endpoint = "https://acme.jfrog.io/artifactory";   # artifactory
    # repository = "crates-local";                       # artifactory
  };
  enable = true;                       # default; a disabled project lowers nothing
}
```

The declaration is validated like a tool or skill: closed field set (`stdlib/leaf.nix` `checkFields`), unknown field is an error, `slug` must be one path segment (`A-Z a-z 0-9 . _ -`, not `.` or `..`), `path` must stay under `DEVENV_ROOT` (no absolute path, no `..`) and must not sit under the declarations directory (`projects/`), so the loader never reads rendered files back as declarations. Only `projects/*.nix` is read (no recursion), like the presets loader's `_*.nix` / `tests/` skip rules.

`projects:new` passes the declaration to Copier as answers (P11). The mapping must be complete for every template question:

| Template answer | Source |
| --- | --- |
| `project_name` | `slug` (title-cased by the template default) |
| `project_slug` | `slug` |
| `project_description` | `description` |
| `runtime` / `kind` | `runtime` / `kind` (new questions; select the 6.7 cell) |
| `enable_<lang>` and `<lang>_min` | `runtime` (the matching one enabled; version min from the pin's `modules/languages/catalog.json` latest non-EOL, overridable) |
| `stdlib_ref` | the stdlib pin of the project declaration (default `main`) |
| `devenv_version` | the loader's tested devenv version default |
| `enable_ci`, `enable_starter_presets`, `enable_agent_docs`, `enable_devcontainer` | fixed defaults (`true`, `true`, `true`, `false`) until the declaration grows fields |
| `registry_*` (if the template asks) | `registry.ecosystem` / `endpoint` / `repository` |

Lowered devenv modules (PROPOSED): `projects.<slug>.enable`, `projects.<slug>.path`, `projects.<slug>.runtime` options; tasks `projects:new`, `projects:update` (aggregate), `<slug>:test`, `<slug>:build`, `<slug>:publish`; scripts with the same ids for direct PATH use (the `non-nix:add` / `openspec:init` pattern defines both).

### 6.3 Copier template contract

- **Answers file**: `.copier-answers.yml` is committed, never edited by hand, and is the only record of `_src_path`, `_commit` and the answers. `copier update` reads it to find the template and the last render. Copier excludes it from the replayed local diff and rewrites it after a successful update.
- **Version pinning (P10)**: `copier update` defaults to the latest tag sorted by PEP 440; `--vcs-ref <ref>` pins; `:current:` reuses the recorded ref. The declaration's `templateRef` maps to `--vcs-ref`. `_commit` records the exact commit (`git describe --tags --always`), so two projects on the same tag can still differ by commit.
- **Partial merge semantics**: update takes (1) the local diff from the recorded `_commit` to the working tree, (2) renders the new template version with the recorded answers, (3) replays the diff with `git apply`, and (4) leaves conflicts as inline markers (`<<<<<<< before updating` / `>>>>>>> after updating`, default) or `.rej` files (`--conflict rej`). Files matched by `_skip_if_exists` (the template's `.env`) are never touched; gitignored outputs of the new render are still updated.
- **Conflict behavior (verified with copier 9.17.1)**: a conflicting update leaves the index with `UU` entries and **exits 0**. The task wrapper must therefore treat "unmerged index entries or conflict markers" as failure, not trust the exit code.
- **Preconditions**: the destination is a git repository (nested subdirectories work), the working tree is clean (an untracked file alone blocks it), the template is git-tracked, and downgrades are refused. The task must check these and print the reason.
- **Determinism**: template files must not render timestamps, random ids or host names; every rendered byte is a merge base. The template may not define `_tasks`/`_migrations` that require `--trust` (P5); if it ever does, the task refuses unless the user passes `--trust`.

### 6.4 Tasks

| Task | Writes | Behavior |
| --- | --- | --- |
| `projects:new` | the project tree under `path` | `copier copy [--vcs-ref <templateRef>] <template> <path>` with the declaration answers passed as `--data` (mapping in 6.2). Refuses an existing non-empty path (like `openspec:init`) and a runtime with no template cell. `--dry-run` prints the copier command only. |
| `projects:update` | the project tree | `copier update` per enabled project, from `DEVENV_ROOT` (a relative `_src_path` breaks inside the project dir). `--dry-run` runs `copier check-update` / `copier update --pretend`. Fails if any project conflicts. Never commits. |
| `<slug>:test` | nothing | Runs the runtime's test command in the project directory (e.g. `cargo test`, `pytest`), with the project's devenv shell as the environment. |
| `<slug>:build` | build outputs | Runs the runtime's compile/package command; omitted when the runtime has no build step for the kind. |
| `<slug>:publish` | the registry | See 6.5. Also `<slug>:publish -- --dry-run` to package only. |

Mapping to devenv tasks (PROPOSED): each is a real devenv task with `exec`, gated on `options ? tasks`, with `<slug>:build` after `<slug>:test` only if Omer wants ordering; `projects:update` is independent per project and the aggregate exits non-zero if any child failed (the `stdlib:update-generated` pattern).

### 6.5 Registry publishing

| Ecosystem | Command | Credentials (Q4) | Artifact |
| --- | --- | --- | --- |
| cargo | `cargo publish` (or `cargo publish --dry-run`) | `CARGO_REGISTRY_TOKEN` or `~/.cargo/credentials.toml` | crate |
| PyPI | `twine upload dist/*` or `uv publish` | `TWINE_USERNAME`/`TWINE_PASSWORD` or `UV_PUBLISH_TOKEN` / `~/.pypirc` | wheel + sdist |
| artifactory | `curl -T <artifact> -u "$ARTIFACTORY_USER:$ARTIFACTORY_TOKEN" <endpoint>/<repo>/<path>` or `jf` CLI | `ARTIFACTORY_USER` + token | generic file |

Publish policy (PROPOSED, fail closed):

1. `publish` without `--yes` is a dry run: it builds and prints the exact command, then exits 0.
2. `publish --yes` requires `registry.ecosystem` (and `endpoint`/`repository` for Artifactory) and a credential source; a missing one is an error naming the variable, never a prompt.
3. No `enterShell` edge, no `projects:new`/`projects:update`, and no test task may publish.
4. The task echoes the registry, artifact and version before invoking.

### 6.6 Runtime model and stdlib consumption

- A generated project consumes devenv-stdlib as a flake input (`devenv-stdlib.url = "github:devenv-stdlib/devenv-stdlib/<tag-or-sha>"`, `nixpkgs.follows = "devenv-stdlib/nixpkgs"`) and calls `inputs.devenv-stdlib.lib.devenv.load` in its `devenv.nix`, as the template already renders.
- The runtime selects the language presets the template enables and the commands the tasks run. In v1 it is a devenv language id; the version policy comes from `supported.<lang>.*` and `modules/languages/catalog.json`, so a template question `rust_min` must be a non-EOL release in the pin's catalog (the template comment already says so).
- The template renders `devenv.local.nix` (gitignored) for machine-local choices and keeps the tracked `devenv.nix` mergeable.

### 6.7 Per-language template repos (L6)

PROPOSED v1 layout (Q3): one template repo with a runtime/kind switch, since Jinja `_subdirectory` selects a subtree (verified: `_subdirectory: "template/{{ language }}"` renders `template/rust` or `template/python`). Each cell is a directory:

```text
devenv-stdlib-template/
  copier.yml                  # runtime, kind, registry, stdlib_ref, version mins
  template/
    rust/library/  rust/cli/
    python/library/  python/cli/
```

Libraries get build + publish tasks (crate/wheel); CLIs additionally get a binary artifact test and, for Python, an entry point. A second repo per language is the OPEN alternative if the cells diverge.

### 6.8 Update and upgrade story

- Template update: `projects:update` -> `copier update` -> review the diff -> commit by the user. `_commit` advances.
- stdlib update: the project's flake pin advances (`devenv update` / `nix flake update` in the project), independent of the template pin.
- stdlib `apiVersion` bump: the template's `stdlib_ref` and `devenv_version` questions carry the tested pin; a project on an old pin keeps working until it updates.
- Copier major bump: `_min_copier_version` in the template guards a too-old Copier only; a too-new Copier is unguarded (the task checks the copier version it runs with and reports a mismatch instead of rendering).

## 7. Release

- **v1**: entity + tasks + one template repo with four cells (rust/python x library/CLI), publish for cargo and PyPI with the fail-closed policy, Artifactory generic upload, BATS coverage of copy/update/conflict.
- **Later**: additional runtimes as the language catalog grows, Artifactory repository layouts, CI publish workflow in the template, `copier check-update` in the status report.
- **Not doing**: a custom scaffolder, publishing from `enterShell`, committing on the user's behalf, or a registry client of our own.

---

## Issue template (required)

### 1. Consumer outcome and touchpoint

**Outcome:** a consumer declares a project once, creates it with a task, and thereafter runs one task to merge template improvements, one to test, one to build, and one to publish - with publishing refusing to happen by accident.

**Touchpoint:** `projects/` declarations loaded through `stdlib.devenv.load` from `devenv.nix`, then `devenv tasks run <id>`. Copy-paste:

```nix
# devenv.nix
{ inputs, ... }:
{
  imports = [
    (inputs.devenv-stdlib.lib.devenv.load {
      presets = [ ./presets ];
      tools = [ ./tools ];
      projects = [ ./projects ];      # PROPOSED: projects/demo.nix
    })
  ];
}
```

```bash
devenv tasks run projects:new                 # render every declared project
devenv tasks run projects:new -- --dry-run    # print the copier command only
devenv tasks run projects:update              # copier update, never commits
devenv tasks run demo:test
devenv tasks run demo:build
devenv tasks run demo:publish                 # dry run: prints the command
devenv tasks run demo:publish -- --yes        # real push, needs credentials
```

### 2. Public contract

#### Attrpaths and tiers

| Attrpath | Tier (PROPOSED) | Meaning |
| --- | --- | --- |
| `stdlib.projects.<helper>` | experimental | Project declaration schema + helpers (beside `stdlib.tasks`, `stdlib.skills`). |
| `projects.<slug>.{enable,path,runtime}` | experimental (devenv option surface) | Per-project options lowered by the loader. |
| `projects.<slug>.result` | private (option, `internal = true`) | Resolved declaration (template, pin, registry) for the report; a devenv option, not an entry on `stdlib.projects`. |
| `projects:new` / `projects:update` | experimental task | Writers of the project tree. |
| `<slug>:test` / `<slug>:build` / `<slug>:publish` | experimental task | Project lifecycle tasks. |
| `.copier-answers.yml` fields (`_src_path`, `_commit`, answers) | third-party (Copier-owned) | The pin and answers; never edited by hand. |

No path moves to `stablePaths` in v1.

#### Numbered invariants

| # | Invariant | Enforcing test |
| --- | --- | --- |
| PJ-01 | A declaration has a closed field set; an unknown field is a load error naming it. | `tests/unit/stdlib/projects.nix` -> `testProjectRejectsUnknownField` |
| PJ-02 | `slug` is one path segment (`A-Z a-z 0-9 . _ -`, not `.` or `..`) and unique; a duplicate is a named failed assertion. | `projects.nix` -> `testProjectSlugIsOneSegment`, `testProjectRejectsDotSlug`, `testProjectRejectsDuplicateSlug` |
| PJ-03 | `path` stays under `DEVENV_ROOT`: non-empty, relative, no `..` segment, and not under the declarations directory. | `projects.nix` -> `testProjectPathStaysUnderTheRoot`, `testProjectPathNotUnderDeclarations` |
| PJ-04 | `projects:new` refuses an existing non-empty path and creates nothing on `--dry-run`. | `tests/projects.bats` -> "new refuses a non-empty path", "new --dry-run writes nothing" |
| PJ-05 | `projects:update` never commits: the project git state after the task equals the state before, plus the working-tree changes. | `projects.bats` -> "update leaves the tree uncommitted" |
| PJ-06 | `projects:update` fails (non-zero) when the update leaves unmerged entries or conflict markers, even though copier exits 0. | `projects.bats` -> "update fails on a conflict" |
| PJ-07 | `projects:update` refuses a dirty project tree and says why. | `projects.bats` -> "update refuses a dirty tree" |
| PJ-08 | Copier runs without `--trust`; a template needing trust (tasks/migrations) is refused unless the user passes `--trust`. | `projects.bats` -> "tasks and migrations need --trust" |
| PJ-09 | `.copier-answers.yml` is committed and records `_src_path` and `_commit`; the declaration's `templateRef` becomes `--vcs-ref`. | `projects.bats` -> "answers file records the pin" |
| PJ-10 | A template update from `vN` to `vN+1` keeps a local edit in a different hunk and updates an untouched file (partial merge). | `projects.bats` -> "update merges template changes and keeps local edits" (against the fixture template, PJ-18) |
| PJ-11 | `publish` without `--yes` builds (or packages) and prints the command, and touches no registry. | `projects.bats` -> "publish defaults to dry-run" |
| PJ-12 | `publish --yes` without registry configuration or credentials fails with a message naming what is missing; never prompts. | `projects.bats` -> "publish fails closed without credentials" |
| PJ-13 | No `enterShell` edge, project-creation task or test task can publish. | `projects.nix` -> `testProjectTaskEdges` (graph assertion) |
| PJ-14 | `enterShell` never writes the project tree: it dry-runs and names `projects:update`. | `tests/unit/stdlib/report.nix` -> `testReportProjectsDryRunOnEnterShell` |
| PJ-15 | `stdlib.projects` and every helper are experimental in v1: they appear in `experimentalPaths`. | `tests/unit/stdlib/api.nix` -> `testStdlibApiPaths` |
| PJ-15b | Every option (`projects.<slug>.*`) and task name is in the surface golden. | `tests/unit/surface.nix` -> `testSurfaceOptionPaths`, `testSurfaceTaskNames` |
| PJ-16 | A disabled project lowers no options and no tasks. | `projects.nix` -> `testDisabledProjectLowersNothing` |
| PJ-17 | Every template question has an answer source: the declaration mapping (6.2) covers the template's `copier.yml` questions, and a missing one is a test failure. | `projects.bats` -> "new passes every template answer"; `projects.nix` -> `testProjectNewDataMapsDeclaration` |
| PJ-18 | The BATS suite runs against a fixture template committed under `tests/fixtures/project-template/` (its own git repo with two tags created by the test), so it needs no network and no external checkout. | `projects.bats` setup -> "fixture template has tags vN and vN+1" |

#### Copier behavior this contract relies on (verified, 9.17.1)

| Observation | Consequence |
| --- | --- |
| Update needs a git destination, a clean tree, a git-tracked template | `projects:update` pre-checks and reports the reason |
| Conflict -> inline markers / `.rej`, index `UU`, **exit 0** | PJ-06 checks the index, not the exit code |
| `_commit` = `git describe --tags --always`, rewritten after update | PJ-09 reads the pin from the answers file |
| Downgrade refused | `templateRef` older than `_commit` is an error, not a silent no-op |
| `--trust` gates `_tasks`/`_migrations` (a pending migration aborts with exit 4 without it) | PJ-08 |
| Nested destination (`apps/demo`) updates from the repo root | Monorepo layout is supported |
| `_subdirectory: "template/{{ language }}"` selects a subtree | One template repo can host several runtimes (6.7) |

### 3. Trust boundary

| Axis | Today | After this PRD |
| --- | --- | --- |
| Installs (pin type) | `pkgs.copier` in the shell; nothing else. The template pins devenv-stdlib as a flake input. | Same; the template adds no package. The generated project's runtime packages come from its own `languages.<id>` presets, pinned by its flake input. |
| Executes at evaluation | Loader validation only. | Declaration validation (closed schema, slug, path). |
| Executes on `enterShell` | Nothing writes tracked files; the report dry-runs generated files. | Same: the report dry-runs the project tree against the recorded `_commit` and names `projects:update`; it never runs copier. |
| Executes as a task | `stdlib:update-generated`, `ci:update-*`, `openspec:init`, `non-nix:add`. | `projects:new`/`projects:update` run `copier` (no `--trust` by default); `<slug>:test|build` run the runtime's commands; `<slug>:publish` runs the registry client only with `--yes`. |
| Executes in CI | Existing workflow matrix. | The generated project's CI runs `devenv test`; publishing stays out of CI in v1 (a release workflow is a non-goal). |
| Writes (repo) | Generated-file tasks write tracked files; `ci:update-*` writes workflows. | `projects:new`/`projects:update` write the project tree (tracked files under `path`), never commit. `enterShell` writes nothing. |
| Writes (`$HOME`) | `mr-boxington:setup` runs `mbx setup --local`; `aletheore:install` reads mise's dir. | Unchanged; publish may read `~/.cargo/credentials.toml` / `~/.pypirc` (Q4), never writes them. |
| Writes (`~/.cursor`) | Nothing in this feature. | Nothing: no MCP configuration is managed by the pin. |
| Writes (registry) | None in this checkout; `container:push` (OCI) on the container lane. | `<slug>:publish -- --yes` pushes to cargo, PyPI or Artifactory; the only task allowed to. |
| Network | None at evaluation; task bodies may fetch when run. | Copier fetches the template on `copy`/`update`; registry clients reach the registry only on publish. |
| Tokens / permissions | None to evaluate. Generated workflows declare their own. | Publish reads registry tokens from the environment or per-tool credential files (Q4). The pin never stores a token; no token is written to a generated file. Template `--trust` is an explicit user flag. |

Security rules (PROPOSED, fail closed):

- No publish without explicit intent (`--yes`), and no publish from `enterShell`, CI (v1), or a test task.
- The template is rendered with `--trust` absent; a template that requires it is an error until the user passes it.
- `projects:update` never commits, never force-pushes, and never resolves conflicts: it stops and prints the conflicted paths.
- `path` is confined to `DEVENV_ROOT`; `projects:new` refuses to overwrite.

### 4. Dogfood proof and deletions

- **Dogfood:** this repository already ships the Copier template (`devenv-stdlib-template`), already has the CLI in the shell, and its own `bundle/` composition is what the template's starter presets mirror. The PRD is proved when `tests/projects.bats` renders the fixture template into a scratch dir, runs the declared tasks against it, and updates it from `vN` to `vN+1`. The stdlib-side dogfood is declaring a scratch project in this repo's `projects/` (OPEN Q7: whether this repo declares any project itself).
- **Deletions:** none in this slice. Docs that say Copier is "reserved for a future projects feature" (`docs/content/tools.md`, `docs/content/apply.md`) and `.cursor/rules/documentation.mdc`'s ban on Copier template language are rewritten when the feature ships, not before.
- **Net line change:** none yet (PRD only).

### 5. Migration and stability

| Topic | Rule |
| --- | --- |
| `apiVersion` | No break planned: everything is additive (`stdlib.projects`, `projects.*`, new tasks). A break is needed if `devenv.load`'s argument record changes (it grows, like `skills = [ ... ]`), which is not a break. |
| Old path to new path | None. `stdlib.project.*` (language helpers) keeps its name; the new namespace is `stdlib.projects`. Docs move from "Copier reserved" to the project flow. |
| Notes for #205 | When this lands: new `projects = [ ./projects ]` loader argument; new tasks `projects:new`, `projects:update`, `<slug>:test`, `<slug>:build`, `<slug>:publish`; Copier is now a supported path next to the manual flake pin; template `.copier-answers.yml` must be committed. |

### 6. CI cost and non-goals

- **Added cost:** unit tests (one `projects.nix` suite) and one BATS file (`tests/projects.bats`) inside the existing `unit-tests` job on both OS cells. No new matrix cells, no runner minutes beyond the existing jobs. The template rendering tests run in the BATS suite against the committed fixture template (PJ-18), so no network and no external checkout.
- **Non-goals, deferred by number:**

| Deferred | Issue |
| --- | --- |
| More runtimes beyond the v1 two | Q8, no issue yet |
| Publishing from CI | OPEN, no issue yet |
| Artifactory repository layout / `jf` CLI | Q5, no issue yet |
| Template README/LICENSE and remote | template repo, no issue yet |
| Conditional rendering gaps in the template (`enable_ci`, `enable_devcontainer`, `enable_agent_docs`) | template repo, no issue yet |
| Migration notes | #205 |
| Tasks contract behind the project tasks | #217 |
| Generated-file registry behind the dry-run | #222 |

## 7. Assumptions and open questions

ASSUMPTION A1 (`[⚠️ UNVERIFIED]`): the template repo `devenv-stdlib/devenv-stdlib-template` will be reachable at its `gh:` URL; the local checkout has no remote, so `copier copy gh:...` cannot resolve today. Verify when the repo is pushed.

ASSUMPTION A2 (`[⚠️ UNVERIFIED]`): `cargo publish`, `twine upload` / `uv publish` and an Artifactory HTTP upload are the right commands per ecosystem; no registry client was run offline. Verify against each tool's docs in the implementation slice.

ASSUMPTION A3 (`[⏳ ACK]`): `devenv tasks run <id> -- <args>` forwards arguments to the task body (the `stdlib:update-generated` `"$@"` pattern). Inferred from the shipped tasks; verify with `devenv tasks` in the implementation slice.

OPEN Q1: runtime meaning (language id vs process runtime vs both).
OPEN Q2: entity location (workspace-hosted `projects.<slug>` vs self-describing declaration).
OPEN Q3: one template repo with subtrees vs one repo per language.
OPEN Q4: credential source for publishing.
OPEN Q5: Artifactory repository layout and whether to require the `jf` CLI.
OPEN Q7: does this repository itself declare a project (dogfood depth)?
OPEN Q8: which runtimes after the v1 two, and how the template follows `devenv-supported.nix`.

## Review log

**2026-12-12, Goldfish spec review (round 1)**

- P1 `projects:new` answer mapping undefined -> accepted: 6.2 mapping table + P11 + PJ-17.
- P1 BATS suite cannot reach the external template -> accepted: fixture template under `tests/fixtures/project-template/`, PJ-18, dogfood and CI-cost sections updated.
- P1 task ownership asserted three ways -> accepted: P9 (stdlib lowers in v1), Summary and 6.2 aligned, Q6 removed.
- P2 L5/L6 overstate and Q3 reopens L6 -> accepted: L5/L6 quote Omer; Q3 stays OPEN as the layout question under L6.
- P2 Q5 named two questions -> accepted: template pin is now P10; Artifactory is Q5.
- P2 missing Review log -> accepted: this section.
- P2 `github:` is not a Copier source -> accepted: `gh:` in the example.
- P2 slug admits `.`/`..` -> accepted: excluded in 6.2, PJ-02.
- P2 example path under `projects/` -> accepted: `apps/demo`, PJ-03.
- P2 P8 declares four runtimes with two cells -> accepted: P8 is python and rust; a missing cell fails `projects:new`.
- P2 `stdlib.projects.<slug>.result` mixes levels -> accepted: `projects.<slug>.result` internal option.
- P2 header Status contradicts LOCKED -> accepted: header now says L1-L7 are locked from Omer's request.
- P3 `container:push` claim -> accepted: qualified "on the container lane, not in this checkout".
- P3 `_min_copier_version` does not guard a major bump -> accepted: 6.8 says a too-new Copier is unguarded.
- P3 PJ-15 conflates two goldens -> accepted: split into PJ-15 and PJ-15b.
- P3 template tag `v0.1.0` stale -> accepted: header says commit `a3ae06b`, no tags.
