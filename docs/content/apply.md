# Consume the package

The preferred way to start and update a devenv-stdlib project is the [Copier](https://copier.readthedocs.io/en/stable) template in [devenv-stdlib-template](https://github.com/devenv-stdlib/devenv-stdlib-template). It renders the consumer files, and `copier update` keeps them in sync as the library structure evolves. Hand-pinned trees still work: this repository publishes **devenv-stdlib** as a Nix flake, and consumers pin it as a flake input.

## Start from the template

`copier` is on PATH inside this repository's `devenv shell` (see [Bootstrap](#bootstrap)); the generated project's shell does not carry it. Run it from a checkout of devenv-stdlib, or install Copier on the host (`pipx install copier` or `uv tool install copier`), from the parent directory of the project you want to create:

```bash
copier copy gh:devenv-stdlib/devenv-stdlib-template my-project \
  -d stdlib_ref=<tag-or-sha>
cd my-project
git init
git add .
git commit -m "chore: scaffold from template"
devenv shell   # first entry resolves the inputs and writes devenv.lock
```

Copier asks the project questions, writes the answers to `.copier-answers.yml`, and renders the consumer tree. The template defaults `stdlib_ref` to `main`; pass a release tag or a commit SHA as above, the same rule as the hand pin below, so the project starts on a locked revision instead of a moving ref. Commit the scaffold before the first `devenv shell`, then commit the `devenv.lock` it writes: `copier update` reads `.copier-answers.yml` and refuses a destination that is not a git repository with a clean tree.

## Pin the package by hand

Without the template, write the pin yourself:

```yaml
# devenv.yaml (see consumer-devenv.yaml.example)
inputs:
  devenv-stdlib:
    url: github:devenv-stdlib/devenv-stdlib/<tag-or-sha>
  nixpkgs:
    follows: devenv-stdlib/nixpkgs
imports:
  - ./devenv.nix
```

```nix
# devenv.nix (see consumer-devenv.nix.example)
{ inputs, ... }:
{
  imports = [
    # Empty load is the framework catalog alone. Add presets/tools only after
    # those directories exist; a missing presets path fails evaluation.
    (inputs.devenv-stdlib.lib.devenv.load { })
  ];
}
```

When you have local composition, pass `presets = [ ./presets ];` and optional `tools = [ ./tools ];` as in `consumer-devenv.nix.example` (create the directories first). If your own presets cover obligation ids the pin does not ship, register them in the same call: `obligations = [ { id = "acme.license"; } ];` (see [Obligations](#stdlib-obligations)).

`<tag-or-sha>` is a Git tag from semantic-release once tags exist, or a commit SHA. Lock the pin in the consumer's `devenv.lock`, and in the optional `flake.lock` if you keep a separate flake (`consumer-flake.nix.example`).

`outputs.lib` is the framework attrset (`mkTool`, `devenv.load`, `version`, `apiVersion`), and the only flake output. The pin does not publish a `devenvModules` output; `devenvModules` is an optional `devenv.load` argument that takes your devenv input (see [Loaders](#stdlib-loaders)). Preset helpers live in `stdlib/preset.nix` on the same pin. See [Standard library](#stdlib).

## Minimal consumer layout

| Piece | Where it comes from |
| --- | --- |
| Framework API | `inputs.devenv-stdlib.lib` |
| devenv entry | Your `devenv.nix` imports the load result (`consumer-devenv.nix.example`, including `devenv.latestVersion = "2.4.0"`) |
| devenv inputs | Your `devenv.yaml` (`consumer-devenv.yaml.example`: pin, `nixpkgs-python`, `rust-overlay`, `allowUnfree`, …). Import `./devenv.nix` only; do not import the pin tree with `flake: false` |
| Optional flake | `consumer-flake.nix.example`: pin plus `nixpkgs.follows`; the shell entry lives in `devenv.nix` |
| Framework presets and tools | Built into the module that `load` returns. Do not pass or copy them |
| Your composition | Local `presets/<category>/` (for example a bundle at `presets/acme/baseline.nix` that `includes` framework presets) and an optional local `tools/` |
| Starter (optional) | Copy `examples/starter-presets/starter/` to `presets/starter/`, then set `presets.starter.baseline.enable = true` |
| Language options | Local `devenv.local.nix` (start from `devenv.local.nix.example`) |

The consumer has one nixpkgs input to follow: the pin's. No copied `modules/` or `presets/cache/` tree is needed.

Enable languages and version bounds in **your** `devenv.local.nix`; a hand-pinned tree has no questionnaire. Copy patterns from `devenv.local.nix.example`.

Nothing auto-enables. Evaluation fails closed until every applicable [obligation](#stdlib-obligations) is met, named under `stdlib.policy.*.providedBy`, or waived with a non-empty reason. The starter bundle covers all 35 ids when every language family is on. Softening is explicit and opt-in (`stdlib.policy.strict`, per-family `mode` / `strict`, `graceUntil`); see [Policy](#stdlib-policy).

Optional Brave / Firecrawl keys stay in SecretSpec or a gitignored `.env`; this dogfood checkout uses the dotenv provider.

### Consumer inputs

The complete `devenv.yaml` is in [`consumer-devenv.yaml.example`](https://github.com/devenv-stdlib/devenv-stdlib/blob/main/consumer-devenv.yaml.example). Copy it to `devenv.yaml`, copy `consumer-devenv.nix.example` to `devenv.nix`, and replace `<tag-or-sha>` with the revision you want. Copier renders the same inputs for the languages you select.

| Input or setting | Purpose |
| --- | --- |
| `devenv-stdlib` | The devenv-stdlib flake. Your `devenv.nix` imports `inputs.devenv-stdlib.lib.devenv.load` |
| `nixpkgs` | Follows `devenv-stdlib/nixpkgs`, so your project and the framework use the same packages |
| `devenv` | The devenv modules revision the pin was tested against |
| `git-hooks`, `treefmt-nix` | Git hooks, formatters, and linters |
| `nixpkgs-python` | Needed when `languages.python.version` is set, locally and in CI |
| `rust-overlay` | Needed for Rust channels other than nixpkgs, such as stable, beta, and nightly matrix cells |
| `nix-log` | Backend for `stdlib.log`; tools and presets call `stdlib.log` |
| `allowUnfree: true` | Optional. Uncomment it when a package needs unfree nixpkgs |
| `require_version: true` | Requires the devenv CLI to match the modules version |

Remove optional inputs your project does not need.

## Consumer defaults

These defaults apply to projects created from the Copier template and to hand-pinned projects that import `lib.devenv.load`. Importing devenv-stdlib also applies its category and policy model.

| Behavior | Consumer default |
| --- | --- |
| Languages, tools, and presets | The framework leaves languages, tools, catalog linters, and presets off unless a declaration sets `defaultEnable = true`. The Copier template enables the languages you select and, if you choose it, the starter bundle |
| Obligations | `stdlib.policy.strict = true`: evaluation fails until every applicable obligation is covered, marked `providedBy`, or waived with a reason. See [Policy](#stdlib-policy) |
| Nix packages | Your nixpkgs follows the framework pin. The examples leave unfree packages disabled unless you set `allowUnfree: true` |
| Supported hosts | Ubuntu 26.04 and 24.04 LTS, on x86_64 or aarch64. The default CI language matrix uses x86_64 runners; pass `arches` to `versions.languageMatrixPlan` to include aarch64. See [CI and tests](#ci) |
| Git rerere | `lib.devenv.load` leaves `rerere.enabled` and `rerere.autoupdate` unchanged. The publisher checkout's own `devenv.nix` sets both to `true` in its local git config on shell entry |
| Docker | `lib.devenv.load` leaves `DOCKER_HOST` unchanged. The publisher checkout's own `devenv.nix` sets local Docker by default to the rootless socket `unix://$XDG_RUNTIME_DIR/docker.sock` (or `/run/user/$(id -u)/docker.sock`), preserves an existing `DOCKER_HOST`, and leaves it unset in CI |
| Status report | `stdlib.report.enable` and `stdlib.report.enterShell` are `true` |
| Category warnings | `stdlib.categories.warnings.enable = true` and `stdlib.categories.warnings.strict = false`; unused categories produce warnings |
| Generated files | `devenv shell` reports stale tracked generated files. Run `devenv tasks run stdlib:update-generated` to write them. The managed `.gitignore` section (`stdlib.gitignore.enable`) is off |
| Assertions that run commands | `stdlib.assert.exec.enable = false`. Enable it locally or set `STDLIB_ASSERT_EXEC_ENABLE=1` to run command checks and `minVersion` probes |
| Skills and VCS merge driver | No skills are required (`stdlib.skills.require` and `stdlib.skills.requirePacks` are empty). `stdlib.vcs.weave.enable = false` |
| Language tooling | `pythonTypeChecker = "pyright"`, `python.extensionToolchain = false`, and `typescript.bundler = null`. Each enabled language needs `supported.<lang>.min`; see [Languages and versions](#languages) |

To use the same Git and Docker settings in your consumer project, add this to your `devenv.nix`:

```nix
{
  enterShell = ''
    if git rev-parse --git-dir >/dev/null 2>&1; then
      git config --local rerere.enabled true
      git config --local rerere.autoupdate true
    fi
    if [ -z "''${DOCKER_HOST:-}" ] && [ -z "''${CI:-}" ] && [ -z "''${GITHUB_ACTIONS:-}" ]; then
      export DOCKER_HOST="unix://''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/docker.sock"
    fi
  '';
}
```

## Updates

In a project created from the template, run `copier update` to pull in the current template structure:

```bash
copier update        # re-render from the template, keeping your answers and local diff
copier check-update  # report whether a newer template version or commit exists
```

Keep the git working tree clean before updating: Copier replays your changes on top of the new render and stops on conflicts. Review the result, resolve conflicts, and commit. The template repo documents its flags; see [devenv-stdlib-template](https://github.com/devenv-stdlib/devenv-stdlib-template).

The framework pin moves with the usual devenv commands, in template and hand-pinned trees alike:

| What you type | Who owns it | What it does |
| --- | --- | --- |
| `devenv update devenv-stdlib` | devenv CLI | Moves the framework pin in `devenv.lock` (canonical yaml input). To select another fixed tag or SHA, edit the URL in `devenv.yaml` first, then run the update |
| `devenv update` | devenv CLI | Refreshes flake inputs in `devenv.lock`, including `devenv-stdlib` when present |
| `nix flake update devenv-stdlib` | Nix | Only if you keep an optional separate flake (`consumer-flake.nix.example`); updates that `flake.lock` and leaves `devenv.lock` untouched |
| `update` | our devenv **script** | In a consumer tree without `includes/update/`: `devenv update`, then `catalog.local.toml`, then `update.local.sh`. In this publisher checkout: refresh shipped non-Nix pins only |

Bump the `devenv-stdlib` input when you want newer debtmap or Aletheore pins, or newer framework presets. Do not vendor those pins from this repo into your tree and edit them by hand.

After a pin or lock change, re-enter `devenv shell` (or run `direnv reload`).

## Migrating from 1.x

This section describes the upcoming 2.0 changes on `main`. The latest published release is v1.0.1.

The package is devenv-only. It no longer installs or updates anything outside the project shell.

| 1.x | Now |
| --- | --- |
| `homeConfigurations.developer` and the `den*` flake outputs | Removed. The only flake output is `lib`. |
| `inputs.devenv-stdlib.stdlib` | Removed. Read `inputs.devenv-stdlib.lib`; it is the same attrset. |
| `import "${inputs.devenv-stdlib}/packaging/den-outputs.nix"` | Removed. Call `inputs.devenv-stdlib.lib.devenv.load` with your own `presets` and `tools` directories. |
| Flake inputs `home-manager`, `den`, `import-tree`, `nixvim` to follow | Drop them. Only `nixpkgs` is left to follow. |
| `home-switch` and `home.local.nix` | Removed. `devenv.local.nix` is unchanged. |
| `stdlib.den.load`, `mkTool.apply`, `homeManager` tool payloads | Removed. `project` payloads and thin presets are unchanged. |
| `load { presets = [ "${pin}/presets/python" … ]; tools = [ "${pin}/tools" ]; }`, or `load [ … ]`, returning a list of modules | `load { presets = [ ./presets ]; tools = [ ./tools ]; }` returns one module, with the framework catalog built in. Pass only your own directories; `presets` directories hold one directory per category. Import the result from `devenv.nix` as one module. |
| Pinning the package with `flake: false` and `imports: [ devenv-stdlib ]` | Unsupported. That pulls the dogfood `devenv.nix`. Pin as a flake input and import the load result from your own `devenv.nix`. |
| A tool file written as a devenv module that calls `mkTool.nixLeaf`, `mkTool.binaryLeaf` or `mkTool.applyLocal` | A tool file returns a declaration, and `install.kind` supplies what the two helpers did. `mkTool.nixLeaf` and `mkTool.binaryLeaf` are removed. See [Standard library](#stdlib). |
| `mkTool.mkRef`, `mkTool.refsFromPaths` | Removed. A preset gets tool refs from its `tools` argument. |
| A preset field the loader does not know, which was ignored | An error. Fix the spelling or remove the field. A leftover `name` field goes; the file location names the preset. |
| `includes` in a preset, which was read by no code | Works: a preset that applies turns on the presets it includes. |
| `.serena/project.yml` written on every shell entry; `presets.<lang>.serena`; `stdlib.lang.<lang>.serena`; `project.serenaLanguageServers` | Replaced. Enable `presets.mcp.serena` to write `.serena/project.yml` from `tools.serena.*` (see [Tools and CLI](#tools)); `project.serenaLanguageServers` is a helper again. Nothing is written unless the preset is on. Setting the removed per-language options fails evaluation. |
| `presets.ide.*`, `presets.terminal.*`, `presets.host.*`, `presets.cache.<name>.scope` | Removed. Setting them fails evaluation. |
| `stdlib.ideExt` | Removed, with no replacement. Build an editor extension in your own tree with `pkgs.vscode-utils.extensionFromVscodeMarketplace`. |
| Global tools: Cursor, VS Code, Neovim, nano, Bash, Zsh, Atuin, Starship, Alacritty, Warp, Zellij, and the Cursor MCP stack | Removed. Install them with your own tooling. |
| `setup.sh` applied the Home Manager profile | `setup.sh` only bootstraps Nix, devenv and Cachix. |
| Catalog linters and most presets on by default | Off by default. Turn each on, or copy `examples/starter-presets/starter/` to `presets/starter/`. |
| Uncovered obligations were silent | Evaluation fails until each applicable id is covered, `providedBy`, or waived (`stdlib.policy.<family>.<capability>`). |
| `defaultEnable` on a leaf | Absent → off. An explicit `defaultEnable = true` still defaults that leaf on; remove or set `false` for fully explicit enablement. |
| Importing the pin's `modules/debtmap`, `modules/linters` or `modules/hooks/common.nix` by path | Unsupported. `lib.devenv.load` returns the one module that declares `linters.*`, `debtmap.*` and `stdlib.policy.*`; import its result from your `devenv.nix`. |
| `lib.terminal`, `lib.shell`, `stdlib/preset.nix` `mkPreset` | Removed. Use project tool declarations and thin preset declarations; see [Standard library](#stdlib). |
| `presets.<lang>.ide`, `cursor-sync-extensions`, `vscode-sync-extensions`, IDE settings tasks | Removed. Manage editor extensions and `.vscode` files in your project. |
| `lib.categoryPolicy`, `lib.categoryWarnings` | `lib.categories.policy`, `lib.categories.warnings`. |
| `stdlib.categoryPolicies`, `stdlib.categoryWarnings` options | `stdlib.categories.policies`, `stdlib.categories.warnings`. |
| `mcp.code`, `mcp.docs`, `mcp.git`, `mcp.web` categories | Removed. Move custom tools in those categories to another category, such as `mcp`. |
| Custom presets with unknown `categoryPolicy` ids, malformed `requires`, or dots in file-name segments | Evaluation fails. Use an existing policy id or `categoryPolicy = false`, write `requires` as `{ assertion; message; }`, and put nested presets in directories. |
| Two enabled tools in an exclusive category | Evaluation fails. Keep at most one enabled; see [Category cardinality](#stdlib-category-cardinality). |
| Runner ids `ubuntu-lts-prev`, `ubuntu-lts-curr`, `ubuntu-lts-prev-aarch64`, `ubuntu-lts-curr-aarch64` | `ubuntu-2404-x86_64`, `ubuntu-2604-x86_64`, `ubuntu-2404-aarch64`, `ubuntu-2604-aarch64`. The GitHub Actions runner labels remain `ubuntu-24.04` and `ubuntu-26.04`. |
| `stdlib.generated` entries with absolute paths, `..`, or duplicate paths | Evaluation fails. Use unique relative paths and supply `source` for copy entries. |
| Shipped non-Nix catalog entries for user-scope tools | Removed user-scope entries. Install those tools separately; Serena is available as the opt-in `presets.mcp.serena`. |

Files Home Manager already wrote to your machine stay until you remove them. To keep the 1.x profile, add a second flake input pinned to `v1.0.1` and use its `homeConfigurations` from there.

Also in the upcoming 2.0: a tool ref passed to a preset in `tools` now carries only the reserved `_ref` payload, not the old top-level `_type`/`path`/`name`/`tasks` fields (those were experimental and undocumented). A preset that read `tools.<…>.path`, `.name` or `.tasks` must pass the ref to `exportTasks` instead; `_ref` is internal. A ref with no path fails with a message that names the payload.

### Direct helper imports

If your project imported helper files from the pin by path, use the corresponding `lib` attribute where it exists:

| v1.x path | Current location |
| --- | --- |
| `modules/lib/project.nix` | `lib.project` (`stdlib/project.nix`) |
| `modules/languages/versions-lib.nix` | `lib.versions` (`stdlib/versions.nix`) |
| `modules/debtmap/lib.nix` | `lib.debtmap` (`stdlib/debtmap.nix`) |
| `modules/non-nix/lib.nix` | `lib.catalog` (`stdlib/catalog.nix`) |
| `home/terminal-lib.nix` | Removed, along with `lib.terminal`. |
| `home/ides/ext-lib.nix` | Removed, along with `lib.ideExt`. |

`lib.harness` and the `harness` category remain available.

### Upgrade procedure for 2.0

1. Commit your current consumer configuration so you can compare changes.
2. For a Copier project, run `copier update -d stdlib_ref=<tag-or-sha>` after 2.0 is published. For a hand-pinned project, point `devenv-stdlib` at the new revision and update `devenv.yaml` and `devenv.nix` using the consumer examples. Remove the old `home-manager`, `den`, `import-tree`, and `nixvim` follows from your optional flake.
3. Move custom presets into category directories, rewrite custom tools as declarations, and enable the presets and linters you need or copy the starter bundle.
4. Run `devenv update devenv-stdlib`. If you also keep a consumer `flake.lock`, run `nix flake update devenv-stdlib`.
5. Run `devenv shell`, resolve any open obligations, and regenerate tracked files with `devenv tasks run stdlib:update-generated`. Run `devenv test`, review the changes, and commit them with the lockfiles.

Before 2.0 is published, use a commit SHA to try these changes.

## Release migration notes

When bumping a fixed tag or commit, edit the `devenv-stdlib` URL in `devenv.yaml` and in your optional `flake.nix`, then update the corresponding lockfiles as described in [Updates](#apply-updates). Copier projects can run `copier update`; pass `-d stdlib_ref=<tag-or-sha>` to select a specific revision.

### v1.0.0

[v1.0.0](https://github.com/devenv-stdlib/devenv-stdlib/releases/tag/v1.0.0) (2026-10-11) is the first tagged release, so there is no earlier release to migrate from. Its consumer entry was the [v1.0.0 consumer flake example](https://github.com/devenv-stdlib/devenv-stdlib/blob/v1.0.0/consumer-flake.nix.example): pin `github:devenv-stdlib/devenv-stdlib/v1.0.0`, follow the pin's `nixpkgs`, `home-manager`, `den`, `import-tree`, and `nixvim` inputs, and import `packaging/den-outputs.nix`. Loaders took a list of directories, including the pin's `presets/` directory. This release included the Home Manager layer.

For a new project, use the current [consumer examples](#apply-pin-the-package-by-hand) with a revision that supports them, or follow the v1.0.0 example if you need that release.

### v1.0.1

[v1.0.1](https://github.com/devenv-stdlib/devenv-stdlib/releases/tag/v1.0.1) (2026-10-11) has no breaking changes from v1.0.0. It moved the documentation site to [devenv-stdlib.github.io/devenv-stdlib](https://devenv-stdlib.github.io/devenv-stdlib/) and updated the project's name and documentation links.

To upgrade from v1.0.0, change the pin to `github:devenv-stdlib/devenv-stdlib/v1.0.1`, update `flake.lock` (and `devenv.lock` if it also pins devenv-stdlib), and re-enter `devenv shell`. Replace any bookmarks or links to `https://devenv4monorepo.github.io/` with the new documentation URL. Consumer inputs, loader calls, and Home Manager configuration stay the same. See the [v1.0.0 to v1.0.1 comparison](https://github.com/devenv-stdlib/devenv-stdlib/compare/v1.0.0...v1.0.1).

### Upcoming 2.0

2.0 has not been released. Upgrading from either v1.0.0 or v1.0.1 requires the changes in [Migrating from 1.x](#apply-migrating-from-1-x). The current `main` branch still records version `1.0.1` in `stdlib/version.nix`; the release will update it to 2.0.0 and `lib.apiVersion` will become `"2"`.
