# Spec Kit

[Spec Kit](https://github.github.io/spec-kit/) (GitHub) is an **opt-in** Spec-Driven Development toolkit: constitution → specify → plan → tasks → implement → converge, with optional clarify/checklist/analyze gates and extension processes (bug fix, idea assessment). This package pins the `specify` CLI (`specify-cli` on PyPI) in the non-Nix catalog; it does **not** scaffold `.specify/` until you ask.

Use it when a megapack slice wants stricter phase gates than [OpenSpec](#openspec). Both CLIs may be installed; do not enable both scaffolds by default.

## Dogfood vs consumers

The `speckit:*` tasks and scripts below are wired only in this repository’s dogfood barrel (`modules/devenv.nix` imports `modules/speckit` and `modules/mise`). Consumer trees that call `lib.devenv.load { }` do **not** get those modules by bumping the `devenv-stdlib` pin alone.

Consumers who want the same workflow can copy the thin pattern: ship or add a catalog pin for `pipx:specify-cli` (binary `specify`), ensure project mise install runs, and add equivalent wrappers that `cd` to the repo root and invoke `mise exec 'pipx:specify-cli@<pin>' -- specify …`.

## Catalog pin (dogfood)

`modules/non-nix/catalog.toml` ships `specify` via `pipx:specify-cli`. After `devenv shell` / `mise:install` in this checkout, the wrappers resolve the pin through `mise exec` (the CLI is not assumed on a bare `PATH`).

```bash
devenv tasks run speckit:version   # or: mise exec 'pipx:specify-cli@1.5.0' -- specify version
```

- Docs: [github.github.io/spec-kit](https://github.github.io/spec-kit/) · source: [github/spec-kit](https://github.com/github/spec-kit) (MIT)

## Opt-in tasks (dogfood)

These wrap the CLI at `$DEVENV_ROOT`. They never run from `enterShell`.

```bash
devenv tasks run speckit:init      # specify init --here --force --non-interactive --integration cursor-agent
devenv tasks run speckit:version  # specify version
```

`speckit:init` refuses if `$DEVENV_ROOT/.specify/` already exists. Review the generated skills/commands before committing. For a shared trunk baseline without agent-specific files, prefer upstream `specify init --integration none` and let each developer `specify integration switch cursor-agent` locally.

Cursor’s integration key is `cursor-agent`. Invoke SDD skills in the agent as `/speckit-specify`, `/speckit-plan`, `/speckit-tasks`, `/speckit-implement`, `/speckit-converge` (syntax may vary by agent mode).

## Layout after init

```text
.specify/                 # templates, scripts, memory/constitution, feature artifacts
# plus agent skills/commands from the chosen integration
```

## Not a megapreset

No `presets.*.speckit` bundle. No always-on scaffold in publisher dogfood. Compose with catalog + these tasks only.
