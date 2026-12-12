# Feature Specification: CI support (#223)

**Feature Branch**: `015-ci`

**Created**: 2026-12-12

**Status**: Draft (locked decisions from the CI product meeting 2026-12-12; proposed shapes
marked PROPOSED)

**Input**: The CI product meeting notes and Omer's locks, the CI policy, and the existing
`stdlib/ci` IR, GHA backend and language-matrix preset.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - One runner catalog (Priority: P1)

As a CI author, I select runners by id from one catalog instead of copying `runs-on` strings
into profiles, the backend, docs and generated workflows.

**Why this priority**: Three runner-label sources drift; the catalog is the fix Omer locked.

**Independent Test**: Choosing a catalog id in a matrix renders that entry's labels; no other
file declares the same label.

**Acceptance Scenarios**:

1. **Given** the runner catalog, **When** a MatrixPlan selects `ubuntu-2604-x86_64`, **Then** the
   rendered job uses that entry's `runsOn`.
2. **Given** a malformed entry, **When** the catalog problems are read, **Then** the id and the
   missing field are reported.
3. **Given** an external provider entry (Depot, RunsOn), **When** it is selected, **Then** its
   provider-specific labels come from the entry only.

### User Story 2 - Select OS, architecture, cpu and memory (Priority: P1)

As a CI author, I choose which OSes, architectures and cpu/memory floors participate in the
matrix.

**Why this priority**: Omer's lock 3: let the user select the dimensions.

**Independent Test**: Selecting `arch = "aarch64"` keeps only ARM runners; selecting a cpu floor
keeps only runners with at least that many cores.

**Acceptance Scenarios**:

1. **Given** the default selector, **When** the plan is built, **Then** only the current Ubuntu
   LTS pair on x86_64 participates (byte-stable default).
2. **Given** `arch = "aarch64"`, **When** the plan is built, **Then** only aarch64 profile ids
   produce cells.

### User Story 3 - Empty matrix fails loudly (Priority: P1)

As a CI author, a language I enabled can never silently render an empty, green matrix.

**Why this priority**: Omer's lock 2 (middle ground): all languages off is fine; an enabled
language with zero cells must fail loudly.

**Independent Test**: Enabling a language whose rows or runners expand to nothing throws; no
language enabled renders the explicit skip workflow.

**Acceptance Scenarios**:

1. **Given** every language disabled, **When** the workflow renders, **Then** the explicit
   `no-language-matrix` skip job is emitted.
2. **Given** an enabled language with zero cells, **When** the plan is built, **Then**
   evaluation fails with a message naming the language.

### User Story 4 - Fixtures, processes and services are used (Priority: P2)

As a CI author, a postgres cell actually provisions postgres, and I can test my ORM against
several database versions.

**Why this priority**: Omer's locks 4 and 6: fixture/process dimensions must not be inert; a
services axis is included.

**Independent Test**: A cell with `fixture = "postgres"` carries the postgres service options
in the rendered job; a plan with a fixture but no provisioning fails.

**Acceptance Scenarios**:

1. **Given** fixture `postgres`, **When** the job renders, **Then** the service options appear
   on the command.
2. **Given** a fixture the backend cannot provision, **When** the plan is built, **Then**
   evaluation fails instead of running a green cell without the service.

### User Story 5 - No default expansion policy (Priority: P2)

As a CI author, I pick the expansion profile (`pr`, `schedule`, `push`, inline) or explicitly
turn expansion off; nothing is chosen for me.

**Why this priority**: Omer's lock 5.

**Independent Test**: Building a plan without an expansion choice fails with a message listing
the choices; naming one applies it.

**Acceptance Scenarios**:

1. **Given** no expansion choice, **When** the language matrix plan is built, **Then** evaluation
   fails.
2. **Given** `expansionProfile = "pr"`, **When** the plan is built, **Then** only current-LTS
   cells remain.

### User Story 6 - Permissions are declared, not inherited (Priority: P2)

As a repository owner, I declare the workflow permissions and the default is read-only.

**Why this priority**: Omer's lock 1 plus the red-team finding that PR-code jobs inherit write tokens.

