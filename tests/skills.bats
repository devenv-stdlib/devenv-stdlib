#!/usr/bin/env bats
# Installed skills (.agents/skills) match skills.lock.json and are attributed.

setup() {
  REPO_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  SKILLS_DIR="$REPO_DIR/.agents/skills"
  LOCK="$REPO_DIR/skills.lock.json"
  # Repository-local skills live in .agents/skills but have no upstream lock
  # entry; they are attributed in the README instead.
  LOCAL_SKILLS="dura"
  command -v jq >/dev/null || skip "jq not installed"
}

is_local() {
  local skill
  for skill in $LOCAL_SKILLS; do
    [ "$skill" = "$1" ] && return 0
  done
  return 1
}

# Same folder hash the install/update tasks use: sha256 over each file's
# relative path then content, sorted by path.
skill_hash() (
  cd "$1"
  find . -type f | sed 's#^\./##' | LC_ALL=C sort | while IFS= read -r file; do
    printf '%s' "$file"
    cat "$file"
  done | sha256sum | cut -d' ' -f1
)

@test "every skills.lock.json skill has a namespaced SKILL.md" {
  while IFS= read -r name; do
    ns=$(jq -r --arg n "$name" '.skills[$n].namespace' "$LOCK")
    [ -f "$SKILLS_DIR/$ns/$name/SKILL.md" ] || {
      echo "missing .agents/skills/$ns/$name/SKILL.md"
      return 1
    }
  done < <(jq -r '.skills | keys[]' "$LOCK")
}

@test "every installed skill is in skills.lock.json under its namespace" {
  local entry name ns dir skill
  for entry in "$SKILLS_DIR"/*/; do
    name=$(basename "$entry")
    # A top-level SKILL.md is a flat (local or legacy) skill, not a namespace.
    if [ -f "$entry/SKILL.md" ]; then
      is_local "$name" || {
        echo "$name is a flat skill with no lock entry and is not listed local"
        return 1
      }
      continue
    fi
    for dir in "$entry"/*/; do
      skill=$(basename "$dir")
      jq -e --arg n "$skill" '.skills[$n]' "$LOCK" >/dev/null || {
        echo "$name/$skill is not in skills.lock.json"
        return 1
      }
      [ "$(jq -r --arg n "$skill" '.skills[$n].namespace' "$LOCK")" = "$name" ] || {
        echo "$name/$skill has the wrong namespace in skills.lock.json"
        return 1
      }
    done
  done
}

@test "every installed skill folder matches its lock hash" {
  while IFS= read -r name; do
    ns=$(jq -r --arg n "$name" '.skills[$n].namespace' "$LOCK")
    want=$(jq -r --arg n "$name" '.skills[$n].hash' "$LOCK")
    got=$(skill_hash "$SKILLS_DIR/$ns/$name")
    [ "$want" = "$got" ] || {
      echo "$ns/$name hash mismatch: lock $want, tree $got"
      return 1
    }
  done < <(jq -r '.skills | keys[]' "$LOCK")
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

@test "every skill source has a pinned source entry" {
  while IFS= read -r source; do
    jq -e --arg s "$source" '.sources[$s].url' "$LOCK" >/dev/null || {
      echo "$source has no sources entry with a url"
      return 1
    }
  done < <(jq -r '[.skills[].source] | unique[]' "$LOCK")
}

@test "every skill source is attributed in .agents/skills/README.md" {
  while IFS= read -r source; do
    grep -q "github.com/$source)" "$SKILLS_DIR/README.md" || {
      echo "$source missing from .agents/skills/README.md"
      return 1
    }
  done < <(jq -r '[.skills[].source] | unique[]' "$LOCK")
}
