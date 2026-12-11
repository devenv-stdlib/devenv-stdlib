# Agent guide

This repository is built for agents as much as for people: it ships specs, skills and a
documented framework API an agent can read. This page covers how to work here as an agent and
which skills the repo provides.

Start with [Agent skills](#skills) for the inventory and its sources. The rules below are the
workflow around them.

## Working in this repo

1. Read `AGENTS.md` at the root. It carries the lane protocol: read `.lane/memory/<path>/`
   before editing a file, record non-obvious findings with `lane note add`, never edit `.lane/`
   by hand, and land with `lane merge` (or `lane push` when trunk is protected).
2. Read the Cursor rules under `.cursor/rules/` when you touch Nix modules, docs, commits, or
   non-Nix pins. `.cursorrules` holds the general "Ponytail" ruleset: prefer deleting and
   simplifying, reuse existing `languages.*` / `services.*` / `packages`, and never modify
   `.devenv/`.
3. Read the docs before the tree: [Standard library](#stdlib) is the framework API,
   [Architecture](#architecture) explains the three layers, and this page covers the rest.

## Parallel work with lanes

Each lane is a copy-on-write git worktree with its own branch and memory notes, so several
agents can work on the same repository at once without reinstalling dependencies.

```bash
lane new fix-login              # create .lane/trees/fix-login/
lane note add src/auth.rs -a 'fn verify' 'tokens rotate on refresh'
lane why src/auth.rs            # read notes for a file
lane ls                         # list lanes and their state
lane merge                      # land locally, then prune
```

Non-interactive callers (agents, scripts) must pass the worktree path explicitly and use it as
the working directory for every command. `lane install skill` writes the full workflow if
`.agents/skills/lane/` is missing.

## Skills the repo ships

Skills are vendored into `.agents/skills/` (187 of them) and recorded in `skills-lock.json`
with their source and content hash. Cursor reads that directory natively. Only a skill's name
and description sit in context until the agent decides it is relevant.

The foundational skills for this repository come from the devenv-stdlib kits:
`devenv-skills` (the `devenv-*` family), `jj-agent-kit` (`jj`) and `vcs-agent-kit`
(`sem`, `weave`, `inspect`, `lane`, `entire`). The rest come from upstream projects;
[Agent skills](#skills) lists every source.

## Skills for working on the framework

The `devenv-*` family (from `devenv-skills`) is the shortest path into this codebase: each skill
knows one part of the package and the tasks and tests around it.

| Skill | Use it for |
| --- | --- |
| `devenv-setup` | Wiring devenv-stdlib into a repository: pin, `lib.devenv.load`, direnv, first shell. |
| `devenv-interview` | Turning "set up my dev environment" into a concrete plan for `devenv.nix`, `devenv.local.nix`, presets and tools. |
| `devenv-languages` | Enabling and tuning language toolchains, formatters, linters, type checkers and version policies. |
| `devenv-hooks` | Hooks, formatters, linters, secrets scanning and commit checks (`linters.*`, treefmt, prek, tag guards). |
| `devenv-authoring` | Writing new framework entities (tools, presets, categories, policies, providers) with nix-unit and BATS tests. |
| `devenv-maintainer` | Changing the package itself: modules, stdlib helpers, docs, tests, toolchain catalog, releases. |
| `devenv-policy-waivers` | Resolving open obligations: covering provider, `providedBy`, waiver with a reason, or policy modes. |
| `devenv-troubleshooting` | Diagnosing failed evaluations, cardinality violations, overlay collisions, inert presets and version gates. |
| `devenv-ci` | CI workflows: language matrix, anti-slop, Aletheore, PR metrics, advisories, local act/actionlint. |
| `devenv-non-nix-catalog` | Adding or updating non-Nix tools in the TOML catalog, or promoting them to Nix. |
| `devenv-migrate` | Moving a hand-rolled `devenv.nix`, a 1.x setup or a non-devenv toolchain onto devenv-stdlib. |

## EGM: design and review

The Elephant-Goldfish-Model skills (from [google/elephant-goldfish-model](https://github.com/google/elephant-goldfish-model))
split planning from adversarial review. The Elephant builds with full context; the Goldfish
reviews with zero context and fresh eyes.

| Skill | Use it when |
| --- | --- |
| `egm-lite` | Small, rapid iterations: specs, refactors, bug fixes. Five-step protocol with a checklist artifact, implementation, and an adversarial diff review. |
| `egm-brainstorm` | You have a half-baked concept and need hypotheses, clarifying questions, and a reviewed brief. |
| `egm-draft` | You have a brainstorm brief and want a design doc drafted section by section. |
| `egm-review` | You want the full Goldfish Review Protocol across five phases. |
| `egm-review-loop` | You want an antagonistic multi-agent review loop that audits docs and applies approved fixes. |
| `egm-resolve` | You have a Goldfish deficiency report and need to apply the proposed fixes with negotiation checkpoints. |
| `egm-bootstrap` | You need README.md files bootstrapped across a repository subtree. |
| `egm-drift-report` | You suspect design docs and READMEs have drifted from the code. |

EGM artifacts are working notes. Prefer writing them outside the tree (for example
`/tmp/opencode/<task>-egm/`) so lanes and commits stay clean.

## Version control skills

These six ship with the repo (`jj` from `jj-agent-kit`; the rest from `vcs-agent-kit`) and
cover the VCS work an agent does in a polyglot monorepo. They also work next to each other:
`jj` auto-snapshots the working copy, `weave` merges at the entity level, and `inspect`
decides what a human must review. The interaction matrix for every pair lives in
[Tools and CLI](#tools-vcs-agent-stack-interaction-matrix).

| Skill | What it does |
| --- | --- |
| `sem` | Semantic version control over an entity graph: what a change touches, who calls an entity, which tests reach it. |
| `weave` | Entity-level semantic merge driver for Git and jj conflicts. |
| `inspect` | Entity-level review triage: which changed entities in a diff or PR need careful review. |
| `jj` | Working in a Jujutsu repository: auto-snapshot, first-class conflicts, no staging area. |
| `lane` | Copy-on-write git worktrees with persistent memory notes. |
| `entire` | Agent-session checkpoints, Trails and Entire-hosted git remotes (the `entire` CLI). |

## Spec-driven work

Two workflows share the same role: turning a locked product decision into a sequence of small,
reviewable changes. Use one per project, not both scaffolds by default.

- **OpenSpec** (`openspec` + 12 `openspec-*` skills, from Fission-AI/OpenSpec): propose, apply,
  archive. Targets Cursor and OpenCode (`.agents/skills/.openspec-target`). See [OpenSpec](#openspec).
- **Spec Kit** (`speckit-*` skills, 9 of them, from github/spec-kit via
  `specify init --integration cursor-agent`): constitution, specify, plan, tasks, implement,
  converge, with clarify/checklist/analyze gates. Mirrored to `.cursor/skills/` and
  `.opencode/commands/`. See [Spec Kit](#speckit).

## Adding a skill

```bash
skills add owner/repo --skill <name> -a cursor -y   # run from the repo root in the project shell
skills list
```

Then list the source in `.agents/skills/README.md`. `tests/skills.bats` checks that the skill
directory, `skills-lock.json`, and the attributions agree. The `skills` CLI is pinned in
`modules/non-nix/catalog.toml`; `update` refreshes vendored skills through
`includes/update/skills.sh`.

## Everyday engineering skills

Beyond the families above, the repo vendors the usual development loop:

| Skill | Use it for |
| --- | --- |
| `brainstorming` | Turning a rough idea into a design before any code. |
| `writing-plans` / `executing-plans` | Splitting a spec into a plan, then executing it with review checkpoints. |
| `test-driven-development` | Writing the test before the implementation. |
| `systematic-debugging` | Diagnosing a bug or failing test before proposing a fix. |
| `verification-before-completion` | Proving work is done with command output before claiming it. |
| `requesting-code-review` / `receiving-code-review` | Asking for review, and handling the feedback with evidence. |
| `codebase-design` | Designing deep module interfaces. |
| `using-git-worktrees` / `finishing-a-development-branch` | Isolating feature work and deciding how to land it. |
| `handoff` | Compacting a session into a handoff document for the next agent. |

## Before you commit

The hooks and CI run the same checks, so run them locally from the project shell:

```bash
treefmt --ci --verbose         # format / lint, check mode
prek run --all-files          # treefmt + residual hooks (commit-msg needs a commit)
test-devenv-unit              # nix-unit + BATS
test-devenv-integration       # nixosTest, actionlint, act
```

Write Conventional Commits (`feat:`, `fix:`, `docs:`, `ci:`, `test:`, `chore:`); `commitlint`
rejects anything else and semantic-release versions from them. When you change docs, run
`docs-build` when `docs/node_modules` exists (installing it needs network), and check the prose
with `proselint` and `typos` if they are on your PATH.

## Where to read next

- [Contribution guide](#contributing) for the human workflow.
- [Standard library](#stdlib) for the API you extend.
- [CI and tests](#ci) for the workflows your change triggers.
