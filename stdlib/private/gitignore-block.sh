#!/usr/bin/env bash
# Splice a managed section into a file, preserving everything outside it.
# Called by the `sync-gitignore` writer (stdlib/gitignore.nix) and exercised
# directly by tests/shell/gitignore-block.bats.
#
# Usage: gitignore-block.sh --root DIR --path FILE --block FILE [--dry-run]
#
# --path is relative to --root. --block is a file holding the full section,
# markers included. Exit codes: 0 up to date (or written), 1 stale in
# --dry-run, 2 on a malformed marker pair or bad arguments.
set -euo pipefail

root=""
path=""
block=""
dry_run="${DEVENV_STDLIB_DRY_RUN:-0}"

while [ "$#" -gt 0 ]; do
  case "$1" in
  --root)
    root="$2"
    shift 2
    ;;
  --path)
    path="$2"
    shift 2
    ;;
  --block)
    block="$2"
    shift 2
    ;;
  --dry-run)
    dry_run=1
    shift
    ;;
  --)
    shift
    ;;
  *)
    echo "gitignore-block: unknown argument: $1" >&2
    exit 2
    ;;
  esac
done

if [ -z "$root" ] || [ -z "$path" ] || [ -z "$block" ]; then
  echo "gitignore-block: --root, --path and --block are required" >&2
  exit 2
fi
if [ ! -f "$block" ]; then
  echo "gitignore-block: block file not found: $block" >&2
  exit 2
fi

target="$root/$path"
begin="# >>> devenv-stdlib >>>"
end="# <<< devenv-stdlib <<<"

# The block is markers-only when it has no lines between them.
block_has_entries() {
  awk -v b="$begin" -v e="$end" '
    { line = $0; sub(/\r$/, "", line) }
    line == b { inside = 1; next }
    line == e { inside = 0; next }
    inside && line != "" { found = 1 }
    END { exit(found ? 0 : 1) }
  ' "$block"
}

# Count markers in the target (line endings normalized for the comparison).
marker_counts() {
  awk -v b="$begin" -v e="$end" '
    { line = $0; sub(/\r$/, "", line) }
    line == b { nb++ }
    line == e { ne++ }
    END { print nb + 0, ne + 0 }
  ' "$1"
}

write_target() {
  # write_target CONTENT-FILE: atomic replace, keeping the mode.
  local src="$1" tmp mode
  tmp="$(mktemp "${target}.XXXXXX")"
  cp "$src" "$tmp"
  mode="$(stat -c %a "$target" 2>/dev/null || stat -f %Lp "$target" 2>/dev/null || true)"
  if [ -n "$mode" ]; then chmod "$mode" "$tmp"; else chmod u+w "$tmp"; fi
  mv "$tmp" "$target"
}

if [ ! -e "$target" ]; then
  if ! block_has_entries; then
    echo "up to date: $path"
    exit 0
  fi
  if [ "$dry_run" = 1 ]; then
    echo "stale: $path"
    exit 1
  fi
  mkdir -p "$(dirname "$target")"
  cp "$block" "$target"
  echo "wrote $path"
  exit 0
fi

read -r begins ends < <(marker_counts "$target")

if [ "$begins" -eq 0 ] && [ "$ends" -eq 0 ]; then
  # No managed section yet: append one, adding a trailing newline if missing.
  # A markers-only block adds nothing, so leave the file alone then.
  if ! block_has_entries; then
    echo "up to date: $path"
    exit 0
  fi
  tmp="$(mktemp)"
  cp "$target" "$tmp"
  if [ -s "$tmp" ] && [ "$(tail -c1 "$tmp" | wc -l)" -eq 0 ]; then
    printf '\n' >>"$tmp"
  fi
  cat "$block" >>"$tmp"
  if cmp -s "$tmp" "$target"; then
    rm -f "$tmp"
    echo "up to date: $path"
    exit 0
  fi
  if [ "$dry_run" = 1 ]; then
    rm -f "$tmp"
    echo "stale: $path"
    exit 1
  fi
  write_target "$tmp"
  rm -f "$tmp"
  echo "wrote $path"
  exit 0
fi

if [ "$begins" -ne 1 ] || [ "$ends" -ne 1 ]; then
  echo "gitignore-block: $path has a malformed managed section (${begins} begin marker, ${ends} end marker); fix it by hand" >&2
  exit 2
fi

tmp="$(mktemp)"
awk -v b="$begin" -v e="$end" -v blockfile="$block" '
  { line = $0; sub(/\r$/, "", line) }
  line == b {
    while ((getline line < blockfile) > 0) print line
    close(blockfile)
    inside = 1
    next
  }
  line == e { inside = 0; next }
  !inside { print }
' "$target" >"$tmp"

if cmp -s "$tmp" "$target"; then
  rm -f "$tmp"
  echo "up to date: $path"
  exit 0
fi
if [ "$dry_run" = 1 ]; then
  rm -f "$tmp"
  echo "stale: $path"
  exit 1
fi
write_target "$tmp"
rm -f "$tmp"
echo "wrote $path"
