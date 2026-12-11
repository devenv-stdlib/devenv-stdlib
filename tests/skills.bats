#!/usr/bin/env bats
# Vendored skills (.agents/skills) match skills-lock.json and are attributed.

setup() {
  REPO_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  SKILLS_DIR="$REPO_DIR/.agents/skills"
  LOCK="$REPO_DIR/skills-lock.json"
  # Repository-local skills live in .agents/skills but have no upstream lock
  # entry; they are attributed in the README instead.
  LOCAL_SKILLS="lane dura"
  command -v jq >/dev/null || skip "jq not installed"
}

is_local() {
  local skill
  for skill in $LOCAL_SKILLS; do
    [ "$skill" = "$1" ] && return 0
  done
  return 1
}

@test "every skills-lock.json entry has a vendored SKILL.md" {
  while IFS= read -r name; do
    [ -f "$SKILLS_DIR/$name/SKILL.md" ] || {
      echo "missing .agents/skills/$name/SKILL.md"
      return 1
    }
  done < <(jq -r '.skills | keys[]' "$LOCK")
}

@test "every vendored skill is in skills-lock.json" {
  local dir name
  for dir in "$SKILLS_DIR"/*/; do
    name=$(basename "$dir")
    is_local "$name" && continue
    jq -e --arg n "$name" '.skills[$n]' "$LOCK" >/dev/null || {
      echo "$name is not in skills-lock.json"
      return 1
    }
  done
}

@test "every repository-local skill is attributed in .agents/skills/README.md" {
  local skill
  for skill in $LOCAL_SKILLS; do
    [ -f "$SKILLS_DIR/$skill/SKILL.md" ] || continue
    grep -q "\`$skill\`" "$SKILLS_DIR/README.md" || {
      echo "$skill missing from .agents/skills/README.md"
      return 1
    }
  done
}

@test "every skill source is attributed in .agents/skills/README.md" {
  while IFS= read -r source; do
    grep -q "github.com/$source)" "$SKILLS_DIR/README.md" || {
      echo "$source missing from .agents/skills/README.md"
      return 1
    }
  done < <(jq -r '[.skills[].source] | unique[]' "$LOCK")
}
