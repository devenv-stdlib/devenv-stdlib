# Backlog 2.0 and 2.1 plan

Status: **DRAFT for Omer** - every unresolved draft question is decided here with a reasoned
default, marked `LOCKED (agent, pending Omer's feedback)`. Omer's feedback lands after the
version is complete; nothing here blocks a release decision that Omer has not made.

| Field | Value |
| --- | --- |
| Issue snapshot | `/tmp/opencode/open-issues.txt`, 137 open issues (number, labels, title) |
| Framework baseline | local `main` at `d463871d` (the lane checkout `7555f342` is 52 commits behind; all evidence is verified against `main`) |
| Version on the tree | `version = "1.0.1"`, `apiVersion = "1"` (`stdlib/version.nix`) |
| PRD drafts | `docs/prd-217..224` on `main`; `docs/prd-projects.md` in the `projects-prd` lane; `docs/prd-vcs-agent-stack.md` (untracked in the main checkout); Wiki PRDs in `/tmp/opencode/devenv-wiki/` |
| Constraint | Omer: "The scope of 2.x does not allow extending tooling to other languages." |

How to read the classes:

- **A** - 2.0 blocker: must land before the 2.0 release.
- **B** - 2.0 nice-to-have: can slip to 2.0.x or 2.1 without blocking.
- **C** - 2.1 new feature: PRD then implement after 2.0 ships.
- **D** - out of scope for 2.x: adds tooling for a new language (Omer's constraint).
- **E** - not product work: harness or tooling for the maintainer's own setup (still listed).

## Classified backlog

| Metric | Count |
| --- | --- |
| Issues in the snapshot | 137 |
| Class A - 2.0 blockers | 12 (9 still actionable, 3 delivered) |
| Class B - 2.0 nice-to-have | 66 |
| Class C - 2.1 new features | 55 |
| Class D - out of scope for 2.x | 1 |
| Class E - not product work | 3 |
| Status: OPEN | 95 |
| Status: IMPLEMENTED | 24 |
| Status: SUPERSEDED | 13 |
| Status: DUPLICATE | 3 |
| Status: BLOCKED (upstream) | 2 |
| Actionable rows (OPEN + BLOCKED + DUPLICATE) | 100 |


### 2.0 blockers (12)

| # | Issue | Status | Slice / next step |
| --- | --- | --- | --- |
| #68 | stdlib(categories): nested taxonomy + categories.nix rules | IMPLEMENTED | Categories: nested taxonomy with per-node cardinality (`stdlib/categories.nix`), policies, warnings, registry, overlays. Tests `categories-cardinality.nix`, `categories-form-ab.nix`; spec `openspec/specs/categories`. |
| #97 | ci(hooks): fix lychee retry wrapper `rc=$?` when re-enabling lychee | OPEN | ci(hooks): lychee retry wrapper does `rc=$?` after `if` (always 0), so a failed lychee run exits 0. `modules/hooks/common.nix:137` on main. Small, real silent-pass bug in a shipped hook. |
| #203 | Extract, spec and dogfood stdlib's existing core concepts | SUPERSEDED | Core-concepts megapack umbrella. ACCEPTED (openspec config, Omer 2026-12-11); slices merged as PRs #350-#382. Remaining accepted-megapack gaps are the A rows #297/#298/#300/#301/#305/#306/#309/#310. |
| #204 | Skills as a stdlib concept | IMPLEMENTED | Skills as a stdlib concept. `stdlib/skills.nix`, `skills.lock.json`, `.agents/skills/`, skills:install/update tasks, specs `007-skills-mandate`; merged as the 4-part skills entity stack. |
| #297 | public surface: skills mandate (fail-closed require / requirePacks) | OPEN | public surface: skills mandate (fail-closed require / requirePacks). Spec `skills-mandate` + MSG-SKILL-* exist; the `require`/`requirePacks` options are absent from the loader. Accepted megapack item. |
| #298 | assert: CI step does something (first-class) | OPEN | assert: CI step does something (first-class). `MSG-CI-STEP-EMPTY/INERT` defined but unused; no generate-time assert. |
| #300 | assert: CI job OS / runs-on under test (first-class) | OPEN | assert: CI job OS / runs-on under test (first-class). `MSG-CI-OS` defined but unused; runners.nix has the metadata. |
| #301 | assert: CI job CPU and memory (larger / external runners) | OPEN | assert: CI job CPU and memory (larger / external runners). `MSG-CI-SIZE` defined but unused; cpu/memory are advisory in runners.nix. |
| #305 | assert: config file predicates (json/toml/yaml/augeas/…) | OPEN | assert: config file predicates (json/toml/yaml/augeas/…). Spec `config-asserts` + `specs/001` + MSG-CFG-* exist; no `stdlib.assert.config` option or parser. |
| #306 | assert: opt-in exec at load (non-zero fails; default off) | OPEN | assert: opt-in exec at load (non-zero fails; default off). `stdlib."assert".exec.enable` gates minVersion probes; no user `commands` list (MSG-EXEC-FAIL/ARGV unused). Spec `exec-asserts` + `specs/002`. |
| #309 | public surface: obligations soft knobs (strict / family mode / graceUntil / extra ids) | OPEN | public surface: obligations soft knobs (strict / family mode / graceUntil / extra ids). Soft knobs landed in `stdlib/policy.nix`; consumer extra ids via `load.obligations` did not (load takes presets/tools/skills/categories/devenvModules). Accepted megapack Q2. |
| #310 | assert: custom Augeas lens files (opt-in after stock) | OPEN | assert: custom Augeas lens files (opt-in after stock). No augeas code; depends on #305. MSG-CFG-LENS/CFG-AUGEAS-ROOT templates exist. |

### 2.0 nice-to-have (66)

| # | Issue | Status | Slice / next step |
| --- | --- | --- | --- |
| #32 | Coding harness foundations (stdlib category + shared helpers) | IMPLEMENTED | harness: `stdlib/harness.nix` (option shapes, configPath, install kinds, payloads), docs "Coding harnesses", api golden. Product wiring is #33-#35. |
| #33 | Coding harness: OpenCode tool + preset hooks | OPEN | harness: OpenCode tool + preset. `tools/harness/README.md` skeleton only; no `presets/harness/`. Needs harness leaf shape (216-r1). |
| #34 | Coding harness: Claude Code tool + preset hooks | OPEN | harness: Claude Code tool + preset. Same skeleton. |
| #35 | Coding harness: Codex tool + preset hooks | OPEN | harness: Codex tool + preset. Same skeleton. |
| #53 | tools(lang/typescript): biome (+ prettier, eslint, pnpm later) | IMPLEMENTED | tool catalog: lang/typescript linters. `tools/lang/javascript/linters/{biome,prettier}.nix`, `tools/lang/typescript/linters/tsc.nix`, presets under javascript/lint and typescript/type. |
| #98 | ci(harness): split BATS fallback log when JUnit XML is missing | IMPLEMENTED | ci(harness): BATS fallback log when JUnit XML is missing. `modules/test/unit.nix` now writes fallback XML to `$junit_dir` and the log to `$bats_log` separately. |
| #99 | ci(act): harden nested-act secrets to file-based injection | OPEN | ci(act): nested-act secrets are passed as `-s`/`--env` argv in `modules/test/act-github-env.sh`; no `--secret-file`/`--env-file` injection. |
| #103 | fix(stdlib): warn on project-scoped missing tools in thin presets | OPEN | fix(stdlib): warn on project-scoped missing tools in thin presets. No missing-tool warning in `stdlib`; only the unknown-tool throw in `stdlib/tasks.nix`. |
| #104 | docs(presets): limit “tool-sized” claim to building-block presets | OPEN | docs(presets): limit "tool-sized" claim to building-block presets. `presets/examples/README.md:3` and `presets/examples/python.nix` still say all framework presets are tool-sized. |
| #105 | fix(stdlib): gate TypeScript CI matrix when only overrides are set | IMPLEMENTED | fix(stdlib): gate the TypeScript CI matrix when only overrides are set. `presets/ci/github_actions/language-matrix.nix` gates on ciMatrix flags; `presets/typescript/ci-matrix.nix` inherits the typescript policy. |
| #106 | fix(stdlib): category-warnings awareness for shared JS/TS policies and toolIndex | IMPLEMENTED | fix(stdlib): category-warnings awareness for shared JS/TS policies and toolIndex. `stdlib/category-warnings.nix` any-of groups + `toolIndex` option; `tests/unit/stdlib/category-warnings.nix`. |
| #108 | docs(ci): correct BATS --jobs claim in ci.md | IMPLEMENTED | docs(ci): correct the BATS --jobs claim. `docs/content/ci.md` now says `bats -r --jobs 1`, matching `modules/test/unit.nix`. (`tools.md`/`contributing.md` still advertise nproc - separate docs nit.) |
| #109 | ci(setup): install jq before ensure_devenv lock lookup | OPEN | ci(setup): install jq before the ensure_devenv lock lookup. `setup.sh:275` uses jq; only cachix is ensured. |
| #110 | docs(contributing): mention devenv.latestVersion when bumping CLI pins | OPEN | docs(contributing): mention `devenv.latestVersion` when bumping CLI pins. contributing.md never names it (ci.md/apply.md do). |
| #111 | fix(stdlib): surface mkPreset strict=false inert warnings | SUPERSEDED | fix(stdlib): surface mkPreset strict=false inert warnings. `mkPreset` was removed (1b42cee9); preset declarations replace it (`docs/prd-218-preset.md` records the removal). |
| #112 | docs(languages): fix TypeScript bundler strict option path in comment | OPEN | docs(languages): fix the TypeScript bundler strict option path. `modules/languages/default.nix:42` says `presets.typescript-bundler.strict`; the real path is `presets.typescript.bundler`. |
| #113 | fix(stdlib): keep supported.* declarations for standalone CI matrix path | IMPLEMENTED | fix(stdlib): keep `supported.*` declarations for the standalone CI matrix path. The supported snapshot stays in `stdlib/devenv-supported.nix`; `stdlib/category-discovery.nix` uses it; the language matrix reads `config.supported`. |
| #114 | fix(stdlib): stop loading presets/fixtures via defaultRoots | OPEN | fix(stdlib): stop loading `presets/fixtures` via `defaultRoots`. `stdlib/devenv.nix` still appends `root + "/fixtures"`; `tests/unit/stdlib/default-roots.nix` expects it. Harmless (nothing auto-enables) but wrong surface. |
| #117 | fix(stdlib): pass loader nix-log into language-matrix snapshot logger | IMPLEMENTED | fix(stdlib): pass the loader nix-log into the language-matrix snapshot logger. `presets/ci/github_actions/language-matrix.nix` inherits `log` from `stdlib` and uses `log.debug'`. |
| #118 | fix(stdlib): bind examples.python when to category policy predicate | IMPLEMENTED | fix(stdlib): bind `examples.python` when to the category policy predicate. `presets/examples/python.nix` sets `categoryPolicy = "python"`; the loader binds `when` from category availability. |
| #119 | fix(stdlib): import category-policy options in den.load | IMPLEMENTED | fix(stdlib): import category-policy options in `den.load`. `stdlib/devenv.nix` adds `categoryPolicy.optionsModule` to the module list. |
| #121 | fix(skills): grill-me delegates to missing grilling; implement references /tdd | IMPLEMENTED | fix(skills): grill-me delegates to missing grilling; implement references /tdd. `grilling/` and `tdd/` are now vendored beside `grill-me` under `.agents/skills/mattpocock/`. |
| #133 | Pin devenv Codespaces/devcontainer image to a digest | OPEN | Pin the devenv Codespaces/devcontainer image to a digest. `.devcontainer/devcontainer.json` uses `ghcr.io/cachix/devenv/devcontainer:latest`; may need an upstream option since devenv generates the file. |
| #151 | ci(matrix): wire MatrixPlan fixture/process dims into devenv test commands | DUPLICATE | ci(matrix): wire MatrixPlan fixture/process dims into devenv test commands. Fixture half merged (`fixtureProvisioning`, per-cell `fixture_args`); process still metadata-only. #183 owns the remainder. |
| #161 | MatrixPlan: wire fixture/process dims into language-matrix devenv commands | DUPLICATE | MatrixPlan: wire fixture/process dims into language-matrix devenv commands. Same as #151; #183 owns the remainder. |
| #168 | lang(python): select CPython as a matrix runtime | IMPLEMENTED | lang(python): select CPython as a matrix runtime. `supported.python.implementations` defaults to `[ "cpython" ]`; `pythonImpls`/`pythonRows` include cpython. Tracker #199. |
| #169 | lang(python): run the matrix on PyPy | IMPLEMENTED | lang(python): run the matrix on PyPy. `pythonImpls = [ "cpython" "pypy" ]`, `pythonRows`, `tests/unit/matrices.nix`; dogfood stays cpython-only by default. |
| #172 | Switch integration tests to use containers | OPEN | Switch integration tests to use containers. `tests/integration/default.nix` still uses `runNixOSTest` (VM); act uses Docker. Infrastructure improvement, not a release gate. |
| #180 | Preset that enables and exports the same local tool defines its tasks twice | IMPLEMENTED | Preset that enables and exports the same local tool defines its tasks twice. Fixed: one body source in the loader; `openspec/specs/tasks` "One body source (#180)"; `tests/unit/stdlib/presets-devenv.nix`. Residual edge dedupe is 217-Q1. |
| #181 | JavaScript-only presets hide the unused lang.typescript warning | OPEN | JavaScript-only presets hide the unused lang.typescript warning. The any-of sibling logic now exists in `stdlib/category-warnings.nix`; confirm the exact repro and close, or fix the remaining case. |
| #182 | Matrix report and status inventory ignore the filtered plan | OPEN | Matrix report and status inventory ignore the filtered plan. `languageMatrixReport` uses `planReport.runners`; test `testLanguageMatrixReportRunnersFollowPlan`. |
| #183 | Wire MatrixPlan arch, fixture, and process dimensions through to CI | OPEN | Wire MatrixPlan arch, fixture and process dimensions through to CI. Arch filtering and fixture provisioning are wired; process profiles remain metadata only (`docs/prd-223-ci.md` CI-07), as does a service version dimension. |
| #184 | Nested tool refs leak into a parent tool's exported tasks | IMPLEMENTED | Nested tool refs leak into a parent tool's exported tasks. Fixed: loader refs carry only the reserved `_ref` payload; `_ref` is a reserved path segment; tests in `tests/unit/stdlib/tasks.nix`. |
| #186 | Dedupe the BATS runner script and harden JUnit report slugs | OPEN | Dedupe the BATS runner script and harden JUnit report slugs. JUnit slug encoding (`--`) is done; the BATS block is still duplicated in `devenv.nix` and `modules/test/unit.nix`. |
| #187 | Multi-label runner profiles produce non-descriptive job names and colliding cache keys | OPEN | Multi-label runner profiles produce non-descriptive job names and colliding cache keys. `stdlib/ci/backends/github_actions.nix` interpolates `${{ matrix.os }}` raw into job names and cache keys; a list value stringifies badly. |
| #188 | Integration eval copies the whole repository into the Nix store | OPEN | Integration eval copies the whole repository into the Nix store. `tests/integration/default.nix` copies `${../..}`; narrow it to `stdlib/` + tests. |
| #189 | Committed test.yml drifts from MatrixPlan generator output | OPEN | Committed test.yml drifts from MatrixPlan generator output. CI (`check-language-matrix-workflow`) only checks existence; add a dry-run diff gate. |
| #190 | Map ARM runner labels for local act replay | OPEN | Map ARM runner labels for local act replay. `.actrc` and `modules/test/integration.nix` map only ubuntu-24.04/26.04. |
| #191 | devenv applyPreset ignores preset extraOptions and exclude | OPEN | devenv applyPreset ignores preset extraOptions and exclude. `extraOptions` is implemented (leafOptions + PRE-14); `exclude` is not in the preset contract. Decide `exclude` in the 2.1 preset revision or close. |
| #194 | Decide how to vendor the rest of phuryn/pm-skills | IMPLEMENTED | Decide how to vendor the rest of phuryn/pm-skills. They are vendored under `.agents/skills/phuryn/` and pinned in `skills.lock.json` (skills entity, #204). |
| #198 | Tracking: MatrixPlan GitHub Actions backend completeness | OPEN | Tracking: MatrixPlan GitHub Actions backend completeness. Runner catalog merged (eea345d1). Remaining: CI-08 expansion, CI-09 service versions, CI-11 permissions, process provisioning; children #151/#161/#182/#183/#187/#189/#190/#207. |
| #199 | Tracking: Python runtimes in the language matrix | OPEN | Tracking: Python runtimes in the language matrix. #168/#169 done; #170 remains. Dogfood matrix runs cpython only. |
| #205 | Consumer docs: devenv.yaml example and per-tag migration notes | OPEN | Consumer docs: devenv.yaml example and per-tag migration notes. The yaml example and the 2.0 migration table exist in `docs/content/apply.md`; per-tag bump notes remain (post-2.0 releases). |
| #206 | Pin CI and release dependencies | OPEN | Pin CI and release dependencies. Mixed: most actions are tag-pinned (`actions/checkout@v4`), some SHA-pinned; `.releaserc.json` plugins unpinned. |
| #207 | Language-matrix cells run tests only | OPEN | Language-matrix cells run tests only. Every cell command in `stdlib/private/versions-matrix.nix` ends in `devenv ... test`; no build/lint cells. Build cells need F1. |
| #208 | Fresh-consumer smoke job | OPEN | Fresh-consumer smoke job. `docs/content/ci.md` says "#208 tracks a CI job… When that job lands"; no consumer-smoke workflow. |
| #209 | Measure CI rerun-pass rate and enforce a flake budget | OPEN | Measure CI rerun-pass rate and enforce a flake budget. No metric or gate in the tree. |
| #211 | Tracking: v2 | OPEN | Tracking: v2. Umbrella. version.nix is 1.0.1/apiVersion 1; 2.0 megapack slices are on main; remaining children are the rows in this table. |
| #213 | PRD: public surface and versioning | SUPERSEDED | PRD: public surface and versioning. The tier split and version rules are on main (`8c1d1fd2`, specs/017-public-surface, api/packaging goldens). The seven Wiki review points are decided in this doc. |
| #214 | PRD: consumer entrypoints | SUPERSEDED | PRD: consumer entrypoints. Slices #283 (docs) and #284 (goldens) merged; `consumer-entrypoints` spec. |
| #215 | PRD: categories | SUPERSEDED | PRD: categories. Shape M merged (#319/#323/#324), `categories` spec, `specs/005`. |
| #217 | PRD: tasks | SUPERSEDED | PRD: tasks. PRD + spec + contract merged (#373); Q1-Q7 decided in this doc. |
| #218 | PRD: preset | SUPERSEDED | PRD: preset. PRD + spec + contract merged (#379); Q1-Q5 decided in this doc. |
| #219 | chore: split presets/omer.nix into private topical presets | IMPLEMENTED | Split presets/omer.nix into private topical presets. `presets/omer.nix` is gone; `bundle/{project,quality,languages,ci}` carry "# Private to this repository (#219)". |
| #223 | PRD: CI | SUPERSEDED | PRD: CI. PRD + spec merged (#376); CI-13 defers sharding/fan-out to 2.1 (F3), permissions and service versions decided in this doc. |
| #224 | PRD: report and status | SUPERSEDED | PRD: report and status. PRD + spec merged (#358); Q1/Q3-Q5/Q7-Q8 decided in this doc. |
| #225 | PRD: project policy modules | SUPERSEDED | PRD: project policy modules. Contract landed (`stdlib/policy.nix`, `stdlib/project.nix`, `bundle/project/baseline.nix`, `modules/debtmap`); no separate PRD text on disk. |
| #226 | PRD: non-Nix catalog and mise | SUPERSEDED | PRD: non-Nix catalog and mise. Contract landed (`modules/non-nix/`, `modules/mise/`, `mise.toml`); no separate PRD text on disk. |
| #308 | test: e2e goldens for core concepts megapack | OPEN | test: e2e goldens for core concepts megapack. CAT/messages/VCS goldens exist; no OBL/SKL/CFG/EXE/INV e2e goldens. |
| #336 | PRD: VCS agent stack - sem, weave, inspect, Entire, jj, lane | OPEN | PRD: VCS agent stack. Draft `docs/prd-vcs-agent-stack.md` (untracked in the main checkout, rev 2); the interaction matrix landed (#337). 336-o1 upstream question is in the drafts table. |
| #337 | VCS stack: interaction matrix doc and nix-unit golden | IMPLEMENTED | VCS stack: interaction matrix doc and nix-unit golden. `docs/content/tools.md` matrix + `tests/unit/vcs-stack-matrix.nix`; commit 35bda957. |
| #338 | VCS stack: load-time assertions for jj+lane and Entire+jj | IMPLEMENTED | VCS stack: load-time assertions for jj+lane and Entire+jj. `tools/vcs/jj.nix` assertions; commit f48f2774. |
| #340 | VCS stack: gitignore tool artifacts under jj | OPEN | VCS stack: gitignore tool artifacts under jj (land.json, view.html, inspect reports). Not on main; implementation sits on branch `340-jj-gitignore` (3b71ce58). |
| #341 | VCS stack: implement weave N-sided merge support (upstream weave#241) | BLOCKED | VCS stack: implement weave N-sided merge support (upstream weave#241). Upstream PR weave#243 open; documented in tools.md. Not local work until it lands. |
| #342 | VCS stack: implement native jj support in Entire (upstream entireio/cli#3346) | BLOCKED | VCS stack: implement native jj support in Entire (upstream entireio/cli#3346). Upstream PR #3348 open; documented. |
| #343 | VCS stack: track jj generalized hook support (jj-vcs/jj#3577) | IMPLEMENTED | VCS stack: track jj generalized hook support (jj-vcs/jj#3577). Documented in tools.md (f58ff5f0); upstream remains open by design. |

### 2.1 new features (55)

| # | Issue | Status | Slice / next step |
| --- | --- | --- | --- |
| #12 | Reintroduce 9Router gateway for Cursor | OPEN | ai-gateways: 9Router gateway for Cursor. Removed deliberately in 5a31303f ("reintroduction tracked in #12/#13"); `ai-gateways` node keeps 9router/litellm shelved. Product decision: reintroduce or close. |
| #41 | tools(shell): starship, atuin, zoxide, fzf (+ blesh later) | OPEN | tool catalog: shell (starship, atuin, zoxide, fzf; blesh later). No tools/shell leaves; category nodes exist. Tracker #201. |
| #42 | tools(containers): docker-client, docker-compose (+ podman, colima, nerdctl, dive later) | OPEN | tool catalog: containers (docker-client, docker-compose; podman, colima, nerdctl, dive later). No tools/containers. |
| #43 | tools(tui): lazygit, lazydocker, k9s (+ gh-dash later) | OPEN | tool catalog: tui (lazygit, lazydocker, k9s; gh-dash later). No tools/tui. |
| #44 | tools(http): curl, httpie, xh, grpcurl, hurl | OPEN | tool catalog: http (curl, httpie, xh, grpcurl, hurl). No tools/http; curl only a mise dep. |
| #45 | tools(vcs): gh, delta (+ glab, jujutsu, difftastic later) | OPEN | tool catalog: vcs (gh, delta; glab, jujutsu, difftastic later). tools/vcs has entire/inspect/jj/lane/sem/weave only; gh is a package, not a tool leaf. |
| #46 | tools(infra/kubernetes): kubectl, helm, kustomize, kind (+ later clients/runtimes) | OPEN | tool catalog: infra/kubernetes (kubectl, helm, kustomize, kind; clients/runtimes later). No k8s tool leaves; tools/lang/helm has READMEs only. |
| #47 | tools(data): usql, sqlite (+ postgresql, redis, pgcli clients later) | OPEN | tool catalog: data (usql, sqlite; postgres/redis/pgcli clients later). No tools/data. |
| #48 | tools(infra/cloud): awscli2, gcloud, azure-cli, doctl, flyctl | OPEN | tool catalog: infra/cloud (awscli2, gcloud, azure-cli, doctl, flyctl). No cloud tools. |
| #49 | tools(infra/iac): terraform XOR opentofu (+ terragrunt, packer, pulumi, ansible, tflint later) | OPEN | tool catalog: infra/iac (terraform XOR opentofu; terragrunt, packer, pulumi, ansible, tflint later). categories.infra.iac is exactly one; no tool leaves. |
| #50 | tools(secrets): sops, age (+ vault CLI later) | OPEN | tool catalog: secrets (sops, age; vault CLI later). No tools/secrets. |
| #51 | tools(scanners): gitleaks, trivy (+ osv-scanner, semgrep, checkov later) | OPEN | tool catalog: scanners (gitleaks, trivy; osv-scanner, semgrep, checkov later). tools/scanners has aletheore, opengrep, osv-scanner; gitleaks only as a hook, trivy absent. |
| #52 | tools(linters): prek, treefmt, lychee, actionlint, shellcheck, shfmt (+ later) | IMPLEMENTED | Linters catalog: treefmt, prek, lychee, actionlint, shellcheck, shfmt in `stdlib/linters.nix`, wired by `modules/linters` / `modules/hooks/common.nix`. eslint/pnpm are explicitly "later". |
| #56 | tools(lang/haskell/linters): fourmolu, hlint | OPEN | tool catalog: Haskell linters (fourmolu, hlint). tools/lang/haskell/linters has README only. |
| #58 | tools(lang/rust): rustfmt, clippy, cargo-nextest (+ cargo-deny later) | OPEN | tool catalog: Rust linters (rustfmt, clippy, cargo-nextest). rustfmt + clippy ship; cargo-nextest missing (needs a build/task story, see F1). |
| #59 | tools(cache): sccache, ccache | OPEN | tool catalog: cache (sccache, ccache). tools/cache has build-cleaner + mr-boxington only. |
| #61 | tools(debuggers): lldb, delve (+ gdb, debugpy later) | OPEN | tool catalog: debuggers (lldb, delve; gdb, debugpy later). No debugger tools; only a VSCode extension id. |
| #62 | tools(monitor): btop, htop (+ hyperfine later) | OPEN | tool catalog: monitor (btop, htop; hyperfine later). No tools/monitor. |
| #63 | tools(tasks): just, watchexec (+ gnumake, entr later) | OPEN | tool catalog: tasks (just, watchexec; gnumake, entr later). No tools/tasks. |
| #65 | tools(docs): mdbook, d2, graphviz | OPEN | tool catalog: docs (mdbook, d2, graphviz). No tools/docs. |
| #66 | tools(mcp): context7, serena (+ git-conflict, git-rebase, firecrawl later) | OPEN | tool catalog: mcp (context7, serena; git-conflict, git-rebase, firecrawl later). No mcp node or tools; the pin manages no MCP config (2.0 removed Serena). |
| #67 | tools(release): git-cliff, cocogitto, svu | OPEN | tool catalog: release (git-cliff, cocogitto, svu). `release.changelog` is zero-or-one; no tool leaves. |
| #73 | lang/rust: compile crates with naersk via devenv tasks | OPEN | lang/rust: compile crates with naersk via devenv tasks. No naersk, no rust build task; `presets/examples/rust-mbx-cache.nix` composes around a `rust:build` nothing provides. Design lands in F1 (build systems). |
| #102 | fix(stdlib): clearer inert warning for Atuin when shell is unresolved | OPEN | fix(stdlib): clearer inert warning for Atuin when the shell is unresolved. No atuin tool or preset ships; only the `shell.history` category node. Revisit with the shell tool wave (#41). |
| #126 | mr-boxington: guard or support x86_64-darwin (no upstream asset) | OPEN | mr-boxington: guard or support x86_64-darwin (no upstream asset). `tools/cache/mr-boxington.nix` archives cover x86_64-linux, aarch64-linux, aarch64-darwin; `stdlib/binary.nix` throws "unsupported platform" on darwin-x86_64. |
| #127 | ci: CircleCI MatrixPlan backend + language-matrix preset (M4) | DUPLICATE | ci: CircleCI MatrixPlan backend + language-matrix preset (M4). Duplicate of #135; tracker #197. |
| #134 | ci: GitLab CI MatrixPlan backend | OPEN | ci: GitLab CI MatrixPlan backend. Only the GitHub Actions backend exists; tracker #197. |
| #135 | ci: CircleCI MatrixPlan backend | OPEN | ci: CircleCI MatrixPlan backend. Same. |
| #136 | ci: Bitbucket Pipelines MatrixPlan backend | OPEN | ci: Bitbucket Pipelines MatrixPlan backend. Same. |
| #141 | feat(ci): Juror AI review preset (deferred — Cursor tooling) | OPEN | feat(ci): Juror AI review preset (deferred - Cursor tooling). No juror reference in the tree. |
| #165 | Consider using nix-init for building nix packages our of rust, python and go tools instead of using mise as a hack | OPEN | Consider nix-init for building Nix packages of Rust/Python/Go tools instead of mise. No nix-init on main; mise is still the install path. |
| #166 | Provide infer as a static analysis tool for supported languages | OPEN | Provide infer as a static analysis tool for supported languages. No infer tool or preset. |
| #167 | Add struct as a CLI tool | OPEN | Add struct as a CLI tool. No struct tool. |
| #170 | lang(python): add RustPython as a matrix runtime | OPEN | lang(python): add RustPython as a matrix runtime. No rustpython in `pythonImpls` or the catalog. |
| #175 | Add support for the Qodo IDE plugin for VSCode/Cursor | OPEN | Support the Qodo IDE plugin for VSCode/Cursor. No qodo reference; IDE extension sync was removed in 2.0 (decision 8 removes ideExt), so this may become a wontfix. |
| #197 | Tracking: MatrixPlan backends beyond GitHub Actions | OPEN | Tracking: MatrixPlan backends beyond GitHub Actions. Children #127/#134/#135/#136. Only the GHA backend exists. |
| #200 | Tracking: coding harnesses | OPEN | Tracking: coding harnesses. Foundation #32 done; product wiring #33-#35 open. |
| #201 | Tracking: tool catalog additions | OPEN | Tracking: tool catalog additions. Children #41-#68 plus #165-#167; most groups have no tool leaves yet. |
| #202 | Tracking: agent integrations | OPEN | Tracking: agent integrations. Children #12/#13 (Cursor), #141 (Juror), #175 (Qodo), #33-#35 (harness). |
| #210 | Registry for installing stdlib concepts outside this repo | OPEN | Registry for installing stdlib concepts outside this repo. No concept registry; only the internal category registry and generated-file registry. Needs a design spike (F11). |
| #288 | categories: deepen lang.* children (package / test / lsp / build) | OPEN | categories: deepen lang.* children (package / test / lsp / build). `mkLangNode` adds only `linters`. |
| #289 | categories: propose test.* root (e2e / api / load / chaos / mutation) | OPEN | categories: propose test.* root (e2e / api / load / chaos / mutation). No test root. |
| #290 | categories: propose observability.* root (keep monitor separate) | OPEN | categories: propose observability.* root (keep monitor separate). No observability root. |
| #291 | categories: decide security.* parent vs scanners children | OPEN | categories: decide security.* parent vs scanners children. No security parent; scanners/secrets are siblings. |
| #292 | categories: propose ci.* paths + deepen release (version / artifacts) | OPEN | categories: propose ci.* paths + deepen release (version / artifacts). No ci node; release has only changelog. |
| #293 | categories: deepen data.* + schema (migrate / etl / query) | OPEN | categories: deepen data.* + schema (migrate / etl / query). data is an empty bundle. |
| #294 | categories: propose network.* and build.* roots | OPEN | categories: propose network.* and build.* roots. Neither exists. |
| #295 | categories: deepen infra siblings (registry / gitops / virt / serverless) | OPEN | categories: deepen infra siblings (registry / gitops / virt / serverless). infra has cloud/iac/kubernetes only. |
| #296 | categories: document ml.* overlay cookbook (keep pin thin) | OPEN | categories: document ml.* overlay cookbook (keep pin thin). No ml node or cookbook; overlay mechanism exists. |
| #299 | categories: deepen docs.* (site / diagram / linkcheck / api) | OPEN | categories: deepen docs.* (site / diagram / linkcheck / api). docs is an empty bundle. |
| #311 | categories: overlay unused warnings (v2 after categories v1) | OPEN | categories: overlay unused warnings (v2 after categories v1). v1 intentionally skips overlay-only paths (CAT-18). |
| #312 | categories: resolve leaf-home tensions (hurl, actionlint, cargo-deny, trivy) | OPEN | categories: resolve leaf-home tensions (hurl, actionlint, cargo-deny, trivy). None are registered in the category tree; actionlint is a linter. |
| #344 | Optional LLM last-resort resolution for unresolvable weave conflicts | OPEN | Optional LLM last-resort resolution for unresolvable weave conflicts (upstream weave#242). Not in v1 per tools.md; 2.1+. |
| #359 | CI: shard matrix cells across parallel jobs | OPEN | CI: shard matrix cells across parallel jobs. Deferred in PRD #223 (CI-13); F3. |
| #360 | CI: staged fan-out - a build job feeds a matrix of dependent test jobs | OPEN | CI: staged fan-out - a build job feeds a matrix of dependent test jobs. Deferred (CI-13); F3. |

### out of scope for 2.x (1)

| # | Issue | Status | Slice / next step |
| --- | --- | --- | --- |
| #101 | test(den): default-home golden without `home.local.nix` overrides | SUPERSEDED | test(den): default-home golden without `home.local.nix`. The Den/Home Manager layer is removed in 2.0 (ffce4859); no golden exists or is relevant. Close. |

### not product work (3)

| # | Issue | Status | Slice / next step |
| --- | --- | --- | --- |
| #13 | Reintroduce RTK for Cursor Agent shell compaction | OPEN | Cursor shell compaction (RTK) for Omer's own Cursor setup. Removed in 5a31303f; `home/` layer gone in ffce4859. No product surface left to host it. |
| #193 | Use nh for home-switch and Nix store cleanup | SUPERSEDED | Use nh for home-switch and Nix store cleanup. The home-switch / Home Manager outputs were removed in 2.0 (`docs/content/apply.md`); no `nh` in the tree. Close. |
| #315 | Exclude non-owned skills from proselint | IMPLEMENTED | Exclude non-owned skills from proselint. Global git-hooks excludes cover `.agents/skills`, `.cursor/skills`, `.opencode`, `.specify` etc. in `modules/hooks/common.nix`; the proselint hook inherits them. |

Not in the snapshot (closed): #220, #221, #222. Their PRD drafts still carry open questions,
decided in the drafts section below. Likewise #216 and the Home Manager-era issues #227-#243 are
closed; #216's remaining leaf-shape item is 216-r1 below.


## Draft PRDs and specs: open questions

Every OPEN item in the drafts on disk gets a decision. Each is my reasoned default, not
Omer's: `LOCKED (agent, pending Omer's feedback)`. A row marked *answered in the tree* is
already resolved by code or a spec and only needs a wording update in the draft.

### #213 public surface and versioning (Wiki annex: review points, no open decisions)

| # | Open item | Resolution | Why |
| --- | --- | --- | --- |
| 213-r1 | `project.vscode*` helpers have no caller | LOCKED (agent): keep them exported as experimental through 2.0, document "no caller", remove in 3.0 with the deferred IDE layer | Decision 8 named only `ideExt`; deleting more than Omer named is worse than documenting |
| 213-r2 | `actions.lint` applies to every project, even non-GitHub ones | LOCKED (agent): keep always-applicable in 2.0; the starter bundle waives it for non-GitHub projects; follow a CI provider when one exists (2.1) | No provider concept exists yet; a waiver is the documented path today |
| 213-r3 | The TypeScript bundler requirement is no longer enforced by default | LOCKED (agent): keep unenforced; document that `presets.typescript.bundler.strict = true` restores the assertion | The strict knob already exists; a default flip would break consumers silently |
| 213-r4 | "No warn-only mode for obligations" | LOCKED (agent): answered in the tree - `stdlib.policy.strict = false` and family `mode = "warn"` are the warn-only modes (soft knobs, #213 Q1-Q5) | The review point predates the soft-knob addendum |
| 213-r5 | Names of the four new leaves are proposals | LOCKED (agent): keep the shipped names `shfmt`, `biome`, `tsc`, `osv-scanner` | They are already documented and tested; renaming has no benefit |
| 213-r6 | `tsc` uses nixpkgs TypeScript | LOCKED (agent): keep in 2.0; prefer a project-pinned TypeScript in 2.1 only if `supported.typescript` gains a toolchain selection | No selection option exists today |
| 213-r7 | This repo never exercises the TypeScript obligations | LOCKED (agent): dogfood the TS obligations in the repo bundle in 2.1 (`docs/` is a TS project) | The repo should prove its own contract, but this is not a release gate |

### #214 consumer entrypoints

| # | Open item | Resolution | Why |
| --- | --- | --- | --- |
| 214-r1 | A guide where a platform team re-exports `devenvModules` from their own flake | LOCKED (agent): 2.1 docs example, not a 2.0 blocker | The canonical entry (`devenv.nix`) is documented and golden-tested |
| 214-r2 | E4: new golden, or existing packaging + dogfood tests suffice | LOCKED (agent): existing tests suffice; no new golden | `consumer-entry.nix` and packaging asserts already pin E1-E4 invariants |

### #215 categories

| # | Open item | Resolution | Why |
| --- | --- | --- | --- |
| 215-r1 | `ml.*` overlay cookbook ("keep the pin thin") not written | LOCKED (agent): 2.1 doc, tracked by #296 | An overlay recipe is a docs feature, not a 2.0 contract |
| 215-r2 | Breakdown tools support OpenSpec and SpecKit - not started | LOCKED (agent): 2.1, after the categories pack (#288-#299) | No consumer needs both today; the specs are the contract for 2.0 |

### #216 tool version gates

| # | Open item | Resolution | Why |
| --- | --- | --- | --- |
| 216-r1 | Q8/Q22 - the leaf declaration shape is not locked; needs a deep red-team | LOCKED (agent): 2.0 keeps `minVersion` on the tool plus `stdlib.mkTool.version` helpers; lock the leaf shape in 2.1 after the red-team | The gate ships fail-closed now; the leaf shape is the only open surface |
| 216-r2 | `stdlib/harness.nix` lists install kind `self`, which `tool.nix` treats as an *upgrade* kind | LOCKED (agent): fix the harness list in 2.0.1 (drop `self` from install kinds), not a release blocker | The harness foundation has no product wiring yet (#33-#35) |

### #217 tasks

| # | Open item | Resolution | Why |
| --- | --- | --- | --- |
| 217-Q1 | Cross-source edge dedupe: a tool body and a workflow both declare the same list field, or two presets export one task | LOCKED (agent): add a post-merge `lib.unique` over `before`/`after` in `taskConfig`; 2.0.1 unless trivial to land before | Duplicated edges are harmless; dropped edges are the real bug and need devenv-side merge semantics |
| 217-Q2 | Opaque tool-ref payload instead of the reserved `_ref` | LOCKED (agent): decline; keep `_ref` (reserved, internal) | `_ref` is tested, reserved and cannot be overwritten; an opaque type is a bigger API change for no user-visible gain |
| 217-Q3 | `stdlib.tasks.*` stays experimental or is promoted | LOCKED (agent): keep experimental through 2.0; promote in 3.0 after consumer use | The surface rule (#213) promotes by PRD, and no consumer has used it yet |
| 217-Q4 | Should `export` resolve specs by path instead of leaf name (`specByName`) | LOCKED (agent): keep name lookup in 2.0; add `specByPath` in 2.1 | Two tools may share a leaf name in a monorepo; path is unambiguous, but no shipped tool needs it yet |
| 217-Q5 | Scope boundary with #222/#223/#224 | LOCKED (agent): tasks owns tool/preset export and composition only; writers, CI presets and report stay in their slices | One concept per slice keeps the specs testable |
| 217-Q6 | `only` with already-qualified leaves; a tool declaring another tool's tasks | LOCKED (agent): `only` matches a leaf or a full id; declaring another tool's tasks is unsupported and documented | The qualification rule already passes full ids through |
| 217-Q7 | Dangling workflow anchors and before/after cycles are not detected | LOCKED (agent): warn in 2.0; validate statically in 2.1 | A cycle is a devenv task-graph error at run time, not an eval error |

### #218 preset

| # | Open item | Resolution | Why |
| --- | --- | --- | --- |
| 218-Q1 | Keep the per-preset registry check now that merged-set assertions catch the same mistake | LOCKED (agent): keep in 2.0 - the error names the preset earlier; remove only if the merged-set message starts naming it | Earlier, named errors are the point of the check |
| 218-Q2 | Is "selecting more than one tool" the right multi-cardinality switch, or should a preset declare it | LOCKED (agent): keep the heuristic in 2.0; add an explicit `presets.<path>.multi` option in 2.1 | An explicit switch is clearer, but adding an option is not a 2.0 fix |
| 218-Q3 | Should a category ref in `tools` fail with the leaves to use (as `exportTasks` does) | LOCKED (agent): yes - fail with the leaf list; 2.0.1 | Silent dropping is the worst option |
| 218-Q4 | Should `presets.<path>.result` become a public option | LOCKED (agent): no - keep internal; surface the same data through `stdlib.report` | The result shape is experimental and changes with realize |
| 218-Q5 | Promote `categories` (with `policy`/`warnings`), `tasks` or `mkTool` to stable | LOCKED (agent): keep all three experimental through 2.0 | The stable set is the loader option surface and the pure policy helpers; promotion needs consumer feedback |
| 218-r1 | The same segment rule for `mkTool.normalizePath` (tool identity) | LOCKED (agent): apply the preset rule (reject empty or dotted segments) in 2.0.1 | Identity must mean the same in both normalizers |

### #220 test harness

| # | Open item | Resolution | Why |
| --- | --- | --- | --- |
| 220-Q1 | Tier of `stdlib.nixUnit.*` and the task | LOCKED (agent): keep experimental in 2.0; promote the three options to stable in 2.1 | The option names are simple, but the reporter is still private |
| 220-Q3 | Parallelism: owner suites or BATS at `--jobs > 1` | LOCKED (agent): no parallelism in 2.0; measure per-suite parallelism in 2.1 | JUnit files and shared caches are not verified under parallelism |
| 220-Q4 | Main-suite exceptions (`devenv-shell.nix`, `surface.nix` evaluate the production catalog) | LOCKED (agent): move both to owner-style suites in 2.1 | The main suite should stay mock-only, but moving them is not a release gate |
| 220-Q5 | Who owns the reporter migration when nix-unit gains native JUnit output | LOCKED (agent): this repository owns it; swap the task body and delete `stdlib/private/nix-unit-junit.py` in the same change | The reporter is a private file with one consumer |
| 220-Q6 | `includeMain` when there is no main suite: implication or explicit knob | LOCKED (agent): keep explicit; absence already skips main | Implicit behavior would hide a cfg mistake |
| 220-Q7 | BATS network stubs allowed everywhere or only in update/skills tests | LOCKED (agent): only update/skills tests in 2.0; add a check in 2.1 | The stubs are for the update path; other tests should stay hermetic |

### #221 language

| # | Open item | Resolution | Why |
| --- | --- | --- | --- |
| 221-o1 | Should all 58 languages eventually carry a version policy, or only the four with `supported.<id>` | LOCKED (agent): only languages with tooling carry `supported.*` in 2.x (rust, python, go, javascript, typescript; c/c++ when their build support lands); others get it with their first tool | A policy without a toolchain has nothing to bound |
| 221-o2 | Should `languages.deno` participate in the JS matrix when `languages.javascript` is off | LOCKED (agent): no in 2.0; revisit in 2.1 when a deno matrix row exists | The JS matrix is defined by `supported.javascript.*`, shared with TS by design |
| 221-o3 | Should catalog EOL/unknown checks apply when a bound carries a patch | LOCKED (agent): yes - when the catalog is active, an unknown release is unsupported (fail closed); 2.1 | A patch bound is more specific, not less checked |
| 221-o4 | Should an explicit `versions` entry dropped by the catalog be a problem instead of a silent drop | LOCKED (agent): warn in 2.1 | Silent drops hide a typo or an EOL pin |
| 221-o5 | Regenerate `devenv-supported.nix` from the pinned devenv input | LOCKED (agent): add a `devenv:update-supported` task in 2.1; hybrid discovery stays for 2.0 | The snapshot is `[⏳ ACK]` until the input is reachable offline |
| 221-o6 | Promote `versions` / `categories.policy` / `devenvSupported` to stable | LOCKED (agent): keep experimental in 2.0 | Same promotion rule as #218-Q5 |
| 221-o7 | Is `includes/toolchain-latest.yml` still needed | LOCKED (agent): it is legacy Copier output - delete it in 2.1 together with the YAML key check in `tests/unit/stdlib/languages.nix`; keep until then because `refresh-toolchain-latest` reads it | Deleting it now breaks a passing test for no release gain |
| 221-o8 | Should `languageMatrixReport.runners` list the runner catalog or only the runners its cells use | LOCKED (agent): only the runners the filtered plan uses (matches #182); 2.0.1 if it is a small change, else 2.1 | A `pr` profile filters cells but not the catalog today |

### #222 generated files

| # | Open item | Resolution | Why |
| --- | --- | --- | --- |
| 222-A1 | A task's `exec` runs with `$DEVENV_ROOT` set and `script` resolves on the task PATH | LOCKED (agent): verify with one smoke task in 2.0 CI, then record it in the spec | The claim is inferred, not tested, and every writer depends on it |
| 222-A2 | New-file mode is `0666 & ~umask` | LOCKED (agent): keep; the BATS suite pins it under the test umask | A runner with an exotic umask only changes expected bits |

### #223 CI

| # | Open item | Resolution | Why |
| --- | --- | --- | --- |
| 223a | Services axis for database-version testing (CI-09) | LOCKED (agent): 2.1 - `fixtureProfiles.<name>.services.<svc>.version` seeds a `<svc>_version` cell key the command interpolates | Fixture services already wire; a version dimension is new matrix data |
| 223b | Permissions option shape (CI-11) | LOCKED (agent): 2.1 - `presets.ci.github_actions.language-matrix.permissions` as attrs of `read|write|none`, default `{ contents = "read"; }`; drop `secrets: inherit` unless a named attachment needs it | The shape in the draft is reasonable; implementing it is not a 2.0 gate |
| 223c | Expansion policy: make it required with a throwing default (CI-08) | LOCKED (agent): keep optional in 2.0; make it required with a throwing default in 2.1 | Every call site already states its choice; forcing it is a cleanup |
| 223d | Runner catalog ids and tiers | LOCKED (agent): keep `distro-release-arch` ids; promote `stdlib.ci.runners` to stable in 2.1 | Ids are new and experimental; promotion follows the surface rule |
| 223e | CPU/memory metadata values | LOCKED (agent): advisory until #301 asserts floors; fill real values in 2.1 with the assert | Placeholders that feed a future scheduler must be replaced when asserted |
| 223f | Process provisioning shape | LOCKED (agent): 2.1 - processes render as devenv process entries per cell | Process profiles are metadata only today |

### #224 report and status

| # | Open item | Resolution | Why |
| --- | --- | --- | --- |
| 224-Q1 | Print the status once: enterShell only, eval warning suppressed while `enterShell = true` | LOCKED (agent): yes - enterShell when enabled, warning only when `enterShell = false`; 2.0.1 | Printing twice is noise; both channels exist for a reason |
| 224-Q3 | Print the disabled-preset count | LOCKED (agent): yes, one line; 2.1 | Data already collected, one line of output |
| 224-Q4 | Keep the `mkEvalWarning` alias | LOCKED (agent): keep through 2.0 (experimental path), delete in 3.0 | It is exported and called once |
| 224-Q5 | Promote `stdlib.report.*` helpers | LOCKED (agent): keep experimental in 2.0 | Same promotion rule |
| 224-Q7 | `stdlib.report.enable` default | LOCKED (agent): keep `true` | The report is the only visibility into what the loader did |
| 224-Q8 | Reject `mode = "copy"` with an empty `source` at the option level | LOCKED (agent): yes, in 2.1; the task already fails with a message that names the entry | Option-level errors are earlier, but the run-time message exists |

### #225 / #226 project policy, non-Nix catalog

No PRD text is on disk to review (the Wiki has no page and the issue is the stub). The contract landed on `main` (`stdlib/policy.nix`, `stdlib/project.nix`, `modules/non-nix/`, `modules/mise/`). LOCKED (agent): close as delivered; no new questions from this plan.

### #336 VCS agent stack

| # | Open item | Resolution | Why |
| --- | --- | --- | --- |
| 336-o1 | Can `weave-driver` resolve 3+ sides, or must jj reduce the conflict first | LOCKED (agent): blocked on upstream `weave#241`; keep the two-side wiring and re-test when upstream lands | We cannot answer it locally without the upstream implementation |
| 336-A1 | Lane worktrees share the common git hooks directory | LOCKED (agent): verify with `entire checkpoint list` inside a lane before 2.0 ships; treat as an assumption until then | Entire + lane is WIRED on this assumption |
| 336-A2 | jj inside a lane worktree binds to the parent workspace | LOCKED (agent): keep the jj+lane EXCLUSIVE assertion regardless | The assertion is safe whether or not the assumption holds |
| 336-A3 | sem/inspect work in colocated jj with explicit refs | LOCKED (agent): document as "supported with rule" in 2.0; add a golden in 2.1 | Reasoned from `.git` discovery, not tested end to end |

