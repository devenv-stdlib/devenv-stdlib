#!/usr/bin/env python3
"""Reject Nix files that reach the framework by path.

Two rules, checked on *.nix files:

1. A file may name the stdlib/ directory by path only when it lives under
   stdlib/, is flake.nix, or is a test listed in the allowlist. Everything
   else takes the `stdlib` argument or the pin's `lib` output.
2. A leaf, meaning a file under tools/ or presets/ outside tests/
   directories, may not name a path outside its own tree.

Usage: import-guard.py --allow ALLOWLIST [--root DIR] [FILE...]

With no FILE, every tracked *.nix file is checked. The allowlist itself is
checked on every run: sorted, tests only, and no entry that has stopped
naming stdlib/.
"""

from __future__ import annotations

import argparse
import posixpath
import re
import subprocess
import sys
from pathlib import Path

FRAMEWORK_DIR = "stdlib"
LEAF_ROOTS = ("tools", "presets")
VENDORED = (".agents/skills/",)

# ./a/b.nix, ../a, ../../a/b: a relative path literal.
RELATIVE_PATH = re.compile(r"(?<![\w./+~-])(\.\.?(?:/[\w.+-]+)+)")
# <nixpkgs/lib>, <devenv4monorepo/stdlib>: a search-path lookup.
SEARCH_PATH = re.compile(r"<([\w.+-]+(?:/[\w.+-]+)*)>")
# root + "/stdlib", "${root}/stdlib/tool.nix": a string piece that starts
# with the directory.
STRING_PATH = re.compile(r"/" + FRAMEWORK_DIR + r"(?![\w.+-])")


def split_code(text: str) -> tuple[str, list[tuple[int, str]]]:
    """Separate Nix code from comments and string text.

    Returns the text with everything but code blanked out (line numbers and
    columns kept), and the start of each piece of string text as
    (line number, text). A piece starts after an opening quote or after an
    interpolation closes. Code inside ${ } counts as code.
    """
    code = []
    pieces: list[tuple[int, str]] = []
    # Each frame is "code", "string" ("…") or "indented" (''…''). A code
    # frame opened by ${ carries its brace depth.
    frames: list[list] = [["code", None]]
    line = 1
    index = 0
    length = len(text)

    def blank(count: int) -> None:
        nonlocal index, line
        for char in text[index : index + count]:
            code.append("\n" if char == "\n" else " ")
            if char == "\n":
                line += 1
        index += count

    def start_piece() -> None:
        pieces.append((line, text[index : index + 80].split("\n", 1)[0]))

    while index < length:
        kind = frames[-1][0]
        rest = text[index : index + 3]
        if kind == "code":
            if rest.startswith("#"):
                end = text.find("\n", index)
                blank((end if end != -1 else length) - index)
            elif rest.startswith("/*"):
                end = text.find("*/", index + 2)
                blank((end + 2 if end != -1 else length) - index)
            elif rest.startswith("''"):
                blank(2)
                frames.append(["indented", None])
                start_piece()
            elif rest.startswith('"'):
                blank(1)
                frames.append(["string", None])
                start_piece()
            elif rest.startswith("{") and frames[-1][1] is not None:
                frames[-1][1] += 1
                code.append("{")
                index += 1
            elif rest.startswith("}") and frames[-1][1] is not None:
                if frames[-1][1] == 0:
                    frames.pop()
                    blank(1)
                    start_piece()
                else:
                    frames[-1][1] -= 1
                    code.append("}")
                    index += 1
            else:
                char = text[index]
                code.append(char)
                if char == "\n":
                    line += 1
                index += 1
        elif kind == "string":
            if rest.startswith("\\"):
                blank(2)
            elif rest.startswith("${"):
                blank(2)
                frames.append(["code", 0])
            elif rest.startswith('"'):
                blank(1)
                frames.pop()
            else:
                blank(1)
        else:
            if rest == "'''" or rest == "''$":
                blank(3)
            elif rest == "''\\":
                blank(4)
            elif rest.startswith("$$"):
                blank(2)
            elif rest.startswith("${"):
                blank(2)
                frames.append(["code", 0])
            elif rest.startswith("''"):
                blank(2)
                frames.pop()
            else:
                blank(1)
    return "".join(code), pieces


def resolve(file: str, literal: str) -> str:
    """Repository-relative target of a relative path literal in `file`."""
    return posixpath.normpath(posixpath.join(posixpath.dirname(file), literal))


def inside(target: str, directory: str) -> bool:
    return target == directory or target.startswith(directory + "/")


def is_test(file: str) -> bool:
    return inside(file, "tests") or "/tests/" in file


def leaf_root(file: str) -> str | None:
    """tools or presets when `file` is a leaf, else None."""
    for root in LEAF_ROOTS:
        if inside(file, root) and not is_test(file):
            return root
    return None


