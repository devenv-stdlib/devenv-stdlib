# CI support

## Purpose

The CI matrix and attachment IR (`stdlib.ci`), the GitHub Actions renderer, and the
language-matrix preset: one declaration of runner, OS, architecture, language, fixture, process
and service policy feeds both the shell and CI (#223, part of #203). Assert contracts
(`MSG-CI-*`) are a separate feature (`ci-asserts`, #298-#301).

## Requirements

### Requirement: Single runner catalog

`stdlib/ci/runners.nix` SHALL be the only source of runner labels and runner facts for the
MatrixPlan/language-matrix path. The catalog SHALL be exported as `stdlib.ci.runners`, and
MatrixPlan runner profiles SHALL be resolved from it by id (`runners.profilesFor`). The
participating ids are a selection policy in `stdlib/ci/matrix.nix` (`defaultRunnerProfiles`,
`aarch64RunnerProfiles`, `allRunnerProfiles`, `preferredRunnerOrder`), not a second label list:
`runners.select` selects ids by OS, architecture, provider and cpu/memory floors, and consumers
compose `runnerProfiles = runners.profilesFor (runners.select { ... })`.
The opt-in host workflows (anti-slop, pr-metrics, aletheore, advisories) keep their own static
runner label until they are migrated.

#### Scenario: Runner facts come from the catalog

- **WHEN** a consumer needs the labels, OS, architecture, CPU, or memory of a runner
- **THEN** it reads them from `stdlib.ci.runners.entries.<id>` and never hard-codes a label

#### Scenario: No second label list

- **WHEN** the empty workflow renders its runner list
- **THEN** it reads the plan's runner profiles (catalog ids), not a separate hard-coded list

### Requirement: Entry schema

Each entry SHALL be `id -> { runsOn, os, arch, provider, release?, distro?, cpu?, memory? }`.
`runsOn` SHALL be a non-empty list of GitHub Actions labels (a single-label runner is a
one-element list). `cpu` (cores) and `memory` (GiB) SHALL be advisory integer metadata when
present. `provider` SHALL name who hosts the runner (`github_actions`, `depot`, `runs-on`, …).

#### Scenario: Malformed entry is reported

- **WHEN** an entry lacks `runsOn`, `os`, `arch`, or `provider`, or has an empty `runsOn`
- **THEN** `stdlib.ci.runners.problems` names the id and the missing field

#### Scenario: Unknown id fails

- **WHEN** `stdlib.ci.runners.get` is called with an id that is not in the catalog
- **THEN** evaluation fails with a message listing the known ids

### Requirement: External providers are catalog entries

Provider-specific labels (Depot, RunsOn, …) SHALL live in the catalog entry of the provider's
runner and SHALL NOT be written at a call site. The GitHub Actions backend SHALL read only the
entry's `runsOn` labels.

#### Scenario: Selecting an external runner

- **GIVEN** a catalog entry with `provider = "depot"` and its provider-specific `runsOn`
- **WHEN** the matrix selects that id
- **THEN** the rendered workflow uses the entry's `runsOn` and no other file mentions the label

### Requirement: Selection by dimensions

`stdlib.ci.runners.select` SHALL select runner ids by `os`, `arch`, `release`, `distro`,
`provider`, and minimum `cpu` / `memory`; an omitted key SHALL match every runner. Results
SHALL be sorted. The default MatrixPlan profiles SHALL be the current Ubuntu LTS pair on
x86_64, so the default generated workflow is unchanged.

#### Scenario: Architecture selection

- **WHEN** `select { arch = "aarch64"; }`
- **THEN** only aarch64 runner ids are returned

#### Scenario: Report order

- **WHEN** `matrix.report` lists the runner labels of the default plan
- **THEN** they are `[ "ubuntu-24.04" "ubuntu-26.04" ]`, in the stable runner order

#### Scenario: CPU floor selection

- **WHEN** `select { cpu = 8; }`
- **THEN** only runners whose advisory `cpu` metadata is at least 8 are returned

### Requirement: Fail-loud empty matrix

An empty matrix SHALL be allowed only when every language is disabled, in which case the
renderer emits the explicit `no-language-matrix` skip workflow. A declared MatrixPlan job that
expands to zero cells SHALL fail at plan construction. An enabled language whose rows or
runners expand to zero cells SHALL fail. An expansion profile that empties a previously
non-empty job SHALL fail. An empty workflow with no resolvable runner labels SHALL fail.

#### Scenario: No languages enabled

- **WHEN** no language is enabled
- **THEN** the workflow is the explicit skip job listing the default runner labels

#### Scenario: Enabled language with no cells

- **WHEN** a language is enabled but its versions or runners expand to nothing
- **THEN** evaluation fails instead of rendering a green workflow

### Requirement: Fixture and process dimensions are consumed

Fixture and process dimension values SHALL be resolved against their catalogs
(`matrix.fixtureProvisioning`), and an unknown value SHALL fail. Fixture services SHALL be
rendered as devenv options on the language-matrix test command: each cell carries its own
fixture's flags as a `fixture_args` matrix value, and the command interpolates them
(`devenv${{ matrix.fixture_args }}`), so no cell applies another fixture's options. Process
profiles carry no CI provisioning shape yet.

#### Scenario: Unknown fixture

- **WHEN** a plan selects fixture `mysql` and the fixture catalog has no `mysql`
- **THEN** evaluation fails naming the value and the known fixture ids

#### Scenario: Postgres cell provisions postgres

- **GIVEN** fixtures `[ "none" "postgres" ]`
- **WHEN** the workflow renders
- **THEN** the Test command interpolates `devenv${{ matrix.fixture_args }}`, and each cell
  carries its own value: `--option services.postgres.enable:bool true` for the postgres cell,
  empty for the none cell

### Requirement: Reserved cell keys

A dimension value that is an attrset SHALL NOT set a reserved cell key (`runner`,
`optional`, `providers`, `secrets`, `env`, `command`, `commandProfile`).

#### Scenario: Dimension tries to set the command

- **WHEN** a dimension value contains `command = ...`
- **THEN** expansion fails instead of letting the value replace the job command
