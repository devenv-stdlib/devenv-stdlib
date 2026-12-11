# EGM Lite — PR1 MSG catalog

**Baseline:** `origin/main` @ 553c81f (feat/203-msg-catalog worktree)

## Tasks

- [x] Create `stdlib/assert/messages.nix` — locked MSG-* templates, `{brace}` `format`, `docsUrlExec` constant
- [ ] Create `tests/unit/messages-catalog.nix` — one golden per MSG id (template + channel); MSG-EXEC-DISABLED docsUrl; MSG-DEP exact template; `format` smoke
- [ ] Create `tests/fixtures/mini-consumer/` — minimal preset + tool stubs for later load slices
- [ ] Modify `stdlib/default.nix` — export `assert.messages`
- [ ] Verify `tests/unit/default.nix` discovers `messages-catalog.nix` via `./.` fold
- [ ] Run `devenv shell -- nix-unit tests/unit/messages-catalog.nix`

## Deferred / exclusions

- BATS MSG asserts — out of scope (PR1)
- Fire-site wiring — later PRs
- `assert.parse` / `assert.config` stubs — omit until PR10 unless export gap

## Assumption lifecycle

- `[⏳ ACK]` MSG-OBLIG-OPEN strict path uses `policy.openMessage` at fire sites; catalog golden locks soft-wrap template only (megapack Q5).

---

### 🔍 Assumption Lifecycle Legend:

- `[⚠️ UNVERIFIED]`: Siloed external contract. Requires indisputable evidence to verify.
- `[⏳ ACK]`: Acknowledged assumption. Factual evidence unavailable; risk accepted.