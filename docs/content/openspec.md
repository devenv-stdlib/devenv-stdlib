# OpenSpec

[OpenSpec](https://openspec.dev/docs) is an **opt-in** spec-driven change workflow: agree on a proposal and delta specs, then implement, then archive into living specs. devenv-stdlib pins the `openspec` CLI; it does **not** scaffold `openspec/` or install OpenSpec skills until you ask.

Use it to break a locked megapack PRD into small brownfield change units. Pair with Spec Kit when you want stricter Spec-Driven Development phase gates — both CLIs may be installed; do not enable both scaffolds by default.

## Catalog pin

`modules/non-nix/catalog.toml` ships `openspec` via `npm:@fission-ai/openspec` (mise). After `devenv shell` / `mise:install`, `openspec` is on PATH. Bump the pin with package `update` (publisher) or by bumping the `devenv-stdlib` flake pin (consumers).

```bash
openspec --version
```

- Docs: [openspec.dev/docs](https://openspec.dev/docs) · source: [Fission-AI/OpenSpec](https://github.com/Fission-AI/OpenSpec) (MIT)

## Opt-in tasks

These wrap the CLI. They never run from `enterShell`.

```bash
devenv tasks run openspec:init       # openspec init --tools cursor --scope project
devenv tasks run openspec:update     # refresh OpenSpec skills / instruction files
devenv tasks run openspec:validate   # openspec validate --all
```

`openspec:init` refuses if `openspec/` already exists. Prefer `--scope project` so Cursor skills land under `.agents/skills/` for teammates; review the diff before committing. Do not hand-vendor OpenSpec skills into the stdlib `skills-lock.json` unless you intend to publish them as framework skills.

## Layout after init

```text
openspec/
├── config.yaml
├── specs/                 # current-system truth by domain
└── changes/
    ├── <change>/          # proposal, design, tasks, delta specs
    └── archive/           # completed changes
```

Agent skills (when scoped to the project) live under `.agents/skills/openspec*` and are invoked as `/openspec-propose`, `/openspec-apply-change`, and related names.

## Not a megapreset

No `presets.*.openspec` bundle. No always-on scaffold in publisher dogfood. Compose with catalog + these tasks only.
