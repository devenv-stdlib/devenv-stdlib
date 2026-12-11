---
name: lane
description: Copy-on-write git worktrees with persistent memory notes. Use when working several tasks/branches in parallel, when you need a worktree without reinstalling dependencies, or when notes about why code must stay a certain way should survive the worktree.
---

# lane - worktrees with memory

`lane` manages git worktrees under `.lane/trees/<name>/` and clones ignored
files (`node_modules`, `target/`, `.venv`, `.env`) by reflink, so a new lane
costs no disk and no cold build. Each lane also carries markdown **memory
notes** anchored to code spans. Docs: <https://lane.lukeed.com>.

## Workflow

```bash
lane init                 # once per repo: .lane/, AGENTS.md protocol, reflink check
lane new fix-login        # create lane; prints its worktree path
lane ls                   # lanes + dirty state + pending notes
lane enter fix-login      # cd into it (shell builtin style)
lane exit
```

Work in the lane's tree path. When done:

```bash
lane merge                # land locally: rebase onto trunk, ff, remove lane
lane push                 # when trunk is protected (open a PR instead)
lane prune                # after the PR lands
```

## Memory notes

Notes record what must stay true, not what changed:

```bash
lane note add src/auth.rs -a "fn verify" "must stay constant-time"
lane why src/auth.rs      # notes for a path, grouped by anchor
lane check                # freshness: fresh / content-changed / contract-changed / anchor-missing
lane audit                # repo-wide, follows git renames
lane note replace <id> "..."
lane note confirm <id>
lane note retire <id>
```

Anchors are tree-sitter resolved: `fn verify` (a declaration), `verify` (a
unique name), `#script`, `## Heading`, or `@file` (default). Drifted notes
stay flagged until confirmed, replaced or retired; unresolved anchors move
to `.lane/attic/`.

`lane install hooks` captures `Why: <path>#<anchor> | <note>` trailers from
commit messages. `lane install skill` writes the fuller agent workflow.

## Rules

- **Non-interactive callers must pass the worktree path explicitly**:
  `lane enter` only changes the current shell, so scripts/agents should use
  `.lane/trees/<name>` as the working directory of each command instead.
- Read notes before editing a file: `lane why <path>` (or `.lane/memory/<path>/`).
- Record non-obvious findings with `lane note add`; never edit `.lane/` by hand.
- Filesystem must support reflinks (APFS, btrfs, XFS reflink=1, bcachefs,
  recent ZFS); `lane init` reports it, otherwise `lane new` is a plain
  worktree. Opt out paths with `git config --add lane.exclude <path>`.
- Each lane has its own working copy; git hooks are shared through the
  common hooks directory.
