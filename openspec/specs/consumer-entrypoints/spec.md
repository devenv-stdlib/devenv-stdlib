# Consumer entrypoints

## Purpose

Canonical consumer attachment: `devenv.nix` imports `lib.devenv.load` result; pin flake stays `lib` only; dogfood uses the same load API (#214).

## Requirements

### Requirement: Canonical entry is devenv.nix

Consumers SHALL attach the pin by importing the `lib.devenv.load` module from `devenv.nix`.

#### Scenario: Documented primary path

- **WHEN** a new consumer follows apply docs
- **THEN** the primary snippet imports load from `devenv.nix`

### Requirement: Flake stays lib only

The devenv-stdlib flake SHALL export `lib` only — no public `devenvModules` (or other module) output.

#### Scenario: Packaging golden enforces lib-only

- **WHEN** packaging unit goldens run
- **THEN** flake output names are exactly `lib`

### Requirement: Reject yaml imports of pin tree

Consumers SHALL NOT use `devenv.yaml` `imports:` of the pin tree with `flake: false` as the attachment path.

#### Scenario: Yaml import of pin tree is non-goal

- **WHEN** evaluating recommended consumer layouts
- **THEN** pin-tree yaml imports are rejected as a supported entry

### Requirement: Dogfood same load API

This repository SHALL dogfood the same callable-flake `lib.devenv.load` path (plus private publisher modules), not a special self path input.

#### Scenario: Dogfood modules call load

- **WHEN** inspecting dogfood `modules/devenv.nix`
- **THEN** it composes via `stdlib.devenv.load` with private extras
