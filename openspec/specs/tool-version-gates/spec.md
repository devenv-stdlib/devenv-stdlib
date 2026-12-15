# Tool version gates

## Purpose

Fail-closed tool `minVersion` gates that compare a declared minimum against the version the
tool's own CLI reports, with pure helpers under `lib.tool.version.*`, plus `dependsOn`
inventory #2 (#216 version gates in #203). The CLI probe runs at evaluation time
(import-from-derivation) only when exec asserts are enabled: off by default, same knob as
#306. E2E VER-01–VER-08. Leaf shape #3 remains out of inventory lock.

## Requirements

### Requirement: minVersion fail-closed only

When a tool leaf declares `minVersion`, the enable-time comparison against the version the
tool's CLI reports SHALL fail closed on mismatch with MSG-MINVER. v1 SHALL NOT offer a
warn-only soft knob for minVersion (VER-02/04). Tools without `minVersion` SHALL not be gated
and SHALL not run their CLI (VER-03).

#### Scenario: Installed version at or above minVersion

- **GIVEN** a tool declares `minVersion` and the CLI reports an equal or higher version
- **WHEN** the tool is enabled with exec asserts enabled
- **THEN** evaluation passes (VER-01)

#### Scenario: Installed version below minVersion

- **GIVEN** a tool declares `minVersion = "1.2.0"`
- **WHEN** the CLI reports a lower version
- **THEN** evaluation fails with MSG-MINVER naming the tool, the reported version and the
  minimum (VER-02)

#### Scenario: No minVersion field

- **WHEN** a tool leaf omits `minVersion`
- **THEN** no version gate applies and no CLI runs (VER-03)

#### Scenario: No warn knob for minVersion

- **WHEN** a consumer seeks a warn-only mode for minVersion in v1
- **THEN** no such option exists in the locked contract (VER-04)

### Requirement: Installed version comes from the CLI

The installed version SHALL be the version printed by the tool's CLI: `lib.getExe` of the
package for the install kind, invoked with `--version`, run in a derivation (sandbox
assumed, so no network in the build), capturing stdout and stderr. The version SHALL be the
first whitespace-separated token of stdout, then of stderr, that parses as a dotted numeric
version: optional leading `v`, a `+…` build suffix ignored, and a `-…` pre-release suffix
kept and sorting below the matching release. v1 SHALL NOT accept a configurable argv; a tool
that needs other arguments is a #216 leaf-shape follow-up. A missing program, non-zero exit
with no parseable output, or unparsable output SHALL fail closed with `{actual}` =
`<unknown>`: the probe script SHALL always exit 0 and print what it captured, so the gate
formats MSG-MINVER instead of surfacing a raw build error.

#### Scenario: CLI output is parsed

- **GIVEN** a tool whose CLI prints `ruff 0.5.7 (abc123)`
- **WHEN** the gate reads the installed version
- **THEN** the version is `0.5.7`

#### Scenario: Build metadata and pre-releases

- **GIVEN** CLI output `tool 1.2.3+build.5` and `tool 1.2.3-rc1`
- **WHEN** the gate parses each
- **THEN** the versions are `1.2.3` and `1.2.3-rc1`
- **AND** `1.2.3-rc1` does not satisfy `minVersion = "1.2.3"`

#### Scenario: Unreadable version fails closed

- **GIVEN** a tool declares `minVersion`
- **WHEN** the CLI is missing or prints no parseable version
- **THEN** evaluation fails with MSG-MINVER and `{actual}` = `<unknown>`

#### Scenario: Kind without a CLI is a declaration error

- **WHEN** a leaf with `install.kind` `project`, `vscode-extension` or `docker-image`
  declares `minVersion`
- **THEN** reading the tool file fails with an explanatory error, since no CLI exists to probe

### Requirement: Exec opt-in

Probing a CLI SHALL be an exec assert: effective enable is
`stdlib.assert.exec.enable || (getEnv "STDLIB_ASSERT_EXEC_ENABLE" == "1")`, default off.
Ambient `CI=true` alone SHALL NOT enable it, and there SHALL be no `enableInCI` knob
(EXE-03/04/05/13). When tools declare `minVersion` and exec is off, MSG-EXEC-DISABLED SHALL
warn once with the sorted gated tool names and SHALL NOT run any CLI. The single warning is
emitted by one module, not per tool. `builtins.getEnv` is impure: in pure evaluation it
returns `""`, so the option (or `devenv.local.nix`) is the reliable path and the env path is
covered by an impure test.

#### Scenario: Configured but off warns and does not execute

- **GIVEN** a tool declares `minVersion` and effective enable is off
- **WHEN** load evaluates
- **THEN** MSG-EXEC-DISABLED warns once and no CLI runs

#### Scenario: Env value 1 enables

- **WHEN** `STDLIB_ASSERT_EXEC_ENABLE=1`
- **THEN** the CLI probe runs (EXE-03)

#### Scenario: Local nix enable

- **WHEN** gitignored `devenv.local.nix` sets `stdlib.assert.exec.enable = true`
- **THEN** the CLI probe runs (EXE-06)

### Requirement: Version helpers

The system SHALL provide pure `lib.tool.version.*` helpers: `parse` (text to version or
null), `satisfies` (`{ installed, min }` to bool, false when `installed` is null) and
`assertMin` (`{ name, min, installed ? null }` to an `{ assertion; message; }` row using
MSG-MINVER). They compose with category `available` / policy bind but SHALL NOT place gates
on category node DSL (VER-05/06).

#### Scenario: Helper unit goldens

- **WHEN** unit tests call `lib.tool.version.satisfies`
- **THEN** true/false results match expected compares (VER-05)

#### Scenario: Gate lives on the tool

- **WHEN** version gates are configured
- **THEN** they attach to tool leaves
- **AND** category nodes do not own a parallel version DSL (VER-06)

### Requirement: dependsOn fail-closed

Tool `dependsOn` SHALL fail closed when unmet using locked MSG-DEP text (VER-07/08).

#### Scenario: dependsOn unmet

- **GIVEN** tool A enabled and dependency B disabled
- **WHEN** load evaluates
- **THEN** evaluation fails with MSG-DEP (VER-07)

#### Scenario: dependsOn met

- **WHEN** A and B are both enabled
- **THEN** evaluation passes (VER-08)

### Requirement: Leaf shape deferred

Broader `mkTool` / install kinds / leaf declaration shape (inventory #3) SHALL remain owned
by #216 body and SHALL NOT be treated as locked inventory in this megapack.

#### Scenario: Inventory lock excludes leaf shape

- **WHEN** implementers cite locked assert inventory
- **THEN** leaf shape (#3) is explicitly not product-locked here
