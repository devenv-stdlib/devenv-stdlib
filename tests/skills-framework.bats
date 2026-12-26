#!/usr/bin/env bats
# Framework skills install from the pins shipped by stdlib, alongside skills
# declared by the consumer.

setup_file() {
  REPO_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  FIX="$(mktemp -d)"
  export FIX REPO_DIR
  SRC="$FIX/src"
  mkdir -p "$SRC/skills/alpha" "$SRC/skills/beta"
  printf '# alpha\n' > "$SRC/skills/alpha/SKILL.md"
  printf '# beta\n' > "$SRC/skills/beta/SKILL.md"
  git -C "$SRC" init -q --object-format=sha1
  git -C "$SRC" add -A
  git -C "$SRC" -c user.email=t@example.com -c user.name=t commit -qm init
  cp -a "$SRC" "$FIX/snapshot"
  rm -rf "$FIX/snapshot/.git"
  NAR="$(nix --extra-experimental-features nix-command hash path --sri "$FIX/snapshot")"
  ALPHA="$(nix --extra-experimental-features nix-command hash path --sri "$SRC/skills/alpha")"
  BETA="$(nix --extra-experimental-features nix-command hash path --sri "$SRC/skills/beta")"
  REV="$(git -C "$SRC" rev-parse HEAD)"
  SOURCE="file://$SRC"
  export SRC NAR ALPHA BETA REV SOURCE

  jq -n --arg s "$SOURCE" --arg r "$REV" --arg n "$NAR" --arg a "$ALPHA" '
    {
      version: 1,
      sources: { ($s): { url: $s, rev: $r, narHash: $n } },
      skills: { alpha: { source: $s, path: "skills/alpha", namespace: "acme", hash: $a } }
    }' > "$FIX/framework.json"

  cat > "$FIX/gen.nix" <<'NIX'
{ root, source, frameworkLock, mode, enabled, consumer }:
let
  lib = (builtins.getFlake root).inputs.nixpkgs.lib;
  s = import (/. + root + "/stdlib") { inherit lib; };
  alpha = s.skills.meta { name = "alpha"; inherit source; path = "skills/alpha"; namespace = "acme"; };
  beta = s.skills.meta { name = "beta"; inherit source; path = "skills/beta"; namespace = "acme"; };
  all = [ alpha ] ++ lib.optional consumer beta;
in
if mode == "install" then
  s.skills.installScript {
    skills = lib.filter (x: builtins.elem x.name enabled) all;
    framework = { lockFile = frameworkLock; skills = [ "alpha" ]; };
  }
else
  s.skills.updateScript {
    skills = all;
    framework = {
      skills = [ "alpha" ];
      enabled = lib.intersectLists [ "alpha" ] enabled;
    };
  }
NIX
}

teardown_file() {
  rm -rf "$FIX"
}

setup() {
  ROOT="$BATS_TEST_TMPDIR/root"
  mkdir -p "$ROOT"
  export DEVENV_ROOT="$ROOT"
}

# gen MODE ENABLED_NIX_LIST CONSUMER_BOOL
gen() {
  nix eval --impure --raw --extra-experimental-features 'nix-command flakes' --expr "
    (import (/. + $(jq -Rn --arg p "$FIX/gen.nix" '$p'))) {
      root = $(jq -Rn --arg p "$REPO_DIR" '$p');
      source = $(jq -Rn --arg p "$SOURCE" '$p');
      frameworkLock = $(jq -Rn --arg p "$FIX/framework.json" '$p');
      mode = \"$1\";
      enabled = $2;
      consumer = $3;
    }" > "$ROOT/$1.sh"
}

@test "install uses shipped pins without a project lock" {
  gen install '[ "alpha" ]' false
  run bash "$ROOT/install.sh"
  [ "$status" -eq 0 ]
  [ "$(cat "$ROOT/.agents/skills/acme/alpha/SKILL.md")" = '# alpha' ]
  diff -u <(jq -S . "$FIX/framework.json") <(jq -S . "$ROOT/skills.lock.json")
}

@test "install combines shipped and consumer skills and prunes disabled ones" {
  jq --arg b "$BETA" '.skills = { beta: { source: (.skills.alpha.source), path: "skills/beta", namespace: "acme", hash: $b } }' \
    "$FIX/framework.json" > "$ROOT/skills.lock.json"
  gen install '[ "alpha" "beta" ]' true
  run bash "$ROOT/install.sh"
  [ "$status" -eq 0 ]
  [ -f "$ROOT/.agents/skills/acme/alpha/SKILL.md" ]
  [ -f "$ROOT/.agents/skills/acme/beta/SKILL.md" ]

  gen install '[ "beta" ]' true
  run bash "$ROOT/install.sh"
  [ "$status" -eq 0 ]
  [ ! -e "$ROOT/.agents/skills/acme/alpha" ]
  [ -f "$ROOT/.agents/skills/acme/beta/SKILL.md" ]
}

@test "install refuses a conflicting source pin and leaves the lock unchanged" {
  jq '.skills = {} | .sources[].rev = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"' \
    "$FIX/framework.json" > "$ROOT/skills.lock.json"
  cp "$ROOT/skills.lock.json" "$ROOT/before.json"
  gen install '[ "alpha" ]' false
  run bash "$ROOT/install.sh"
  [ "$status" -ne 0 ]
  [[ "$output" == *"pinned differently"* ]]
  cmp "$ROOT/before.json" "$ROOT/skills.lock.json"
  [ ! -e "$ROOT/.agents/skills/acme/alpha" ]
}

@test "failed install does not create a project lock" {
  cp "$FIX/framework.json" "$FIX/framework-backup.json"
  jq '.skills.alpha.hash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="' \
    "$FIX/framework-backup.json" > "$FIX/framework.json"
  gen install '[ "alpha" ]' false
  run bash "$ROOT/install.sh"
  cp "$FIX/framework-backup.json" "$FIX/framework.json"
  [ "$status" -ne 0 ]
  [[ "$output" == *"content mismatch"* ]]
  [ ! -e "$ROOT/skills.lock.json" ]
}

@test "update skips unused framework skills and pins enabled ones" {
  gen update '[ "beta" ]' true
  run bash "$ROOT/update.sh"
  [ "$status" -eq 0 ]
  [ "$(jq -c '.skills | keys' "$ROOT/skills.lock.json")" = '["beta"]' ]

  gen update '[ "alpha" "beta" ]' true
  run bash "$ROOT/update.sh"
  [ "$status" -eq 0 ]
  [ "$(jq -c '.skills | keys' "$ROOT/skills.lock.json")" = '["alpha","beta"]' ]
  [ "$(jq -r '.skills.alpha.hash' "$ROOT/skills.lock.json")" = "$ALPHA" ]

  rm "$ROOT/skills.lock.json"
  gen update '[ ]' false
  run bash "$ROOT/update.sh"
  [ "$status" -eq 0 ]
  [ "$(jq -c '[.skills, .sources]' "$ROOT/skills.lock.json")" = '[{},{}]' ]
}
