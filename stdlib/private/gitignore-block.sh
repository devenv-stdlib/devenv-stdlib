#!/usr/bin/env bash
# Splice a managed section into a file, preserving everything outside it.
# Called by the `sync-gitignore` writer (stdlib/gitignore.nix) and exercised
# directly by tests/shell/gitignore-block.bats.
#
# Usage: gitignore-block.sh --root DIR --path FILE --block FILE [--dry-run]
#        [--pre-commit-config FILE | --pre-commit-copy FILE]
#
# --pre-commit-config omits the generated ignore entry for FILE when the
# consumer maintains FILE (a tracked regular file, or an existing file that
# devenv did not generate). --pre-commit-copy does the same for a tracked
# regular file when devenv generates FILE in copy mode.
#
# --path is relative to --root. --block is a file holding the full section,
# markers included. Exit codes: 0 up to date (or written), 1 stale in
# --dry-run, 2 on a malformed marker pair or bad arguments.
set -euo pipefail

root=""
path=""
block=""
dry_run="${DEVENV_STDLIB_DRY_RUN:-0}"
pre_commit=""
pre_commit_copy=0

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
  --pre-commit-config)
    pre_commit="$2"
    pre_commit_copy=0
    shift 2
    ;;
  --pre-commit-copy)
    pre_commit="$2"
    pre_commit_copy=1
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
# --path is relative to --root: an absolute path would be re-rooted and a
# `..` segment would write outside the project.
case "$path" in
/*)
  echo "gitignore-block: --path must be relative to --root: $path" >&2
  exit 2
  ;;
esac
case "/$path/" in
*/../*)
  echo "gitignore-block: --path must not contain '..': $path" >&2
  exit 2
  ;;
esac
if [ ! -f "$block" ]; then
  echo "gitignore-block: block file not found: $block" >&2
  exit 2
fi

target="$root/$path"
begin="# >>> devenv-stdlib >>>"
end="# <<< devenv-stdlib <<<"

if [ -n "$pre_commit" ]; then
  preserve=0
  config_file="$root/$pre_commit"
  if command -v git >/dev/null 2>&1; then
    indexed="$(git -C "$root" --literal-pathspecs ls-files -s -- "$pre_commit" 2>/dev/null || true)"
    while read -r mode object stage name; do
      [ -n "$mode" ] || continue
      if [ "$mode" = 120000 ]; then
        link="$(git -C "$root" cat-file -p "$object")"
        case "$link" in
          /nix/store/*) ;;
          *) preserve=1 ;;
        esac
      else
        preserve=1
      fi
    done <<<"$indexed"
  fi
  if [ -L "$config_file" ]; then
    case "$(readlink "$config_file")" in
      /nix/store/*) ;;
      *) preserve=1 ;;
    esac
  elif [ -e "$config_file" ] && [ "$pre_commit_copy" = 0 ]; then
    preserve=1
  fi

  if [ "$preserve" = 1 ]; then
    filtered="$(mktemp)"
    trap 'rm -f "$filtered"' EXIT
    # The first group contains generated patterns; later groups contain
    # negations and the project's own extra lines, which remain unchanged.
    PRE_COMMIT_ENTRY="$pre_commit" awk -v b="$begin" -v e="$end" '
      $0 == b || $0 == e { print; previous = $0; next }
      !later && $0 == "" { later = 1 }
      !later && ($0 ~ /^!/ || $0 ~ /^#/) { later = 1 }
      !later && !removed && $0 == ENVIRON["PRE_COMMIT_ENTRY"] { removed = 1; next }
      $0 == "" && previous == b { next }
      { print; previous = $0 }
    ' "$block" >"$filtered"
    block="$filtered"
  fi
fi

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

# Count markers in the target (line endings normalized for the comparison) and
# report the first line of each, so a reversed pair can be rejected.
marker_counts() {
  awk -v b="$begin" -v e="$end" '
    { line = $0; sub(/\r$/, "", line) }
    line == b { nb++; if (nb == 1) firstBegin = NR }
    line == e { ne++; if (ne == 1) firstEnd = NR }
    END { print nb + 0, ne + 0, firstBegin + 0, firstEnd + 0 }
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

read -r begins ends begin_line end_line < <(marker_counts "$target")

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

if [ "$begins" -ne 1 ] || [ "$ends" -ne 1 ] || [ "$begin_line" -ge "$end_line" ]; then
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
