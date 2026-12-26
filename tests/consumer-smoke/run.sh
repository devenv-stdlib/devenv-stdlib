#!/usr/bin/env bash
# Build a scratch consumer from the published consumer examples and run it
# against this checkout. Set CONSUMER_SMOKE_DIR to a new directory to keep it.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

if [ -n "${CONSUMER_SMOKE_DIR:-}" ]; then
  mkdir "$CONSUMER_SMOKE_DIR"
  scratch="$(cd "$CONSUMER_SMOKE_DIR" && pwd)"
else
  scratch="$(mktemp -d)"
  trap 'rm -rf "$scratch"' EXIT
fi

consumer="$scratch/consumer"
mkdir -p "$consumer/presets" "$consumer/tools"

# Avoid carrying the publisher's devenv project into the scratch consumer.
unset DEVENV_ROOT DEVENV_DOTFILE DEVENV_TASKS DEVENV_PROFILE || true

# git+file uses the checkout under test, including for pull requests from forks.
source_url="git+file://$root"

python3 - "$root" "$consumer" "$source_url" <<'PY'
import pathlib, sys
root, consumer = map(pathlib.Path, sys.argv[1:3])
url = sys.argv[3]
for src, dst in [
    ("consumer-devenv.yaml.example", "devenv.yaml"),
    ("consumer-devenv.nix.example", "devenv.nix"),
    ("consumer-flake.nix.example", "flake.nix"),
]:
    text = (root / src).read_text()
    if src != "consumer-devenv.nix.example":
        pin = "github:devenv-stdlib/devenv-stdlib/<tag-or-sha>"
        if pin not in text:
            sys.exit(f"{src}: expected devenv-stdlib pin {pin}")
        text = text.replace(pin, url)
    (consumer / dst).write_text(text)
PY

cp -R "$root/examples/starter-presets/starter" "$consumer/presets/starter"
cd "$consumer"

cat >.gitignore <<'EOF'
.devenv*
.direnv
.pre-commit-config.yaml
.debtmap.toml
mise.toml
junit/
result
EOF

cat >devenv.local.nix <<'EOF'
_: {
  name = "fresh-consumer";
  presets.starter.baseline.enable = true;
  languages.python.enable = true;
  supported.python.min = "3.12";

  enterTest = ''
    python3 -c 'import sys; print(sys.version)'
    touch "$DEVENV_ROOT/.devenv-consumer-test"
  '';
}
EOF

git init --object-format=sha1 -q
git config user.name "Consumer smoke test"
git config user.email "consumer-smoke@example.invalid"
git config commit.gpgsign false
git config core.hooksPath .git/hooks
git add .
git -c core.hooksPath=/dev/null commit -q -m "chore: create scratch consumer"

echo "==> Optional consumer flake"
nix flake lock
nix flake metadata --json . >/dev/null

python3 - "$root" <<'PY'
import json, pathlib, sys, urllib.parse
lock = json.load(open("flake.lock"))
node = lock["nodes"][lock["nodes"][lock["root"]]["inputs"]["devenv-stdlib"]]
locked = node["locked"]
print("Consumer flake input:", json.dumps(locked, sort_keys=True))
path = locked.get("path") or urllib.parse.urlparse(locked.get("url", "")).path
if pathlib.Path(path).resolve() != pathlib.Path(sys.argv[1]).resolve():
    sys.exit("Consumer flake does not point to the checkout under test")
PY
rev="$(git -C "$root" rev-parse HEAD)"
nix eval --json --expr "builtins.attrNames (builtins.getFlake \"git+file://$root?rev=$rev\").outputs" |
  python3 -c 'import json,sys; v=json.load(sys.stdin); assert v == ["lib"], v; print("Framework outputs:", v)'

run_consumer() {
  local phase="$1"
  echo "==> $phase: devenv shell"
  # shellcheck disable=SC2016 # The inner shell expands these variables.
  devenv shell -- bash -euc '
    test "$(cd "$DEVENV_ROOT" && pwd -P)" = "$(pwd -P)"
    python3 --version
    command -v pyright
    printf "import sys\nimport os\nx=  1\n" > smoke_sample.py
    treefmt --formatters ruff-format,ruff-check smoke_sample.py
    test "$(cat smoke_sample.py)" = "x = 1"
    rm smoke_sample.py
    if [ -f acceptance.nix ]; then
      test "$ACME_ACCEPTANCE" = enabled
      test "$ACME_LAB" = enabled
    fi
    python3 -c "print(\"fresh consumer shell ok\")"
  '

  echo "==> $phase: devenv test"
  rm -f .devenv-consumer-test
  devenv test
  test -f .devenv-consumer-test
  rm -f .devenv-consumer-test
}

run_consumer "Canonical consumer"

