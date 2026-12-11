# Spec Kit

[Spec Kit](https://github.github.io/spec-kit/) (GitHub) is a Spec-Driven Development toolkit: constitution → specify → plan → tasks → implement → converge, with optional clarify/checklist/analyze gates and extension processes (bug fix, idea assessment). Use it when a megapack slice wants stricter phase gates than [OpenSpec](#openspec). Both CLIs may be installed; do not enable both scaffolds by default.

In this dogfood checkout the `specify` CLI is **enabled by default** (catalog pin + `mise:install` + PATH wrapper). Scaffolding `.specify/` stays **opt-in** until `speckit:init`.

## Dogfood vs consumers

The `speckit:*` tasks and scripts below are wired only in this repository's dogfood barrel (`modules/devenv.nix` imports `modules/speckit` and `modules/mise`). Consumer trees that call `lib.devenv.load { }` do **not** get those modules by bumping the `devenv-stdlib` pin alone.

Consumers who want the same workflow can copy the thin pattern: ship or add a catalog pin for `pipx:specify-cli` (binary `specify`), ensure the project mise install runs, and add equivalent wrappers that `cd` to the repo root and invoke `mise exec 'pipx:specify-cli@<pin>' -- specify …`.

## Catalog pin (dogfood)

`modules/non-nix/catalog.toml` ships `specify` via `pipx:specify-cli`. After `devenv shell` / `mise:install`, `specify` is on PATH via the dogfood wrapper (and via `mise exec` as fallback). Dogfood `enterTest` asserts `command -v specify`.

```bash
devenv tasks run speckit:version   # or: mise exec 'pipx:specify-cli@1.5.0' -- specify version
```

Docs: [spec-kit documentation](https://github.github.io/spec-kit/). Source: [github/spec-kit](https://github.com/github/spec-kit) (MIT).

## Opt-in tasks (dogfood)

These wrap the CLI at `$DEVENV_ROOT`. They never run from `enterShell`.

```bash
devenv tasks run speckit:init      # cursor-agent init, then integration install opencode
devenv tasks run speckit:version  # specify version
```

`speckit:init` refuses if `$DEVENV_ROOT/.specify/` already exists. It installs **Cursor** (`cursor-agent`, primary for this dogfood) and then **OpenCode** (`specify integration install opencode`, kept for a possible later migrate; the default integration stays Cursor). For a shared trunk baseline without agent-specific files, prefer upstream `specify init --integration none` and let each developer switch integrations locally.

Dogfood already vendors Spec Kit SDD skills (from official `specify init --integration cursor-agent`) under `.agents/skills/speckit-*` and `.cursor/skills/speckit-*`, plus OpenCode command files under `.opencode/commands/speckit.*.md`. They are MIT Spec Kit output, not the AGPL third-party skills.sh mirror. `skills update` may warn that the `.agents` copies look deleted upstream; refresh by regenerating with `specify`, copying into the trees, and updating the `skills-lock.json` hashes.

Cursor's integration key is `cursor-agent`. Invoke SDD skills in Cursor as `/speckit-specify`, `/speckit-plan`, `/speckit-tasks`, `/speckit-implement`, `/speckit-converge` (syntax may vary by agent mode). OpenCode uses the markdown commands in `.opencode/commands/`.

## Feature specs (dogfood)

The shared Spec Kit baseline uses `--integration none`. The constitution is `.specify/memory/constitution.md`. SDD feature specs live under `specs/`:

- `001-config-asserts` · `002-exec-asserts` · `003-tool-version-gates` · `004-ci-schema-asserts`
- `005-categories-shape-m` · `006-obligations-soft-knobs` · `007-skills-mandate`
- `008-assert-inventory-loader` · `009-message-catalog`

Like OpenSpec, Spec Kit holds the **implementation view** of published [Wiki](https://github.com/devenv-stdlib/devenv-stdlib/wiki) product locks (constitution + feature specs + e2e IDs). Keep them aligned, and keep decision history out of the constitution and `specs/*/spec.md`.

## Layout after init

```text
.specify/                 # templates, scripts, memory/constitution, feature artifacts
# plus agent skills/commands from the chosen integration
```

Git hooks and treefmt skip the Spec Kit scaffold under `.specify/scripts/`, `templates/`, `workflows/`, and `integrations/` (upstream text). Keep `.specify/memory/` and `specs/` in review: those are the living constitution and feature specs.

## Not a megapreset

No `presets.*.speckit` bundle. Dogfood installs the CLI by default and does not auto-scaffold. Compose with a catalog pin, a PATH wrapper, and the opt-in tasks.
