"""Measure CI runs that pass after a failed attempt and enforce the flake budget."""

import argparse
import json
import os
import re
import subprocess
import sys
from datetime import datetime, timedelta, timezone
from urllib.parse import urlencode

FAILURES = {"failure", "timed_out", "startup_failure"}
MEANINGFUL = FAILURES | {"success"}
FIX_TITLE = re.compile(r"^(fix|test|ci)\(flake\):\s+\S", re.IGNORECASE)
FIX_BODY = re.compile(r"^\s*Flake fix:\s*\S.*$", re.IGNORECASE | re.MULTILINE)
FEATURE = re.compile(r"^feat(?:\([^)]*\))?!?:", re.IGNORECASE)


def parse_time(value):
    return datetime.fromisoformat(value.replace("Z", "+00:00")).astimezone(timezone.utc)


def stamp(value):
    return value.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


class GitHub:
    def __init__(self, repo):
        self.repo = repo

    def get(self, path, **params):
        query = "?" + urlencode(params) if params else ""
        result = subprocess.run(
            ["gh", "api", f"repos/{self.repo}/{path}{query}"],
            text=True,
            capture_output=True,
            check=False,
        )
        if result.returncode:
            raise RuntimeError(
                f"GitHub API request failed for {path}: {result.stderr.strip()}"
            )
        return json.loads(result.stdout)


def is_flake_fix(pr):
    return bool(
        FIX_TITLE.search(pr.get("title") or "")
        and FIX_BODY.search(pr.get("body") or "")
    )


def last_fix(api, branch, start, end):
    latest = None
    page = 1
    while True:
        prs = api.get(
            "pulls",
            state="closed",
            base=branch,
            sort="updated",
            direction="desc",
            per_page=100,
            page=page,
        )
        for pr in prs:
            merged = pr.get("merged_at")
            if merged and is_flake_fix(pr):
                when = parse_time(merged)
                if start <= when <= end and (latest is None or when > latest[0]):
                    latest = (when, pr["number"])
        if len(prs) < 100 or parse_time(prs[-1]["updated_at"]) < start:
            return latest
        page += 1