**Independent Test**: The rendered workflow carries the requested `permissions` block, and
`contents: read` by default.

**Acceptance Scenarios**:

1. **Given** no permissions declaration, **When** the workflow renders, **Then** it declares
   `contents: read`.
2. **Given** `permissions = { pull-requests = "write"; }`, **When** it renders, **Then** the
   block appears with that scope.

### Edge Cases

- Every language disabled is not an error (explicit skip workflow).
- A runner catalog with no entry matching the selector fails loudly, not with an empty matrix.
- A profile that empties one job while siblings keep cells still fails (`forProfile`).
- External runner providers are data; the backend never special-cases them.
- Assert contracts (`MSG-CI-*`) are out of scope (#298-#301).

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: `stdlib.ci.runners` SHALL be the single catalog of runner labels and facts for the
  language-matrix/MatrixPlan path, and that path SHALL reference runners by id (LOCKED).
- **FR-002**: Catalog entries SHALL follow `{ runsOn, os, arch, provider, release?, distro?,
  cpu?, memory? }` with a non-empty `runsOn` list and advisory integer `cpu`/`memory`
  (LOCKED schema; ids PROPOSED).
- **FR-003**: External GitHub Actions runner providers (Depot, RunsOn, …) SHALL be catalog
  entries only (LOCKED).
- **FR-004**: Consumers SHALL select participating runners by OS, architecture, and minimum
  cpu/memory (LOCKED).
- **FR-005**: An empty matrix SHALL be allowed only when every language is disabled; an enabled
  language with zero cells SHALL fail loudly (LOCKED).
- **FR-006**: A declared job with zero cells SHALL fail at plan construction (LOCKED).
- **FR-007**: Fixture and process dimensions SHALL be consumed, never inert (LOCKED). Fixture
  services render as per-cell `fixture_args` devenv options; process provisioning has no
  shape yet.
- **FR-008**: Expansion SHALL have no default; the caller picks a profile or turns it off
  (LOCKED).
- **FR-009**: A services axis SHALL support testing against several service versions (LOCKED).
- **FR-010**: Workflow permissions SHALL be user-specifiable with a read-only default (LOCKED).
- **FR-011**: The default runner selection SHALL keep the current Ubuntu LTS pair on x86_64 so
  the default generated workflow is byte-stable (LOCKED invariance).
- **FR-012**: Sharding and staged fan-out SHALL stay deferred (#359, #360) (LOCKED).

### Key Entities

- **Runner catalog entry**: id, `runsOn` labels, OS, architecture, provider, optional release,
  distro, cpu, memory.
- **Runner profile**: the MatrixPlan view of a catalog entry (`providers.<provider>.runs-on`).
- **MatrixPlan**: dimensions, seeds, expansion, allow/exclude/include, strategy and jobs.
- **Fixture / process profile**: a named service or process set a cell selects.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- nix-unit tests for the catalog schema, selection, external entries and the empty-matrix rule.
- The default language matrix YAML stays byte-identical.
- No runner label is declared outside the catalog (checked by a test over the default profiles
  and the empty workflow).
- The full main suite passes.

## Assumptions and open items

- `[⏳ ACK]` Provider labels for Depot/RunsOn are external facts carried as data; they cannot be
  verified offline.
- Implemented in this slice: the runner catalog and selection (FR-001 to FR-004, FR-011), the
  fail-loud empty matrix (FR-005, FR-006), reserved cell keys, and fixture/process value
  validation and fixture-service rendering (FR-007).
- Fixture services render as per-cell `fixture_args` devenv options, interpolated as
  `devenv${{ matrix.fixture_args }}`; process provisioning has no shape yet.
- Not implemented (documented in `docs/prd-223-ci.md` section 7): the services version axis
  (FR-009), no-default expansion policy (FR-008), and the permissions option (FR-010).
- OPEN: the service version-seeding shape (a version dimension for FR-009).
- OPEN: the exact `permissions` option name on the language-matrix preset.
- OPEN: whether `stdlib.ci.runners` stays experimental or is promoted.
