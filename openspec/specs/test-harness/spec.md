# Test harness

## Purpose

The runners, suites and reports that test devenv-stdlib: the main nix-unit suite under `tests/unit/`, per-owner nix-unit suites under `tools|presets/**/tests/`, BATS for shell/install mechanics, the nixosTest + act integration suite, the shared fixtures in `tests/lib/`, and the `stdlib.nixUnit` module behind the `nix-unit:test` task. TH-01-TH-20 are the harness invariants (#220 in #203). Runner ownership and the JUnit report names are the contract; the private reporter is an implementation detail.

## Requirements

### Requirement: Suite loading

`tests/lib/suite.nix` `load` SHALL read every regular `*.nix` file in a suite directory except `default.nix` and `harness.nix`, SHALL NOT recurse into subdirectories, and SHALL import each topic with the harness argument set (TH-01, TH-02).

#### Scenario: Entry, fixtures and nested directory

- **GIVEN** a suite directory whose `default.nix`, `harness.nix` and `nested/topic.nix` all throw
- **WHEN** `suite.load` runs on it
- **THEN** it returns only the topics' tests (TH-01)

#### Scenario: Harness arguments reach topics

- **GIVEN** a topic that uses `contains` and `lib`
- **WHEN** the suite is loaded
- **THEN** the test evaluates with those arguments (TH-02)

### Requirement: Duplicate test names fail

`mergeTests` SHALL throw when two topics define the same test name, and SHALL keep distinct names (TH-03).

#### Scenario: Two topics, one name

- **GIVEN** topics that both define `shared`
- **WHEN** they are merged
- **THEN** the merge does not evaluate successfully (TH-03)

### Requirement: Shared harness fixtures

`tests/lib/harness.nix` SHALL forward `lib`, `stdlib`, `ci`, `project`, `debtmap` and `versions`, SHALL provide `policy { min, max ? null, versions ? [], unsupported ? [] }` and `contains`, and SHALL NOT be loaded as a suite itself (TH-04).

#### Scenario: Policy defaults

- **GIVEN** `policy { min = "1.0"; }`
- **WHEN** it is evaluated
- **THEN** `max` is `null` and `versions` / `unsupported` are empty (TH-04)

### Requirement: Host fixture

`tests/lib/devenv-host.nix` SHALL declare the devenv options the loader's modules write to (`assertions`, `warnings`, `enterShell`, `name`, `packages`, `env`, `scripts`, `files`, `git-hooks`, `treefmt`, `processes`, `tasks`, `languages.*`, `services.*`), with every language and service disabled and no tasks by default (TH-05).

#### Scenario: Nothing enabled

- **WHEN** the host module is evaluated alone
- **THEN** `languages.python.enable` and `services.postgres.enable` are `false` and `tasks` is `{ }` (TH-05)

### Requirement: Owner suite discovery

Owner suites SHALL be exactly `tools|presets/**/tests/{unit,integration}/default.nix`: `_`-prefixed directories SHALL be pruned and the walk SHALL stop at the first `tests/` directory, for both `tests/lib/discover-suites.nix` and the shell walk in `stdlib/nix-unit.nix` / `modules/test/integration.nix` (TH-06, TH-18).

#### Scenario: Pruned and nested suites

- **GIVEN** a fixture tree with `tools/_ignored/tests/unit/default.nix` and `tools/demo/tests/unit/nested/tests/unit/default.nix`
- **WHEN** unit suites are discovered
- **THEN** only `tools/demo/tests/unit/default.nix` is returned from that tree (TH-06)

### Requirement: Main suite is cross-cutting

`tests/unit/default.nix` SHALL fold only its own directory, `stdlib/`, and `tests/ci/`; it SHALL NOT import production `tools/` or `presets/` (TH-07).

#### Scenario: Entry imports

- **WHEN** the entry file is read
- **THEN** it names `./.` and `./stdlib` and no `../../tools` or `../../presets` (TH-07)

### Requirement: Core concept scenario tests

The main suite SHALL include tests named after the core concept scenario IDs defined by the product specs. When a scenario test reuses an existing feature test through `tests/lib/e2e.nix`, the main suite SHALL run the scenario-named test and omit the original name. `mergeTests` SHALL combine the `e2eReused` metadata of multiple topics.

### Requirement: nixUnit options

`stdlib.nixUnit` SHALL default to `enable = true`, `includeMain = true`, `nixPathRootName = null` (TH-08).

#### Scenario: Defaults

- **WHEN** the module is evaluated on the host fixture
- **THEN** the three options have their defaults (TH-08)

### Requirement: Task and script wiring

With `options.scripts`, the `nix-unit:test` task SHALL run the `nix-unit-test` script and set `showOutput = true`; without it, the run body SHALL be inline on the task (TH-09).

#### Scenario: Script host and task-only host

- **GIVEN** a host with `scripts` and one with only `tasks`
- **WHEN** the module is evaluated
- **THEN** the first task exec is `nix-unit-test` and the second contains the run body (TH-09)

### Requirement: Enable switch

`enable = false` SHALL register no task and no script (TH-10).

#### Scenario: Disabled

- **WHEN** `stdlib.nixUnit.enable = false`
- **THEN** `tasks` and `scripts` have no nix-unit entries (TH-10)

### Requirement: Host shape guards

A host that declares neither `tasks` nor `scripts` SHALL evaluate without error and register nothing, and a host that declares `scripts` but not `tasks` SHALL register nothing: task and script wiring is gated on `options.tasks` (TH-11).

#### Scenario: Bare host

- **GIVEN** a host with only an `options.scripts` declaration
- **WHEN** the module is evaluated
- **THEN** it has no `tasks` option and no scripts (TH-11)

### Requirement: Main then owner suites

The run script SHALL invoke the main suite first when `includeMain` is true, then each discovered owner suite as a separate nix-unit invocation; `includeMain = false` SHALL drop only the main invocation (TH-12).

#### Scenario: Main disabled

- **WHEN** `stdlib.nixUnit.includeMain = false`
- **THEN** the script has no main `run_suite` and still lists owner suites (TH-12)

### Requirement: Root include

The script SHALL pass `-I <root_name>=$DEVENV_ROOT`, with `root_name` taken from `nixPathRootName` when set and from `config.name` otherwise (TH-13).

#### Scenario: Default and override

- **GIVEN** the host fixture (`name = "host"`) and `nixPathRootName = "mono"`
- **THEN** `root_name` is `host` and `mono` respectively (TH-13)

### Requirement: JUnit report names

The task SHALL write `junit/nix-unit.xml` for the main suite and `junit/nix-unit-<slug>.xml` per owner suite, with `/` encoded as `--`; it SHALL remove only its own stale reports before running (TH-14).

#### Scenario: Distinct slugs

- **GIVEN** `tools/a-b` and `tools/a/b`
- **THEN** their report basenames differ (TH-14)

The slug encoding is pinned: `/` SHALL be encoded as `--` and the suffix (`/tests/{unit,integration}/default.nix`) SHALL be dropped before encoding. The encoding is not reversible: a path component that itself contains `--` can still collide (`tools/a--b` and `tools/a/b` both encode to `tools--a--b`). The nix-unit task SHALL fail before removing previous reports or running any suite when two owner suites produce the same slug, and SHALL name both paths. Consumers SHALL treat `nix-unit-<slug>.xml` and `integration-<slug>.log` basenames as stable, and SHALL NOT parse the slug back into a path.

### Requirement: Tool PATH

The task PATH SHALL find `nix-unit` and `python3` without adding them to the consumer shell (TH-15).

#### Scenario: Bin path

- **WHEN** the script is generated with both packages
- **THEN** their `bin` directories are prepended to PATH (TH-15)

### Requirement: BATS ownership

BATS SHALL own shell/install mechanics and SHALL run serially (`--jobs 1`), recursively over `tests/`, with TAP on stdout and JUnit on disk (`--report-formatter junit`, `--print-output-on-failure`), enriched to `junit/bats.xml` (TH-16).

#### Scenario: Serial recursive run

- **WHEN** the unit script is read
- **THEN** it runs `bats --jobs 1 … --recursive "$DEVENV_ROOT/tests"` and calls `enrich-bats` (TH-16)

### Requirement: Unit task order

`test-devenv-unit` SHALL run `nix-unit:test` then BATS; `test-devenv-bats` SHALL NOT run nix-unit (TH-17).

#### Scenario: CI split

- **WHEN** the BATS-only script is read
- **THEN** it does not name `nix-unit-test` (TH-17)

### Requirement: Integration discovery

`test-devenv-integration` SHALL discover owner integration suites with the same prune rule, build each separately, and log each under the same `--` slug rule (TH-18).

#### Scenario: Slug uniqueness

- **WHEN** the integration script is read
- **THEN** it encodes `/` as `--` in the log slug (TH-18)

### Requirement: Local gate

`test-devenv` SHALL run unit then integration and SHALL skip integration when unit failed; act SHALL be skipped inside act and on GitHub-hosted CI, and nixosTest inside act (TH-19).

#### Scenario: Unit fails

- **WHEN** the unit suite fails
- **THEN** the script prints `skip integration (unit suite failed)` and exits non-zero (TH-19)

### Requirement: Tiers

`stdlib.nixUnit.module` and `stdlib.nixUnit.taskId` SHALL stay experimental, the three options SHALL stay in the surface golden, and the `nix-unit:test` task / `nix-unit-test` script names SHALL NOT change without a surface update (TH-20).

#### Scenario: API and surface snapshots

- **WHEN** `tests/unit/stdlib/api.nix` and `tests/unit/surface.nix` run
- **THEN** the two attrpaths are experimental and the options, task and script are in the goldens (TH-20)
