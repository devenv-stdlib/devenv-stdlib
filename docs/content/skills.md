# Agent skills

An agent skill is instruction text (`SKILL.md` plus supporting files) that an agent loads on demand: only its name and description sit in context until the agent decides it is relevant. Skills are a first-class stdlib entity beside tools and presets: declarations are validated, a lock pins the sources, and devenv tasks install and update the tree. Tools may require skills.

## Layout

| What | Where |
| --- | --- |
| Declarations | Any directory passed to `stdlib.devenv.load` as `skills = [ ./skills ]` |
| Lock | `skills.lock.json`, relative to the project root (override with `stdlib.skills.lockFile`) |
| Installed tree | `.agents/skills/<namespace>/<name>/`, relative to the project root (override with `stdlib.skills.root`) |

A declaration file may return one skill declaration, a list of them, or a function of `lib` (and `stdlib`) returning either. Group declarations by source repository.

The namespace is one directory level and defaults to the source owner, lowercased. The Vercel [skills CLI](https://github.com/vercel-labs/skills) installs flat `<name>/` directories and cannot namespace, so this framework installs the tree itself into `<namespace>/<name>/`, grouping skills by source. Agents key a skill by its leaf directory name, so leaf names must still be globally unique: the catalog rejects a duplicate rather than letting one shadow the other.

Git hooks, prose linters and treefmt skip the installed tree, including a custom `stdlib.skills.root`, as well as skills and commands generated for agent integrations. See [vendored and generated content](#hooks-vendored-and-generated-content) for the full list.

## Declaring a skill

```nix
# skills/acme-skills.nix
let
  defaults = {
    source = "acme/skills";
    defaultEnable = true;
  };
in
[
  (defaults // { name = "writing-plans"; path = "skills/writing-plans"; })
]
```

| Field | Meaning |
| --- | --- |
| `name` | Required. Identity and leaf directory name: one path segment (`A-Z a-z 0-9 . _ -`). Not `root`, `lockFile`, `require` or `requirePacks`. |
| `source` | Required. `owner/repo` GitHub shorthand or a git URL. The lock keys sources by this string. |
| `path` | Required. Directory inside the source that holds `SKILL.md` (`.` for the repository root). Relative, no `..`. |
| `namespace` | Optional. One directory level, default the source owner. Lowercased and sanitized. |
| `description` | Optional text added to the enable option. |
| `defaultEnable` | Optional bool (default `false`): the `skills.<name>.enable` default. |

Each declaration adds a `skills.<name>.enable` option (the generic `skills` namespace: a consumer that already has its own `skills` option shares it, so leaf names must not collide). The install task materializes the enabled ones.

## Recommended skills

`stdlib.devenv.load` ships a small list of recommended skills, declared in `stdlib/skills/recommended.nix` and pinned in `stdlib/skills/lock.json`. They are off until the consumer enables them. This works both in projects created from the Copier template and in hand-configured trees that pin the flake ([Apply](#apply)).

| Skill | Purpose |
| --- | --- |
| `devenv-setup` | Set up devenv-stdlib in a repository |
| `devenv-languages` | Enable and configure language toolchains |
| `devenv-troubleshooting` | Diagnose devenv evaluation errors |
| `tdd` | Develop features and fixes test-first |
| `code-review` | Review changes against coding standards and the specification |
| `verification-before-completion` | Verify results before claiming completion |

```nix
imports = [
  (inputs.devenv-stdlib.lib.devenv.load {
    skills = [ ./skills ]; # optional: your own skill declarations
  })
];

stdlib.skills.recommended.enable = true;
skills.tdd.enable = false; # optional: leave out one recommended skill
```

```bash
devenv tasks run skills:install
```

You can also enable a single recommended skill, for example `skills.code-review.enable = true`. A consumer declaration with the same leaf name replaces the recommended skill, including its default enablement.

The first `skills:install` copies the shipped pins of enabled recommended skills into the project's `skills.lock.json`, creating that file if needed, and records them after a successful installation. Commit the lock. Existing project pins are preserved. If the project already pins the same source to a different revision, installation stops with an error: run `skills:update` to align that source at upstream `HEAD`, or declare your own version of the skill.

The skills tasks are available when the project declares its own skills, enables a shipped skill, or has a shipped skill recorded in its lock.

## Optional product management plugins

devenv-stdlib also ships the product management plugins from [phuryn/pm-skills](https://github.com/phuryn/pm-skills) (MIT). All of these plugins are off by default, including when `stdlib.skills.recommended.enable` is true. Enable only the plugins a project needs:

```nix
stdlib.skills.plugins.pm-ai-shipping.enable = true;
skills.pricing-strategy.enable = true; # or enable an individual skill
```

Then run `devenv tasks run skills:install`. The plugins use the same shipped lock as the recommended skills. They are optional and are not part of the recommended list, so the recommended-skills audit does not cover them; review them before enabling them.

| Plugin (`stdlib.skills.plugins.<plugin>.enable`) | Skills |
| --- | --- |
| `pm-product-discovery` | `analyze-feature-requests`, `brainstorm-experiments-existing`, `brainstorm-experiments-new`, `brainstorm-ideas-existing`, `brainstorm-ideas-new`, `identify-assumptions-existing`, `identify-assumptions-new`, `interview-script`, `metrics-dashboard`, `opportunity-solution-tree`, `prioritize-assumptions`, `prioritize-features`, `summarize-interview` |
| `pm-product-strategy` | `ansoff-matrix`, `business-model`, `lean-canvas`, `monetization-strategy`, `pestle-analysis`, `porters-five-forces`, `pricing-strategy`, `product-strategy`, `product-vision`, `startup-canvas`, `swot-analysis`, `value-proposition` |
| `pm-execution` | `brainstorm-okrs`, `create-prd`, `dummy-dataset`, `job-stories`, `live-polls`, `live-qa`, `outcome-roadmap`, `pre-mortem`, `prioritization-frameworks`, `release-notes`, `retro`, `sprint-plan`, `stakeholder-map`, `strategy-red-team`, `summarize-meeting`, `test-scenarios`, `user-stories`, `wwas` |
| `pm-market-research` | `competitor-analysis`, `customer-journey-map`, `market-segments`, `market-sizing`, `sentiment-analysis`, `survey-design`, `user-personas`, `user-segmentation` |
| `pm-data-analytics` | `ab-test-analysis`, `cohort-analysis`, `sql-queries` |
| `pm-go-to-market` | `beachhead-segment`, `competitive-battlecard`, `growth-loops`, `gtm-motions`, `gtm-strategy`, `ideal-customer-profile` |
| `pm-marketing-growth` | `marketing-ideas`, `north-star-metric`, `positioning-ideas`, `product-name`, `value-prop-statements` |
| `pm-toolkit` | `draft-nda`, `grammar-check`, `privacy-policy`, `review-resume` |
| `pm-ai-shipping` | `pm-code-review`, `derive-tests`, `document-app`, `independent-review`, `intended-vs-implemented`, `release-gate`, `ship-check`, `shipping-artifacts`, `static-audit`, `test-harness` |

Upstream moved the AI shipping skills to [phuryn/product-engineering](https://github.com/phuryn/product-engineering) (MIT), so `pm-ai-shipping` installs the complete current plugin from that repository. Its `code-review` skill installs as `pm-code-review`, preserving the upstream files and their hashes; the existing `code-review` skill remains the one from mattpocock/skills. The renamed skill's frontmatter still contains the upstream name `code-review`.

This repository keeps its existing product management skills enabled through its own declarations in `skills/phuryn-pm-skills.nix`. Those declarations take precedence over the shipped ones, as with any consumer declaration.

## Auditing recommended skills

Every recommended skill must pass two checks before it is added or updated:

- [skills-evals](https://github.com/ahnafyy/skills-evals) checks the skill structure and runs the routing cases in `stdlib/skills/evals/cases/`.
- [skills-security-audit](https://github.com/agentnode-dev/skills-security-audit) is an agent skill for semantic security review. A maintainer or agent applies its rules to every file in the skill and records the result in `stdlib/skills/security-audit.json`. A passing review has no critical findings and a score of at most 2.0.

The `Skills audit` workflow (`.github/workflows/skills-audit.yml`) runs skills-evals and verifies that each recorded security review matches the shipped source, revision, and content hash. Changing a recommended skill's content requires a new security review. Skills that consumers declare themselves are the consumer's responsibility.

To run both checks locally:

```bash
stage="$(mktemp -d)"
python3 stdlib/skills/audit.py --stage "$stage"
git clone https://github.com/ahnafyy/skills-evals /tmp/skills-evals
git -C /tmp/skills-evals checkout ef618aabbbd4c03cd7ccc44916f91f320eb389ea
node /tmp/skills-evals/bin/skills-evals.js run --root "$stage"
```

When updating recommended skills in this repository, run `skills:update` and `skills:install`, copy the corresponding entries from `skills.lock.json` to `stdlib/skills/lock.json`, repeat the security review, and update `stdlib/skills/security-audit.json`.

## Install and update

The loader declares two tasks when skills are available:

| Task | What it does |
| --- | --- |
| `skills:install` | Fetches every source at its pinned `rev`, verifies the source `narHash` and each skill folder hash against the lock, and copies the skills into the tree. |
| `skills:update` | Resolves each source at upstream `HEAD`, fetches it, records `rev`, `narHash` and the folder hashes in the lock, and prunes entries no declaration names. Shipped skills are included when enabled or already recorded in the project lock. |

```bash
devenv tasks run skills:update    # re-pin sources at upstream HEAD
devenv tasks run skills:install   # materialize the enabled skills
```

Installation is explicit: no task edge installs skills at shell entry, and `skills:install` never re-pins - it materializes exactly what the lock says. `skills:update` is the only task that resolves upstream `HEAD`, rewrites the lock and prunes entries no declaration names; run it first, then `install`. Every source in the lock is pinned (`rev` + a sha256 `narHash`), and `checkLock` rejects an unpinned one. The tasks need `git`, `jq`, `nix` and coreutils on `PATH` and stop with a message that names a missing one.

After a successful run in a project outside any version-controlled tree, both tasks initialize the project's Git repository with SHA-256 and leave existing repositories unchanged. The temporary repositories used to fetch skills from SHA-1 upstreams such as GitHub use SHA-1. `skills:update` calculates a new SHA-256 `narHash` from the fetched content and writes it to the lock, replacing any previous value. `skills:install` verifies the fetched content against the `narHash` recorded in the lock. See [Consume the package](#apply) for details.

## Tools that require skills

A tool declaration may name skills it needs. Tool files receive the catalog's skill refs as `skills`:

```nix
# tools/tasks/openspec.nix
{ skills, ... }:
{
  name = "openspec";
  category = "tasks";
  install.kind = "project";
  upgrade = "none";
  requiresSkills = [ skills.openspec ];
}
```

Enabling the tool enables the required skills and asserts they are enabled. A required skill that no loaded declaration provides fails with a message naming it. A skill needs no tool: the PM skills are skill declarations only, with no Nix package.

## Requiring installed skills

`stdlib.skills.require` and `stdlib.skills.requirePacks` mandate that skills are installed, fail closed when one is missing:

| Option | Asserts | Failure |
| --- | --- | --- |
| `stdlib.skills.require` | Every named skill leaf exists under the skills root (`<root>/<namespace>/<name>`; the namespace is the source owner, so a requirement names the leaf only). | `MSG-SKILL-MISSING`, naming the skill and the root |
| `stdlib.skills.requirePacks` | Every named pack directory exists, relative to the skills root or as an escape path (absolute, or with `..`). | `MSG-SKILL-PACK-MISSING`, naming the pack and the root |

Both default to `[ ]`, which mandates nothing. A pack is a directory: the mandate asserts presence only, not `skills.lock.json` agreement (that is `tests/skills.bats`, `MSG-SKILLS-LOCK`). The checks read `stdlib.skills.root` (default `.agents/skills`, resolved against the project root `devenv.root`) at evaluation time, so they are meaningful in impure evaluation; under pure evaluation (`nix flake check`) the root cannot be read and a non-empty list fails closed. Skills failures are their own assert: a category overlay never populates these lists, and a missing skill fires `MSG-SKILL-*` without category or obligation noise.

```nix
stdlib.skills.require = [ "writing-plans" "tdd" ];
stdlib.skills.requirePacks = [ "packs/egm" "/abs/path/to/shared-skills" ];
```

## The published helpers

`stdlib.skills` is the pure library behind the loader:

| Helper | Meaning |
| --- | --- |
| `declarationFields` | The fields a declaration may set. |
| `meta` | Check one declaration and fill the derived fields (`id`, `namespace`, `url`, `installPath`, …). |
| `specs` | Read declaration files into `{ file, spec }` entries. |
| `refsFromSpecs` | Nested refs so tools write `requiresSkills = [ skills.egm-lite ]`. |
| `readLock`, `checkLock` | Read a lock; list every disagreement between a lock and the declarations (`[ ]` when they agree). |
| `installScript`, `updateScript`, `taskIds` | The generated task shell and their names. |
| `sourceOf`, `sanitize`, `sourcesOf`, `byName` | Source and catalog helpers. |
| `namespacesOf`, `isEscaped`, `packPath`, `missingSkills`, `missingPacks` | The presence checks behind `require` / `requirePacks` (impure: they read the root). |

## Repository-local skills

A skill may be maintained here instead of vendored from a registry. `dura` lives at `.agents/skills/dura/SKILL.md` and is attributed in the README table without a `skills.lock.json` entry, since the lock tracks installed upstream sources.

Coming from the old flat layout, remove the leftover `.agents/skills/<name>/` directories once: the install task only manages the namespaced `<namespace>/<name>/` tree, and a flat directory that is not a repository-local skill is rejected by `tests/skills.bats`.

Two install-time limits: the install task prunes the skills it still finds in the lock, so a declaration removed and then pruned from the lock by `skills:update` leaves its installed directory behind (delete it once by hand; a managed/local manifest would close this); and until `skills.lock.json` replaces the old Vercel lock, the tasks fail closed - `skills:install` reports the missing lock and `skills:update` refuses to rewrite the old one.

## This repository

The development environment enables `stdlib.skills.recommended.enable`, which selects the six recommended skills. `skills/` declares another 171 of the 189 installed skills, one file per source repository, and `skills.lock.json` pins each source (`rev` + `narHash`). The other 12 are repository-local (dura, the nine `speckit-*` generated by `specify init`, and `spec-kit-code-review` / `mattpocock-retro`, renamed upstream skills); `skills:update` refreshes the pins online. `.agents/skills/README.md` has the per-source attribution and licenses, and `tests/skills.bats` checks the tree, the lock and that attribution agree. Some capabilities are declared from two sources on purpose (test-driven-development from obra/superpowers beside tdd from mattpocock/skills, systematic-debugging beside diagnosing-bugs); leaf names stay unique, so both install side by side.

- Docs: [Cursor skills](https://cursor.com/docs/skills), [agentskills.io](https://agentskills.io), [skills.sh](https://skills.sh/)
