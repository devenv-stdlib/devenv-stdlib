#!/usr/bin/env bats
# Runs the generated nix-unit task with a stubbed Python reporter.

setup() {
  command -v nix-instantiate >/dev/null || skip "nix-instantiate not installed"
  REPO_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  FIXTURE="$BATS_TEST_TMPDIR/project"
  BIN="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$FIXTURE/tests/unit" "$FIXTURE/junit" "$BIN"
  touch "$FIXTURE/tests/unit/default.nix"
  export DEVENV_ROOT="$FIXTURE"
  export CALLS="$BATS_TEST_TMPDIR/calls"
  : >"$CALLS"

  cat >"$BIN/python3" <<'EOF'
#!/usr/bin/env bash
set -eu
out=
while [ "$#" -gt 0 ]; do
  if [ "$1" = --output ]; then out=$2; shift; fi
  shift
done
echo "$out" >>"$CALLS"
printf '<testsuites/>\n' >"$out"
EOF
  chmod +x "$BIN/python3"
  PYTHON="$(command -v python3)"
  export PATH="$BIN:$PATH"

  nix-instantiate --eval --strict --json -E '
    let
      m = (import '"$REPO_DIR"'/stdlib/nix-unit.nix {}).module {
        config = { name = "test"; };
        pkgs = { };
        options = { tasks = { }; scripts = { }; };
        lib = {
          makeBinPath = _: "";
          optional = c: x: if c then [ x ] else [ ];
          mkMerge = x: x;
          optionals = c: x: if c then x else [ ];
          mkIf = c: x: x;
          optionalAttrs = c: x: if c then x else { };
          mkOption = x: x;
          types = { bool = null; str = null; nullOr = _: null; };
        };
      };
    in (builtins.head m.config).scripts.nix-unit-test.exec
  ' | "$PYTHON" -c 'import json,sys; sys.stdout.write(json.load(sys.stdin))' \
    >"$BATS_TEST_TMPDIR/run.sh"
}

suite() {
  mkdir -p "$FIXTURE/$1/tests/unit"
  touch "$FIXTURE/$1/tests/unit/default.nix"
}

@test "nix-unit keeps stable report names for distinct suites" {
  suite tools/a-b
  suite tools/a/b
  suite presets/demo
  touch "$FIXTURE/junit/nix-unit-stale.xml" "$FIXTURE/junit/bats.xml"
  run bash "$BATS_TEST_TMPDIR/run.sh"
  [ "$status" -eq 0 ]
  [ -f "$FIXTURE/junit/nix-unit.xml" ]
  [ -f "$FIXTURE/junit/nix-unit-tools--a-b.xml" ]
  [ -f "$FIXTURE/junit/nix-unit-tools--a--b.xml" ]
  [ -f "$FIXTURE/junit/nix-unit-presets--demo.xml" ]
  [ ! -e "$FIXTURE/junit/nix-unit-stale.xml" ]
  [ -f "$FIXTURE/junit/bats.xml" ]
  [ "$(wc -l <"$CALLS")" -eq 4 ]
}

@test "nix-unit rejects colliding report names before running suites" {
  suite tools/a--b
  suite tools/a/b
  echo previous >"$FIXTURE/junit/nix-unit.xml"
  run bash "$BATS_TEST_TMPDIR/run.sh"
  [ "$status" -eq 1 ]
  [[ "$output" == *"JUnit report slug collision for nix-unit-tools--a--b.xml"* ]]
  [[ "$output" == *"tools/a--b/tests/unit/default.nix"* ]]
  [[ "$output" == *"tools/a/b/tests/unit/default.nix"* ]]
  [ ! -s "$CALLS" ]
  [ "$(cat "$FIXTURE/junit/nix-unit.xml")" = previous ]
}

@test "nix-unit runs the main suite when there are no owner suites" {
  run bash "$BATS_TEST_TMPDIR/run.sh"
  [ "$status" -eq 0 ]
  [ "$(cat "$CALLS")" = "$FIXTURE/junit/nix-unit.xml" ]
}
