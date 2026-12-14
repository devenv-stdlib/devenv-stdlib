# devenv-stdlib Constitution

## Core Principles

### I. Package-first, lib-only flake

Consumers pin the flake and call `lib.devenv.load`. The flake exports `lib` only. Dogfood uses the same load API plus private publisher modules — never a second public module output.

### II. Fail closed; soften only when opted in

Obligations, skills mandate, version gates, and locked asserts fail closed by default. Soft knobs (`mode`, `graceUntil`, exec enable, registry census) are explicit and documented. Ambient `CI=true` alone never enables tempered exec asserts.

### III. Orthogonal layers (NON-NEGOTIABLE)

Categories ≠ obligations ≠ unused warnings ≠ skills mandate ≠ tool version gates. Compose; do not merge concepts or invent cross-layer ids from overlays.

### IV. Thin leaves; no megapresets

Ship thin named presets and tools. Never a megapreset named `CI`, `Rust`, or `Spec`. Opinionated bundles stay private to the consumer (and this repo’s private `bundle/`).

### V. Spec tools dual-support

Support both OpenSpec (brownfield deltas / living specs) and Spec Kit (stricter SDD phase gates). Dogfood installs both CLIs by default; scaffolds stay opt-in. Prefer OpenSpec for post-PRD brownfield slices; Spec Kit when a slice needs constitution→specify→plan→tasks gates.

### VI. Message stability

User-visible assert/policy strings use locked **MSG-*** ids suitable for goldens. Docs pages that MSG strings link to ship in the same change as the feature.

### VII. Test what you lock

Locked inventory, CI schema rows, and attrpaths get unit/BATS/goldens. Living specs map to e2e variation IDs (CAT/OBL/SKL/VER/CFG/EXE/CI/INV/X).

## Additional Constraints

- Hosts: Ubuntu-class Linux for dogfood CI; Cloud Agents use official devenv image.
- Conventional Commits + semantic-release; one topic per commit.
- No secrets in the Nix store. `devenv.local.nix` / `home.local.nix` stay gitignored for local overrides.
- Augeas config asserts: nixpkgs package/bindings only; always rooted in the project, never host `/`; stock lenses first, custom lens files opt-in after them.
- Config asserts prefer parsers; exec asserts are tempered default-off IFD with argv only and no network in v1.
- Specs and constitution state current required behavior only — no decision history, meeting names, or unpublished Library paths.

## Development Workflow

1. Treat published Wiki PRDs as the human-facing product lock; keep OpenSpec/Spec Kit specs aligned with that lock.
2. Capture living behavior in `openspec/specs/` (OpenSpec) and/or Spec Kit `specs/` for SDD slices.
3. Implement in focused stacked PRs (infrastructure → wiring → call-site).
4. Update `docs/content/` in the same session as user-facing behavior.
5. Keep CI green on each stack rung before merge.

## Governance

This constitution guides Spec Kit SDD work and complements OpenSpec living specs. ACCEPTED megapack product locks supersede speculative drafts. Amendments require matching Wiki (when published) and `docs/content/` updates.

**Version**: 1.0.1 | **Ratified**: 2026-12-11 | **Last Amended**: 2026-12-11
