---
name: inspect
description: Entity-level code review triage. Use when reviewing a diff, commit range or PR to decide which changed entities actually need careful review, or when an agent must summarize review risk.
---

# inspect - entity-level review triage

`inspect` parses a diff with tree-sitter, classifies each changed entity
(text / syntax / functional), scores it by risk (blast radius, dependents,
public API exposure, change type) and groups independent changes. Use it to
answer "what in this diff deserves human attention?" - not to replace tests.

## Commands

```bash
inspect diff HEAD~1                  # last commit
inspect diff main..feature           # branch comparison
inspect diff HEAD~1 --min-risk high  # only high/critical entities
inspect diff HEAD~1 --format json    # machine-readable
inspect diff HEAD~1 --format markdown
inspect pr 42                       # GitHub PR via gh CLI
inspect file src/main.rs            # uncommitted changes in one file
inspect review HEAD~1               # triage + LLM review of riskiest entities
```

`inspect review` providers: Anthropic (default, `ANTHROPIC_API_KEY`), OpenAI
(`--provider openai`, `OPENAI_API_KEY`), Ollama (`--provider ollama`), or any
OpenAI-compatible server (`--api-base http://localhost:8000/v1`).

## Reading the output

- Change classes: `text` (comments/whitespace), `syntax` (signatures/types),
  `functional` (logic), plus combinations.
- Risk levels: Critical (>= 0.7), High (>= 0.5), Medium (>= 0.3), Low.
- Verdicts: `likely_approvable`, `standard_review`, `requires_review`,
  `requires_careful_review`.
- Groups are Union-Find untangled logical changes; review them separately.

## Rules

- Start from the verdict and the Critical/High list; skip cosmetic entities.
- A high blast radius means cross-file impact - review dependents too.
- `inspect pr` needs an authenticated `gh` and a GitHub remote.
- MCP tools (`inspect_triage`, `inspect_entity`, `inspect_group`,
  `inspect_file`, `inspect_stats`, `inspect_risk_map`) come from `inspect-mcp`.
- The hosted API at inspect.ataraxy-labs.com adds multi-lens LLM review; local
  triage needs no account.
