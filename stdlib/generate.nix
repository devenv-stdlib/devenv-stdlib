# Shared helpers for git-tracked generated files.
# Write mode updates $DEVENV_ROOT. --dry-run compares only (no writes).
# cmp treats newline-only differences as drift.
{ lib }:
let
  ensureTrailingNewline = text: if text == "" || lib.hasSuffix "\n" text then text else text + "\n";

  # Parse --dry-run / DEVENV_STDLIB_DRY_RUN into $dry_run. The writers take no
  # positional arguments: an unknown flag or argument exits 2 before any write.
  parseDryRun = ''
    dry_run=0
    if [ "''${DEVENV_STDLIB_DRY_RUN:-0}" = 1 ]; then
      dry_run=1
    fi
    for arg in "$@"; do
      case "$arg" in
        --dry-run) dry_run=1 ;;
        --) ;;
        -*)
          echo "unknown option: $arg" >&2
          exit 2
          ;;
        *)
          echo "unexpected argument: $arg" >&2
          exit 2
          ;;
      esac
    done
  '';

  # Shell function: true when $1 exists and is either empty or ends with a
  # newline. Empty counts as up to date, matching ensureTrailingNewline "".
  # A function, not a fragment: an `[ … ]` fragment spliced before `; then`
  # ended the line at `]` and produced invalid shell.
  destHasTrailingNewline = ''
    dest_has_trailing_newline() {
      [ -f "$1" ] && { [ ! -s "$1" ] || [ "$(tail -c1 "$1" | tr -d '\n' | wc -c)" -eq 0 ]; }
    }
  '';

  # Give $tmp the destination's mode when it exists, else the mode a plain
  # redirection would create (0666 minus the umask). mktemp starts at 0600, so
  # without this every tracked generated file lost its read bits.
  preserveMode = dest: ''
    if [ -e ${dest} ]; then
      chmod --reference=${dest} "$tmp"
    else
      chmod "$(printf '%o' "$(( 0666 & ~0$(umask) ))")" "$tmp"
    fi
  '';
in
{
  inherit ensureTrailingNewline;

  # Copy storePath over $DEVENV_ROOT/relPath when bytes differ (incl. newline-only).
  mkSyncFileExec =
    {
      storePath,
      relPath,
    }:
    ''
      set -euo pipefail
      dest="$DEVENV_ROOT/${relPath}"
      src=${lib.escapeShellArg (toString storePath)}
      ${parseDryRun}
      if [ -z "$src" ]; then
        echo "no source for ${relPath}: set source on the stdlib.generated entry" >&2
        exit 1
      fi
      if cmp -s "$src" "$dest" 2>/dev/null; then
        echo "up to date: ${relPath}"
        exit 0
      fi
      if [ "$dry_run" -eq 1 ]; then
        echo "stale: ${relPath}"
        current="$dest"
        if [ ! -f "$current" ]; then
          current=/dev/null
        fi
        diff -u --label ${lib.escapeShellArg "${relPath} (current)"} --label ${lib.escapeShellArg "${relPath} (generated)"} "$current" "$src" || true
        exit 1
      fi
      mkdir -p "$(dirname "$dest")"
      tmp="$(mktemp)"
      cp "$src" "$tmp"
      ${preserveMode "\"$dest\""}
      mv "$tmp" "$dest"
      echo "wrote ${relPath}"
    '';

  # Keep on-disk contents; only add a trailing newline when it is missing.
  mkEnsureTrailingNewlineExec =
    { relPath }:
    ''
      set -euo pipefail
      dest="$DEVENV_ROOT/${relPath}"
      ${parseDryRun}
      ${destHasTrailingNewline}
      if dest_has_trailing_newline "$dest"; then
        echo "up to date: ${relPath}"
        exit 0
      fi
      if [ "$dry_run" -eq 1 ]; then
        echo "stale: ${relPath}"
        exit 1
      fi
      if [ ! -f "$dest" ]; then
        echo "missing: ${relPath}" >&2
        exit 1
      fi
      tmp="$(mktemp)"
      cat "$dest" >"$tmp"
      printf '\n' >>"$tmp"
      ${preserveMode "\"$dest\""}
      mv "$tmp" "$dest"
      echo "wrote ${relPath}"
    '';
}
