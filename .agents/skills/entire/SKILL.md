---
name: entire
description: Entire CLI - agent session checkpoints, Trails and Entire-hosted git remotes. Use when a repository is enabled for Entire, when you need to explain or resume an agent session, or when working a Trail instead of a pull request.
---

# Entire - agent-human forge CLI

Entire is a Git forge for agent-human collaboration. Repositories live on
`entire://` remotes (GitHub mirrors optional), **Trails** replace pull
requests, and agent sessions are captured as **checkpoints** linked to
commits. Docs: <https://docs.entire.com>.

## Session checkpoints

`entire enable` installs agent hooks and Entire's git hooks (keeping
existing hooks). Every commit containing agent work gets a checkpoint - the
prompt, transcript and files touched - linked by an `Entire-Checkpoint`
trailer. Checkpoints are stored as `refs/entire/checkpoints/...` and pushed
alongside code; Entire never adds commits to your branch.

```bash
entire status
entire checkpoint list               # checkpoints on this branch
entire checkpoint explain <id>       # prompt, transcript, files behind one
entire session resume <branch>       # restore a branch's sessions in the agent
entire search                        # hybrid search over checkpoints/commits/sessions
```

## Trails (instead of PRs)

```bash
entire trail create --title "Add rate limiting" --type feature
entire trail show                    # the Trail for the current branch
entire trail watch                   # live reviews, findings, agent runs
entire trail finding                 # findings + each review agent's reading
entire trail finding apply <id>
entire trail finding resolve <id> -m "fixed in abc123"
entire trail ready                   # mark ready for review (--undo back to draft)
entire trail merge
```

## Remotes

```bash
entire login
entire repo clone gh/<owner>/<repo> --nearest
entire repo clone et/<project>/<name>
entire repo remote add entire         # add Entire beside origin
entire api <path>                    # authenticated API call, like gh api
```

## Rules

- Checkpoint transcripts are pushed to the remote: if the repo is public,
  anyone can read them. Redaction of secrets is best effort. Use
  `entire checkpoint list --outgoing` to see what the next push uploads, or
  `entire configure --local --skip-push-sessions` to stop uploading.
- A Trail is the review unit for the branch; push the branch before creating
  or updating one.
- Checkpoints are not commits: `git log` will not show them; use
  `entire checkpoint list`.
- After a CLI upgrade, hooks may be stale: `entire agent add <name> --force`.
