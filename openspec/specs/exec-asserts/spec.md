# Exec asserts

## Purpose

Opt-in argv command asserts during load/eval via IFD; default off for tempered codebases (#306). Prefer config asserts when a parser exists. E2E variations EXE-01–EXE-13.

## Requirements

### Requirement: Default off

`stdlib.assert.exec.enable` SHALL default to false (or omit). Ambient `CI=true` alone SHALL NOT enable exec. There is no `enableInCI` knob (EXE-05 / EXE-13).

#### Scenario: Idle when no commands

- **WHEN** enable is off/omitted and `commands = []`
- **THEN** exec asserts are idle (EXE-01)

#### Scenario: CI alone does not enable

- **GIVEN** commands are configured and `enable` is false
- **WHEN** environment has `CI=true` but not `STDLIB_ASSERT_EXEC_ENABLE=1`
- **THEN** commands do not run and MSG-EXEC-DISABLED warns (EXE-05)

#### Scenario: No enableInCI option

- **WHEN** inspecting options schema
- **THEN** `enableInCI` is absent (EXE-13)

### Requirement: Effective enable formula

Effective enable SHALL be `cfg.enable || (getEnv "STDLIB_ASSERT_EXEC_ENABLE" == "1")`. Only the exact env value `1` enables (EXE-03/04).

#### Scenario: Env value 1 enables

- **WHEN** `STDLIB_ASSERT_EXEC_ENABLE=1` and commands are listed
- **THEN** commands run during load/eval (EXE-03)

#### Scenario: Other env values do not enable

- **WHEN** the env var is `true`, `yes`, or any value other than `1`
- **THEN** it does not enable exec asserts (EXE-04)

#### Scenario: Local nix enable

- **WHEN** gitignored `devenv.local.nix` sets `stdlib.assert.exec.enable = true`
- **THEN** commands run (EXE-06)

### Requirement: Configured-but-off warns once

When commands are non-empty and effective enable is off, the system SHALL emit **MSG-EXEC-DISABLED** once with sorted `{names}` and locked docs URL, and SHALL NOT execute (EXE-02/10/11).

#### Scenario: Configured but off emits MSG-EXEC-DISABLED

- **GIVEN** `commands ≠ []` and effective enable off
- **WHEN** load evaluates
- **THEN** MSG-EXEC-DISABLED warns once with docs URL `https://devenv-stdlib.github.io/devenv-stdlib/#exec-asserts-and-tempered-codebases`
- **AND** no command runs (EXE-02 / EXE-11)

#### Scenario: Multiple commands single warn

- **GIVEN** several configured commands and enable off
- **WHEN** load evaluates
- **THEN** a single warn lists comma-separated sorted names (EXE-10)

### Requirement: Non-zero exit fails load

When effective enable is on, a non-zero command exit SHALL fail load with **MSG-EXEC-FAIL**. Exit 0 passes (EXE-07/08).

#### Scenario: Failing argv fails load

- **GIVEN** effective enable on
- **WHEN** a command exits non-zero
- **THEN** load fails with MSG-EXEC-FAIL (EXE-07)

#### Scenario: Successful argv passes

- **GIVEN** effective enable on
- **WHEN** a command exits 0
- **THEN** load passes (EXE-08)

### Requirement: Argv only and no network in v1

Commands SHALL be argv lists (no shell strings). Missing/empty argv fails with MSG-EXEC-ARGV (EXE-09). v1 SHALL NOT allow network in the exec sandbox (EXE-12).

#### Scenario: Shell string rejected

- **WHEN** a consumer attempts a shell-string command field or empty argv
- **THEN** evaluation fails with MSG-EXEC-ARGV (EXE-09)

#### Scenario: Network disallowed in v1

- **WHEN** an enabled exec argv requires network access
- **THEN** the sandbox fails closed without network (MSG-EXEC-FAIL or sandbox denial) (EXE-12)
