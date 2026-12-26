# Generated files

## Purpose

The registry of git-tracked files that stdlib writers own: `stdlib.generated` entries, the copy and ensure-newline writers (`stdlib.generate.*`), the aggregate `stdlib:update-generated` task, and the read-only enterShell dry-run. GEN-01-GEN-13 are local to this draft (#222 in #203); product choices are OPEN in `docs/prd-222-generated-files.md` (Q1-Q7). Block mode is owned by #356.

## Requirements

### Requirement: Relative path under the project root

An entry's `path` SHALL be relative to `DEVENV_ROOT`: non-empty, with no leading `/` and no `..` segment (GEN-01).

#### Scenario: Accepted and rejected paths

- **GIVEN** entries with `path` `.github/workflows/test.yml`, `/etc/passwd`, `../outside.txt` and `""`
- **WHEN** `stdlib.generated` is evaluated
- **THEN** only the relative path is accepted; the others fail option checking (GEN-01)

### Requirement: One entry per path

Two entries with the same `path` SHALL fail with the assertion `stdlib.generated: duplicate path <p>: one entry per file` (GEN-02).

#### Scenario: Duplicate path

- **GIVEN** two entries for `a.txt`
- **WHEN** the loader evaluates
- **THEN** one failed assertion names `a.txt` (GEN-02)

#### Scenario: Distinct paths

- **GIVEN** entries for `a.txt` and `b.txt`
- **WHEN** the loader evaluates
- **THEN** no assertion fails (GEN-02)

### Requirement: Copy needs a source

A copy-mode writer with an empty source SHALL fail with `no source for <path>` instead of reporting stale forever (GEN-03).

#### Scenario: Sourceless copy

- **GIVEN** `mkSyncFileExec { storePath = ""; relPath = "out.txt"; }`
- **WHEN** the script runs
- **THEN** it exits 1 and names `out.txt` (GEN-03)

### Requirement: The aggregate task

`stdlib:update-generated` SHALL run each entry's `script` in order, forward its arguments, and exit non-zero when any writer failed (GEN-04).

#### Scenario: Argument forwarding

- **GIVEN** one entry with `script = "sync-a"`
- **WHEN** the task body is read
- **THEN** it runs `sync-a` with `"$@"` (GEN-04)

### Requirement: Dry-run only

Both writers SHALL accept `--dry-run` and `DEVENV_STDLIB_DRY_RUN=1`: compare only, exit 1 when stale, never write (GEN-05).

#### Scenario: Stale copy in dry-run

- **GIVEN** a target whose bytes differ from `source`
- **WHEN** the copy writer runs with `--dry-run`
- **THEN** it prints `stale: <path>`, exits 1 and leaves the file unchanged (GEN-05)

#### Scenario: Env override

- **GIVEN** `DEVENV_STDLIB_DRY_RUN=1`
- **WHEN** the writer runs without flags
- **THEN** it behaves as with `--dry-run` (GEN-05)

### Requirement: Flags only

A writer SHALL reject any other option or a positional argument with exit 2 before writing (GEN-06).

#### Scenario: Unknown arguments

- **WHEN** a writer runs with `--bogus` or `positional`
- **THEN** it exits 2 with `unknown option` / `unexpected argument` (GEN-06)

### Requirement: Copy is idempotent

The copy writer SHALL write only changed bytes and SHALL report `up to date` (exit 0) on the second run; a newline-only difference SHALL count as drift (GEN-07).

#### Scenario: Second run

- **GIVEN** a written target
- **WHEN** the copy writer runs again
- **THEN** it prints `up to date: <path>` and exits 0 (GEN-07)

### Requirement: Newline writer semantics

The newline writer SHALL append only a missing trailing newline; an empty file SHALL be up to date; a missing file SHALL be `missing` (exit 1) in write mode and `stale` in dry-run (GEN-08).

#### Scenario: Empty file

- **GIVEN** an empty target
- **WHEN** the newline writer runs
- **THEN** it reports up to date and does not write (GEN-08)

### Requirement: Mode preservation

Writers SHALL keep an existing target's mode and SHALL give a new target the umask mode, never `mktemp`'s 0600 (GEN-09).

#### Scenario: Existing 755 target

- **GIVEN** a target with mode 755
- **WHEN** the copy writer rewrites it
- **THEN** the mode stays 755 (GEN-09)

### Requirement: Valid shell

Each writer script SHALL parse as shell: no line starts with `;` from a spliced fragment (GEN-10).

#### Scenario: bash -n

- **WHEN** `bash -n` runs on either writer
- **THEN** it succeeds (GEN-10)

### Requirement: Modes

`mode` SHALL be `copy` (default) or `ensure-newline` on this tree; the inventory SHALL normalize a missing mode to `copy`. `block` is added by #356 (GEN-11).

#### Scenario: Ensure-newline inventory

- **GIVEN** an entry with `mode = "ensure-newline"`
- **WHEN** the inventory is built
- **THEN** the entry keeps that mode and the enterShell check does not `cmp` against the empty source (GEN-11)

### Requirement: enterShell never writes

`enterShell` SHALL only dry-run generated files and name the task when one is stale (GEN-12). The managed `.gitignore` section is an exception: when `stdlib.gitignore` is enabled and either `linters.lychee` is enabled or devenv generates the pre-commit configuration, `enterShell` SHALL write that section unless `DEVENV_STDLIB_DRY_RUN=1`.

#### Scenario: Stale workflow on shell entry

- **GIVEN** a stale generated entry
- **WHEN** `enterShell` is built
- **THEN** it contains a compare and a `devenv tasks run <task>` hint, and no write (GEN-12)

### Requirement: Tiers

`stdlib.generate.*` SHALL stay stable; the `stdlib.generated` option surface and `stdlib:update-generated` SHALL stay experimental in v1 (GEN-13).

#### Scenario: API snapshot

- **WHEN** `tests/unit/stdlib/api.nix` and `tests/unit/surface.nix` run
- **THEN** the three `generate.*` helpers are in the stable tier and no new exported path is untiered (GEN-13)
