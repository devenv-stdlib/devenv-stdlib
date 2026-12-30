# Tools and CLI

A first-session tour of the programs this package installs, with a command you can run and a link to each project's own docs. Open-source projects with a donations page get that link too; commercial products (Cachix's paid caches, GitHub) and projects without one are docs-only.

After `./setup.sh`, enter `devenv shell` for the project toolchain (`nixfmt`, `bats`, `copier`, `debtmap`, `commitlint`, `navi`, …). Host tools such as Cursor, your terminal, and everyday CLIs are yours to install; this package does not manage them.

## Platform

### Nix

The package manager everything else is built from. `setup.sh` installs the daemon (needs `sudo` once) and does **not** add your user to `trusted-users`.

```bash
nix --version
```

- Docs: [nix.dev](https://nix.dev/) · [Nix manual](https://nixos.org/manual/nix/stable/)
- Donate: [nixos.org/donate](https://nixos.org/donate/)

### devenv

[devenv](https://devenv.sh/) is the project environment: packages, `languages.*`, processes, git hooks, and tasks. Enter it in a monorepo (or this dogfood checkout) with `devenv shell`. The banner is `devenv4monorepo ready: <user>@<hostname>` here, or the `name` from `devenv.local.nix` in a consumer.

```bash
devenv shell
devenv test          # enterTest: required binaries + BATS
devenv tasks run --show-output devenv:test-devenv            # unit then integration
devenv tasks run --show-output devenv:test-devenv-unit       # nix-unit + BATS
devenv tasks run --show-output devenv:test-devenv-integration
```

- Docs: [devenv.sh](https://devenv.sh/) · [Getting started](https://devenv.sh/getting-started/)

### devenv tasks MCP

`devenv up` also runs `devenv-tasks-mcp`, a local HTTP MCP server (default `http://127.0.0.1:8765/mcp`) that exposes every devenv task as an MCP tool. Tool names are task names sanitized to MCP's naming rules, each tool keeps the task's own description, and the tool list is reconciled automatically as tasks change. Each tool takes an optional `mode` argument (`before`, `single`, `after`, `all`; default `before`) selecting how much of the task's dependency chain runs.

```bash
devenv up                                            # http://127.0.0.1:8765/mcp
DEVENV_MCP_HOST=127.0.0.1 DEVENV_MCP_PORT=9000 devenv up
```

- Docs: [devenv.sh](https://devenv.sh/) · [Model Context Protocol](https://modelcontextprotocol.io/)

### Serena

[Serena](https://oraios.github.io/serena/) is a semantic code-intelligence MCP server. It is not installed by the pin; you install the `serena` CLI yourself and enable the preset to have Nix write its per-project `.serena/project.yml` instead of letting Serena generate it. The file is written through devenv's `files` machinery from the `tools.serena.*` options: `projectName` (defaults to the project name), `languageServers` (defaults to `nix` plus every enabled language's Serena server via `project.serenaLanguageServers`), `ignoredPaths`, and `copyMode` (`seed` by default: written once if missing, so local edits survive; `copy` rewrites it on every shell entry, `symlink` links the read-only store file).

The preset also defines a `serena-mcp` devenv process, so `devenv up` can serve the project over MCP (`sse` on `127.0.0.1:9121` by default). It does not auto-start unless you set `tools.serena.server.enable = true`; `transport`, `host`, `port`, `context` and a `package` for the CLI are options too.

```nix
# devenv.local.nix
presets.mcp.serena.enable = true;
# tools.serena.languageServers = [ "nix" "rust" ];  # optional override
# tools.serena.server.enable = true;                # serve via `devenv up`
```

- Docs: [oraios.github.io/serena](https://oraios.github.io/serena/)

### Copier

[Copier](https://copier.readthedocs.io/en/stable) is on PATH inside this repository's `devenv shell`; a project generated from the template does not get it. New projects start from the Copier template (`copier copy gh:devenv-stdlib/devenv-stdlib-template my-project`), and `copier update` keeps a generated project in sync as the library structure evolves; see [Consume the package](#apply). It still works as a general scaffolding CLI for other projects. The bundled Copier is version 9.19.2 or later and supports updating both SHA-256 and SHA-1 Git repositories, including recording conflicts.

```bash
copier --version
```

- Docs: [Copier](https://copier.readthedocs.io/en/stable)

### Cachix

[Cachix](https://docs.cachix.org/) is the binary cache. `setup.sh` runs `cachix use devenv` as root so you substitute devenv builds instead of compiling them; CI gets the same cache from `cachix-action`. `devenv.nix` sets `cachix.enable = false` because the cache is already in `nix.conf` and devenv's own pull would add it a second time, which Nix reports as a warning. Cachix also sells private caches; there is no separate donations page.

```bash
cachix use devenv    # already done by setup.sh
```

- Docs: [Cachix](https://docs.cachix.org/)

### Docker (rootless)

This stack defaults to **rootless Docker**. `devenv shell` and `includes/shell/docker-rootless.sh` set `DOCKER_HOST=unix://$XDG_RUNTIME_DIR/docker.sock` so `docker` and `act` talk to the user daemon even if a rootful Engine is also installed. GitHub Actions leaves `DOCKER_HOST` unset (`CI` / `GITHUB_ACTIONS`). `setup.sh` does not install Docker.

```bash
echo "$DOCKER_HOST"    # unix:///run/user/$(id -u)/docker.sock
docker info
```

Install [rootless mode](https://docs.docker.com/engine/security/rootless/), then run `dockerd-rootless-setuptool.sh install`, `systemctl --user enable --now docker`, and `loginctl enable-linger "$USER"`. Override with `DOCKER_HOST=unix:///var/run/docker.sock` or unset `DOCKER_HOST` before starting a rootful daemon.

- Docs: [docs.docker.com/engine/security/rootless](https://docs.docker.com/engine/security/rootless/)

### direnv

[direnv](https://direnv.net/) loads the devenv when you `cd` into the repo (`.envrc` is committed). Install direnv and [nix-direnv](https://github.com/nix-community/nix-direnv) on the host and hook your shell yourself; this package does not install them.

```bash
direnv allow         # once per clone
```

Without direnv, add `eval "$(devenv hook bash)"` to your shell rc file, then `devenv allow` here.

- Docs: [direnv](https://direnv.net/) · [nix-direnv](https://github.com/nix-community/nix-direnv)

## Shell packages

These are the programs you meet in `devenv shell`, installed by `modules/packages/default.nix` unless the entry says otherwise (opt-in presets, catalog tools; enabled `linters.*` entries install their own CLIs).

### git

Version control. The tag guard and `prek` hooks wrap `git commit` and `git tag`.

```bash
git status
git commit           # pre-commit + commitlint
```

- Docs: [git-scm.com](https://git-scm.com/doc)
- Donate: [Git via Software Freedom Conservancy](https://git-scm.com/sfc/)

### gh

[GitHub CLI](https://cli.github.com/manual/) for pull requests, checks, and releases. `semantic-release` in CI uses the GitHub API; `gh` is what you use locally.

```bash
gh auth login
gh pr status
```

- Docs: [GitHub CLI](https://cli.github.com/manual/)

### entire

[Entire](https://entire.com) is a Git forge built around agent–human collaboration: host repositories natively on Entire (`entire://` remotes, replicable across clusters) or mirror GitHub repositories into it. Trails replace pull requests, and agent sessions become checkpoints. The [Entire CLI](https://github.com/entireio/cli) talks to it. Pushes through a GitHub mirror still trigger GitHub Actions, and Trails can also show CI results from Buildkite and Depot.

Enable this opt-in preset in `devenv.local.nix`:

```nix
presets.vcs.entire.enable = true;
```

Then:

```bash
entire login
entire enable          # in a repository
entire trail show              # the Trail for the current branch
entire checkpoint list
```

- Docs: [entireio/cli](https://github.com/entireio/cli) · [entire.com](https://entire.com)
- Note: `entire://` remotes go through the `git-remote-entire` helper, which ships alongside `entire` in this package and in upstream installers.
- Mixing with other VCS tools (jj, lane, weave, sem, inspect): see [VCS agent stack interaction matrix](#tools-vcs-agent-stack-interaction-matrix) below.

### VCS agent stack interaction matrix

Six version-control agent tools overlap: `sem`, `weave`, `inspect`, [Entire](#tools-entire), [Jujutsu (`jj`)](https://jj-vcs.github.io/jj/) and [lane](https://lane.lukeed.com). Every pair has one verdict:

| Verdict | Meaning |
| --- | --- |
| **COEXIST** | Both may be enabled. They touch different files or different layers, so no wiring is needed. |
| **WIRE** | Both may be enabled, but devenv-stdlib must wire them together (config written, hooks shared). |
| **EXCLUSIVE** | Never in one working copy. Enabling both must fail at load with a message that names the fix. |

| Pair | Verdict | Why / wiring |
| --- | --- | --- |
| sem + inspect | COEXIST | Same entity ids; inspect ranks review risk, sem explains impact. |
| sem + weave | COEXIST | `weave land --check sem` delegates final-tree correctness to sem. |
| sem + jj | COEXIST, with a rule | Colocated workspace only (`jj git init --colocate`). Pass bookmarks or SHAs, never `HEAD`: in jj, `HEAD` is the parent of `@`. |
| inspect + jj | COEXIST, with a rule | Same rule. `inspect pr` additionally needs a GitHub remote. |
| weave + jj | WIRE | `presets.vcs.jj-weave` writes the `[merge-tools.weave]` block into jj's repo config; resolve with `jj resolve --tool weave`. `weave setup` (`.gitattributes`) is inert when jj performs the merge; use `jj-weave` there. For git-driven merges in a colocated repo, `weave setup` still applies. |
| weave + Entire | COEXIST | Entire never merges locally; resolve with weave before pushing. |
| sem/inspect/weave + non-colocated jj | EXCLUSIVE | No discoverable `.git` for sem/inspect. Require `jj git init --colocate`. Exception: weave through `presets.vcs.jj-weave` is jj-side and needs no `.git`. |
| Entire + jj | EXCLUSIVE until upstream | jj does not run git hooks, so checkpoints cannot link. Upstream: [entireio/cli#3346](https://github.com/entireio/cli/issues/3346), [jj-vcs/jj#3577](https://github.com/jj-vcs/jj/issues/3577). Use a Git spine or a lane worktree. |
| jj + lane | EXCLUSIVE (verified) | lane is a git-worktree tool; do not nest it in a jj repo. Tested: `jj` inside `.lane/trees/<x>` resolves to the parent workspace root and snapshots the parent's working copy. Use `jj workspace add`. |
| Entire + lane | WIRE (verified) | lane worktrees share the common git hooks dir, so Entire's hooks fire; `entire checkpoint list` runs in a lane and shows the lane branch. Checkpoint capture still needs an agent session. Exception: where Entire's hooks must fire from the shared hooks directory, do not apply the per-worktree `core.hooksPath` workaround in [hooks](#hooks-linked-worktrees). |

Pairs not listed (lane + sem/inspect/weave, Entire + sem/inspect) are COEXIST: they touch different files or different layers.

Rules that follow from the matrix:

- **jj work:** colocated repos for sem and inspect (weave via `presets.vcs.jj-weave` is jj-side and works in a non-colocated repo), explicit bookmarks/SHAs in sem and inspect, and `weave setup` skipped in favor of the jj merge tool (`presets.vcs.jj-weave`).
- **Entire work:** from a Git spine or a lane worktree, never a jj checkout, until [entireio/cli#3346](https://github.com/entireio/cli/issues/3346) lands.
- **Parallel work:** lane for git worktrees, `jj workspace add` for jj workspaces. Do not nest one in the other.

The table is the contract from [devenv-stdlib#336](https://github.com/devenv-stdlib/devenv-stdlib/issues/336); `tests/unit/vcs-stack-matrix.nix` pins it, so changing a verdict fails the unit suite. The EXCLUSIVE pairs are enforced at load with assertions (jj + lane, Entire + jj), and the WIRE pairs are covered: `presets.vcs.jj-weave` wires jj + weave, and lane worktrees share Entire's git hooks unless the per-worktree hooks workaround is applied; keep the shared directory where Entire's hooks must fire (see [hooks](#hooks-linked-worktrees)).

#### Upstream tracking

- **jj hooks** ([jj-vcs/jj#3577](https://github.com/jj-vcs/jj/issues/3577), FR: Generalized hook support): Jujutsu (`jj`) does not run git hooks, so Entire checkpoint linking and git-hook based linters do not fire under a jj checkout. This repo tracks it and does not add a local workaround. When it lands, Entire checkpoints can link under jj and the git-hook based linters and guards (`prek`, `treefmt`, the tag guard) can run there too. Related: `jj git push` does not run git's `pre-push` hook (verified on jj 0.48.0; a plain `git push` from the same colocated repo does), so an Entire checkpoint sync cannot fire from a jj push either.
- **N-sided merges for weave** ([Ataraxy-Labs/weave#241](https://github.com/Ataraxy-Labs/weave/issues/241), task #341): jj can hand a merge tool more than two sides. The implementation PR is [Ataraxy-Labs/weave#243](https://github.com/Ataraxy-Labs/weave/pull/243) (3+ sides accepted, `--reduce-sides` pairwise fold, tests), open upstream.
- **Entire under jj** ([entireio/cli#3346](https://github.com/entireio/cli/issues/3346), task #342): native jj support. The implementation PR is [entireio/cli#3348](https://github.com/entireio/cli/pull/3348) (jj workspace detection, `checkpoint create --commit`, docs, tests), open upstream.
- **Optional LLM last resort** ([Ataraxy-Labs/weave#242](https://github.com/Ataraxy-Labs/weave/issues/242), task #344): an LLM fallback for conflicts weave cannot resolve. Not in v1; it lands in a later optional PR.

### jj and lane

[Jujutsu (`jj`)](https://jj-vcs.github.io/jj/) is a VCS with automatic working-copy snapshots, first-class conflicts and an operation log; [lane](https://lane.lukeed.com) manages copy-on-write git worktrees with persistent memory notes. Both are opt-in presets:

```nix
presets.vcs.jj.enable = true;
presets.vcs.lane.enable = true;
```

jj and lane cannot share a working copy: a lane tree is a git worktree, and jj run inside it snapshots the parent workspace instead of the lane's. Enabling both fails at load. Use `jj workspace add` for parallel jj work and keep lane for plain git checkouts. lane's pin lives in the non-nix catalog (`modules/non-nix/catalog.local.toml`).

### jj and weave

[weave](#tools-ataraxy-labs-stack-sem-weave-inspect) is a git merge driver configured through `.gitattributes`, and jj does not read `.gitattributes` for merges: jj resolves conflicts with its own merge machinery or a configured merge tool. Both are opt-in presets, and the wiring is its own opt-in preset that requires both:

```nix
presets.vcs.jj.enable = true;
presets.vcs.weave.enable = true;
presets.vcs.jj-weave.enable = true;
```

At shell entry `presets.vcs.jj-weave` writes the `[merge-tools.weave]` block into jj's repo config (`jj config set --repo`): `program = "weave-driver"`, the `merge-args` jj substitutes, `merge-conflict-exit-codes = [1]` and `merge-tool-edits-conflict-markers = true` so jj parses weave's git-style conflict markers when weave cannot resolve a hunk, `conflict-marker-style = "git"`, and `ui.merge-editor = "weave"`. Resolve with `jj resolve --tool weave`. weave merges two sides, so for conflicts with more than two sides use `jj resolve --tool :editor` until [weave#243](https://github.com/Ataraxy-Labs/weave/pull/243) lands. `weave setup` is still the right command for plain git checkouts (including a colocated jj repo used through git); under `jj resolve` the merge tool replaces it.

### Git merge driver (`stdlib.vcs.weave`)

For git-driven merges, enable the wiring alongside the weave tool (or turn on `presets.vcs.weave`, which defaults it on):

```nix
presets.vcs.weave.enable = true;
# or explicitly:
# tools.weave.enable = true;
# stdlib.vcs.weave.enable = true;
```

Each `devenv shell` entry runs `weave setup` when `.git` exists and both `weave` and `weave-driver` are on PATH, writing `merge.weave.name`, `merge.weave.driver` and the `merge=weave` attribute rules. Set `stdlib.vcs.weave.local = true` to write attributes only to `.git/info/attributes`. When the binaries are missing, the hook prints a notice and does nothing.

### Entire and jj

Entire checkpoints attach through git hooks, and jj does not run git hooks, so Entire and jj are exclusive until upstream support ([entireio/cli#3346](https://github.com/entireio/cli/issues/3346), [jj-vcs/jj#3577](https://github.com/jj-vcs/jj/issues/3577)). Enabling both fails at load. Use Entire from a Git spine (or a lane worktree), never a jj checkout. `jj git push` does not run git's `pre-push` hook either (verified on jj 0.48.0), so a checkpoint sync cannot fire from a jj push.

### jj artifact ignores

jj snapshots every unignored file in the working copy, so artifacts written by the companion VCS tools would become part of `@`. When `presets.vcs.jj` is enabled together with `presets.vcs.sem` and/or `presets.vcs.inspect`, `devenv shell` appends their artifact names to `.git/info/exclude` at shell entry (idempotently) - a local ignore file git and jj both read, so the tracked `.gitignore` stays untouched:

| Enabled with jj | Ignored |
| --- | --- |
| sem | `land.json`, `view.html` |
| inspect | `inspect.json`, `land.json` |
| both | `inspect.json`, `land.json`, `view.html` |

This assumes a colocated workspace (`jj git init --colocate`), the same rule sem and inspect follow under jj. Nothing is ignored when jj is off.

- Docs: [jj-vcs.github.io/jj](https://jj-vcs.github.io/jj/) · [tutorial](https://jj-vcs.github.io/jj/latest/tutorial/)

### sbh (disk pressure)

[storage_ballast_helper](https://github.com/Dicklesworthstone/storage_ballast_helper) (`sbh`) watches free space, keeps a ballast reserve it can release when a volume fills, and reports reclaimable build artifacts. `presets.cache.sbh` is **on by default whenever Rust is available**, because Cargo target trees are the workload that fills a disk mid-build. It runs `sbh daemon` as a devenv process, so the monitoring loop starts with `devenv up`.

The daemon reads a repository-local configuration under `$DEVENV_STATE/sbh`, so a dev shell never writes `~/.config/sbh`. The reserve is four files of 256 mebibytes, where the upstream default is ten files of one gibibyte.

The scanner clears Cargo artifacts and nothing else. This repository is registered as a target-only root, which upstream protects as a whole except for pure, idle Cargo target directories. A directory qualifies when its top level holds only what Cargo writes, nothing between it and the root is a `.git` or `.sbh-protect` marker, and no process holds a file open inside it. The stock sweep of `/tmp`, `/var/tmp`, and `/data/tmp` stays switched off, and a target tree must sit untouched for 24 hours before it counts. Drop a `.sbh-protect` file in a target tree to exempt it.

```bash
sbh status
sbh ballast status
sbh explain --why-not target
devenv tasks run sbh:doctor
```

Tune or opt out in `devenv.local.nix`:

```nix
tools.sbh.daemon = false;            # keep the CLI and tasks, drop the process
tools.sbh.reclaim = false;           # report candidates instead of clearing them
tools.sbh.targetIdleHours = 72;      # wait longer before a target tree counts
tools.sbh.ballastFileCount = 8;      # reserve size
tools.sbh.ballastFileSizeMiB = 512;
presets.cache.sbh.enable = false;    # off entirely
```

- Docs: [storage_ballast_helper](https://github.com/Dicklesworthstone/storage_ballast_helper)
- Note: `sbh install --systemd` / `--launchd` is deliberately unused here — devenv owns the process lifecycle.
- Note: a daemon that cannot read `/proc` for every process holds candidates rather than removing them, so an unprivileged dev shell reclaims space through ballast release alone. `sbh explain --why-not <path>` prints the veto.

### jq, ripgrep, fd

JSON, search, and find. `rg` respects `.gitignore`; `fd` is the `find` replacement.

```bash
nix flake metadata
rg 'supported.rust.min'
fd devenv.local.nix
```

- jq docs: [jqlang.github.io/jq](https://jqlang.github.io/jq/)
- ripgrep docs: [GUIDE](https://github.com/BurntSushi/ripgrep/blob/master/GUIDE.md) · Donate: [BurntSushi](https://github.com/sponsors/BurntSushi)
- fd docs: [sharkdp/fd](https://github.com/sharkdp/fd) · Donate: [sharkdp](https://github.com/sponsors/sharkdp)

### navi

[navi](https://github.com/denisidoro/navi) browses interactive cheatsheets. `devenv shell` prepends the repo-local sheets in `cheats/` to `NAVI_PATH`, and each stdlib tool leaf has `cheats/<leaf>.cheat` (use `navi <tool name>`; the stdlib status report prints that hint).

```bash
navi
```

- navi: [denisidoro/navi](https://github.com/denisidoro/navi) · syntax: [cheatsheet syntax](https://github.com/denisidoro/navi/blob/master/docs/cheatsheet/syntax/README.md)

### Non-Nix catalog and mise

The non-Nix catalog at `modules/non-nix/catalog.toml` pins CLI, Docker-image and VS Code-extension tools; each `[[tool]]` has a one-line comment pointing at upstream docs. Monorepos add team tools in `modules/non-nix/catalog.local.toml` (same shape, committed; copy from root `catalog.local.toml.example`). At eval time, a CLI entry promotes to a Nix package when the attr exists, `lib.versionAtLeast` meets the pin, and `homepage`/`pname` matches `homepageContains`. Otherwise [mise](https://mise.jdx.dev/) installs it. Duplicate names across the two files fail evaluation.

Add or remove entries with flag-first tasks (they create `catalog.local.toml` from root `catalog.local.toml.example` when missing):

```bash
# Team / monorepo (catalog.local.toml)
devenv tasks run non-nix:add-local -- --name example-cli --kind cli --scope project \
  --pin 1.0.0 --mise ubi:owner/example-cli \
  --docs 'Example CLI. Docs: https://example.com'
devenv tasks run non-nix:remove-local -- --name example-cli

# Package authors only (catalog.toml; refuses without includes/update/)
devenv tasks run non-nix:add -- --name example-cli --kind cli --scope project \
  --pin 1.0.0 --mise ubi:owner/example-cli \
  --docs 'Example CLI. Docs: https://example.com'
devenv tasks run non-nix:remove -- --name example-cli
```

Pass `--dry-run` to preview. Each command's `--help` includes copy-pasteable examples.

| Scope | Config | Install |
| --- | --- | --- |
| Project (`debtmap`, `skills`, `aletheore`, `openspec`, `specify`, plus `catalog.local.toml`) | generated `mise.toml` (gitignored) | `mise:install` after `devenv:files` |

Docker images (when present in the catalogs) and the devenv VS Code extension pin share the same catalogs; mise manages only `[tools]` entries. Activation / `docker pull` handles images, and the extension row is a version pin only. Languages stay on devenv: the generated TOML disables mise's `python`/`node`/`rust`/`go` tools and sets `pipx.uvx = true` so catalog `pipx:` CLIs use `uv tool install`. Package authors bump shipped pins with `update` → `includes/update/non-nix.sh`. In a consumer tree, `update` runs `devenv update` and then refreshes `catalog.local.toml` (Nix when promotable, else `mise install`); consumers get framework pin moves by bumping `devenv-stdlib`.

### OpenSpec CLI

[OpenSpec](https://openspec.dev/docs) is the brownfield spec-driven change CLI (`npm:@fission-ai/openspec` in the catalog). Dogfood enables it by default (mise install + PATH wrapper); scaffold tasks stay opt-in. See [OpenSpec](#openspec).

### Spec Kit CLI

[Spec Kit](https://github.github.io/spec-kit/) is the Spec-Driven Development CLI (`pipx:specify-cli` → `specify` in the catalog). Dogfood enables it by default (mise install + PATH wrapper); scaffold tasks stay opt-in. See [Spec Kit](#speckit).

### Agent skills

`.agents/skills/` holds the namespaced skill tree installed from the declarations under `skills/` by the `skills:install` task (`skills:update` re-pins). The Vercel `skills` CLI stays available for ad-hoc discovery, but it installs flat directories and does not manage this tree. See [Agent skills](#skills).

### Headroom

[Headroom](https://github.com/headroomlabs-ai/headroom) is optional MCP for large context compression. This repo ships one MCP server of its own, `devenv-tasks-mcp` (see [devenv tasks MCP](#devenv-tasks-mcp)); add Headroom yourself if you want it. `.cursor/rules/headroom-compress.mdc` tells agents to call Headroom only for large tool output or pastes.

- Docs: [docs.headroomlabs.ai](https://docs.headroomlabs.ai/docs)

## Quality and release

### treefmt and prek

Formatters and file linters are first-class under `linters.*` (see [Hooks](#hooks)) and run through [devenv's treefmt integration](https://devenv.sh/integrations/treefmt/). [prek](https://prek.j178.dev/) runs the residual git-hooks (`commit-msg`, secrets, hygiene) plus one `treefmt` hook. devenv generates the config; do not commit a hand-edited `.pre-commit-config.yaml`. `reference-transaction` is installed separately so `git tag` is gated.

```bash
treefmt                 # format / lint treefmt-backed programs
treefmt --ci --verbose  # check mode (fail on change; verbose logs)
prek run --all-files    # treefmt + residual prek
```

- treefmt: [devenv.sh/integrations/treefmt](https://devenv.sh/integrations/treefmt/)
- prek: [prek.j178.dev](https://prek.j178.dev/)

### commitlint and semantic-release

Subjects must be [Conventional Commits](https://www.conventionalcommits.org/) (`feat:`, `fix:`, `docs:`, `ci:`, `test:`, `chore:`). [commitlint](https://commitlint.js.org/) is the `commit-msg` hook (`commitlint.config.mjs`). On push to `master`/`main`, [semantic-release](https://semantic-release.gitbook.io/semantic-release/) (CI uses `.releaserc.json`) versions and publishes a GitHub Release. Those tags are what consumers pin as `devenv-stdlib` once releases exist.

- Conventional Commits: [conventionalcommits.org](https://www.conventionalcommits.org/)
- commitlint: [commitlint.js.org](https://commitlint.js.org/)
- semantic-release: [handbook](https://semantic-release.gitbook.io/semantic-release/)

### Formatters, linters, and secrets

Always-on via `linters.*` → treefmt: [nixfmt](https://github.com/NixOS/nixfmt), [statix](https://github.com/oppiliappan/statix), [deadnix](https://github.com/astro/deadnix), [nixf-diagnose](https://github.com/inclyc/nixf-diagnose), [ShellCheck](https://www.shellcheck.net/), [typos](https://github.com/crate-ci/typos), [actionlint](https://github.com/rhysd/actionlint), [yamlfmt](https://github.com/google/yamlfmt), [Taplo](https://taplo.tamasfe.dev/) format. Residual prek: [proselint](https://github.com/amperser/proselint), [lychee](https://lychee.cli.rs/) (off by default), `check-json` / `check-toml` / `taplo-lint`, hygiene fixers, [Gitleaks](https://gitleaks.io/), commitlint. Language formatters (rustfmt, ruff, prettier, gofmt) follow `languages.*` and also land on treefmt; clippy / golangci-lint / typecheckers stay on prek.

Off until you turn them on: [shfmt](https://github.com/mvdan/sh) formats shell scripts (`linters.shfmt.enable`), [Biome](https://biomejs.dev/) lints JavaScript and TypeScript (`presets.javascript.lint.biome.enable`), a `tsc --noEmit` hook type-checks TypeScript (`presets.typescript.type.tsc.enable`), [Opengrep](https://opengrep.dev) runs static analysis (SAST) over the tree (`presets.scanners.opengrep.enable`), and [Trivy](https://trivy.dev) scans the tree for secrets and misconfigurations (`presets.scanners.trivy.enable`). See [Hooks](#hooks).

- nixfmt: [NixOS/nixfmt](https://github.com/NixOS/nixfmt)
- ShellCheck: [shellcheck.net](https://www.shellcheck.net/)
- Gitleaks: [gitleaks.io](https://gitleaks.io/)
- lychee: [lychee.cli.rs](https://lychee.cli.rs/)
- shfmt: [mvdan/sh](https://github.com/mvdan/sh) · Donate: [mvdan](https://github.com/sponsors/mvdan)
- Biome: [biomejs.dev](https://biomejs.dev/) · Donate: [Open Collective](https://opencollective.com/biome) · [GitHub Sponsors](https://github.com/sponsors/biomejs)
- tsc: [TypeScript compiler options](https://www.typescriptlang.org/docs/handbook/compiler-options.html)
- Opengrep: [opengrep.dev](https://opengrep.dev) · rules: [opengrep/opengrep-rules](https://github.com/opengrep/opengrep-rules)
- Trivy: [trivy.dev](https://trivy.dev)

### Opengrep

[Opengrep](https://opengrep.dev) is a Semgrep-compatible static analysis engine. `presets.scanners.opengrep.enable` turns on the `opengrep` prek hook, which scans the whole tree (not just changed files) with the pinned [opengrep-rules](https://github.com/opengrep/opengrep-rules) per-language directories at `ERROR` severity and fails on findings. Nix is not an Opengrep language, so Nix files are matched only by the framework's local generic rules. The hook is opt-in: a ruleset update can flag existing code without a code change on our side. Upstream rules are pinned in `tools/scanners/opengrep.nix`; the publisher refreshes them with `update` (`includes/update/opengrep.sh`).

Local rules live in `tools/scanners/opengrep/rules/` (`nix.yml` for generic Nix patterns, `shell.yml` for shell gaps) and the hook passes them beside the upstream directories; `tools.opengrep.localRules` overrides that list. To add a rule, write Opengrep YAML there with `metadata.category`, a message that says how to fix the finding, and a `tests/<rule-id>/positive.*` plus `negative.*` fixture; `tests/opengrep.bats` proves every rule flags its positive fixture and leaves its negative one alone.

Enabling the scanner covers the `scanners.opengrep` obligation. The hook already failed on findings; what this adds is the policy surface around that failure. `tools.opengrep.failOnFindings = false` keeps the scan printing findings but never failing (and removes the obligation), and `stdlib.policy.scanners.opengrep.waiver = "<reason>"` holds the obligation while the hook stays advisory. The hook has to run to see findings, so the failure happens there rather than during evaluation.

```bash
opengrep scan --config <rules>/python .   # ad hoc, against a checked-out ruleset
prek run opengrep --all-files             # run the hook once enabled
```

### Trivy

[Trivy](https://trivy.dev) scans filesystems, container images and infrastructure-as-code for vulnerabilities, secrets, misconfigurations and licenses. `presets.scanners.trivy.enable` adds the tool and turns on the `trivy` prek hook, which scans the tree (not just changed files, because `trivy fs` takes a single target) with `--scanners secret,misconfig` at `HIGH` and `CRITICAL` severity and fails on findings. Secret and misconfiguration scanning run locally with the binary's embedded checks (`--skip-check-update`); vulnerability scanning needs the trivy-db, so it stays out of the commit hook and belongs to CI. The hook is opt-in: the scan is slower than a formatter and can flag existing code without a code change on our side.

```bash
trivy fs --scanners secret,misconfig .    # ad hoc, all severities
trivy config .                           # IaC misconfigurations only, full report
prek run trivy --all-files                # run the hook once enabled
```

- Docs: [trivy.dev](https://trivy.dev) · CLI: [trivy filesystem](https://trivy.dev/docs/latest/references/configuration/cli/trivy_filesystem/)

### aicommits

[aicommits](https://github.com/Nutlope/aicommits) (`aic` or `aicommits`, pin in `modules/non-nix/catalog.toml` as `npm:aicommits`) drafts commit messages from the staged diff. It is a suggestion, never the commit itself: use the Conventional Commits format and review the text before committing (see the commits rule).

```bash
aicommits setup                 # once: provider + API key
aicommits -t conventional       # draft in Conventional Commits format
aicommits -t conventional --yes # accept the draft (still editable in $EDITOR)
```

### forge

[forge](https://github.com/0xtlt/forge) is a Rust codegen backend and shared build cache: it takes cargo's command line, runs the real cargo, and compiles with its own backend instead of LLVM. Select it beside cargo with `supported.rust.compilers = [ "cargo" "forge" ];` and `presets.rust.forge.enable = true;`; it installs the pinned Forge release when Rust is available. See [Languages and versions](#languages-rust-compilers).

```bash
forge build
forge test
forge build --llvm
forge doctor
```

- Docs: [Forge repository](https://github.com/0xtlt/forge) · [command reference](https://github.com/0xtlt/forge/blob/main/docs/cli.md)

### tuist

[Tuist](https://tuist.dev) is a build and test insights service whose CLI wraps cargo: `tuist cargo build`, `test` and `clippy` run the real cargo and record the run. Enable `presets.rust.tuist` while Rust is available; it installs the pinned Tuist release (nixpkgs ships it only for aarch64-darwin) and exports `TUIST_CARGO_EXECUTABLE` pointing at the shell's cargo unless the project already set one. See [Languages and versions](#rust-cargo-plugins).

```bash
tuist cargo build
tuist cargo test
tuist auth whoami
```

- Docs: [Tuist](https://tuist.dev) · [CLI repository](https://github.com/tuist/tuist)

Do not enable `presets.rust.tuist` together with `presets.cache.mr-boxington`: mr-boxington prepends `~/.local/share/mbx/bin` (or the macOS equivalent) so its `cargo` shim wins on `PATH` and Tuist no longer routes through the toolchain cargo you set with `TUIST_CARGO_EXECUTABLE`. With both presets applied, load fails on obligation `cache.tuist-mr-boxington-exclusive` until you turn one preset off or waive with a reason (`stdlib.policy.cache.tuist-mr-boxington-exclusive.waiver`). See [Obligations](../stdlib.md#obligations).

### mr-boxington

[mr-boxington](https://mr-boxington.jdx.dev) (`mbx`) is a shared Cargo compile cache across worktrees. Enable `presets.cache.mr-boxington`; it installs the pinned release, runs `mbx setup --local` before shell entry, and prepends the shim directory to `PATH`. Use the `mr-boxington:doctor`, `mr-boxington:gc`, and `mr-boxington:stats` tasks for maintenance.

```bash
mbx doctor
mbx gc
mbx stats
```

Do not combine this preset with `presets.rust.tuist` (see [tuist](#tuist)).

- Docs: [mr-boxington](https://mr-boxington.jdx.dev)

### Cargo plugins

When Rust is available, `presets.rust.cargo-nextest` and `presets.rust.cargo-make` are on by default: [cargo-nextest](https://nexte.st/) is the `cargo nextest` test runner and [cargo-make](https://sagiegurari.github.io/cargo-make/) is the `cargo make` task runner. [cargo-binstall](https://github.com/cargo-bins/cargo-binstall), [cargo-expand](https://github.com/dtolnay/cargo-expand) and [cargo-insta](https://insta.rs/docs/cli/) are opt-in through `presets.rust.cargo-binstall`, `presets.rust.cargo-expand` and `presets.rust.cargo-insta`. All five install from the pinned nixpkgs when Rust is available.

```bash
cargo nextest run
cargo make --list-steps
cargo binstall ripgrep   # presets.rust.cargo-binstall
cargo expand            # presets.rust.cargo-expand
cargo insta review      # presets.rust.cargo-insta
```

### Hegel property-based testing

[Hegel](https://hegel.dev) is a property-based testing engine with a library per language, in the spirit of Hypothesis. It is a library, not a CLI: the project pulls it with its own package manager (`hegeltest` on crates.io for Rust, `hegeltest` on PyPI for Python, `hegel.dev/go/hegel` for Go, `@hegeldev/hegel` for TypeScript, `dev.hegel:hegel` for Java, `hegel` on opam for OCaml, the CMake package for C++, and the NuGet packages for C# and F#). Nothing is added to the shell.

`presets.<lang>.hegel` is opt-in and stays inert until that language is available:

```nix
presets.rust.hegel.enable = true; # or python, go, cplusplus, typescript, java, ocaml, dotnet
```

Enabling a preset enables its `hegel-<lang>` tool, which requires the `hegel` agent skill (declared in `skills/hegeldev-hegel-skill.nix`): the skill is enabled with the tool, and the loader fails closed if it is switched off. The skill teaches an agent to write, run, and triage Hegel tests, and `hegel-review` checks them for the usual property-based-testing failure modes.

- Docs: [hegel.dev](https://hegel.dev) · skill source: [hegeldev/hegel-skill](https://github.com/hegeldev/hegel-skill)

### debtmap

[debtmap](https://github.com/iepathos/debtmap) (pin in `modules/non-nix/catalog.toml` as `github:iepathos/debtmap`; Nix when promotable, else project mise) is opt-in per language. Enable `presets.<lang>.debtmap` for rust, python, javascript, typescript or go, and `devenv shell` writes `.debtmap.toml` (gitignored) and turns the `debtmap` prek hook on. Nothing is written while no language opts in. Override thresholds in `devenv.local.nix`.

```bash
debtmap --help
```

- Docs: [iepathos/debtmap](https://github.com/iepathos/debtmap)

### Aletheore

The opt-in preset `presets.ci.github_actions.aletheore` adds the local CLI (`tools.scanners.aletheore` → catalog `pipx:aletheore`) and the PR review workflow. See [CI and tests](#ci).

```bash
aletheore scan --help
```

- Docs: [aletheore.com](https://www.aletheore.com)

### Ataraxy Labs stack (sem, weave, inspect)

Three companion tools for entity-level git work, each opt-in via `presets.vcs.<name>`:

- **sem** (`presets.vcs.sem`) — semantic version control: entity-level diffs, blame, and impact over git history.
- **weave** (`presets.vcs.weave`) — entity-level merge driver; ships both `weave` and `weave-driver`, which git invokes during merges. Run `weave setup` once per clone (under jj, enable `presets.vcs.jj-weave` instead; see [jj and weave](#tools-jj-and-weave)).
- **inspect** (`presets.vcs.inspect`) — structural risk triage and review of diffs and pull requests.

Agents should reach for these before raw git when the question is semantic rather than textual:

```bash
sem impact HEAD~1                 # what does my change touch?
sem diff main..HEAD              # entity-level diff instead of line diff
inspect diff HEAD~1 --min-risk high   # what should a human review first?
weave setup                      # enable the merge driver in this clone
```

- Docs: [sem](https://github.com/Ataraxy-Labs/sem) · [weave](https://github.com/Ataraxy-Labs/weave) · [inspect](https://github.com/Ataraxy-Labs/inspect) · [ataraxy-labs.com](https://ataraxy-labs.com)

### osv-scanner

The opt-in preset `presets.ci.github_actions.advisories` adds [osv-scanner](https://google.github.io/osv-scanner/) to the shell, a `scan-advisories` script that checks the project's lockfiles against the OSV advisory database, and a scheduled workflow that runs the same scan. See [CI and tests](#ci).

```bash
scan-advisories
```

- Docs: [google.github.io/osv-scanner](https://google.github.io/osv-scanner/)

### Tool version gates

Tool leaves may declare `minVersion`. When the tool is enabled the loader compares it to the version the installed CLI reports (`--version`) and fails closed with `MSG-MINVER` if the CLI is older or its version cannot be read. The check is an **exec assert**: running the CLI during evaluation is off by default for security on a tempered codebase. Enable it with `stdlib.assert.exec.enable = true`, `STDLIB_ASSERT_EXEC_ENABLE=1` (impure evaluation), or `devenv.local.nix`; there is deliberately no `enableInCI` and no warn-only knob. When a gated tool is enabled with exec asserts off, one `MSG-EXEC-DISABLED` warning lists the affected tools.

The shipped `tools/durability/dura.nix` (`nix`) and `tools/cache/mr-boxington.nix` (`binary`) declare `minVersion`. This repository enables dura through `bundle/project/baseline.nix`.

`minVersion` needs an install kind with a probeable CLI (`nix`, `binary` or `catalog`); `project`, `vscode-extension` and `docker-image` leaves are rejected at declaration time. The helpers behind it are public: `lib.tool.version.parse`, `lib.tool.version.satisfies` and `lib.tool.version.assertMin`.

```nix
# devenv.local.nix
{
  stdlib.assert.exec.enable = true;
}
```

- Docs: [Exec asserts](stdlib.md#exec-asserts-and-tempered-codebases)

### BATS and act

[BATS](https://bats-core.readthedocs.io/) is the shell test runner (`bats -r --jobs 1 tests`; the suite is serial until it is verified under `--jobs` above 1). [act](https://nektosact.com/) replays GitHub Actions locally; `test-devenv` builds `devenv-act:24.04` and runs `act workflow_call` on generated workflows. `.actrc` maps `ubuntu-24.04`, `ubuntu-26.04`, `ubuntu-24.04-arm`, and `ubuntu-26.04-arm` to that image. Local act uses the rootless Engine (`DOCKER_HOST`). `act` and `actionlint` are on PATH while integration tests run; the default `packages` list omits them.

```bash
bats -r --jobs 1 tests
build-act-image
```

- BATS: [bats-core.readthedocs.io](https://bats-core.readthedocs.io/)
- act: [nektosact.com](https://nektosact.com/)

### endoflife.date

The catalog script fetches cycle/EOL data from [endoflife.date](https://endoflife.date). Package authors run:

```bash
refresh-toolchain-latest
```

- Docs: [endoflife.date](https://endoflife.date)

## This documentation site

Live site: [devenv-stdlib.github.io/devenv-stdlib](https://devenv-stdlib.github.io/devenv-stdlib/). Vite + React, [Spectrum](https://spectrum.adobe.com/) web components via [`@lit/react`](https://lit.dev/docs/frameworks/react/), and `react-markdown` + `remark-gfm`. Content is `docs/content/*.md` imported with `?raw`. How to edit it: [Contribution guide](#contributing).

```bash
docs-dev             # http://localhost:5173
docs-build           # docs/dist
```

- Vite: [vite.dev](https://vite.dev/)
- React: [react.dev](https://react.dev/)
- Spectrum: [spectrum.adobe.com](https://spectrum.adobe.com/)
- Lit + React: [lit.dev](https://lit.dev/docs/frameworks/react/)
