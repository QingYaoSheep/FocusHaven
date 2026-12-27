#!/usr/bin/env python3
"""Portable tests of simulator-host command bounds, not an iOS mock."""
import pathlib
import subprocess
import sys
import time
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
RUNNER = ROOT / "Scripts" / "run_bounded.py"


class BoundedHostTests(unittest.TestCase):
    def run_code(self, code, budget=2):
        return subprocess.run(
            [sys.executable, str(RUNNER), str(budget), sys.executable, "-c", code],
            text=True, capture_output=True, timeout=6, check=False
        )

    def test_success_output_and_status(self):
        result = self.run_code("print('same process evidence')")
        self.assertEqual(result.returncode, 0)
        self.assertEqual(result.stdout.strip(), "same process evidence")

    def test_failure_is_not_success(self):
        result = self.run_code("import sys; print('partial data'); sys.exit(9)")
        self.assertEqual(result.returncode, 9)
        self.assertIn("partial data", result.stdout)

    def test_deadline_and_partial_diagnostic(self):
        started = time.monotonic()
        result = self.run_code("import time; print('began',flush=True); time.sleep(20)", .3)
        self.assertEqual(result.returncode, 124)
        self.assertLess(time.monotonic() - started, 5)
        self.assertIn("began", result.stdout)
        self.assertIn("Host command exceeded", result.stderr)

    def run_recording(self,code,interval=.4,total=1.5):
        return subprocess.run(
            [sys.executable,str(RUNNER),"--interrupt-after",str(interval),str(total),
             sys.executable,"-c",code],text=True,capture_output=True,timeout=6,check=False
        )

    def test_recording_graceful_group_interrupt(self):
        result=self.run_recording(
            "import signal,time,sys; signal.signal(signal.SIGINT,lambda *a:(print('finalized',flush=True),sys.exit(0))); print('started',flush=True); time.sleep(20)"
        )
        self.assertEqual(result.returncode,0)
        self.assertIn("started",result.stdout)
        self.assertIn("finalized",result.stdout)

    def test_recording_refuses_ignored_interrupt(self):
        started=time.monotonic()
        result=self.run_recording("import signal,time; signal.signal(signal.SIGINT,signal.SIG_IGN); print('started',flush=True); time.sleep(20)")
        self.assertEqual(result.returncode,124)
        self.assertLess(time.monotonic()-started,5)
        self.assertIn("Host command exceeded",result.stderr)

    def test_recording_early_success_is_not_motion_evidence(self):
        result=self.run_recording("print('too early')")
        self.assertEqual(result.returncode,125)
        self.assertIn("before requested",result.stderr)

    def test_recording_invalid_interval_never_invokes_command(self):
        result=self.run_recording("print('must not run')",interval=2,total=1)
        self.assertNotEqual(result.returncode,0)
        self.assertNotIn("must not run",result.stdout)

    def test_invalid_budget_never_invokes_command(self):
        result = self.run_code("print('must not run')", 0)
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn("must not run", result.stdout)


if __name__ == "__main__":
    unittest.main()
