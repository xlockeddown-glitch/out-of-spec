#!/usr/bin/env python3
"""Tests for raise_protocol.py, in throwaway repositories. Run: python tools/test_raise_protocol.py"""
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent / "raise_protocol.py"
GAME = "scripts/autoload/CoopSession.gd"
PIN = "tests/helpers/protocol_pin.gd"


class RaiseProtocol(unittest.TestCase):
    def setUp(self) -> None:
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)
        self.root = Path(self.dir.name)
        (self.root / "tools").mkdir()
        shutil.copy(SCRIPT, self.root / "tools")
        self.git("init", "-q")
        self.git("config", "user.name", "Test")
        self.git("config", "user.email", "test@example.invalid")
        self.git("config", "core.autocrlf", "false")
        self.write("246", "246")
        self.commit()
        self.git("update-ref", "refs/remotes/origin/main", "HEAD")

    def git(self, *args: str) -> None:
        subprocess.run(["git", *args], cwd=self.root, check=True, capture_output=True)

    def commit(self) -> None:
        self.git("add", "-A")
        self.git("commit", "-qm", "x")

    def write(self, game: str, pin: str) -> None:
        for path, text in ((GAME, f"const PROTOCOL: int = {game}\r\n"), (PIN, f"const EXPECTED: int = {pin}  # why\n")):
            (self.root / path).parent.mkdir(parents=True, exist_ok=True)
            (self.root / path).write_bytes(text.encode())

    def files(self) -> tuple:
        return (self.root / GAME).read_bytes(), (self.root / PIN).read_bytes()

    def run_it(self) -> int:
        return subprocess.run([sys.executable, "tools/raise_protocol.py"], cwd=self.root, capture_output=True).returncode

    def refused(self) -> None:
        before = self.files()
        self.assertNotEqual(self.run_it(), 0)
        self.assertEqual(self.files(), before)

    def test_raises_both_once(self) -> None:
        raised = (b"const PROTOCOL: int = 247\r\n", b"const EXPECTED: int = 247  # why\n")
        for _ in range(2):
            self.assertEqual(self.run_it(), 0)
            self.assertEqual(self.files(), raised)

    def test_refuses_a_branch_behind_main(self) -> None:
        self.git("checkout", "-qb", "batch")
        self.git("commit", "-q", "--allow-empty", "-m", "other")
        self.git("update-ref", "refs/remotes/origin/main", "HEAD")
        self.git("reset", "-q", "--hard", "HEAD~1")
        self.refused()

    def test_refuses_numbers_that_do_not_fit(self) -> None:
        for game, pin in (("248", "248"), ("245", "245"), ("247", "246"), ("246 + 1", "246")):
            with self.subTest(game=game, pin=pin):
                self.write(game, pin)
                self.refused()


if __name__ == "__main__":
    unittest.main()