python3 - "$root" <<'PY'
import json, pathlib, sys, urllib.parse
lock = json.load(open("devenv.lock"))
node = lock["nodes"][lock["nodes"][lock["root"]]["inputs"]["devenv-stdlib"]]
locked = node["locked"]
path = locked.get("path") or urllib.parse.urlparse(locked.get("url", "")).path
if pathlib.Path(path).resolve() != pathlib.Path(sys.argv[1]).resolve():
    sys.exit(f"Consumer devenv.lock does not point to the checkout under test: {locked}")
print("Consumer devenv.lock uses the checkout under test")
PY

echo "==> Add PRD consumer acceptance examples"
cp -R "$root/tests/consumer-smoke/acceptance/." "$consumer/"
mkdir -p .agents/skills/agent-skills/writing-plans .agents/skills/agent-skills/create-prd
printf '[server]\nport = 8080\n' >config.toml
printf 'http {\n  server {\n    listen 80;\n  }\n}\n' >nginx.conf

python3 - <<'PY'
from pathlib import Path
p = Path("devenv.nix")
s = p.read_text()
load = "    (inputs.devenv-stdlib.lib.devenv.load {\n"
if load not in s:
    raise SystemExit("consumer-devenv.nix.example: expected lib.devenv.load call")
s = s.replace(load, load + """      categories = ./categories-overlay.nix;
      devenvModules = inputs.devenv;
      obligations = [
        {
          id = "acme.license";
          description = "license headers";
        }
      ];
""", 1)
imports = "  imports = [\n"
if imports not in s:
    raise SystemExit("consumer-devenv.nix.example: expected imports list")
s = s.replace(imports, imports + "    ./acceptance.nix\n", 1)
p.write_text(s)
PY

# #222: entering the shell must report missing generated files without writing them.
test ! -e .github/workflows/test.yml
run_consumer "Acceptance examples" 2>&1 | tee "$scratch/acceptance.log"
grep -q 'Applied presets' "$scratch/acceptance.log"
grep -q 'stdlib:update-generated' "$scratch/acceptance.log"
test ! -e .github/workflows/test.yml

if DEVENV_STDLIB_DRY_RUN=1 devenv tasks run --show-output stdlib:update-generated 2>&1 | tee "$scratch/dry-run.log"; then
  echo "Expected dry run to report missing generated files" >&2
  exit 1
fi
grep -q '==> ci:update-language-matrix (.github/workflows/test.yml)' "$scratch/dry-run.log"
test ! -e .github/workflows/test.yml
devenv tasks run stdlib:update-generated
test -s .github/workflows/test.yml
grep -q 'python' .github/workflows/test.yml
grep -q '>>> devenv-stdlib >>>' .gitignore
DEVENV_STDLIB_DRY_RUN=1 devenv tasks run stdlib:update-generated

devenv tasks run --mode all acme:build
diff -u <(printf 'before\nbuild\nafter\n') .devenv-workflow

devenv tasks run --show-output nix-unit:test
compgen -G 'junit/nix-unit-*acme-ruff*.xml' >/dev/null

echo "==> #221 Rust language example"
mkdir -p "$scratch/rust"
cp devenv.yaml devenv.lock flake.nix flake.lock "$scratch/rust/"
cp "$root/consumer-devenv.nix.example" "$scratch/rust/devenv.nix"
cp -R "$root/examples/starter-presets/starter" "$scratch/rust-starter"
mkdir -p "$scratch/rust/presets" "$scratch/rust/tools"
mv "$scratch/rust-starter" "$scratch/rust/presets/starter"
cat >"$scratch/rust/devenv.local.nix" <<'EOF'
{ config, ... }:
{
  presets.starter.baseline.enable = true;
  languages.rust.enable = true;
  supported.rust.min = "1.85.0";
  supported.rust.edition = "2024";
  presets.rust.lint.clippy.enable = true;

  # #217: documented mr-boxington workflow.
  presets.acme.cache.enable = true;

  # #215: Form A overlay.
  assertions = [
    {
      assertion = config.presets.rust.lint.clippy.result.applied;
      message = "#221 Rust clippy preset did not apply";
    }
    {
      assertion = config.tools.mr-boxington.enable;
      message = "#217 mr-boxington workflow preset did not enable its tool";
    }
  ];
}
EOF
mkdir -p "$scratch/rust/presets/acme"
cp presets/acme/cache.nix "$scratch/rust/presets/acme/cache.nix"
cat >"$scratch/rust/categories-overlay.nix" <<'EOF'
{
  lang.python.spikes.lab.description = "Python spike tools.";
}
EOF
python3 - "$scratch/rust/devenv.nix" <<'PY'
from pathlib import Path
import sys
p = Path(sys.argv[1])
s = p.read_text()
load = "    (inputs.devenv-stdlib.lib.devenv.load {\n"
if load not in s:
    raise SystemExit("consumer-devenv.nix.example: expected lib.devenv.load call")
p.write_text(s.replace(load, load + "      categories = ./categories-overlay.nix;\n", 1))
PY
(
  cd "$scratch/rust"
  git init --object-format=sha1 -q
  devenv eval languages.rust.enable
  devenv eval tools.mr-boxington.enable
)

echo "==> Fresh-consumer smoke test passed"