def stdlib_references(file: str, text: str) -> list[tuple[int, str]]:
    """(line number, what was written) for each reference to stdlib/ by path."""
    found = []
    code, pieces = split_code(text)
    for number, line in enumerate(code.splitlines(), start=1):
        for match in RELATIVE_PATH.finditer(line):
            if inside(resolve(file, match.group(1)), FRAMEWORK_DIR):
                found.append((number, match.group(1)))
        for match in SEARCH_PATH.finditer(line):
            if FRAMEWORK_DIR in match.group(1).split("/"):
                found.append((number, match.group(0)))
    for number, piece in pieces:
        if STRING_PATH.match(piece):
            found.append((number, '"/' + FRAMEWORK_DIR + '…"'))
    return sorted(found)


def outside_references(file: str, root: str, text: str) -> list[tuple[int, str, str]]:
    """(line number, what was written, where it points) for each path a leaf
    names outside `root`."""
    found = []
    code, _ = split_code(text)
    for number, line in enumerate(code.splitlines(), start=1):
        for match in RELATIVE_PATH.finditer(line):
            target = resolve(file, match.group(1))
            if not inside(target, root):
                found.append((number, match.group(1), target))
        for match in SEARCH_PATH.finditer(line):
            found.append((number, match.group(0), "a search path"))
    return found


def read_allowlist(path: Path) -> list[str]:
    entries = []
    for raw in path.read_text().splitlines():
        entry = raw.split("#", 1)[0].strip()
        if entry:
            entries.append(entry)
    return entries


def check_allowlist(root: Path, name: str, entries: list[str]) -> list[str]:
    problems = []
    if entries != sorted(set(entries)):
        problems.append(f"{name}: keep the entries sorted, one per file")
    for entry in entries:
        file = root / entry
        if not is_test(entry):
            problems.append(f"{name}: {entry} is not a test. Only tests can be listed.")
        elif not file.is_file():
            problems.append(f"{name}: {entry} does not exist. Remove the entry.")
        elif not stdlib_references(entry, file.read_text()):
            problems.append(
                f"{name}: {entry} no longer names {FRAMEWORK_DIR}/ by path. Remove the entry."
            )
    return problems


def check_file(file: str, text: str, allowed: set[str], allow_name: str) -> list[str]:
    problems = []
    exempt = inside(file, FRAMEWORK_DIR) or file == "flake.nix" or file in allowed
    if not exempt:
        for number, written in stdlib_references(file, text):
            problems.append(
                f"{file}:{number}: stdlib.assert.import-guard: forbidden relative stdlib import: {written}. "
                f"Take the stdlib argument or the pin's lib output instead. "
                f"Only {FRAMEWORK_DIR}/, flake.nix and the tests listed in {allow_name} may do this."
            )
    root = leaf_root(file)
    if root is not None:
        for number, written, target in outside_references(file, root, text):
            problems.append(
                f"{file}:{number}: leaves {root}/ ({written} is {target}). "
                f"A file under {root}/ may name paths only inside {root}/."
            )
    return problems


def tracked_nix_files(root: Path) -> list[str]:
    listed = subprocess.run(
        ["git", "-C", str(root), "ls-files", "-z", "--", "*.nix"],
        check=True,
        capture_output=True,
    ).stdout.decode()
    return [file for file in listed.split("\0") if file]


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(
        description="Reject Nix files that reach the framework by path."
    )
    parser.add_argument(
        "--allow", required=True, help="file listing the tests that may name stdlib/"
    )
    parser.add_argument(
        "--root", default=".", help="repository root (default: current directory)"
    )
    parser.add_argument(
        "files", nargs="*", help="files to check (default: every tracked *.nix file)"
    )
    args = parser.parse_args(argv)

    root = Path(args.root).resolve()
    allow_path = Path(args.allow)
    if not allow_path.is_absolute():
        allow_path = root / allow_path
    try:
        allow_name = allow_path.resolve().relative_to(root).as_posix()
    except ValueError:
        allow_name = str(allow_path)
    entries = read_allowlist(allow_path)

    # An entry that is not a test is reported and buys no exception.
    allowed = {entry for entry in entries if is_test(entry)}

    files = args.files or tracked_nix_files(root)
    problems = check_allowlist(root, allow_name, entries)
    for given in files:
        path = Path(given)
        file = (
            (path if path.is_absolute() else root / path)
            .resolve()
            .relative_to(root)
            .as_posix()
        )
        if not file.endswith(".nix") or file.startswith(VENDORED):
            continue
        target = root / file
        if not target.is_file():
            continue
        problems.extend(check_file(file, target.read_text(), allowed, allow_name))

    for problem in problems:
        print(problem, file=sys.stderr)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
