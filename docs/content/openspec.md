# OpenSpec

[OpenSpec](https://openspec.dev/docs) is a spec-driven change workflow: agree on a proposal and delta specs, implement, then archive into living specs. Use it to break a locked megapack PRD into small brownfield change units. Pair it with [Spec Kit](#speckit) when you want stricter Spec-Driven Development phase gates; both CLIs may be installed, but do not enable both scaffolds by default.

In this dogfood checkout the `openspec` CLI is **enabled by default** (catalog pin + `mise:install` + PATH wrapper). Scaffolding `openspec/` stays **opt-in** until `openspec:init`.

## Dogfood vs consumers

The `openspec:*` tasks and scripts below are wired only in this repository's dogfood barrel (`modules/devenv.nix` imports `modules/openspec` and `modules/mise`). Consumer trees that call `lib.devenv.load { }` do **not** get those modules by bumping the `devenv-stdlib` pin alone.

Consumers who want the same workflow can copy the thin pattern: ship or add a catalog pin for `npm:@fission-ai/openspec`, ensure the project mise install runs, and add equivalent wrappers that `cd` to the repo root and invoke `mise exec 'npm:@fission-ai/openspec@<pin>' -- openspec …`.

## Catalog pin (dogfood)

`modules/non-nix/catalog.toml` ships `openspec` via `npm:@fission-ai/openspec`. After `devenv shell` / `mise:install`, `openspec` is on PATH via the dogfood wrapper (and via `mise exec` as fallback). Dogfood `enterTest` asserts `command -v openspec`.

```bash
devenv tasks run openspec:validate   # or: mise exec 'npm:@fission-ai/openspec@2.3.0' -- openspec --version
```

Docs: [openspec.dev/docs](https://openspec.dev/docs). Source: [Fission-AI/OpenSpec](https://github.com/Fission-AI/OpenSpec) (MIT).

## Opt-in tasks (dogfood)

These wrap the CLI at `$DEVENV_ROOT`. They never run from `enterShell`.

```bash
devenv tasks run openspec:init       # openspec init --tools cursor,opencode --scope project
devenv tasks run openspec:update     # refresh OpenSpec skills / instruction files
devenv tasks run openspec:validate   # openspec validate --all
```

`openspec:init` refuses if `$DEVENV_ROOT/openspec/` already exists. It configures **Cursor** (primary) and **OpenCode** (kept for a possible later migrate) via `--tools cursor,opencode`. Dogfood declares the OpenSpec agent skills in `skills/fission-ai-openspec.nix` and installs them under `.agents/skills/fission-ai/openspec*` with `skills:install`; `.agents/skills/.openspec-target` lists both tools. Refresh with `skills:update` then `skills:install`, and review the diff.

## Living specs (dogfood)

Committed under `openspec/specs/` from the ACCEPTED #203 megapack (aligned to e2e OBL/SKL/CAT/VER/CFG/EXE/CI/INV/X rows): categories, obligations, skills-mandate, tool-version-gates, assert-inventory, ci-asserts, config-asserts, exec-asserts, message-catalog, consumer-entrypoints, public-surface, cross-layer.

`openspec/config.yaml` `context` and the living specs state **current required behavior** only. Published [Wiki PRDs](https://github.com/devenv-stdlib/devenv-stdlib/wiki) are the human-facing product lock; OpenSpec is the agent/engineering view of that lock. Do not paste Wiki pages, meeting notes, or decision history into `context` or the specs.

## Layout after init

```text
openspec/
├── config.yaml
├── specs/                 # current-system truth by domain
└── changes/
    ├── <change>/          # proposal, design, tasks, delta specs
    └── archive/           # completed changes
```

Agent skills live under `.agents/skills/fission-ai/openspec*` (lock source `Fission-AI/OpenSpec`) and are invoked as `/openspec-propose`, `/openspec-apply-change`, and related names.

## Not a megapreset

No `presets.*.openspec` bundle. Dogfood installs the CLI by default and does not auto-scaffold. Compose with a catalog pin, a PATH wrapper, and the opt-in tasks.
