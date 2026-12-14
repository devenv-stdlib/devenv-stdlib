# Config asserts

## Purpose

Fail-loud devops policy over project files via parse + expect/predicate during load (#305). Default empty; orthogonal to categories. E2E variations CFG-01–CFG-16.

## Requirements

### Requirement: Default empty list

`stdlib.assert.config` SHALL default to an empty list and impose no file asserts until entries are listed (CFG-01).

#### Scenario: Empty config asserts idle

- **WHEN** `stdlib.assert.config` is empty or omitted
- **THEN** load performs no config-file asserts

### Requirement: Native JSON and TOML parse

JSON and TOML config asserts SHALL use Nix-native `fromJSON` / `fromTOML` after `readFile` (CFG-02–05).

#### Scenario: JSON expect pass

- **GIVEN** a JSON assert with `expect` for a key
- **WHEN** the file value matches
- **THEN** load passes (CFG-02)

#### Scenario: JSON expect mismatch fails load

- **GIVEN** a JSON assert with `expect` for a key
- **WHEN** the file value differs
- **THEN** load fails with MSG-CFG-EXPECT (CFG-03)

#### Scenario: Predicate fail uses MSG-CFG-PRED

- **WHEN** `pred` returns false
- **THEN** load fails with MSG-CFG-PRED and optional consumer message suffix (CFG-04)

#### Scenario: TOML native parse

- **WHEN** format is `toml` (or auto-detected)
- **THEN** parsing uses Nix-native `fromTOML` and expect/pred apply as for JSON (CFG-05)

### Requirement: YAML via yq-go IFD

YAML config asserts SHALL convert via IFD `yq-go` → JSON → `fromJSON` (CFG-06/07). Pure-Nix YAML is not the default.

#### Scenario: YAML assert uses yq-go path

- **WHEN** format is `yaml` (or auto-detected as YAML)
- **THEN** parsing goes through the yq-go IFD path (CFG-06)

#### Scenario: Broken YAML parse fails

- **WHEN** YAML is unparsable
- **THEN** load fails with MSG-CFG-PARSE (CFG-07)

### Requirement: HCL via hcl2json

HCL/Terraform config asserts SHALL convert via `hcl2json` → JSON → config assert (CFG-08).

#### Scenario: HCL expect uses hcl2json

- **WHEN** format is `hcl`
- **THEN** parsing goes through hcl2json before expect/pred (CFG-08)

### Requirement: Unknown format and missing file

Unknown formats SHALL fail with MSG-CFG-FORMAT (CFG-09). Missing paths SHALL fail with MSG-CFG-MISSING (CFG-10).

#### Scenario: Unknown format rejected

- **WHEN** `format = "nope"`
- **THEN** load fails with MSG-CFG-FORMAT

### Requirement: Augeas package not module

Augeas asserts SHALL use nixpkgs `augeas`/`augtool` and/or nixpkgs bindings only — never a NixOS/devenv Augeas *module*.

#### Scenario: No devenv services.augeas module

- **WHEN** implementing Augeas config asserts
- **THEN** the framework does not add `services.augeas` or similar host module

### Requirement: Augeas root is project root

Every Augeas invocation SHALL be rooted in the project (`augtool -r` and/or `AUGEAS_ROOT`), never the host `/` (MSG-CFG-AUGEAS-ROOT). Stock lens directories SHALL be searched first; extra lens files are an opt-in searched after them (CFG-11–15).

#### Scenario: Stock lens pass

- **GIVEN** `format = "augeas"` with stock `lens = "Nginx.lns"` and project root
- **WHEN** expect holds
- **THEN** load passes (CFG-11)

#### Scenario: Bad lens fails

- **WHEN** the stock lens is missing or fails to load
- **THEN** load fails with MSG-CFG-LENS (CFG-12)

#### Scenario: Augeas without project root fails

- **WHEN** an Augeas assert would run with library default root `/`
- **THEN** load fails with MSG-CFG-AUGEAS-ROOT (CFG-13)

#### Scenario: Augeas always uses project root argv or env

- **WHEN** an Augeas assert runs under a valid project root
- **THEN** `AUGEAS_ROOT` and/or `augtool -r` equal `$DEVENV_ROOT` / project root (CFG-14)

#### Scenario: Custom lens files are opt-in after stock lenses

- **WHEN** a consumer points `lenses` at custom `.lns` / `.aug` files
- **THEN** Augeas resolves them after the stock lenses, so a stock lens of the same name still wins
- **AND** without `lenses` only stock lenses are searched (CFG-15)

### Requirement: Prefer config over exec

When a check is expressible as a config assert, docs and examples SHALL prefer config over exec (CFG-16).

#### Scenario: Docs prefer config when parser exists

- **WHEN** the same check can be expressed as config assert or exec
- **THEN** docs and examples use the config assert path (CFG-16)
