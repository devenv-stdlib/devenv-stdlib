# Installed agent skills

Upstream agent skills installed from their git repositories. The tree is
generated data: `stdlib/skills/recommended.nix` declares the recommended skills
enabled by `stdlib.skills.recommended.enable`, `skills/` at the repository root
declares the remaining pinned skills,
`skills.lock.json` pins each source (`rev` + `narHash`) and each installed
folder hash, and the `skills:install` devenv task materializes
`.agents/skills/<namespace>/<name>/`. `skills:update` re-pins every source at
upstream HEAD, refreshes the hashes and prunes entries that are no longer
declared.

We install the tree ourselves instead of using the [Vercel skills
CLI](https://github.com/vercel-labs/skills) because the CLI only installs flat
`<name>/` directories and cannot namespace. Agent-side discovery of the
nested layout was verified against the Cursor docs ("Nested skill
directories": the skills root is walked recursively and any `SKILL.md` is
picked up, <https://cursor.com/docs/context/skills>). A namespace is one directory level,
by default the source owner (lowercased), which groups a source's skills. Agents
key a skill by its leaf directory name, so leaf names stay globally unique: the
catalog rejects a duplicate rather than letting one shadow the other.

```bash
devenv tasks run skills:update    # re-pin sources at upstream HEAD
devenv tasks run skills:install   # materialize the enabled skills
```

Skills run with the agent's permissions. Review the diff of every update.

| Source | License | Skills |
| --- | --- | --- |
| [obra/superpowers](https://github.com/obra/superpowers) © Jesse Vincent | [MIT](https://github.com/obra/superpowers/blob/main/LICENSE) | `brainstorming`, `diagnosing-superpowers`, `dispatching-parallel-agents`, `executing-plans`, `finishing-a-development-branch`, `receiving-code-review`, `requesting-code-review`, `subagent-driven-development`, `systematic-debugging`, `test-driven-development`, `using-git-worktrees`, `using-superpowers`, `verification-before-completion`, `writing-plans`, `writing-skills` |
| [mattpocock/skills](https://github.com/mattpocock/skills) © Matt Pocock | [MIT](https://github.com/mattpocock/skills/blob/main/LICENSE) | `ask-matt`, `chief-of-staff`, `claude-handoff`, `code-review`, `codebase-design`, `diagnosing-bugs`, `domain-modeling`, `git-guardrails-claude-code`, `grill-me`, `grill-with-docs`, `grilling`, `handoff`, `implement`, `implement-spec`, `improve-codebase-architecture`, `loop-me`, `migrate-to-shoehorn`, `perfect-docs`, `pr`, `prototype`, `research`, `scaffold-exercises`, `setup-matt-pocock-skills`, `setup-pre-commit`, `setup-ts-deep-modules`, `software-factory`, `tdd`, `teach`, `to-questionnaire`, `to-spec`, `to-tickets`, `triage`, `wait-what`, `wayfinder`, `wizard`, `writing-beats`, `writing-for-agents`, `writing-fragments`, `writing-shape`,  |
| [cursor/plugins](https://github.com/cursor/plugins) © Anysphere | MIT per plugin ([cursor-team-kit](https://github.com/cursor/plugins/blob/main/cursor-team-kit/LICENSE), [pstack](https://github.com/cursor/plugins/blob/main/pstack/LICENSE), [cli-for-agent](https://github.com/cursor/plugins/blob/main/cli-for-agent/LICENSE)) | `blast-radius`, `check-compiler-errors`, `cli-for-agents`, `deslop`, `fix-ci`, `fix-merge-conflicts`, `get-pr-comments`, `loop-on-ci`, `make-pr-easy-to-review`, `new-branch-and-pr`, `no-comments`, `principle-fix-root-causes`, `principle-prove-it-works`, `principle-subtract-before-you-add`, `review-and-ship`, `run-smoke-tests`, `technical-writing`, `typescript-best-practices`, `unslop`, `verify-this` |
| [trailofbits/skills](https://github.com/trailofbits/skills) © Trail of Bits | [CC-BY-SA-4.0](https://github.com/trailofbits/skills/blob/main/LICENSE) | `agentic-actions-auditor`, `differential-review`, `fp-check`, `gh-cli`, `modern-python`, `mutation-testing`, `property-based-testing`, `rust-review`, `second-opinion`, `sharp-edges`, `supply-chain-risk-auditor` |
| [anthropics/skills](https://github.com/anthropics/skills) © Anthropic | [Apache-2.0](anthropics/mcp-builder/LICENSE.txt) | `academy-guide`, `algorithmic-art`, `brand-guidelines`, `canvas-design`, `claude-api`, `discernment-nudge`, `doc-coauthoring`, `docx`, `frontend-design`, `internal-comms`, `mcp-builder`, `pdf`, `pptx`, `skill-creator`, `slack-gif-creator`, `template-skill`, `theme-factory`, `web-artifacts-builder`, `webapp-testing`, `xlsx` |
| [phuryn/pm-skills](https://github.com/phuryn/pm-skills) © Pawel Huryn | [MIT](https://github.com/phuryn/pm-skills/blob/main/LICENSE) | `pm-execution`: `brainstorm-okrs`, `create-prd`, `dummy-dataset`, `job-stories`, `outcome-roadmap`, `pre-mortem`, `prioritization-frameworks`, `release-notes`, `retro`, `sprint-plan`, `stakeholder-map`, `strategy-red-team`, `summarize-meeting`, `test-scenarios`, `user-stories`, `wwas`; `pm-product-discovery`: `analyze-feature-requests`, `brainstorm-experiments-existing`, `brainstorm-experiments-new`, `brainstorm-ideas-existing`, `brainstorm-ideas-new`, `identify-assumptions-existing`, `identify-assumptions-new`, `interview-script`, `metrics-dashboard`, `opportunity-solution-tree`, `prioritize-assumptions`, `prioritize-features`, `summarize-interview`; `pm-product-strategy`: `product-strategy`, `product-vision` |
| [google/elephant-goldfish-model](https://github.com/google/elephant-goldfish-model) © Google LLC | [Apache-2.0](https://github.com/google/elephant-goldfish-model/blob/main/LICENSE) | `egm-bootstrap`, `egm-brainstorm`, `egm-draft`, `egm-drift-report`, `egm-lite`, `egm-resolve`, `egm-review`, `egm-review-loop` (full Goldfish review also needs plugin `agents/` + `resources/` — see [EGM harnesses](https://github.com/google/elephant-goldfish-model/blob/main/docs/harnesses.md)) |
| [Fission-AI/OpenSpec](https://github.com/Fission-AI/OpenSpec) © Fission AI | [MIT](https://github.com/Fission-AI/OpenSpec/blob/main/LICENSE) | `openspec`, `openspec-explore`, `openspec-propose`, `openspec-apply-change`, `openspec-update-change`, `openspec-sync-specs`, `openspec-archive-change`, `openspec-new-change`, `openspec-continue-change`, `openspec-ff-change`, `openspec-verify-change`, `openspec-bulk-archive-change`, `openspec-onboard` |
| [github/spec-kit](https://github.com/github/spec-kit) © GitHub | [MIT](https://github.com/github/spec-kit/blob/main/LICENSE) | `add-community-extension` |
| [devenv-stdlib/jj-agent-kit](https://github.com/devenv-stdlib/jj-agent-kit) © Omer Katz | [MIT](https://github.com/devenv-stdlib/jj-agent-kit/blob/main/LICENSE) | `jj` (bundles jj 0.48 typed tools, pinned docs and evals; MIT © Omer Katz, license text at <https://github.com/devenv-stdlib/jj-agent-kit/blob/main/LICENSE> - not copied into the tree so its folder hash matches the pinned source) |
| [devenv-stdlib/devenv-skills](https://github.com/devenv-stdlib/devenv-skills) © devenv-stdlib contributors | [MIT](https://github.com/devenv-stdlib/devenv-skills/blob/main/LICENSE) | `devenv-interview`, `devenv-setup`, `devenv-languages`, `devenv-authoring`, `devenv-policy-waivers`, `devenv-ci`, `devenv-hooks`, `devenv-non-nix-catalog`, `devenv-troubleshooting`, `devenv-migrate`, `devenv-maintainer` |
| [devenv-stdlib/vcs-agent-kit](https://github.com/devenv-stdlib/vcs-agent-kit) © devenv-stdlib contributors | [MIT](https://github.com/devenv-stdlib/vcs-agent-kit/blob/main/LICENSE) | `entire`, `inspect`, `lane`, `sem`, `weave` (VCS agent skills) |
| [hegeldev/hegel-skill](https://github.com/hegeldev/hegel-skill) © Antithesis | [MIT](https://github.com/hegeldev/hegel-skill/blob/main/LICENSE) | `hegel`, `hegel-review` |
| [tkellogg/dura](https://github.com/tkellogg/dura) © Tim Kellogg | [MIT](https://github.com/tkellogg/dura/blob/master/LICENSE) | `dura` (background snapshots of uncommitted work for recovery; repository-local skill, not upstream) |
| `specify init --integration cursor-agent` (local) | generated by the Spec Kit CLI | `speckit-analyze`, `speckit-checklist`, `speckit-clarify`, `speckit-constitution`, `speckit-converge`, `speckit-implement`, `speckit-plan`, `speckit-specify`, `speckit-tasks` (repository-local, not vendored from github/spec-kit; also under `.cursor/skills/`), `spec-kit-code-review` (upstream `.github/skills/code-review`; directory and frontmatter renamed to avoid a clash with mattpocock/skills), `mattpocock-retro` (upstream `skills/engineering/retro`, renamed) |
