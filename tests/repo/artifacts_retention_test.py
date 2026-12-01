"""Assertion tests for tools/repo/artifacts_retention.py and tools/repo/artifacts.py.

Builds a throw-away artifacts tree in a temp folder; never touches the real one.
Run: python -I tests/repo/artifacts_retention_test.py
"""
import datetime as dt
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "repo"))

import artifacts  # noqa: E402
import artifacts_retention as ar  # noqa: E402


def touch(path: Path, size: int = 10, age: float = 0.0) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(b"x" * size)
    stamp = time.time() - age
    os.utime(path, (stamp, stamp))


class ParseNameTest(unittest.TestCase):
    def check(self, name, series, is_dir=True, versioned=True):
        parsed = ar.parse_name(name, is_dir)
        self.assertEqual((parsed.series, parsed.versioned), (series, versioned), name)

    def test_version_markers(self):
        self.check("visual-blind-20261116-v3", "visual-blind")
        self.check("chapter1-candidate-1fadfd1", "chapter1-candidate")
        self.check("oriha-mainline-dd3807d", "oriha-mainline")
        self.check("eval-20261116t153849-6cec33c3", "eval")
        self.check("multidimension-20261117-124938", "multidimension")
        self.check("wake-blind-20261118-fec773f", "wake-blind")
        self.check("review-bundle-20261114-terra-lossless", "review-bundle-terra-lossless")
        self.check("20261202-wake-window", "wake-window")
        self.check("story-capture-20261114-terra.zip", "story-capture-terra.zip", is_dir=False)
        self.check("20261115-020340.rar", "(dated).rar", is_dir=False)

    def test_unversioned(self):
        self.check("mainline-development", "mainline-development", versioned=False)
        self.check("gameplay_reviews.json", "gameplay_reviews.json", is_dir=False, versioned=False)
        self.check("deadbeef-cafe", "deadbeef-cafe", versioned=False)  # hex words without digits stay


class RetentionTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        a = self.art = self.root / "artifacts"
        for n, age in ((1, 300), (2, 200), (3, 100)):
            touch(a / f"acceptance/visual-blind-20261116-v{n}/shot.png", 100, age)
        for h, age in (("aaaa111", 50), ("bbbb222", 40), ("cccc333", 30), ("dddd444", 20)):
            touch(a / f"acceptance/chapter1-candidate-{h}/report.json", 1000, age)
        touch(a / "acceptance/mainline-development/keep.json")             # unversioned: never pruned
        touch(a / "acceptance/terra-20261116/only.json")                   # single copy: kept
        touch(a / "acceptance/opening-20261116-v1/latest.json.previous")    # residue inside a kept unit
        for i in range(3):
            run = a / f"evaluation/runs/eval-2026111{i}t120000-0000aaa{i}"
            touch(run / "status.json", 5, 100 - i)
            (run / "xdg/config").mkdir(parents=True)
            touch(run / "fixtures/roundtrip.json.corrupt", 7)
        touch(a / "evaluation/runs/eval-20261112t120000-0000aaa2/xdg/data/cache.bin", 50)
        touch(a / "review-bundle-20261114-terra/a.txt", 1, 10)
        touch(a / "review-bundle-20261115-terra/a.txt", 1, 5)
        touch(a / "tmp/scratch.txt", 3)
        (a / "review/empty/deeper").mkdir(parents=True)
        touch(a / "review/focused/note.md")
        touch(a / "review/focused/note.md.tmp")

    def tearDown(self):
        self.tmp.cleanup()

    def plan(self, keep=2):
        return ar.build_plan(self.art, keep)

    def paths(self, plan, kind):
        return sorted(i.path for i in plan.items if i.kind == kind)

    def test_series_keep_newest(self):
        plan = self.plan()
        self.assertEqual(self.paths(plan, "series"), [
            "acceptance/chapter1-candidate-aaaa111",
            "acceptance/chapter1-candidate-bbbb222",
            "acceptance/visual-blind-20261116-v1",
            "evaluation/runs/eval-20261110t120000-0000aaa0",
        ])
        keep1 = self.paths(self.plan(keep=1), "series")
        self.assertIn("acceptance/visual-blind-20261116-v2", keep1)
        self.assertIn("review-bundle-20261114-terra", keep1)
        self.assertNotIn("review-bundle-20261115-terra", keep1)
        self.assertFalse(any("mainline-development" in p or "terra-20261116" in p for p in keep1))

    def test_residue(self):
        plan = self.plan()
        self.assertEqual(self.paths(plan, "scratch-dir"), ["tmp"])
        self.assertEqual(self.paths(plan, "empty-dir"), [
            "evaluation/runs/eval-20261111t120000-0000aaa1/xdg",
            "review/empty",
        ])
        # Non-empty sandbox is listed as such; residue inside a pruned run is not double counted.
        self.assertEqual(self.paths(plan, "xdg-sandbox"), ["evaluation/runs/eval-20261112t120000-0000aaa2/xdg"])
        self.assertEqual(self.paths(plan, "residue-file"), ["review/focused/note.md.tmp"])
        # Folders holding nothing but residue go as a whole, so no empty shells are left behind.
        self.assertEqual(self.paths(plan, "residue-only-dir"), [
            "acceptance/opening-20261116-v1",
            "evaluation/runs/eval-20261111t120000-0000aaa1/fixtures",
            "evaluation/runs/eval-20261112t120000-0000aaa2/fixtures",
        ])
        total = ar.summarize(plan)
        self.assertEqual(total["files"], sum(i.files for i in plan.items))
        self.assertEqual(total["by_category"]["acceptance"]["files"], 4)

    def test_dry_run_reports_and_deletes_nothing(self):
        before = sorted(p for p in self.art.rglob("*"))
        out = self.root / ".runtime/artifacts_retention"
        self.assertEqual(ar.main(["--root", str(self.root)]), 0)
        self.assertEqual(sorted(p for p in self.art.rglob("*")), before)
        data = json.loads((out / "report.json").read_text(encoding="utf-8"))
        self.assertEqual(data["plan_hash"], self.plan().plan_hash)
        self.assertIn(data["plan_hash"], (out / "report.md").read_text(encoding="utf-8"))

    def test_apply_requires_matching_hash(self):
        plan = self.plan()
        with self.assertRaises(SystemExit):
            ar.main(["--root", str(self.root), "--apply"])
        with self.assertRaises(SystemExit):
            ar.main(["--root", str(self.root), "--apply", "--confirm", "0" * 16])
        with self.assertRaises(SystemExit):  # hash of keep=2 does not authorise keep=1
            ar.main(["--root", str(self.root), "--keep", "1", "--apply", "--confirm", plan.plan_hash])
        self.assertTrue((self.art / "tmp/scratch.txt").exists())
        self.assertEqual(ar.main(["--root", str(self.root), "--apply", "--confirm", plan.plan_hash]), 0)
        for item in plan.items:
            self.assertFalse((self.art / item.path).exists(), item.path)
        self.assertTrue((self.art / "acceptance/mainline-development/keep.json").exists())
        self.assertTrue((self.art / "acceptance/visual-blind-20261116-v3/shot.png").exists())
        self.assertTrue((self.art / "review/focused/note.md").exists())
        self.assertEqual(self.plan().items, [])


