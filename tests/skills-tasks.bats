#!/usr/bin/env bats
# Executes the generated skills:install / skills:update shell against a local
# git fixture and a temp DEVENV_ROOT, so quoting, hashing and prune bugs fail
# here instead of shipping green.

setup_file() {
  REPO_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  FIX="$(mktemp -d)"
  export FIX REPO_DIR
  SRC="$FIX/src"
  mkdir -p "$SRC/skills/alpha"
  printf '# alpha\n' > "$SRC/skills/alpha/SKILL.md"
  git -C "$SRC" init -q --object-format=sha1
  git -C "$SRC" add -A
  git -C "$SRC" -c user.email=t@example.com -c user.name=t commit -qm init
  cp -a "$SRC" "$FIX/src-nogit"
  rm -rf "$FIX/src-nogit/.git"
  NAR="$(nix --extra-experimental-features nix-command hash path --sri "$FIX/src-nogit")"
  HASH="$(nix --extra-experimental-features nix-command hash path --sri "$SRC/skills/alpha")"
  REV="$(git -C "$SRC" rev-parse HEAD)"
  SOURCE="file://$SRC"
  export SRC NAR HASH REV SOURCE
  # Nix string literals for paths that may contain spaces or quotes (this
  # repository's own path does); jq emits valid JSON, which is valid Nix.
  REPO_NIX="$(jq -Rn --arg p "$REPO_DIR" '$p')"
  SOURCE_NIX="$(jq -Rn --arg p "$SOURCE" '$p')"
  # Generate the two scripts once from this catalog, using the repo's locked
  # nixpkgs so the test does not depend on an ambient NIX_PATH (which CI
  # points at a channel that would need a network fetch).
  gen() {
    nix eval --raw --impure --extra-experimental-features 'nix-command flakes' --expr "
      let
        lib = (builtins.getFlake (toString ${REPO_NIX})).inputs.nixpkgs.lib;
        s = import (${REPO_NIX} + \"/stdlib\") { inherit lib; };
        skills = [ (s.skills.meta { name = \"alpha\"; source = ${SOURCE_NIX}; path = \"skills/alpha\"; namespace = \"acme\"; }) ];
      in
      s.skills.$1 { inherit skills; }"
  }
  # A source that git would read as an option.
  gen_bad_url() {
    nix eval --raw --impure --extra-experimental-features 'nix-command flakes' --expr "
      let
        lib = (builtins.getFlake (toString ${REPO_NIX})).inputs.nixpkgs.lib;
        s = import (${REPO_NIX} + \"/stdlib\") { inherit lib; };
        skills = [ (s.skills.meta { name = \"alpha\"; source = \"--upload-pack=touch $FIX/pwned://\"; path = \"skills/alpha\"; namespace = \"acme\"; }) ];
      in
      s.skills.updateScript { inherit skills; }"
  }
  gen installScript > "$FIX/install.sh" || return 1
  gen updateScript > "$FIX/update.sh" || return 1
  gen_bad_url > "$FIX/update-bad.sh" || return 1
  [ -s "$FIX/install.sh" ] && [ -s "$FIX/update.sh" ] && [ -s "$FIX/update-bad.sh" ]
}

teardown_file() {
  rm -rf "$FIX"
}

setup() {
  ROOT="$BATS_TEST_TMPDIR/root"
  mkdir -p "$ROOT"
  export DEVENV_ROOT="$ROOT"
  cat > "$ROOT/skills.lock.json" <<EOF
{
  "version": 1,
  "sources": {
    "$SOURCE": { "url": "$SOURCE", "rev": "$REV", "narHash": "$NAR" }
  },
  "skills": {
    "alpha": { "source": "$SOURCE", "path": "skills/alpha", "namespace": "acme", "hash": "$HASH" }
  }
}
EOF
}

@test "install materializes an enabled skill from the lock" {
  run bash "$FIX/install.sh"
  [ "$status" -eq 0 ]
  [ -f "$ROOT/.agents/skills/acme/alpha/SKILL.md" ]
}

@test "install fails on a hash mismatch and installs nothing" {
  jq '.skills.alpha.hash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="' \
    "$ROOT/skills.lock.json" > "$ROOT/lock.tmp" && mv "$ROOT/lock.tmp" "$ROOT/skills.lock.json"
  run bash "$FIX/install.sh"
  [ "$status" -ne 0 ]
  [[ "$output" == *"content mismatch"* ]]
  [ ! -d "$ROOT/.agents/skills/acme/alpha" ]
}

@test "install prunes a skill that is in the lock but no longer enabled" {
  mkdir -p "$ROOT/.agents/skills/acme/beta"
  printf '# beta\n' > "$ROOT/.agents/skills/acme/beta/SKILL.md"
  jq '.skills.beta = { source: .skills.alpha.source, path: "skills/alpha", namespace: "acme", hash: .skills.alpha.hash }' \
    "$ROOT/skills.lock.json" > "$ROOT/lock.tmp" && mv "$ROOT/lock.tmp" "$ROOT/skills.lock.json"
  run bash "$FIX/install.sh"
  [ "$status" -eq 0 ]
  [ ! -d "$ROOT/.agents/skills/acme/beta" ]
}

@test "install refuses a stale lock instead of deleting what it installed" {
  mkdir -p "$ROOT/.agents/skills/old-ns/alpha"
  printf '# old\n' > "$ROOT/.agents/skills/old-ns/alpha/SKILL.md"
  jq '.skills.alpha.namespace = "old-ns"' "$ROOT/skills.lock.json" > "$ROOT/lock.tmp" &&
    mv "$ROOT/lock.tmp" "$ROOT/skills.lock.json"
  run bash "$FIX/install.sh"
  [ "$status" -ne 0 ]
  [[ "$output" == *"lock is stale"* ]]
  [ -f "$ROOT/.agents/skills/old-ns/alpha/SKILL.md" ]
  [ ! -d "$ROOT/.agents/skills/acme/alpha" ]
}

@test "install drops the same leaf left under a renamed namespace" {
  mkdir -p "$ROOT/.agents/skills/old-ns/alpha"
  printf '# old\n' > "$ROOT/.agents/skills/old-ns/alpha/SKILL.md"
  run bash "$FIX/install.sh"
  [ "$status" -eq 0 ]
  [ ! -d "$ROOT/.agents/skills/old-ns/alpha" ]
  [ -f "$ROOT/.agents/skills/acme/alpha/SKILL.md" ]
}

@test "update rejects an option-like source url without running it" {
  run bash "$FIX/update-bad.sh"
  [ "$status" -ne 0 ]
  [[ "$output" == *"unsafe url"* ]]
  [ ! -e "$FIX/pwned" ]
}

@test "update refuses to rewrite a lock without sources" {
  printf '{"version":2,"skills":{}}\n' > "$ROOT/skills.lock.json"
  run bash "$FIX/update.sh"
  [ "$status" -ne 0 ]
  [[ "$output" == *"refusing to rewrite"* ]]
  [ "$(cat "$ROOT/skills.lock.json")" = '{"version":2,"skills":{}}' ]
}

@test "update pins the source and keeps the lock on a failed fetch" {
  run bash "$FIX/update.sh"
  [ "$status" -eq 0 ]
  [ "$(jq -r '.version' "$ROOT/skills.lock.json")" = "1" ]
  [ "$(jq -r --arg s "$SOURCE" '.sources[$s].rev' "$ROOT/skills.lock.json")" = "$REV" ]
  before="$(cat "$ROOT/skills.lock.json")"
  mv "$SRC" "$SRC.gone"
  run bash "$FIX/update.sh"
  mv "$SRC.gone" "$SRC"
  [ "$status" -ne 0 ]
  [ "$(cat "$ROOT/skills.lock.json")" = "$before" ]
}
