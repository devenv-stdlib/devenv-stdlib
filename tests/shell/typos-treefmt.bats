#!/usr/bin/env bats
# The generated treefmt configuration is the real treefmt-nix output for this
# shell. typos must report findings, never rewrite files: it used to run with
# --write-changes and could replace a valid identifier with a dictionary word.

setup() {
  wrapper="$(command -v treefmt)"
  config="$(sed -n 's/.*--config-file \([^ ]*\) .*/\1/p' "$wrapper")"
  # The wrapper text is an internal contract, not a public one.
  if [ -z "$config" ]; then
    echo "treefmt wrapper has no --config-file: $wrapper" >&2
    return 1
  fi
}

@test "typos formatter keeps --force-exclude and drops --write-changes" {
  [ -n "$config" ]
  [ -f "$config" ]
  run grep -A5 '^\[formatter.typos\]' "$config"
  [ "$status" -eq 0 ]
  [[ "$output" == *'--force-exclude'* ]]
  [[ "$output" != *'--write-changes'* ]]
}
