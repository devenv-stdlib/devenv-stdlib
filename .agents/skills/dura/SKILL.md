---
name: dura
description: Recover earlier uncommitted work with dura snapshots when an edit needs to be undone or a previous state restored.
---

# dura

dura snapshots this repository's uncommitted changes in the background, on
`dura/<sha>` branches, without touching HEAD, the current branch, or the git
index. When you conclude that an earlier state is needed again (an edit went
the wrong way, a refactor should be rolled back, work was lost), recover it
from a snapshot instead of rewriting from memory.

## Check what is running

```bash
dura status          # is the daemon running, which repos are watched
dura status --json   # same, machine readable
```

In this repository the devenv process `dura` runs `dura serve`, and the
project's git root is watched automatically.

## Find a snapshot

```bash
git branch --list 'dura/*'             # snapshot branches for this repo
echo "dura/$(git rev-parse HEAD)"      # the branch tracking the current HEAD
git log --oneline "dura/$(git rev-parse HEAD)"  # snapshots, newest first
```

Each snapshot commit is a full capture of the working tree at that point.
Pick the commit whose tree matches the state you want back.

## Restore

Prefer a non-destructive restore first:

```bash
git show <snapshot>:<path>   # inspect a single file at that snapshot
git checkout <snapshot> -- <path>   # bring one file back, leave the rest alone
```

For a whole-tree restore, put the snapshot in a temporary branch so the
current branch and index stay untouched:

```bash
git branch dura-recover <snapshot>
git checkout dura-recover
# inspect, then cherry-pick or copy what you need back to your branch
```

Only reset your working branch when you are sure nothing uncommitted matters:

```bash
git stash            # or: git reset HEAD --hard
git checkout <snapshot>
git checkout -b temp-branch
git reset <your-branch>
git checkout <your-branch>
git branch -D temp-branch
```

## Rules

- Never delete `dura/*` branches on your own; they are the recovery history.
- Capture on demand before a risky operation: `dura capture`.
- Stop the daemon only with `dura kill` (it asks the running process to exit).
