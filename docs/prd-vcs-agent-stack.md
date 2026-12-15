# PRD: VCS agent stack - sem, weave, inspect, Entire, jj, lane

Status: DRAFT rev 2. Decisions marked LOCKED were locked by Omer on 2026-12-11.

## 1. Summary

One product contract for how the six version-control agent tools compose: which pairs devenv-stdlib wires together automatically, which simply coexist, and which must never be enabled together. Pairs that cannot work are reported upstream (and where possible fixed upstream) instead of being papered over locally.

## 2. Background

The repo ships three Ataraxy Labs tools (`sem`, `weave`, `inspect`), Entire (`entire`), Jujutsu (`jj`) and lane (`lane`). They overlap:

- jj and lane both isolate parallel work.
- Entire and GitHub both review.
- weave and git both merge.

Today a user can enable any combination and get silent breakage: weave's `.gitattributes` setup is inert under jj, Entire's checkpoint hooks never run under jj, and jj snapshots every unignored tool artifact. The fix is a contract, enforced where possible and documented everywhere else.

## 3. Objective

Every supported combination either works wired or is refused at load with a message that names the fix. Unsupported combinations are tracked upstream.

Key Results:

1. All 15 unordered pairs of the six tools have a verdict (WIRED / COEXIST / EXCLUSIVE) in the matrix, and a nix-unit golden fails if the matrix changes.
2. Enabling any EXCLUSIVE pair fails at load with a message linking the upstream issue; zero silent misconfigurations for the reviewed pairs.
3. Both upstream requests we opened (`weave#241`, `entireio/cli#3346`) have an implementation PR or a design comment with tests, by the next minor release.

## 4. Market Segment(s)

- **jj-first agent/developer** - uses jj as the main VCS and wants semantic merge and review on top.
- **Team on Git + Entire Trails** - needs parallel warm worktrees (lane) and session review (Entire).
- **Preset composer** - enables tools in `devenv.nix` and expects combinations to be safe or refused.

## 5. Value Proposition(s)

**jj-first agent/developer**

- Who: an agent or developer who works in jj and wants entity-level merge and review.
- Why: weave, sem and inspect were built for Git; under jj they silently do nothing or read the wrong ref.
- What before: read six READMEs, guess, and discover conflicts as lost work or a dead hook.
- How: a documented matrix plus load-time assertions plus the jj merge-tool wiring.
- What after: `jj resolve --tool weave` works, sem/inspect get correct refs, and a forbidden mix is refused before any work is lost.
- Alternatives: per-tool docs only. We win because the check is executable.

**Team on Git + Entire Trails**

- Who: a team reviewing work as Entire Trails on mirrored GitHub repos.
- Why: Entire needs a Git spine and a checked-out branch; jj checkouts break checkpoint linking.
- What before: Entire silently misses checkpoints when someone works from a jj checkout.
- How: document and enforce "Entire from a Git spine (or lane worktree) only" until upstream support lands.
- What after: Trail review is reliable, and jj users get an explicit error instead of a missing checkpoint.
- Alternatives: avoid jj entirely. We win by keeping jj usable locally while Entire stays correct.

## 6. Solution

### 6.1 Interaction matrix (LOCKED verdicts)

| Pair | Verdict | Why / wiring |
|---|---|---|
| sem + inspect | COEXIST | Same entity ids; inspect ranks review risk, sem explains impact. |
| sem + weave | COEXIST | `weave land --check sem` delegates final-tree correctness to sem. |
| sem + jj | COEXIST with rule | Colocated workspace only; pass bookmarks/SHAs, never `HEAD` (in jj, `HEAD` is the parent of `@`). |
| inspect + jj | COEXIST with rule | Same rule; `inspect pr` additionally needs a GitHub remote. |
| weave + jj | WIRED | Configure `[merge-tools.weave]` in jj config; `.gitattributes`/`weave setup` is inert under jj and must not be used there. |
| weave + Entire | COEXIST | Entire never merges locally; resolve with weave before pushing. |
| sem/inspect/weave + non-colocated jj | EXCLUSIVE | No discoverable `.git`; require `jj git init --colocate`. |
| Entire + jj | EXCLUSIVE until upstream | jj does not run git hooks, so checkpoints cannot link. Upstream: `entireio/cli#3346`, `jj-vcs/jj#3577`. |
| jj + lane | EXCLUSIVE (verified) | lane is a git-worktree tool; do not nest it in a jj repo. Tested: `jj` inside `.lane/trees/<x>` resolves to the parent workspace root and snapshots the parent's working copy. Use `jj workspace add`. |
| Entire + lane | WIRED (verified) | lane worktrees share the common git hooks dir, so Entire's hooks fire; `entire checkpoint list` runs in a lane and shows the lane branch. Checkpoint capture still needs an agent session. |

