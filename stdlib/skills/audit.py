"""Verify recorded security reviews and stage recommended skills for skills-evals.

Usage: python3 stdlib/skills/audit.py --stage /tmp/skills-audit
"""

import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SECURITY_AUDITOR = "agentnode-dev/skills-security-audit"
SECURITY_REVISION = "24b005b16a7d0347c7cded0393c0b2ef98dc78a9"


def load(path):
    return json.loads(path.read_text())


def audit(root, stage, security_dir=None):
    errors = []
    declarations = json.loads(
        subprocess.check_output(
            [
                "nix-instantiate",
                "--eval",
                "--strict",
                "--json",
                str(root / "stdlib/skills/recommended.nix"),
            ],
            cwd=root,
            text=True,
        )
    )
    lock = load(root / "stdlib/skills/lock.json")
    reviews = load(root / "stdlib/skills/security-audit.json")
    cases = root / "stdlib/skills/evals/cases"

    if not declarations:
        errors.append("the recommended skill list is empty")
    names = [d["name"] for d in declarations]
    if len(names) != len(set(names)):
        errors.append("the recommended skill list contains duplicate names")

    if (
        reviews.get("auditor") != SECURITY_AUDITOR
        or reviews.get("revision") != SECURITY_REVISION
    ):
        errors.append(
            "security reviews do not name the pinned skills-security-audit revision"
        )
    if security_dir is not None:
        for relative in (
            "skills/skills-security-audit/SKILL.md",
            "skills/skills-security-audit/references/security-rules.md",
        ):
            if not (security_dir / relative).is_file():
                errors.append(f"skills-security-audit is missing {relative}")

    recorded = reviews.get("skills", {})
    for extra in sorted(set(recorded) - set(names)):
        errors.append(
            f"{extra}: security review exists but the skill is not recommended"
        )
    case_names = {p.stem for p in cases.glob("*.json")}
    for extra in sorted(case_names - set(names)):
        errors.append(
            f"{extra}: evaluation case exists but the skill is not recommended"
        )

    staged = []
    for decl in declarations:
        name = decl["name"]
        entry = lock.get("skills", {}).get(name)
        review = recorded.get(name)
        if entry is None:
            errors.append(f"{name}: missing from the shipped skill lock")
            continue
        source = lock.get("sources", {}).get(entry.get("source"), {})
        if entry.get("source") != decl["source"] or entry.get("path") != decl["path"]:
            errors.append(f"{name}: shipped lock does not match the declaration")

        directory = root / ".agents/skills" / entry["namespace"] / name
        if not (directory / "SKILL.md").is_file():
            errors.append(f"{name}: {directory.relative_to(root)}/SKILL.md is missing")
            continue
        actual = subprocess.check_output(
            [
                "nix",
                "--extra-experimental-features",
                "nix-command",
                "hash",
                "path",
                "--sri",
                str(directory),
            ],
            cwd=root,
            text=True,
        ).strip()
        if actual != entry.get("hash"):
            errors.append(f"{name}: installed content does not match the shipped lock")

        if review is None:
            errors.append(f"{name}: no security review")
        else:
            expected = {
                "source": entry.get("source"),
                "path": entry.get("path"),
                "rev": source.get("rev"),
                "hash": actual,
            }
            for key, value in expected.items():
                if value is None or review.get(key) != value:
                    errors.append(
                        f"{name}: security review is stale or missing ({key})"
                    )
            counts = [review.get(k) for k in ("critical", "warning", "info")]
            if any(type(c) is not int or c < 0 for c in counts):
                errors.append(f"{name}: invalid security finding counts")
            else:
                score = min(10.0, counts[0] * 2.0 + counts[1] * 0.8 + counts[2] * 0.2)
                if counts[0] or score > 2.0:
                    errors.append(
                        f"{name}: security review did not pass (score {score:.1f})"
                    )
            if (
                not isinstance(review.get("summary"), str)
                or not review["summary"].strip()
            ):
                errors.append(f"{name}: security review has no summary")

        case = cases / f"{name}.json"
        if not case.is_file():
            errors.append(f"{name}: no skills-evals case")
        else:
            data = load(case)
            trigger = data.get("trigger", {})
            if (
                data.get("artifact") != name
                or not trigger.get("positive")
                or not trigger.get("negative")
            ):
                errors.append(
                    f"{name}: evaluation case needs positive and negative triggers"
                )
        staged.append((name, directory))

    if errors:
        return errors

    if stage.exists() and any(stage.iterdir()):
        return [f"staging directory {stage} is not empty"]
    (stage / "skills").mkdir(parents=True, exist_ok=True)
    (stage / "evals/cases").mkdir(parents=True, exist_ok=True)
    for name, directory in staged:
        shutil.copytree(directory, stage / "skills" / name, symlinks=True)
        shutil.copy2(cases / f"{name}.json", stage / "evals/cases" / f"{name}.json")
    print(
        f"{len(staged)} recommended skills have current security reviews; staged in {stage}"
    )
    return []


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--stage", required=True, type=Path)
    parser.add_argument("--security-dir", type=Path)
    args = parser.parse_args()
    errors = audit(ROOT, args.stage.resolve(), args.security_dir)
    for error in errors:
        print(f"skills audit: {error}", file=sys.stderr)
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