class SeriesRefinementTest(unittest.TestCase):
    def test_eval_runs_grouped_by_profile(self):
        with tempfile.TemporaryDirectory() as tmp:
            runs = Path(tmp) / "artifacts/evaluation/runs"
            profiles = ["room_fast", "room_fast", "room_fast", "chapter1_ui", "scenario"]
            for i, profile in enumerate(profiles):
                launch = {"profile": profile}
                if profile == "scenario":
                    launch["scenario_path"] = "C:\\x\\test_scenarios\\wake.yaml"
                touch(runs / f"eval-2026111{i}t120000-0000aaa{i}/status.json")
                (runs / f"eval-2026111{i}t120000-0000aaa{i}/launch.json").write_text(json.dumps(launch))
            plan = ar.build_plan(Path(tmp) / "artifacts", keep=2)
            self.assertEqual([i.path for i in plan.items], ["evaluation/runs/eval-20261110t120000-0000aaa0"])
            names = sorted(s.series for s in plan.series)
            self.assertEqual(names, ["eval[chapter1_ui]", "eval[room_fast]", "eval[scenario:wake]"])

    def test_hash_series_also_keeps_newest_commits(self):
        git = shutil.which("git")
        if not git:
            self.skipTest("git not available")
        with tempfile.TemporaryDirectory() as tmp:
            repo = Path(tmp)
            env = dict(os.environ, GIT_AUTHOR_NAME="t", GIT_AUTHOR_EMAIL="t@t", GIT_COMMITTER_NAME="t",
                       GIT_COMMITTER_EMAIL="t@t")
            subprocess.run([git, "init", "-q", str(repo)], check=True, env=env)
            commits = []
            for n in range(3):
                stamp = f"2026-11-1{n}T12:00:00"
                subprocess.run([git, "-C", str(repo), "commit", "-q", "--allow-empty", "-m", str(n)],
                               check=True, env=dict(env, GIT_AUTHOR_DATE=stamp, GIT_COMMITTER_DATE=stamp))
                commits.append(subprocess.run([git, "-C", str(repo), "rev-parse", "--short=7", "HEAD"],
                                              check=True, capture_output=True, text=True).stdout.strip())
            # Artifact file times run opposite to commit order: the oldest commit was built last.
            for n, commit in enumerate(commits):
                touch(repo / f"artifacts/acceptance/candidate-{commit}/r.json", 1, age=100 * n)
            plan = ar.build_plan(repo / "artifacts", keep=1, repo=repo)
            self.assertEqual([i.path for i in plan.items], [f"acceptance/candidate-{commits[1]}"])
            no_git = ar.build_plan(repo / "artifacts", keep=1)
            self.assertEqual(len(no_git.items), 2)


class ArtifactDirTest(unittest.TestCase):
    def test_layout(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = artifacts.artifact_dir("Evaluation/runs", "Wake Window", root=tmp,
                                          date=dt.date(2026, 12, 2))
            self.assertEqual(path, Path(tmp) / "artifacts/evaluation/runs/20261202-wake-window")
            self.assertTrue(path.is_dir())
            self.assertEqual(ar.parse_name(path.name, True).series, "wake-window")
            with self.assertRaises(ValueError):
                artifacts.artifact_dir("", "x", root=tmp)


if __name__ == "__main__":
    unittest.main(verbosity=2)
