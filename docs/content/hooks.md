# Hooks, linters, and commits

How formatting, linting, and commit checks run in this package: which backend owns each check, how language formatters join in, and the local and CI commands.

Linting is first-class under `linters.*`, parallel to `languages.*`. Most formatters and file linters run through [devenv's treefmt integration](https://devenv.sh/integrations/treefmt/) (`treefmt-nix`). Residual checks that fit treefmt poorly stay on [prek](https://prek.j178.dev/) / git-hooks.

## treefmt or prek

| Backend | Always-on (defaults) | Role |
| --- | --- | --- |
| treefmt | `nixfmt`, `statix`, `deadnix`, `nixf-diagnose`, `shellcheck`, `yamlfmt`, `typos`, `actionlint`, `taplo` | Format / lint files through one `treefmt` config and one git-hooks entry (`treefmt`) |
| treefmt (off) | `shfmt` | Shell formatter. Set `linters.shfmt.enable = true` to turn it on |
| prek | `commitlint`, `gitleaks`, `proselint`, `vale`, `harper`, `check-json`, `check-toml`, `taplo-lint`, `trim-trailing-whitespace`, `end-of-file-fixer`, `check-added-large-files`, `check-case-conflicts`, `check-merge-conflicts` | Commit-msg, secrets, prose, JSON/TOML syntax, hygiene |
| prek (off) | `lychee` | Link checker. Keep `lychee.toml` and the retry wrapper; set `linters.lychee.enable = true` to turn it on |

Toggle any of them with `linters.<name>.enable` in `devenv.local.nix` (or `devenv.nix`). The catalog and backends live in `stdlib/linters.nix`; the wiring is `modules/linters` (treefmt) and `modules/hooks/common.nix` (prek residual). Both modules ship through `stdlib.devenv.load`, so a consumer that imports only the loader gets `linters.*`, the same path this repository uses. Every package-backed catalog entry declares its nixpkgs package in `stdlib/linters.nix` (`package`); enabling it installs that package in the dev shell's `packages` so the CLI is directly on `PATH`, and disabling it drops the package. Entries that need no package (the hygiene fixers) add nothing; shared packages such as `taplo` (used by `taplo` and `taplo-lint`) are installed once. `trim-trailing-whitespace` and `end-of-file-fixer` skip `devenv.lock` so lock refreshes are not rewritten by the hygiene fixers. treefmt skips Copier answers files (`.copier-answers*.yml`, at any depth) because Copier owns them and `copier update` rewrites them; a fully custom `_answers_file` name is not covered.

`typos` checks spelling in text and file names and only reports findings: the commit fails with the file, line, word and suggestion, and the file stays staged. Accept a word (a package name, an identifier) in the project's `typos.toml`:

```toml
[default.extend-words]
acme = "acme"

[default.extend-identifiers]
acmeWidget = "acmeWidget"
```

`extend-words` covers the word wherever it appears, including inside code identifiers; `extend-identifiers` matches a complete identifier exactly (listing `acme` does not cover `acmeWidget`). typos discovers `typos.toml` upward from each checked file, so the file must live in the consuming project: the framework's own `typos.toml` does not reach a consumer's tree. `linters.typos.settings` cannot turn writing back on: setting `autoFix` there is a conflicting definition, and `autoFix` stays `false`.

`lychee` writes its link cache to `.lycheecache`. When `linters.lychee.enable = true`, directly or through the starter quality preset, `stdlib.gitignore` is enabled automatically and `devenv shell` writes the managed `.gitignore` section, including `.lycheecache` and the other enabled languages', services', tools' and presets' entries. The writer preserves content outside the managed section. Commit the updated `.gitignore` to share it. This applies to consumers using the Copier template or the flake pin through `stdlib.devenv.load`.

Whenever devenv generates `.pre-commit-config.yaml`, including when `lychee` is disabled, `stdlib.gitignore` is enabled automatically and `devenv shell` adds that file to the managed `.gitignore` section. If `git-hooks.configPath` changes the generated file's location, the ignore entry follows it. This applies to consumers using the Copier template or the flake pin through `stdlib.devenv.load`.

A consumer-maintained pre-commit configuration, such as a regular file already tracked by Git, stays tracked and unchanged, and the writer omits the generated ignore entry for it. If Git already tracks a generated symlink into the Nix store, run `git rm --cached .pre-commit-config.yaml` and commit that change to stop tracking it. Set `stdlib.gitignore.enable = false` to disable managed `.gitignore` updates, or add `"!.pre-commit-config.yaml"` to `stdlib.gitignore.extra` to keep only this file unignored.

Set `stdlib.gitignore.enable = false` to leave `.gitignore` unmanaged, or add `"!.lycheecache"` to `stdlib.gitignore.extra` to keep the cache unignored. `DEVENV_STDLIB_DRY_RUN=1` also prevents automatic writes. If the cache is already tracked, run `git rm --cached .lycheecache` and commit that change, because `.gitignore` applies only to untracked files.

`vale` and `harper` are opt-in prose linters (both provide `text.prose`, like `proselint`). The `docs.lint` preset enables them only when you set `presets.docs.lint.enable = true` and the project has docs; it does not supply their config. `vale` lints `*.md`, needs `.vale.ini` (with `StylesPath`) in the project root, and is only enabled by the preset when that file exists. `harper` runs `harper-cli lint` from the harper package and lints Markdown and MDX; harper's config file (`.harper.toml`) is read by `harper-ls`, not `harper-cli`, so a hook run uses harper's default rules. Add a project dictionary through the hook args, for example `git-hooks.hooks.harper.args = [ "--user-dict-path" ".harper-dictionary.txt" ];` (this repository does); without one harper-cli reads the user dictionary at `~/.config/harper-ls/dictionary.txt` (or its built-in word list when that file is absent).

`shfmt` formats `*.sh`, `*.bash` and `.envrc` files with two-space indentation, the treefmt-nix default. Change the style with `linters.shfmt.settings`: `indent_size = 4;`, or `useEditorConfig = true;` to take it from `.editorconfig`.

`nixf-diagnose` runs nixd's `nixf-tidy` checks with `--auto-fix`, so the hook rewrites fixable findings (such as a needless `builtins.` prefix) and fails on the rest. It ignores `sema-primop-unknown` by default because nixf does not know experimental builtins such as `builtins.getFlake`. Add more diagnostic IDs with `linters.nixf-diagnose.settings.ignore = [ "…" ];`.

## Vendored and generated content

`modules/lib/vendored-content.nix` defines the paths shared by `git-hooks.excludes` (including `proselint`, `vale` and `harper`), Vale's `--glob`, and treefmt's global excludes. These files come from upstream projects or are generated by agent tools, so linting or rewriting them would change content that the next install or update replaces.

| Path | Reason |
| --- | --- |
| `.<agent>/skills/` at the project root, such as `.agents/skills/`, `.cursor/skills/`, `.claude/skills/`, `.codex/skills/` and `.github/skills/` | Installed agent skills and skills generated by OpenSpec or Spec Kit. The pattern covers future agent integrations that use the same layout. |
| `stdlib.skills.root` | Custom relative directory where `skills:install` writes skills. |
| `.opencode/` | OpenCode commands and integration files generated by Spec Kit. |
| OpenSpec and Spec Kit commands under `.<agent>/{commands,command,prompts,agents,workflows,rules}/` | Generated `opsx/` directories and files named `opsx-*`, `speckit.*` or `speckit-*`. |
| `.specify/{scripts,templates,workflows,integrations}/` | Upstream Spec Kit scaffold. |
| `stdlib/gitignore/templates/` | Verbatim templates from github/gitignore. |

Project-owned prose remains checked, including `README.md`, `AGENTS.md`, `docs/`, `.cursor/rules/`, commands you write yourself, `.specify/memory/constitution.md`, `specs/` and `openspec/`. Repository-local skills stored inside an excluded skills directory, such as `.agents/skills/dura/`, share that directory's exclusion. For vendored content in any other location, add its path to `git-hooks.excludes` and `treefmt.config.settings.global.excludes`.

## Language formatters

Language-gated formatters are thin tool presets (`presets/<lang>/lint/…` → `tools/lang/…/linters/`). When a preset applies it enables treefmt programs that the single `treefmt` hook runs:

| `languages.*` | treefmt programs | Still on prek |
| --- | --- | --- |
| `rust` | `rustfmt` | `clippy` |
| `go` | `gofmt` | `golangci-lint` |
| `python` | `ruff-check`, `ruff-format` | `check-python`, `python-debug-statements`, `sort-requirements-txt`, `pyright` / `ty` |
| `javascript` or `typescript` | `prettier` (JS/TS globs only) | none |
| any of those | none | `debtmap` when its opt-in language preset is on (reads the generated `.debtmap.toml`) |

treefmt's rustfmt is the selected Rust toolchain's rustfmt (for a `rust-toolchain.toml`, the file's toolchain; nixpkgs rustfmt is the fallback) and agrees with `cargo fmt` when `supported.rust.edition` matches your crate edition; any consumer definition of `treefmt.config.programs.rustfmt.package` wins.

`devenv shell` writes `.debtmap.toml` (gitignored) from `languages.*` and `debtmap.*` once debtmap is enabled: the per-language preset (`presets.<lang>.debtmap.enable = true` for rust, python, javascript, typescript or go) opts in; without one, neither the file nor the `debtmap` prek hook is active. Override thresholds in `devenv.local.nix`; do not edit the generated file.

Two more language leaves are off until you turn them on:

- `presets.javascript.lint.biome.enable = true;` lints JavaScript and TypeScript with [Biome](https://biomejs.dev/linter/). It applies when either language is on and runs as a treefmt formatter entry named `biome-lint`. It lints only; formatting stays with Prettier. Biome runs from the project root and reads your `biome.json`, falling back to its recommended rules. Safe fixes are written to the files and any other finding fails the run.
- `presets.typescript.type.tsc.enable = true;` adds a `tsc` git hook that runs `tsc --noEmit --project .` when a TypeScript source or a `tsconfig*.json` file changes. It checks the project as a whole with the compiler `languages.typescript.enable` puts on PATH. `tsc` resolves imports as usual, so install the project's dependencies first (for npm, `languages.javascript.npm.install.enable = true;`). When `tsconfig.json` is not at the repository root, point the hook at it:

```nix
git-hooks.hooks.tsc.args = [ "--project" "web" ];
```

## Local and CI commands

```bash
# Format / lint every treefmt-backed program (writes fixes).
treefmt

# Check mode: fail if files would change, with verbose formatter logs.
treefmt --ci --verbose

# Full hook set: treefmt plus residual prek (commit-msg hooks need a commit).
prek run --all-files
```

The generated `treefmt` git-hooks / prek entry runs in check mode:

```text
treefmt --ci --verbose
```

It is pinned in `modules/linters` via `git-hooks.hooks.treefmt.args = [ "--ci" "--verbose" ]`, with `settings.fail-on-change` / `no-cache` left false because `--ci` already enables both. So `prek run --all-files` in CI fails when any treefmt-backed program would rewrite a file or exits non-zero without changing one (typos reports findings that way), and the log shows which formatter failed and why.

`ci.yml` runs **Lint (prek)** (`prek run --all-files`) before the unit, integration, and language-matrix jobs so formatting and static checks fail fast. That single run includes the `treefmt` hook plus residual checks. On pull requests, a failed run comments with the log and uploads `prek.log`; a later green run removes the comment. The ruleset required check is the real job name **Lint (prek)**.

Alongside hooks, enable `presets.ci.github_actions.anti-slop` and run `devenv tasks run ci:update-anti-slop` to refresh `pr-quality.yml`, then [peakoss/anti-slop](https://github.com/marketplace/actions/anti-slop) runs on `pull_request`. That check runs in GitHub Actions only (account age, PR description, spam signals, …), outside the local prek/treefmt suite. It is opt-in for consumers; this repository enables it through its project baseline bundle. See [CI](#ci-workflows).

`aletheore.yml` (preset `ci.github_actions.aletheore`; refresh with `devenv tasks run ci:update-aletheore`) runs [Aletheore](https://www.aletheore.com) ([Marketplace Action](https://github.com/marketplace/actions/aletheore)) on `pull_request`. That check is GitHub Actions only too (evidence-grounded secrets / vulnerability / layer diffs); paid Aletheore AIR plans are on [aletheore.com](https://www.aletheore.com).

Autofixes (including PRs from forks) are pushed by [pre-commit.ci lite](https://pre-commit.ci/lite.html), not by `GITHUB_TOKEN`. Install the [pre-commit-ci-lite](https://github.com/apps/pre-commit-ci-lite) GitHub App on the repository. The Action job only has `contents: read`; the App applies the diff from outside the runner, which is what lets [pre-commit.ci](https://pre-commit.ci/) write a fork branch. A fork `pull_request` workflow cannot do that itself: GitHub issues a read-only token and withholds repository secrets.

This repository also enables the `pinned-actions` hook (`modules/hooks/pinned-actions.nix`), which rejects GitHub Actions references that are not pinned to full commit SHAs. See [Pinned CI and release dependencies](#ci-pinned-ci-and-release-dependencies).

## Conventional Commits
Commit messages must follow [Conventional Commits](https://www.conventionalcommits.org/) (`feat:`, `fix:`, `docs:`, `ci:`, `test:`, `chore:`). The `commitlint` hook rejects other subjects. On push to `master` or `main`, CI runs [semantic-release](https://semantic-release.gitbook.io/semantic-release/) to version, tag, and publish a GitHub Release. Those tags are what consumers pin as `devenv-stdlib` by default once releases exist.

## Hook versions

`.pre-commit-config.yaml` is generated and gitignored; tool versions come from `devenv.lock` (`nixpkgs`, `git-hooks`, `treefmt-nix`), so `pre-commit autoupdate` and the weekly pre-commit.ci updates do not apply.

Refresh the hook framework locally with `devenv update git-hooks`. `update-lock.yml` runs that weekly (and on `workflow_dispatch`) and opens `chore: refresh the git-hooks lock`. It does not run a full `devenv update`, so the `nixpkgs` and `devenv` pins stay put. Bump formatters with `devenv update treefmt-nix` or an intentional `devenv update nixpkgs`.

Hook binaries that come from this project's nixpkgs (`nixfmt`, `lychee`, `ruff`, …) move only when you intentionally `devenv update nixpkgs`. `debtmap` is a separate non-Nix catalog pin (mise or Nix promotion).

## Linked worktrees

Git keeps one hooks directory shared by every linked worktree, and the installed hook embeds the absolute `.pre-commit-config.yaml` path of whichever worktree entered `devenv shell` last. A commit from another worktree then runs that worktree's hook configuration, and removing that worktree leaves the hook pointing at a deleted file, so commits fail. Until devenv's git-hooks integration fixes this, if `core.hooksPath` is not already set, give each linked worktree its own hooks directory (Git with `git config --worktree` support, 2.20 or newer; non-bare repository):

```bash
# once per repository: every worktree is affected
git config extensions.worktreeConfig true
# in the main worktree: move core.worktree (and core.bare, if set) to its config.worktree
git config --worktree core.worktree "$(git rev-parse --show-toplevel)"
git config --unset core.worktree
# repeat both lines for core.bare if the shared config sets it
# in each linked worktree
git config --worktree core.hooksPath "$(git rev-parse --absolute-git-dir)/hooks"
# then re-enter the shell from that worktree
```

- The main worktree is a no-op here and stays exposed until every linked worktree is isolated: any linked worktree's shell entry still rewrites the shared hook.
- With the extension on, `core.bare` and `core.worktree` are read per worktree, so a value left in the shared config starts applying to every linked worktree (it was ignored there before). That is why the commands move those keys into the main worktree's `config.worktree` and unset them from the shared config, instead of only copying them.
- The new hooks directory starts empty. Only the prek hooks that `devenv shell` installs and this project's `reference-transaction` hook are reinstalled; where another tool's hooks (Entire's, for example) must fire from the shared directory, do not apply this workaround.
- The absolute path breaks if the repository is moved; git then runs no hooks silently.

## Tag guard

Git has no `pre-tag` hook. `hooks/reference-transaction` runs the test suite when a tag is created or force-moved; `enterShell` installs it into `$(git rev-parse --git-path hooks)`. `DEVENV_SKIP_TAG_TESTS=1 git tag ...` bypasses the check. The hook is a no-op when `CI` or `GITHUB_ACTIONS` is set, so semantic-release can tag from GitHub Actions.
