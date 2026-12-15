# AGENTS

<!-- lane:protocol -->
## Context memory

The steps below assume the `lane` CLI is on PATH. In a fresh checkout or sandbox where it is unavailable, every step still completes through the fallback in parentheses:

- Before editing a file, read `.lane/memory/<path>/` if it exists, or run `lane why <path>` (without lane: read `.lane/memory/<path>/` directly when it exists, skip `lane why`, and also read the notes in recent commit messages and the PR description).
- Record non-obvious findings with `lane note add <path> -a <anchor> "..."` (without lane: write them in the commit message or PR description, where the next contributor will read them).
- Do not edit `.lane/` by hand; landing manages it.
- Land with `lane merge`, or `lane push` where trunk is protected, then `lane prune` once it merges (without lane: commit and push the branch; where trunk is protected, open a PR with `gh pr create` instead of pushing to trunk).
- Detailed workflow lives in `.agents/skills/devenv-stdlib/lane/SKILL.md`; run `devenv tasks run skills:install` if it is absent (without lane: the skill stays absent, and the summary above is the whole protocol - proceed with the plain git steps).
<!-- /lane:protocol -->

## Processes

After entering `devenv shell`, run `devenv up` so the project's processes
(daemons, including the devenv tasks MCP server) start in the background.

## devenv tasks MCP

`devenv up` runs `devenv-tasks-mcp`, an HTTP MCP server (default
http://127.0.0.1:8765/mcp). It exposes every devenv task as an MCP tool: the
tool name is the task name sanitized to MCP's naming rules and each tool keeps
the task's own description. The tool list is reconciled automatically when
tasks change, so it always matches `devenv.nix`.

Use these MCP tools to drive the project (builds, tests, lint, generation,
installs) instead of invoking `devenv tasks run` manually. Each tool takes an
optional `mode` argument (`before`, `single`, `after`, `all`; default
`before`) selecting how much of the task's dependency chain runs.
