# Vendored agent skills

Cursor loads every `*/SKILL.md` here (project skills). The files are upstream
copies installed with the [Vercel skills CLI](https://github.com/vercel-labs/skills);
`skills-lock.json` at the repo root records source and content hash.

Template checkouts refresh them with `update` (runs `npx skills update -y -p`).
Consumers receive skill/pin changes by bumping the devenv-stdlib flake pin. To add or drop one here:

```bash
npx skills add owner/repo --skill <name> -a cursor -y
npx skills remove <name>
```

Skills run with the agent's permissions. Review the diff of every update.

| Source | License | Skills |
| --- | --- | --- |
| [obra/superpowers](https://github.com/obra/superpowers) © Jesse Vincent | [MIT](https://github.com/obra/superpowers/blob/main/LICENSE) | `brainstorming`, `executing-plans`, `finishing-a-development-branch`, `receiving-code-review`, `requesting-code-review`, `systematic-debugging`, `test-driven-development`, `using-git-worktrees`, `verification-before-completion`, `writing-plans` |
| [mattpocock/skills](https://github.com/mattpocock/skills) © Matt Pocock | [MIT](https://github.com/mattpocock/skills/blob/main/LICENSE) | `code-review`, `codebase-design`, `domain-modeling`, `grill-me`, `handoff`, `implement`, `improve-codebase-architecture`, `teach`, `to-spec`, `to-tickets`, `triage`, `writing-for-agents` |
| [cursor/plugins](https://github.com/cursor/plugins) © Anysphere | MIT per plugin ([cursor-team-kit](https://github.com/cursor/plugins/blob/main/cursor-team-kit/LICENSE), [pstack](https://github.com/cursor/plugins/blob/main/pstack/LICENSE), [cli-for-agent](https://github.com/cursor/plugins/blob/main/cli-for-agent/LICENSE)) | `blast-radius`, `check-compiler-errors`, `cli-for-agents`, `deslop`, `fix-ci`, `fix-merge-conflicts`, `get-pr-comments`, `loop-on-ci`, `make-pr-easy-to-review`, `new-branch-and-pr`, `no-comments`, `principle-fix-root-causes`, `principle-prove-it-works`, `principle-subtract-before-you-add`, `review-and-ship`, `run-smoke-tests`, `technical-writing`, `typescript-best-practices`, `unslop`, `verify-this` |
| [trailofbits/skills](https://github.com/trailofbits/skills) © Trail of Bits | [CC-BY-SA-4.0](https://github.com/trailofbits/skills/blob/main/LICENSE) | `agentic-actions-auditor`, `differential-review`, `fp-check`, `gh-cli`, `modern-python`, `mutation-testing`, `property-based-testing`, `rust-review`, `second-opinion`, `sharp-edges`, `supply-chain-risk-auditor` |
| [anthropics/skills](https://github.com/anthropics/skills) © Anthropic | [Apache-2.0](mcp-builder/LICENSE.txt) | `mcp-builder` |
| [phuryn/pm-skills](https://github.com/phuryn/pm-skills) © Pawel Huryn | [MIT](https://github.com/phuryn/pm-skills/blob/main/LICENSE) | `pm-execution`: `brainstorm-okrs`, `create-prd`, `dummy-dataset`, `job-stories`, `outcome-roadmap`, `pre-mortem`, `prioritization-frameworks`, `release-notes`, `retro`, `sprint-plan`, `stakeholder-map`, `strategy-red-team`, `summarize-meeting`, `test-scenarios`, `user-stories`, `wwas`; `pm-product-discovery`: `analyze-feature-requests`, `brainstorm-experiments-existing`, `brainstorm-experiments-new`, `brainstorm-ideas-existing`, `brainstorm-ideas-new`, `identify-assumptions-existing`, `identify-assumptions-new`, `interview-script`, `metrics-dashboard`, `opportunity-solution-tree`, `prioritize-assumptions`, `prioritize-features`, `summarize-interview`; `pm-product-strategy`: `product-strategy`, `product-vision` |
| [google/elephant-goldfish-model](https://github.com/google/elephant-goldfish-model) © Google LLC | [Apache-2.0](https://github.com/google/elephant-goldfish-model/blob/main/LICENSE) | `egm-bootstrap`, `egm-brainstorm`, `egm-draft`, `egm-drift-report`, `egm-lite`, `egm-resolve`, `egm-review`, `egm-review-loop` (skills CLI copies; full Goldfish review also needs plugin `agents/` + `resources/` — see [EGM harnesses](https://github.com/google/elephant-goldfish-model/blob/main/docs/harnesses.md)) |
| [Fission-AI/OpenSpec](https://github.com/Fission-AI/OpenSpec) © Fission AI | [MIT](https://github.com/Fission-AI/OpenSpec/blob/main/LICENSE) | `openspec`, `openspec-explore`, `openspec-propose`, `openspec-apply-change`, `openspec-update-change`, `openspec-sync-specs`, `openspec-archive-change`, `openspec-new-change`, `openspec-continue-change`, `openspec-ff-change`, `openspec-verify-change`, `openspec-bulk-archive-change`, `openspec-onboard` (via `skills add Fission-AI/OpenSpec`) |
| [devenv-stdlib/jj-agent-kit](https://github.com/devenv-stdlib/jj-agent-kit) © Omer Katz | [MIT](https://github.com/devenv-stdlib/jj-agent-kit/blob/main/LICENSE) | `jj` (via `skills add devenv-stdlib/jj-agent-kit`; bundles jj 0.48 typed tools, pinned docs and evals) |
| [github/spec-kit](https://github.com/github/spec-kit) © GitHub | [MIT](https://github.com/github/spec-kit/blob/main/LICENSE) | `speckit-constitution`, `speckit-specify`, `speckit-clarify`, `speckit-plan`, `speckit-checklist`, `speckit-tasks`, `speckit-analyze`, `speckit-implement`, `speckit-converge` (from `specify init --integration cursor-agent`; also under `.cursor/skills/`) |
| [devenv-stdlib/devenv-skills](https://github.com/devenv-stdlib/devenv-skills) © devenv-stdlib contributors | [MIT](https://github.com/devenv-stdlib/devenv-skills/blob/main/LICENSE) | `devenv-interview`, `devenv-setup`, `devenv-languages`, `devenv-authoring`, `devenv-policy-waivers`, `devenv-ci`, `devenv-hooks`, `devenv-non-nix-catalog`, `devenv-troubleshooting`, `devenv-migrate`, `devenv-maintainer` |
| [lukeed/lane](https://github.com/lukeed/lane) © Luke Edwards | [MIT](https://github.com/lukeed/lane/blob/main/LICENSE) | `lane` (copy-on-write worktrees with persistent memory notes; from `lane install skill`) |
| [tkellogg/dura](https://github.com/tkellogg/dura) © Tim Kellogg | [MIT](https://github.com/tkellogg/dura/blob/master/LICENSE) | `dura` (background snapshots of uncommitted work for recovery; repository-local skill, not upstream) |
