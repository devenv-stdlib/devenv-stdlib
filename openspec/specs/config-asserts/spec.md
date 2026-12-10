# Config asserts

## Purpose

Fail-loud devops policy over project files via parse + expect/predicate during load (#305). Default empty; orthogonal to categories.

## Requirements

### Requirement: Default empty list

`stdlib.assert.config` SHALL default to an empty list and impose no file asserts until entries are listed.

#### Scenario: Empty config asserts idle

- **WHEN** `stdlib.assert.config` is empty or omitted
- **THEN** load performs no config-file asserts

### Requirement: Native JSON and TOML parse

JSON and TOML config asserts SHALL use Nix-native `fromJSON` / `fromTOML` after `readFile`.

#### Scenario: TOML expect mismatch fails load

- **GIVEN** a TOML assert with `expect` for a dotted path
- **WHEN** the file value differs
- **THEN** load fails with file + path + expected vs actual

### Requirement: YAML via yq-go IFD

YAML config asserts SHALL convert via IFD `yq-go` → JSON → `fromJSON` (Q10). Pure-Nix YAML is not the default.

#### Scenario: YAML assert uses yq-go path

- **WHEN** format is `yaml` (or auto-detected as YAML)
- **THEN** parsing goes through the locked yq-go IFD path

### Requirement: HCL via hcl2json

HCL/Terraform config asserts SHALL convert via `hcl2json` → JSON → config assert (Q12).

#### Scenario: HCL expect uses hcl2json

- **WHEN** format is `hcl`
- **THEN** parsing goes through hcl2json before expect/pred

### Requirement: Augeas package not module

Augeas asserts SHALL use nixpkgs `augeas`/`augtool` and/or nixpkgs bindings only — never a NixOS/devenv Augeas *module*.

#### Scenario: No devenv services.augeas module

- **WHEN** implementing Augeas config asserts
- **THEN** the framework does not add `services.augeas` or similar host module

### Requirement: Augeas root is project root

Every Augeas invocation SHALL set root to `$DEVENV_ROOT` / project root (`augtool -r` and/or `AUGEAS_ROOT`). Default host root `/` is forbidden. Stock lens names only (Q11).

#### Scenario: Augeas without project root fails golden

- **WHEN** an Augeas assert would run with library default root `/`
- **THEN** that path is rejected; goldens require project root

#### Scenario: Stock lens name required

- **WHEN** format is `augeas`
- **THEN** a stock `lens` name is required
- **AND** custom `.lns` files are out of v1 scope