Pairs not listed (lane + sem/inspect/weave, Entire + sem/inspect) are COEXIST: they touch different files or different layers.

### 6.2 Wiring to implement

- **jj + weave**: when both are enabled, write the `[merge-tools.weave]` block into the project's jj config and emit a warning that `weave setup` is skipped under jj.
- **Assertion jj + lane**: fail with "lane and jj cannot share a working copy; use jj workspace add".
- **Assertion Entire + jj**: fail with a message linking `entireio/cli#3346` and suggesting a Git spine or lane worktree.
- **Gitignore**: when jj + sem/inspect are enabled, ensure `land.json`, `view.html` and inspect JSON reports are ignored so jj does not snapshot them.

### 6.3 Upstream work

- **Ataraxy-Labs/weave#241** (we opened): N-sided merge support for jj multi-sided conflicts. Scope: accept more than two sides in `weave-driver` (repeated positionals or a sides directory) or document an official reduction; cross-link the jj tracker if the interface must change. Language Rust.
- **entireio/cli#3346** (we opened): native jj support. Scope: detect a jj workspace, link checkpoints without git hooks (for example an explicit `entire` command that records the jj change, or a `trail create` that accepts a jj bookmark), and test `jj git push` pre-push behavior. Language Go (mold only if cgo).
- **jj-vcs/jj#3577** (existing, generalized hook support): tracked only; add our use case as a comment if asked. No implementation in v1.

Build environment for the upstream lanes: install `mold`, `ccache` and the Go toolchain through Home Manager; configure Rust (`~/.cargo/config.toml` `linker = "clang"`, `rustflags = ["-C", "link-arg=-fuse-ld=mold"]`) and C/C++ (`CC="ccache clang"`, `CXX="ccache clang++"`, `LDFLAGS="-fuse-ld=mold"`) to use mold; use the repo's `mbx` cache for Rust and `GOCACHE` for Go.

### 6.4 Documented Entire workflow (LOCKED)

Entire is used from a Git spine (or lane git worktree) that mirrors to GitHub, never from a jj checkout until `entireio/cli#3346` is resolved. Documented in `docs/content/tools.md`.

### 6.5 Assumptions and open questions

- ASSUMPTION: lane worktrees share the common git hooks directory (to verify with `entire checkpoint list`).
- ASSUMPTION: jj run inside a lane worktree binds to the parent workspace; treated as EXCLUSIVE regardless.
- ASSUMPTION: sem/inspect work in colocated jj with explicit refs (reasoned from `.git` discovery, not tested end-to-end).
- ANSWERED: `jj git push` does NOT run git's `pre-push` hook (verified on jj 0.48.0; a plain `git push` from the same repo does). Entire's checkpoint sync therefore cannot fire from a jj push, which is one more reason Entire+jj stays EXCLUSIVE until entireio/cli#3346 lands.
- OPEN: can weave-driver resolve 3+ sides at all, or does jj need to reduce the conflict first?

## 7. Release

- **v1**: locked matrix, matrix section in `docs/content/tools.md`, two load-time assertions (jj+lane, Entire+jj), automatic jj weave merge-tool wiring (LOCKED 2026-12-11: when jj and weave are both enabled, the merge tool is written automatically, not just documented), gitignore rule, and both upstream PRs opened.
- **Later**: remove EXCLUSIVE entries as upstream support lands. Optional LLM last-resort resolution for unresolvable weave conflicts is tracked in #344 (upstream Ataraxy-Labs/weave#242) and lands in a subsequent optional PR, not in v1.
- **Not doing**: a custom VCS, replacing jj or Entire, or supporting non-colocated jj.
