# Consume the package

The preferred way to start and update a devenv-stdlib project is the [Copier](https://copier.readthedocs.io/en/stable) template in [devenv-stdlib-template](https://github.com/devenv-stdlib/devenv-stdlib-template). It renders the consumer files, and `copier update` keeps them in sync as the library structure evolves. Hand-pinned trees still work: this repository publishes **devenv-stdlib** as a Nix flake, and consumers pin it as a flake input.

## Start from the template

`copier` is on PATH inside this repository's `devenv shell` (see [Bootstrap](#bootstrap)); the generated project's shell does not carry it. Run it from a checkout of devenv-stdlib, or install Copier on the host (`pipx install copier` or `uv tool install copier`), from the parent directory of the project you want to create:

```bash
copier copy gh:devenv-stdlib/devenv-stdlib-template my-project \
  -d stdlib_ref=<tag-or-sha>
cd my-project
git init --object-format=sha256
git add .
git commit -m "chore: scaffold from template"
devenv shell   # first entry resolves the inputs and writes devenv.lock
```

Copier asks the project questions, writes the answers to `.copier-answers.yml`, and renders the consumer tree. The template defaults `stdlib_ref` to `main`; pass a release tag or a commit SHA as above, the same rule as the hand pin below, so the project starts on a locked revision instead of a moving ref. Commit the scaffold before the first `devenv shell`, then commit the `devenv.lock` it writes: `copier update` reads `.copier-answers.yml` and refuses a destination that is not a git repository with a clean tree.

## Git object format

New projects created with the Copier template or with a hand-written flake pin use SHA-256 for Git objects. If you initialize Git before entering the development shell, run `git init --object-format=sha256`. Otherwise, the first `devenv shell`, `skills:update`, or successful `skills:install` initializes the project with SHA-256. Check the result with `git rev-parse --show-object-format`.

Existing repositories retain their object format, history, index, and configuration. This includes SHA-1 repositories, linked worktrees, and projects inside a parent repository. If your hosting service requires SHA-1, initialize or clone the repository with SHA-1 before entering the development shell.

## Pin the package by hand

Without the template, write the pin yourself. For a new project, you can initialize Git first with `git init --object-format=sha256`; otherwise, the first `devenv shell` does it (see [Git object format](#apply-git-object-format)).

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

## Updates

In a project created from the template, run `copier update` to pull in the current template structure:

```bash
copier update        # re-render from the template, keeping your answers and local diff
copier check-update  # report whether a newer template version or commit exists
```

For SHA-256 projects, run `copier update` inside this repository's `devenv shell`, or use Copier 9.19.2 or later on the host. Earlier Copier releases create SHA-1 temporary repositories during updates, which cannot read SHA-256 objects.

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

Files Home Manager already wrote to your machine stay until you remove them. To keep the 1.x profile, add a second flake input pinned to `v1.0.1` and use its `homeConfigurations` from there.

Within 2.x: a tool ref passed to a preset in `tools` now carries only the reserved `_ref` payload, not the old top-level `_type`/`path`/`name`/`tasks` fields (those were experimental and undocumented). A preset that read `tools.<…>.path`, `.name` or `.tasks` must pass the ref to `exportTasks` instead; `_ref` is internal. A ref with no path fails with a message that names the payload.

Per-tag bump notes for consumers stay on [#205](https://github.com/devenv-stdlib/devenv-stdlib/issues/205); this table is the 2.0 contract change set.
