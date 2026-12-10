# Exec asserts

## Purpose

Opt-in argv command asserts during load/eval via IFD; default off for tempered codebases (#306). Prefer config asserts when a parser exists.

## Requirements

### Requirement: Default off

`stdlib.assert.exec.enable` SHALL default to false (or omit). Ambient `CI=true` alone SHALL NOT enable exec. There is no `enableInCI` knob (Q13).

#### Scenario: CI alone does not enable

- **GIVEN** commands are configured and `enable` is false
- **WHEN** environment has `CI=true` but not `STDLIB_ASSERT_EXEC_ENABLE=1`
- **THEN** commands do not run

### Requirement: Effective enable formula

Effective enable SHALL be `cfg.enable || (getEnv "STDLIB_ASSERT_EXEC_ENABLE" == "1")`. Only the exact env value `1` enables.

#### Scenario: Env value 1 enables

- **WHEN** `STDLIB_ASSERT_EXEC_ENABLE=1` and commands are listed
- **THEN** commands run during load/eval

#### Scenario: Other env values do not enable

- **WHEN** the env var is set to any value other than `1`
- **THEN** it does not enable exec asserts

### Requirement: Configured-but-off warns once

When commands are non-empty and effective enable is off, the system SHALL emit **MSG-EXEC-DISABLED** once (including locked docs URL) and SHALL NOT execute.

#### Scenario: Configured but off emits MSG-EXEC-DISABLED

- **GIVEN** `commands ≠ []` and effective enable off
- **WHEN** load evaluates
- **THEN** MSG-EXEC-DISABLED warns once with docs URL `https://devenv-stdlib.github.io/devenv-stdlib/#exec-asserts-and-tempered-codebases`
- **AND** no command runs

### Requirement: Non-zero exit fails load

When effective enable is on, a non-zero command exit SHALL fail load with **MSG-EXEC-FAIL**. Exit 0 passes.

#### Scenario: Failing argv fails load

- **GIVEN** effective enable on
- **WHEN** a command exits non-zero
- **THEN** load fails with MSG-EXEC-FAIL

### Requirement: Argv only and no network in v1

Commands SHALL be argv lists (no shell strings). v1 SHALL NOT allow network in the exec sandbox (Q14).

#### Scenario: Shell string rejected

- **WHEN** a consumer attempts a shell-string command field
- **THEN** the contract requires argv instead
