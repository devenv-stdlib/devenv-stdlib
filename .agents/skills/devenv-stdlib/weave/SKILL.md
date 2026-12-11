---
name: weave
description: Entity-level semantic merge driver for Git and jj. Use when a merge/rebase/cherry-pick conflicts on independent changes in the same file, when resolving conflicts, or when landing an agent's merge.
---

# weave - entity-level merge

Git merges by lines, so two agents editing different functions in one file
conflict. `weave` parses base/ours/theirs into entities (functions, classes,
JSON keys) and merges those instead. It is a merge driver: after setup,
plain `git merge` / `git rebase` / `git cherry-pick` use it. Two binaries are
required: `weave` (CLI) and `weave-driver` (what git invokes).

## Workflow

1. One-time setup per repo (or `--global` for every repo):
   ```bash
   weave setup          # writes .gitattributes + merge driver config
   weave setup --local  # same rules, but in .git/info/attributes
   ```
2. Merge as usual; real conflicts come back as markers that name the entity
   and the internal guard that refused, e.g.
   `<<<<<<< ours - function 'process' ... // refused_by: statement_fold`.
3. Resolve:
   ```bash
   weave explain <file>     # per-hunk detail from the three stages
   weave preview <branch>   # dry-run: what would merging this branch do
   # ...edit...
   weave check              # verify resolution; exit 1 findings, 2 could not verify
   ```
4. Land an agent's merge:
   ```bash
   weave land --resolver '<cmd>' --certificate land.json
   weave land --onto origin/main --verify-cmd 'go build ./... && go test ./...'
   weave land --onto origin/main --check sem
   ```
   Files are labelled **PROVEN** (structural proof), **VERIFIED** (passed the
   gate) or **REFUSED** (not accepted). `--onto` publishes fast-forward only.
   Without `--onto`, `land` stages but does not publish.
5. Advanced:
   ```bash
   weave patch extract <base-file> <changed-file>
   weave patch apply <ops-file> <target-file>
   weave stats --bench
   ```

## Jujutsu

weave-driver also works as a jj merge tool. In `jj config edit --user`:

```toml
[merge-tools.weave]
program = "weave-driver"
merge-args = ["$base", "$left", "$right", "-o", "$output", "-l", "$marker_length", "-p", "$path"]
merge-conflict-exit-codes = [1]
merge-tool-edits-conflict-markers = true
conflict-marker-style = "git"
```

Then `jj resolve --tool weave`, or make it the default with
`jj config set --user ui.merge-editor weave`.

## Rules

- `weave setup` fails if `weave-driver` is not on PATH; install both binaries.
- A conflict marker's `refused_by:` line is real information: weave declined
  because the merge was semantically ambiguous (e.g. decorator order). Do not
  paper over it - decide the order deliberately.
- `weave-set` gitattributes can declare an ordered container a set (e.g.
  `setup.cfg weave-set=console_scripts`) when union-merging is correct.
- `weave land` labels describe merge checks, not runtime correctness; still
  run the project's tests.
- `WEAVE_STATS=1` opts into lifetime merge counters.