def list_runs(api, start, end):
    params = {"created": f"{stamp(start)}..{stamp(end)}", "per_page": 100, "page": 1}
    path = "actions/workflows/ci.yml/runs"
    first = api.get(path, **params)
    if first["total_count"] >= 1000:
        seconds = int((end - start).total_seconds())
        if seconds < 1:
            raise RuntimeError("Too many CI runs in one second to measure completely")
        middle = start + timedelta(seconds=seconds // 2)
        return list_runs(api, start, middle) + list_runs(
            api, middle + timedelta(seconds=1), end
        )
    runs = list(first["workflow_runs"])
    page = 1
    batch = first["workflow_runs"]
    while len(batch) == 100:
        page += 1
        batch = api.get(path, **{**params, "page": page})["workflow_runs"]
        runs.extend(batch)
    if len({r["id"] for r in runs}) < first["total_count"]:
        raise RuntimeError(
            "GitHub returned an incomplete list of CI runs; rerun this check"
        )
    return runs


def classify(api, run):
    if run.get("status") != "completed":
        return "pending"
    attempts = []
    for attempt in range(1, run.get("run_attempt", 1)):
        previous = api.get(f"actions/runs/{run['id']}/attempts/{attempt}")
        attempts.append(previous.get("conclusion"))
    attempts.append(run.get("conclusion"))
    meaningful = [c for c in attempts if c in MEANINGFUL]
    if not meaningful:
        return "cancelled" if "cancelled" in attempts else "skipped"
    if meaningful[-1] == "success" and any(c in FAILURES for c in meaningful[:-1]):
        return "rerun-pass"
    return "other"


def measure(api, runs):
    counts = dict.fromkeys(
        ["pending", "cancelled", "skipped", "rerun-pass", "other"], 0
    )
    flaky = []
    seen = set()
    for run in runs:
        if run["id"] in seen:
            continue
        seen.add(run["id"])
        kind = classify(api, run)
        counts[kind] += 1
        if kind == "rerun-pass":
            flaky.append(run)
    total = counts["rerun-pass"] + counts["other"]
    return {
        "counts": counts,
        "total": total,
        "flaky": flaky,
        "exceeded": counts["rerun-pass"] * 10 > total,
    }


def pr_commits(api, pr):
    if pr.get("commits", 0) > 250:
        raise RuntimeError(
            "Pull request has more than 250 commits; split it before checking"
        )
    commits = []
    page = 1
    while True:
        batch = api.get(f"pulls/{pr['number']}/commits", per_page=100, page=page)
        commits.extend(batch)
        if len(batch) < 100:
            return commits
        page += 1


def gate(api, pr):
    # Read the current PR so edits to its title or description are reflected.
    pr = api.get(f"pulls/{pr['number']}")
    if not is_flake_fix(pr):
        return (
            False,
            (
                "Flake budget exceeded. Fix flakiness before feature work: use a "
                "`fix(flake): ...`, `test(flake): ...`, or `ci(flake): ...` PR title "
                "and add a `Flake fix: ...` line to the PR description."
            ),
        )
    for commit in pr_commits(api, pr):
        subject = commit["commit"]["message"].splitlines()[0]
        if FEATURE.match(subject):
            return False, f"Flake-fix pull request contains a feature commit: {subject}"
    return True, "Flake budget exceeded; this pull request is a dedicated flake fix."


def report(result, start, end, reset):
    c = result["counts"]
    total = result["total"]
    rate = (100 * c["rerun-pass"] / total) if total else 0
    lines = [
        "## CI flake budget",
        "",
        f"Window: {stamp(start)} to {stamp(end)}",
        "",
        f"- Rerun-pass rate: **{rate:.1f}%** ({c['rerun-pass']} of {total} measured runs)",
        f"- Budget: 10% — **{'exceeded' if result['exceeded'] else 'within budget'}**",
        f"- Excluded: {c['cancelled']} cancelled, {c['pending']} in progress, {c['skipped']} skipped or other",
    ]
    if reset:
        lines.append(
            f"- Window starts after flake-fix pull request #{reset[1]} was merged."
        )
    if result["flaky"]:
        lines += ["", "Runs that passed after a failed attempt:", ""]
        for run in result["flaky"]:
            lines.append(f"- [{run['id']}]({run['html_url']})")
    return "\n".join(lines) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", default=os.environ.get("GITHUB_REPOSITORY"))
    parser.add_argument("--branch", default="main")
    parser.add_argument("--days", type=int, default=14)
    parser.add_argument(
        "--end", help="End of the measurement window (ISO 8601); defaults to now"
    )
    parser.add_argument(
        "--pr-event", help="GitHub pull_request event JSON; enforce the budget"
    )
    args = parser.parse_args()
    if not args.repo:
        parser.error("--repo or GITHUB_REPOSITORY is required")
    if args.days < 1:
        parser.error("--days must be positive")

    api = GitHub(args.repo)
    end = (
        parse_time(args.end)
        if args.end
        else datetime.now(timezone.utc).replace(microsecond=0)
    )
    start = end - timedelta(days=args.days)
    reset = last_fix(api, args.branch, start, end)
    if reset:
        start = reset[0] + timedelta(seconds=1)
    runs = list_runs(api, start, end) if start <= end else []
    result = measure(api, runs)
    text = report(result, start, end, reset)
    ok = True
    if args.pr_event and result["exceeded"]:
        with open(args.pr_event, encoding="utf-8") as f:
            event = json.load(f)
        ok, message = gate(api, event["pull_request"])
        text += "\n" + message + "\n"
    print(text, end="")
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as f:
            f.write(text)
    if not ok:
        print(
            "::error::CI flake budget exceeded; submit a dedicated flake fix.",
            file=sys.stderr,
        )
    return 0 if ok else 1


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (RuntimeError, KeyError, ValueError, OSError) as exc:
        print(f"flake budget: {exc}", file=sys.stderr)
        sys.exit(1)
