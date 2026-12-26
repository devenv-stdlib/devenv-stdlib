#!/usr/bin/env python3
"""Check that GitHub Actions and reusable workflows use immutable references."""

import re
import subprocess
import sys
from pathlib import Path

import yaml

PINNED = re.compile(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+(?:/[^\s@]+)?@[0-9a-f]{40}")
DOCKER = re.compile(r"docker://[^\s@]+@sha256:[0-9a-f]{64}")
GENERATOR_USES = re.compile(r"""\buses:\s*(?:\\?["'])?([^\s"'\\]+)""")


def is_workflow(path):
    p = Path(path)
    if p.suffix not in (".yml", ".yaml"):
        return False
    return p.parent.as_posix() == ".github/workflows" or p.name in (
        "action.yml",
        "action.yaml",
    )


def allowed(value):
    if not isinstance(value, str):
        return False
    if value == "." or value.startswith("./"):
        return ".." not in Path(value).parts
    return bool(PINNED.fullmatch(value) or DOCKER.fullmatch(value))


def check_yaml(path, text):
    errors = []

    def fail(node, message):
        errors.append(f"{path}:{node.start_mark.line + 1}: {message}")

    def mapping(node):
        if node is None:
            return {}
        if not isinstance(node, yaml.MappingNode):
            fail(node, "expected a mapping")
            return {}
        result = {}
        for key, value in node.value:
            if not isinstance(key, yaml.ScalarNode):
                fail(key, "expected a scalar key")
                continue
            if key.value in result:
                fail(key, f"duplicate key {key.value!r}")
            result[key.value] = value
        return result

    def check_uses(node):
        entry = mapping(node)
        if "<<" in entry:
            fail(
                entry["<<"], "YAML merge keys are not supported; write steps explicitly"
            )
        if "uses" in entry:
            value = entry["uses"]
            ref = value.value if isinstance(value, yaml.ScalarNode) else None
            if not allowed(ref):
                fail(
                    value,
                    f"unpinned uses: {ref!r}; use a full 40-character commit SHA "
                    "(or a sha256 digest for docker://)",
                )

    def steps(node):
        if node is None:
            return
        if not isinstance(node, yaml.SequenceNode):
            fail(node, "expected a list of steps")
            return
        for step in node.value:
            check_uses(step)

    try:
        root = yaml.compose(text, Loader=yaml.SafeLoader)
    except yaml.YAMLError as exc:
        return [f"{path}: invalid YAML: {exc}"]
    if root is None:
        return errors
    doc = mapping(root)
    for job in mapping(doc.get("jobs")).values():
        check_uses(job)
        if isinstance(job, yaml.MappingNode):
            for key, value in job.value:
                if isinstance(key, yaml.ScalarNode) and key.value == "steps":
                    steps(value)
    if "runs" in doc:
        steps(mapping(doc["runs"]).get("steps"))
    return errors


def check_generator(path, text):
    errors = []
    for number, line in enumerate(text.splitlines(), 1):
        if line.lstrip().startswith("#"):
            continue
        for match in GENERATOR_USES.finditer(line):
            ref = match.group(1)
            # Dynamic attachments are checked in the generated workflow.
            if ref.startswith("${"):
                continue
            if not allowed(ref):
                errors.append(
                    f"{path}:{number}: unpinned uses: {ref!r}; "
                    "use a full 40-character commit SHA"
                )
    return errors


GENERATORS = [
    "stdlib/ci/backends/github_actions.nix",
    "stdlib/ci/private/github-actions-yaml.nix",
    "presets/ci/github_actions/advisories/_workflow-text.nix",
]


def main(args):
    if not args:
        out = subprocess.check_output(
            ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"]
        )
        args = [p for p in out.decode().split("\0") if p]
    errors = []
    for path in args:
        path = Path(path).as_posix()
        if not Path(path).is_file():
            continue
        if is_workflow(path):
            errors.extend(check_yaml(path, Path(path).read_text()))
        elif path in GENERATORS:
            errors.extend(check_generator(path, Path(path).read_text()))
    for error in errors:
        print(error, file=sys.stderr)
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
