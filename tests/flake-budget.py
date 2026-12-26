import importlib.util
import unittest
from datetime import timedelta
from pathlib import Path

path = Path(__file__).resolve().parents[1] / ".github/scripts/flake-budget.py"
spec = importlib.util.spec_from_file_location("flake_budget", path)
if spec is None or spec.loader is None:
    raise ImportError(f"Cannot load {path}")
fb = importlib.util.module_from_spec(spec)
spec.loader.exec_module(fb)


class FakeAPI:
    def __init__(self):
        self.runs = []
        self.attempts = {}
        self.prs = []
        self.commits = []
        self.pr: dict = {}

    def add(self, *conclusions, status="completed"):
        run_id = len(self.runs) + 1
        run = {
            "id": run_id,
            "status": status,
            "conclusion": conclusions[-1],
            "run_attempt": len(conclusions),
            "html_url": f"https://github.com/example/repo/actions/runs/{run_id}",
            "created_at": "2026-10-10T00:00:00Z",
        }
        self.runs.append(run)
        for i, conclusion in enumerate(conclusions[:-1], 1):
            self.attempts[f"actions/runs/{run_id}/attempts/{i}"] = {
                "conclusion": conclusion
            }
        return run

    def get(self, path, **params):
        if path in self.attempts:
            return self.attempts[path]
        if path == "pulls":
            return self.prs if params["page"] == 1 else []
        if path.startswith("pulls/") and path.endswith("/commits"):
            return self.commits if params["page"] == 1 else []
        if path.startswith("pulls/"):
            return self.pr
        if path == "actions/workflows/ci.yml/runs":
            start, end = params["created"].split("..")
            runs = [r for r in self.runs if start <= r["created_at"] <= end]
            offset = (params["page"] - 1) * 100
            return {
                "total_count": len(runs),
                "workflow_runs": runs[offset : offset + 100],
            }
        raise AssertionError(path)


class FlakeBudgetTest(unittest.TestCase):
    def setUp(self):
        self.api = FakeAPI()

    def test_classifies_attempts(self):
        cases = [
            (("success",), "other"),
            (("failure",), "other"),
            (("failure", "success"), "rerun-pass"),
            (("timed_out", "success"), "rerun-pass"),
            (("startup_failure", "success"), "rerun-pass"),
            (("cancelled",), "cancelled"),
            (("cancelled", "success"), "other"),
            (("cancelled", "cancelled"), "cancelled"),
            (("cancelled", "failure", "success"), "rerun-pass"),
            (("failure", "cancelled", "success"), "rerun-pass"),
            (("failure", "cancelled"), "other"),
            (("success", "success"), "other"),
            (("failure", "failure"), "other"),
            (("skipped",), "skipped"),
        ]
        for conclusions, expected in cases:
            with self.subTest(conclusions=conclusions):
                self.assertEqual(
                    fb.classify(self.api, self.api.add(*conclusions)), expected
                )
        pending = self.api.add(None, status="in_progress")
        self.assertEqual(fb.classify(self.api, pending), "pending")

    def test_threshold_and_cancelled_denominator(self):
        self.api.add("failure", "success")
        for _ in range(9):
            self.api.add("success")
        for _ in range(20):
            self.api.add("cancelled")
        result = fb.measure(self.api, self.api.runs + self.api.runs[:1])
        self.assertEqual(result["total"], 10)
        self.assertEqual(result["counts"]["cancelled"], 20)
        self.assertFalse(result["exceeded"])

        self.api.add("failure", "success")
        self.assertTrue(fb.measure(self.api, self.api.runs)["exceeded"])
        self.assertFalse(fb.measure(self.api, [])["exceeded"])

    def test_gate_requires_dedicated_flake_fix(self):
        self.api.pr = {"number": 1, "title": "feat: add feature", "body": ""}
        self.assertFalse(fb.gate(self.api, self.api.pr)[0])

        self.api.pr = {
            "number": 1,
            "title": "fix(flake): stabilize cache restore",
            "body": "",
        }
        self.assertFalse(fb.gate(self.api, self.api.pr)[0])

        self.api.pr["body"] = "Flake fix: serialize concurrent cache restores."
        self.api.commits = [{"commit": {"message": "fix: serialize cache restores"}}]
        self.assertTrue(fb.gate(self.api, self.api.pr)[0])

        self.api.commits.append(
            {"commit": {"message": "feat(ci): add another feature"}}
        )
        self.assertFalse(fb.gate(self.api, self.api.pr)[0])

    def test_merged_flake_fix_resets_window(self):
        start = fb.parse_time("2026-10-01T00:00:00Z")
        end = fb.parse_time("2026-10-15T00:00:00Z")
        fix = {
            "number": 2,
            "title": "test(flake): remove timing dependency",
            "body": "Flake fix: wait for the process to signal readiness.",
            "merged_at": "2026-10-10T00:00:00Z",
            "updated_at": "2026-10-10T00:00:00Z",
        }
        self.api.prs = [
            {**fix, "number": 3, "merged_at": None},
            {**fix, "number": 4, "title": "fix: unrelated bug"},
            fix,
        ]
        self.assertEqual(
            fb.last_fix(self.api, "main", start, end),
            (fb.parse_time(fix["merged_at"]), 2),
        )

    def test_pagination_and_large_windows(self):
        start = fb.parse_time("2026-10-10T00:00:00Z")
        for i in range(1005):
            run = self.api.add("success")
            run["created_at"] = fb.stamp(start + timedelta(seconds=i))
        runs = fb.list_runs(self.api, start, start + timedelta(days=1))
        self.assertEqual(len(runs), 1005)
        self.assertEqual(len({r["id"] for r in runs}), 1005)


if __name__ == "__main__":
    unittest.main()
