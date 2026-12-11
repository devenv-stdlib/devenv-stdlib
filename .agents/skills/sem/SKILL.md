---
name: sem
description: Semantic version control over an entity graph. Use when you need to know what a change touches, who calls an entity, which tests reach it, or what a human should review - instead of grepping and reading whole files.
---

# sem - semantic version control

`sem` parses code with tree-sitter and works in **entities** (functions,
methods, classes, modules) instead of lines. It works in any Git repo with no
setup. Prefer it over grep/read loops when the question is about code
structure or change impact.

Four questions, four verbs (all support `--json`):

| Question | Verb |
|---|---|
| Where is it? | `sem find`, `sem grep` |
| What does my change touch? | `sem impact` |
| Is it correct? | `sem check` |
| What should a human review? | `sem certify` |

## Workflow

1. Locate the code before editing:
   ```bash
   sem find parse_config                 # definition
   sem find parse_config --callers       # who calls it
   sem find parse_config --context       # code + callers + callees within a token budget
   sem grep "TODO" src/                  # rg-style text search
   ```
2. Before changing an entity, learn the blast radius and the tests to run:
   ```bash
   sem impact parse_config --tests
   sem impact --diff HEAD --tests        # whole uncommitted change
   ```
3. After editing, verify only what the change can affect:
   ```bash
   sem check                            # exit 0 pass, 1 fail, 2 could not decide
   sem check --checkers ts,lint,tests
   ```
4. Before handing work to a human, produce a review certificate:
   ```bash
   sem certify main..HEAD
   sem certify main..HEAD --arch       # architecture delta instead
   ```
5. Inspect what changed at the entity level:
   ```bash
   sem diff                             # working changes
   sem diff --from HEAD~5 --to HEAD --format json
   sem history authenticateUser         # how the entity evolved
   sem graph --modules blast-radius pkg-a
   ```

## Rules

- Exit code 2 from `sem check` means "could not decide" - never treat it as
  a pass; report what is missing instead.
- `sem impact --tests` is the correct way to pick a test subset; don't guess
  tests from file names.
- `sem` collides with GNU Parallel's `/usr/bin/sem`; if output looks wrong,
  check `sem --version`.
- The entity cache lives outside the repository (OS cache dir,
  `SEM_CACHE_DIR` to override); it never dirties the working tree.
- For MCP-speaking agents, `sem mcp` serves the same verbs as tools
  (`sem_find`, `sem_impact`, `sem_check`, `sem_certify`, ...).
- Cloud queries are opt-in per repo; local results are identical without
  login. `SEM_LOCAL=1` forces local.