### #projects (draft `prd-projects.md`)

| # | Open item | Resolution | Why |
| --- | --- | --- | --- |
| PROJ-Q1 | Runtime meaning | LOCKED (agent): a devenv language id in v1 (`runtime = "rust"`); process runtime later | It maps to the presets the project renders |
| PROJ-Q2 | Entity location | LOCKED (agent): workspace-hosted `projects.<slug>` | Self-describing trees need a new file format; a workspace option reuses the loader |
| PROJ-Q3 | Template repo layout | LOCKED (agent): one repo with a runtime/kind switch | The template already renders four combinations from one repo |
| PROJ-Q4 | Credential source for publishing | LOCKED (agent): environment variables first (`CARGO_REGISTRY_TOKEN`, `TWINE_*`); `jf` for Artifactory | CI already injects secrets as env; a credential file adds a writer |
| PROJ-Q5 | Artifactory layout and whether to require the `jf` CLI | LOCKED (agent): defer - no Artifactory publish in 2.x; generic HTTP upload only when needed | No consumer has asked; keep the publish task generic |
| PROJ-Q7 | Does this repository declare a project (dogfood depth) | LOCKED (agent): no project declaration in 2.0; dogfood the template in 2.1 | The repository is not a template-rendered project |

### Specs

The sixteen Spec Kit specs (`specs/001..016` on `main`) and the thirteen OpenSpec specs carry no OPEN markers: each
is "Specced (from ACCEPTED megapack)" or "Specced (locked rows only; park/soft stay parked)". The
executable gaps they name are the issue rows in the classified table (#305, #306, #298-#301, #310,
#297, #309, #308).

### What to expand in the drafts

1. **`prd-221-language.md`** - add a `Build systems` section (2.1): the language contract stops at
   version policy today, and Omer's build-system directive is the natural next chapter.
2. **`prd-223-ci.md`** - add sharding (#359) and staged fan-out (#360) to the deferred section as a
   2.1 section with the MatrixPlan shape (`shards` on a job, `needs` stages), per CI-13.
3. **`prd-224-report-and-status.md`** - add the disabled-preset listing (Q3) and the "one print"
   rule (Q1) to the section-2 contract so the 2.1 change has a spec home.
4. **`prd-217-tasks.md`** - add task-graph validation (dangling anchors, cycles) as a section-7
   item with a proposed warning in 2.0.
5. **`prd-218-preset.md`** - add the `exclude` field (#191) to the preset field table as a 2.x
   proposal; the draft's field list is the single place consumers read.
6. **`prd-projects.md`** - add the template repo layout (Q3) and the publish boundary (Q4/Q5) as
   explicit sections; both are currently a question row.
7. **`prd-213` annex** - refresh the seven review points above so the annex matches the soft-knob
   addendum and the shipped leaf names.
8. **`prd-vcs-agent-stack.md`** - record the answered `jj git push` pre-push question (it does not
   run git's hook) and mark the weave 3+ sides item as upstream-blocked.

## API additions worth exposing

Readable, ergonomic, idiomatic additions. Each is additive or an alias; none removes a path in 2.x.

| # | Addition | Justification |
| --- | --- | --- |
| API-1 | `stdlib.messages` as an alias of `stdlib."assert".messages` | `assert` is a Nix keyword, so the locked attrpath can only be reached as `stdlib."assert".messages`; a plain alias makes the message catalog usable in dot syntax |
| API-2 | Move `stdlib.tool.version` to `stdlib.mkTool.version` (keep the old path one minor) | `stdlib.tool` is a one-child namespace created only for the version helpers; `mkTool` is the schema namespace they belong to |
| API-3 | Drop `stdlib.mkTool.tasks` and keep `stdlib.tasks` | The same helpers are reachable twice; tool files already receive `stdlib` |
| API-4 | `stdlib.categories.resolvePath` accepting a segment list (keep `resolve` for dotted strings) | Categories, presets and tools all have attrpath identity; only categories force a dotted string |
| API-5 | `stdlib.categories.toolIndex` (`[ { name; category; } ]`) | `stdlib/preset.nix` rebuilds the same tree walk plus tool specs for its registry; one shared index removes the duplication |
| API-6 | `stdlib.ci.matrix.plan` accepting `catalogs = { runners; fixtures; processes; expansions; }` | Four different things are all called "*Profiles"; one grouped argument is self-describing |
| API-7 | `stdlib.ci.matrix.report` field `runnerLabels` (keep `runners` as an alias) | "runners" means profile ids in `runnerIds`, labels in `report`, and a profile attrset in `runnerProfiles` |
| API-8 | `stdlib.versions { catalog ? stdlib.toolchainCatalog; }` (or a `withCatalog` helper) | The shipped catalog is a top-level value that `versions { }` ignores; the common call should not repeat it |
| API-9 | Unify the `js*` / `javascript*` / `node*` names in `stdlib.versions` under `javascript*` (aliases) | `jsRuntimes`, `javascriptRows`, `nodePackage` are the same language family under three prefixes |
| API-10 | `stdlib.project.vscode = { recommendations; unwanted; languageIds; alwaysRecommend; }` (keep flat aliases) | Six flat `vscode*` helpers read as one namespace |
| API-11 | `stdlib.project.linters = { alwaysOn; gitHooks; treefmt; prek; }` (keep flat aliases) | Five flat `alwaysOn*` helpers read as one namespace |
| API-12 | `stdlib.policy.status` returning `[ { id; status; covering; } ]` | `statusOf` is positional and returns strings only; the report needs the covering leaves per id |
| API-13 | `stdlib.harness.knownTools` read from `stdlib.categories` | The list duplicates the category tree's `harness.tools` |
| API-14 | `stdlib.tasks.export` rejects string items in 2.0 (keep the shape one major with a warning) | Strings are a legacy test-only shape; refs are the documented input |
| API-15 | `stdlib.supportedLanguages` as an alias of `stdlib.devenvSupported` | The name says what it is (flat devenv language ids); "devenvSupported" reads like a boolean |

## 2.1 features (PRD-ready pitches)

Ordered by the 2.1 sequence I recommend: build systems first (Omer's directive), then the
framework gaps the 2.0 drafts deferred, then the catalog and integration waves.
Each pitch is one paragraph: what, why, shape, size (S < 1 week, M 1–3 weeks, L 3+ weeks of
one person), and what it depends on.

All of them respect the 2.x constraint: no tooling for a language that is not already in the
stdlib tooling set (rust, python, go, javascript/typescript, c/c++).

### F1 Build-system support (first) - new PRD, `prd-227-build-systems.md`

**Build-system support: detect a workspace, generate per-package tasks.**

- **What:** a `stdlib.build` concept: a pure `detect` helper per language that reads the
  project's build files and returns a normalized model
  `{ language; system; root; kind = "workspace" | "virtual" | "package"; packages = [ { name; path; kind; } ]; defaultPackages; }`,
  plus a lowering step that turns the model into devenv tasks (`<lang>:build`, `<lang>:test`,
  `<lang>:<leaf>:<package>`) and an option surface per language preset
  (`supported.<lang>.build = { system = "auto"; packages = "auto" | [ ... ]; }`).
- **Why:** every language preset today declares a toolchain and version policy but no build
  tasks; `presets/examples/rust-mbx-cache.nix` already composes around a `rust:build` that
  nothing provides (#73). A monorepo needs "build everything" at the root and "build this
  crate" from a member, and the virtual-vs-real workspace distinction decides which is which.
- **Shape:** detection is eval-time by default (build files are tracked, so pure evaluation
  sees them) with a shell-side `--detect` task that prints the model and a `build.system`
  override when detection is wrong. Unknown or missing files fall back to one package at the
  root, never an error. Package tasks are namespaced by the package name from the manifest,
  not the directory, so a renamed directory does not rename tasks.
- **Per language:**
  - **Rust (S).** `Cargo.toml` with `[workspace]`: members, exclude, default-members, globs.
    `[workspace]` + `[package]` = real workspace (root crate plus members); `[workspace]` only
    = virtual workspace. Tasks: `rust:build` = `cargo build --workspace`,
    `rust:build:<crate>` = `cargo build -p <crate>`, same for `test`, `clippy`, `nextest` when
    the linter is on. A package with no workspace = one package. Nested `Cargo.toml` under
    `exclude` is ignored.
  - **Python (S).** `pyproject.toml`: `[build-system].build-backend` (hatchling, setuptools,
    poetry-core, pdm-backend, maturin, uv) picks `python:build` (`uv build`, `python -m build`,
    `maturin build`); `[project].name` and `[tool.uv.workspace].members` / `[tool.poetry].packages`
    decide workspace vs one package; `python:test` = pytest at the root or per package.
  - **Go (S).** `go.work` (`use` dirs) = workspace; `go.mod` = one module. `go:build ./...`
    at the root; `go:build:<module>` per module in a workspace; `go:test` mirrors it.
  - **Node / TypeScript (M).** `package.json` `workspaces` (array or object) and
    `pnpm-workspace.yaml` = workspace; `lerna.json`, `nx.json`, `turbo.json` are runner hints.
    The lockfile picks the manager (`pnpm-lock.yaml`, `yarn.lock`, `package-lock.json`,
    `bun.lockb`). Tasks: `node:install`, `node:build`, `node:test`, with
    `--filter <pkg>` per package.
  - **C / C++ (M).** `CMakeLists.txt` (`project()`, `add_subdirectory`) - configure once into
    `build/`, `cmake --build build --target <t>`, `ctest`; `meson.build` - `meson setup
    build`, `meson compile -C build`, `meson test`; a plain `Makefile` as the fallback.
    Targets come from the manifest (or `build.targets` when detection cannot see them).
- **Dependencies:** none beyond the existing presets; it turns #73 (Rust), and the C/C++
  CMake/Meson case into tasks. It also gives #207 (matrix cells run tests only) a build cell
  worth adding later.
- **Size:** M for the concept + Rust/Python/Go, M for Node and C/C++.

**Why not in 2.0:** it adds tasks and options to every language preset - a new feature
surface, exactly what a minor release is for; 2.0 is the release that locks the framework.

### F2 Task graph completion

**Task graph completion: cross-source dedupe, anchors, cycles.** Add the post-merge dedupe
(217-Q1), static validation of workflow anchors and before/after cycles (217-Q7), `specByPath`
(217-Q4), and an explicit `presets.<path>.multi` switch (218-Q2). Why: 2.0 ships the contract
and the two defects; the residual edge cases are silent misconfigurations that a small
validation pass removes. Size S-M. Depends on #217/#218 drafts.

### F3 CI matrix completion: sharding, fan-out, dimensions

**CI matrix completion.** Add job sharding (#359: `shards = n` splits a job's cells into
`n` jobs with a `shard` cell key) and staged fan-out (#360: a `needs` stage graph so one
build job feeds a matrix of dependent test jobs), then the service-version dimension
(223a), user-specified permissions (223b), process provisioning (223f) and the CPU/memory
floor asserts (#301). Why: 2.0 ships the plan IR and the GHA backend; these are the parts the
draft explicitly defers (CI-13) or leaves metadata-only. MatrixPlan already has the right
seam (`jobs` with `strategy`, `expand`), so sharding is a pure function and fan-out is a
renderer change. Size M-L. Depends on #223 PRD.

### F4 CI backends beyond GitHub Actions

**CI backends beyond GitHub Actions.** Implement the MatrixPlan renderers for GitLab CI
(#134), CircleCI (#135, duplicate #127) and Bitbucket Pipelines (#136), tracked by #197. The
IR is provider-shaped already (`providers.<bag>`), so each backend is a renderer plus a runner
label mapping in the catalog. Why: the IR exists precisely so the plan is not GHA-shaped.
Size M each. Not before #223's GHA backend stabilizes.

### F5 Asserts pack: config, exec, CI schema

**Asserts pack.** Implement `stdlib.assert.config` (#305: JSON/TOML native, YAML, Augeas lenses with #310), `stdlib.assert.exec` user commands (#306), and the CI schema asserts (#298 step does something, #300 OS/runs-on, #301 CPU/memory). The message catalog and the specs (`specs/001`, `002`, `004`, `008`, `009`) are already merged; only the loaders are missing. Why: they are the fail-loud policy layer the whole "assert inventory" concept is built for. Size M. Depends on #305 first (config parsing), then #310; #298-#301 on #223.

### F6 Categories pack

**Categories pack.** Land the proposed tree deepening (#288 `lang.*` children, #289 `test.*`, #290 `observability.*`, #291 `security.*` parent, #292 `ci.*` + release, #293 `data.*` + schema, #294 `network.*`/`build.*`, #295 infra siblings, #296 ml overlay cookbook, #299 docs children) and the two follow-ups (#311 overlay unused warnings, #312 leaf-home tensions). Each is a data change in `stdlib/categories.nix` plus a policy id; the spec `CAT-01..25` already describes the semantics. Why: 2.0 fixes the shape (Shape M); the pack fills it. Size S each, parallel.

### F7 Projects entity

**Projects entity.** Implement the `projects` PRD: `stdlib.projects` with `projects:new` / `projects:update` (Copier), `<slug>:test|build|publish` tasks, publish that fails closed, and a template that renders Rust/Python library and CLI projects. Why: the template and the docs half already exist; the entity turns `copier` from a shell extra into a stdlib concept. Size L. Depends on the PROJ-Q1 to Q5 decisions above.

### F8 Harness and agent integrations

**Harness product wiring.** OpenCode (#33), Claude Code (#34) and Codex (#35) tools and presets on the `stdlib/harness.nix` foundation, the Qodo IDE plugin (#175) if it survives the IDE removal, and the Juror AI review preset (#141). Why: the foundation ships in 2.0; these are the product modules it was built for. Size M. Not before the harness leaf shape is settled.

### F9 Tool catalog waves

**Tool catalog waves.** Ship the requested catalog groups in tool-sized batches: shell (#41: starship, atuin, zoxide, fzf), containers (#42), tui (#43), http (#44), vcs (#45), kubernetes (#46), data (#47), cloud (#48), iac (#49), secrets (#50), scanners (#51: gitleaks, trivy), linters (#52 remnants), Haskell linters (#56), Rust extras (#58: cargo-nextest), cache (#59), debuggers (#61), monitor (#62), tasks (#63), docs (#65), mcp (#66), release (#67). Each leaf is a declaration plus a preset and a test; the `mkTool` schema already carries everything they need. Why: the catalog is the product's breadth and the schema is stable after 2.0. Size S per leaf, fully parallel. Tracked by #201.

### F10 Language matrix runtimes

**Language matrix runtimes.** Add RustPython (#170) as a Python matrix runtime, decide deno in the JS matrix (221-o2), and finish CPython selection (#168) and PyPy coverage (#169) in the dogfood matrix. Why: the matrix is the CI contract for languages; more runtimes is more coverage at the same job shape. Size S. Depends on #199.

### F11 Distribution and registry

**Concept registry.** #210: a registry that installs stdlib concepts (presets, tools, skills) outside this repo, building on the skills catalog and `catalog.local.toml`. Why: consumers should not vendor the tree. Size L. Needs a design spike first.

### F12 VCS stack completion

**VCS stack completion.** Land #340 (gitignore jj/weave/sem artifacts), #344 (optional LLM last-resort for unresolvable weave conflicts) and re-test the upstream-blocked #341/#342/#343 when `weave#241`, `entireio/cli#3346` and `jj-vcs/jj#3577` move. Why: the matrix and assertions ship in 2.0; these are the wiring leftovers and the upstream follow-ups. Size S-M, blocked where upstream is.

### F13 Release and CI hygiene

**Release and CI hygiene.** Pin CI and release dependencies (#206), add the fresh-consumer smoke job (#208), measure the rerun-pass rate and enforce a flake budget (#209), pin the devcontainer image by digest (#133), and finish the harness fixes that are not 2.0 gates (#98 BATS fallback log, #99 nested-act secrets, #121 grill-me skill). Why: release confidence work that does not change the product surface. Size S each.

## Recommended burn-down order

Three rules: release gates before polish; slices touching disjoint directories run in
parallel; anything that waits on Omer's feedback is last.

### Top 10 blockers (ranked; the first 9 are the whole actionable A set)

| Rank | # | Why now | Parallel with |
| --- | --- | --- | --- |
| 1 | #97 | Real silent-pass bug in a shipped hook (`rc=$?` after `if`); one-line fix plus a BATS test | 2 |
| 2 | #305 | The base of the asserts pack (config parsing); #310 depends on it | 1 |
| 3 | #297 | Accepted megapack: skills mandate options (`require`/`requirePacks`) are absent | 4 |
| 4 | #306 | Accepted megapack: user exec commands (the `enable` gate exists, the commands do not) | 3 |
| 5 | #309 | Accepted megapack Q2: consumer extra obligation ids via `load.obligations` | 6 |
| 6 | #298 | Accepted megapack: CI step-effect assert (messages already defined) | 5 |
| 7 | #300 | Accepted megapack: CI OS/runs-on assert (runner metadata exists) | 8 |
| 8 | #301 | Accepted megapack: CI CPU/memory floor assert (depends on real catalog values) | 7 |
| 9 | #310 | Augeas lens files; blocked on #305 | 2–8 |
| 10 | #340 | The VCS PRD v1 wiring leftover; the implementation already exists on `340-jj-gitignore` | 1–9 |

If Omer reads the accepted megapack as "2.0 scope", ranks 2–9 are release gates. If not, they
move to the 2.0.x patch queue and the only hard gates are #97 and the release steps.

### Phases

1. **Release gate - correctness (parallel with 2).** #97; #114 (fixtures leak into the default
   roots); #189 (CI drift check for the committed `test.yml`); #187 (cache-key collision).
   Files: `modules/hooks/`, `stdlib/devenv.nix`, `.github/workflows/`, `stdlib/ci/`.
2. **Release gate - accepted megapack (parallel with 1).** #305 → #310; #306; #297; #309;
   #298, #300, #301. Shared files: `stdlib/assert/`, `stdlib/private/devenv-modules.nix`,
   `stdlib/ci/`.
3. **Release steps.** #205 per-tag notes (the 1.x table exists), the `press-2.0` release text,
   the version bump (`stdlib/version.nix`), then the tag.
4. **2.0.x patch queue (parallel after 3).** #99, #103, #104, #109, #110, #112, #126, #133,
   #172, #181 (verify then close), #183 (process dims), #186, #188, #190, #191 (`exclude`
   decision), #206, #207, #208, #209, #217-Q1, #218-Q3, #221-o8, #224-Q1, #216-r2. Each is one
   file plus one test.
5. **2.1 design (after 3).** `prd-227-build-systems.md` first (F1); then the asserts pack
   (F5) and the categories pack (F6) in parallel with the tool catalog waves (F9).
6. **2.1 implementation waves.** Build systems (F1) is the headline; CI completion
   (F3) and backends (F4) follow #223; projects (F7), harness (F8) and VCS
   completion (F12) are independent; the rest is parallel catalog work.

## Decisions that most need Omer

1. **A vs B for the accepted-megapack asserts** (#297/#298/#300/#301/#305/#306/#309/#310): is
   the accepted megapack the 2.0 definition, or 2.0.x?
2. **#12/#13 (Cursor stack)**: reintroduce elsewhere or close. The harness that hosts them was
   removed with the Home Manager layer.
3. **#175 Qodo / #141 Juror**: IDE and AI-review integrations after the IDE layer was removed in
   2.0 - keep, or close as wont-fix?
4. **#66 MCP tools**: the 2.0 direction is "the pin manages no MCP"; the issue asks for MCP
   tool leaves (context7, serena).
5. **#170 RustPython**: a runtime of an existing language (C by my call) or new-language tooling
   (D)?
6. **#219/#220-#226 PRD issues**: close them now that the contracts and PRD texts are merged, or
   keep them open until Omer locks every question in this document?
7. **#191 `exclude`**: is a preset-level exclude field wanted at all, or is `extraOptions` enough?

## Sources and method

- The issue snapshot was triaged against `main` (`d463871d`) with `git grep`, `git log --grep`,
  owner test suites and the specs; the lane checkout is 52 commits behind, so worktree-only evidence
  was not trusted.
- A verdict is `IMPLEMENTED` only with a file and test (or a merged commit) on `main`;
  `SUPERSEDED` names the merged PR or commit; anything partial is `OPEN` with the remaining part
  listed.
- The PRD texts are `docs/prd-217..224` on `main`; the projects and VCS drafts live in side lanes
  or the main checkout. This document quotes their OPEN markers and decides each one.
