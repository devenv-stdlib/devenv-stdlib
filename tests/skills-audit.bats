#!/usr/bin/env bats
# The recommended-skills audit fails closed when a review or skill changes.

setup() {
  REPO_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  ROOT="$BATS_TEST_TMPDIR/root"
  mkdir -p "$ROOT/stdlib" "$ROOT/.agents/skills"
  cp -a "$REPO_DIR/stdlib/skills" "$ROOT/stdlib/skills"
  while IFS=$'\t' read -r name ns; do
    mkdir -p "$ROOT/.agents/skills/$ns"
    cp -a "$REPO_DIR/.agents/skills/$ns/$name" "$ROOT/.agents/skills/$ns/$name"
  done < <(jq -r --slurpfile reviews "$REPO_DIR/stdlib/skills/security-audit.json" '.skills | to_entries[] | select(.key as $k | $reviews[0].skills | has($k)) | "\(.key)\t\(.value.namespace)"' "$REPO_DIR/stdlib/skills/lock.json")
}

audit() {
  run python3 "$ROOT/stdlib/skills/audit.py" --stage "$BATS_TEST_TMPDIR/stage"
}

edit_reviews() {
  jq "$1" "$ROOT/stdlib/skills/security-audit.json" > "$ROOT/reviews.tmp"
  mv "$ROOT/reviews.tmp" "$ROOT/stdlib/skills/security-audit.json"
}

@test "audit stages every reviewed recommended skill" {
  audit
  [ "$status" -eq 0 ]
  [ "$(find "$BATS_TEST_TMPDIR/stage/skills" -name SKILL.md | wc -l)" -eq "$(jq '.skills | length' "$ROOT/stdlib/skills/security-audit.json")" ]
}

@test "audit rejects a recommended skill without a security review" {
  edit_reviews 'del(.skills.tdd)'
  audit
  [ "$status" -ne 0 ]
  [[ "$output" == *"tdd: no security review"* ]]
}

@test "audit rejects changed skill content" {
  printf '\nChanged content.\n' >> "$ROOT/.agents/skills/mattpocock/tdd/SKILL.md"
  audit
  [ "$status" -ne 0 ]
  [[ "$output" == *"tdd: installed content does not match"* ]]
  [[ "$output" == *"tdd: security review is stale"* ]]
}

@test "audit rejects a failing security review" {
  edit_reviews '.skills.tdd.critical = 1'
  audit
  [ "$status" -ne 0 ]
  [[ "$output" == *"tdd: security review did not pass"* ]]
}

@test "audit rejects a recommended skill without evaluation cases" {
  rm "$ROOT/stdlib/skills/evals/cases/tdd.json"
  audit
  [ "$status" -ne 0 ]
  [[ "$output" == *"tdd: no skills-evals case"* ]]
}
