---
name: jj
description: Working in a Jujutsu (jj) repository. Use when the workspace is a jj repo (or jj is mentioned), especially next to weave, sem, inspect or Entire - jj auto-snapshots the working copy, uses first-class conflicts and has no staging area.
---

# jj - Jujutsu

jj is a VCS with automatic working-copy snapshots, first-class conflicts,
an operation log and bookmarks instead of branches. It usually runs on a Git
backend (colocated repos are common). Deep docs and typed tooling live in
[jj-agent-kit](https://github.com/devenv-stdlib/jj-agent-kit).

## Mental model

- Every command snapshots the working copy into `@` (the working-copy commit).
  There is no index/staging area; `jj new` starts a fresh change.
- Edits amend the current change. Describe it with `jj describe`.
- Conflicts are values in commits, not markers in files: a conflicted commit
  can be edited, moved and rebased, and resolution is stored. `jj resolve`
  edits files if you prefer markers.

## Everyday commands

```bash
jj status
jj new -m "feat: ..."        # start a new change on top
jj describe -m "feat: ..."   # set/change the current message
jj log                       # graph of changes
jj diff                      # working-copy change
jj split                    # split the current change
jj squash                   # fold into parent
jj absorb                   # move each hunk into the commit that last touched it
jj bookmark create feat/x   # bookmark at @
jj git push --bookmark feat/x
jj op log                   # every operation
jj op undo                  # undo the last operation
```

## With this stack

- **weave**: jj calls merge tools for conflicts. Configure `weave-driver` as a
  merge tool (see the weave skill) and use `jj resolve --tool weave`, or set
  `ui.merge-editor weave`. First-class conflicts mean a conflicted commit can
  wait while you keep working - resolve when convenient.
- **sem / inspect**: both read files from the working tree and git objects;
  run them inside a jj checkout as usual (`sem impact --diff @-`, etc.).
  Prefer explicit revsets/refs over `HEAD`.
- **Entire**: checkpoints attach to commits created with `entire enable`'s
  hooks; with jj, commit export/hook timing differs from plain git - verify
  `entire checkpoint list` shows what you expect before relying on it.
- **lane**: lane trees are git worktrees, not jj workspaces. Inside a lane you
  can run jj only if the lane tree is a jj repo/workspace; prefer one VCS mode
  per working copy to avoid double snapshotting.

## Rules

- Tool-generated files get snapshotted: add them to `.gitignore` (jj honors
  it) or the snapshot will commit them.
- `jj undo`/`jj op restore` recover almost anything - don't panic-delete.
- In colocated repos, do not run `git commit`/`git checkout` while jj owns the
  working copy; export/import happens automatically at jj operations.
- Use `jj log -r 'all()'` and revsets rather than assuming branch names.
