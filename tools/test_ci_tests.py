"""Canned runner output through tools/ci_tests.py: a red run must never come out green.

Run by the workflow's first job, and by hand: python tools/test_ci_tests.py
"""
import contextlib
import io
import json
import os
import sys
import tempfile
import time
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import ci_tests  # noqa: E402

A, B = "test_a.gd", "test_b.gd"


def output(files, lines, passed, failed, closed=True):
    mark = "Ran some (--only=" + ",".join(files) + "). This is not the whole suite."
    end = [f"Tests: {passed} passed, {failed} failed", mark] if closed else []
    return [mark, *lines, *end]


class Case(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        (self.root / "tests").mkdir()
        for name in (A, B):
            (self.root / "tests" / name).write_text("", encoding="utf-8")
        self.out = self.root / "out"
        self.out.mkdir()
        for patch in (mock.patch.object(ci_tests, "ROOT", self.root), mock.patch.dict(os.environ)):
            patch.start()
            self.addCleanup(patch.stop)
        for key in ("TESTS", "GITHUB_STEP_SUMMARY", "CI_SHA"):
            os.environ.pop(key, None)
        os.environ["GODOT"] = "godot"

    def group(self, *runs):
        """One group of both files; each run is (lines, exit code), the later ones second tries."""
        left = list(runs)

        def popen(*_args, **_kwargs):
            lines, code = left.pop(0)
            return mock.Mock(stdout=iter(line + "\n" for line in lines), wait=lambda: code, pid=0)

        with mock.patch.object(ci_tests.subprocess, "Popen", popen), contextlib.redirect_stdout(io.StringIO()):
            ci_tests.run_group(0, [A, B], self.out)
        self.assertEqual(left, [])
        return json.loads((self.out / "group0.json").read_text(encoding="utf-8"))

    def report(self):
        said = io.StringIO()
        with contextlib.redirect_stdout(said):
            code = ci_tests.report(self.out)
        return code, said.getvalue()

    def test_green_and_child_output_left_out(self):
        child = ["FAIL test_fixture.gd::test_x: meant to fail", "Tests: 0 passed, 1 failed",
                 "(--only=test_fixture.gd). This is not"]
        os.environ["CI_SHA"] = "abc123"
        got = self.group((output([A, B], [f"PASS {A}::test_1", *child, f"PASS {B}::test_2"], 2, 0), 0))
        self.assertTrue(got["ok"])
        self.assertEqual((got["passed"], got["fails"]), (2, []))
        code, text = self.report()
        self.assertEqual(code, 0)
        self.assertTrue(text.startswith("## PASS FULL\nCommit: abc123\n"), text)

    def test_missing_closing_mark(self):
        got = self.group((output([A, B], [f"PASS {A}::test_1", f"PASS {B}::test_2"], 2, 0, closed=False), 0))
        self.assertFalse(got["ok"])
        self.assertEqual(self.report()[0], 1)

    def test_exit_0_with_a_fail_line(self):
        got = self.group((output([A, B], [f"FAIL {A}::test_1: no", f"PASS {B}::test_2"], 2, 0), 0))
        self.assertFalse(got["ok"])
        self.assertEqual(self.report()[0], 1)

    def test_failure_with_no_file_gets_no_second_try(self):
        lines = [f"PASS {A}::test_1", "FAIL script error", f"PASS {B}::test_2"]
        got = self.group((output([A, B], lines, 2, 1), 1))
        self.assertFalse(got["ok"])
        self.assertIn("FAIL script error", got["fails"])
        self.assertEqual(self.report()[0], 1)

    def test_second_try_passes(self):
        got = self.group((output([A, B], [f"FAIL {A}::test_1: slow", f"PASS {B}::test_2"], 1, 1), 1),
                         (output([A], [f"PASS {A}::test_1"], 1, 0), 0))
        self.assertTrue(got["ok"])
        code, text = self.report()
        self.assertEqual(code, 0)
        self.assertIn("## PASS FULL, 1 only on second try", text)
        self.assertIn(f"::warning::Passed only on second try: FAIL {A}::test_1: slow", text)

    def test_second_try_fails(self):
        first = (output([A, B], [f"FAIL {A}::test_1: no", f"PASS {B}::test_2"], 1, 1), 1)
        got = self.group(first, (output([A], [f"FAIL {A}::test_1: no"], 0, 1), 1))
        self.assertFalse(got["ok"])
        self.assertEqual(self.report()[0], 1)

    def test_missing_group_file(self):
        self.assertEqual(self.report()[0], 1)
        self.group((output([A, B], [f"PASS {A}::test_1", f"PASS {B}::test_2"], 2, 0), 0))
        (self.root / "tests" / "test_c.gd").write_text("", encoding="utf-8")  # in no group
        code, text = self.report()
        self.assertEqual(code, 1)
        self.assertIn("Never started: test_c.gd", text)

    def test_file_with_no_result(self):
        self.group((output([A, B], [f"PASS {A}::test_1"], 1, 0), 0))
        code, text = self.report()
        self.assertEqual(code, 1)
        self.assertIn("No result from: " + B, text)

    def test_chosen_files_are_called_a_subset(self):
        os.environ["TESTS"] = A
        self.assertIn("## FAIL SUBSET", self.report()[1])

    @unittest.skipUnless(hasattr(os, "killpg"), "needs process groups")
    def test_time_limit_ends_children_too(self):
        engine = self.root / "engine"
        engine.write_text("#!/bin/sh\nsleep 60 &\nsleep 60\n", encoding="utf-8")
        engine.chmod(0o755)
        os.environ["GODOT"] = str(engine)
        start = time.monotonic()
        _, code = ci_tests.run_files([A], self.root / "home", io.StringIO(), 1)
        self.assertNotEqual(code, 0)
        self.assertLess(time.monotonic() - start, 20)

    @unittest.skipUnless(sys.platform == "linux", "needs /proc and setsid")
    def test_time_limit_ends_a_child_in_its_own_session(self):
        engine = self.root / "engine"
        engine.write_text("#!/bin/sh\nsetsid sleep 60 &\nexit 0\n", encoding="utf-8")
        engine.chmod(0o755)
        os.environ["GODOT"] = str(engine)
        start = time.monotonic()
        ci_tests.run_files([A], self.root / "home", io.StringIO(), 1)
        self.assertLess(time.monotonic() - start, 20)


if __name__ == "__main__":
    unittest.main()
