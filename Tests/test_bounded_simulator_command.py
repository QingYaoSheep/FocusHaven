#!/usr/bin/env python3
"""Portable tests of simulator-host command bounds, not an iOS mock."""
import pathlib
import subprocess
import sys
import tempfile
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

    def test_initial_setup_stage_preserves_stdout_and_real_failure_status(self):
        script = (ROOT / "Scripts" / "simulator-smoke.sh").read_text()
        start = script.index("setup_stage() {")
        end = script.index("\n# A real screen recording", start)
        stage = script[start:end]
        def run(code, budget):
            return subprocess.run(
                ["bash", "-c", stage +
                 '\nbounded_host() { "$runner" "$program" "$@"; }\n'
                 'family=iPad; device=actual-device; runner="$1"; program="$2"; shift 2; '
                 'setup_stage launch "$@"',
                 "setup-test", sys.executable, str(RUNNER), str(budget),
                 sys.executable, "-c", code],
                text=True, capture_output=True, timeout=6, check=False)
        success = run("print('com.focushaven.study: 1234')", 2)
        self.assertEqual(success.returncode, 0, success.stderr)
        self.assertEqual(success.stdout.strip(), "com.focushaven.study: 1234")
        self.assertIn("iPad actual-device launch begin (2s)", success.stderr)
        self.assertIn("launch completed (status 0)", success.stderr)
        rejected = run("import sys; print('partial'); sys.exit(9)", 2)
        self.assertEqual(rejected.returncode, 9)
        self.assertEqual(rejected.stdout.strip(), "partial")
        self.assertIn("launch failed (status 9)", rejected.stderr)
        expired = run("import time; print('pending', flush=True); time.sleep(20)", .2)
        self.assertEqual(expired.returncode, 124)
        self.assertEqual(expired.stdout.strip(), "pending")
        self.assertIn("Host command exceeded", expired.stderr)
        self.assertIn("launch failed (status 124)", expired.stderr)
        # Existing mandatory setup goes through its real wrapper; no
        # alternate launch or artificial PID may replace a failed stage.
        self.assertIn('setup_stage boot 240 xcrun simctl boot "$device"', script)
        self.assertIn('setup_stage bootstatus 240 xcrun simctl bootstatus "$device" -b', script)
        self.assertIn('setup_stage status-bar 30 xcrun simctl status_bar', script)
        self.assertIn('setup_stage install 120 xcrun simctl install', script)
        self.assertIn('launch="$(setup_stage launch 60 xcrun simctl launch --terminate-running-process', script)


class NativeReceiptHostTests(unittest.TestCase):
    """Exercise the actual shell aggregator, not simulated iOS state."""

    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.directory = pathlib.Path(temporary.name)
        self.output = self.directory / "accepted.receipts"
        self.pid = "31415"
        self.token = "deadbeef-1234-4321-9876-123456789abc"
        script = (ROOT / "Scripts" / "simulator-smoke.sh").read_text()
        start = script.index("capture_phase_receipts() {")
        end = script.index("\nwind_send_phase() {", start)
        self.function = script[start:end]
        self.phases = ("ready", "captured", "complete")
        for phase in self.phases:
            self.receipt(phase)

    def receipt(self, phase, *, pid=None, token=None):
        (self.directory / phase).write_text(
            f"{pid or self.pid} {token or self.token} {phase}\n"
        )

    def aggregate(self):
        return subprocess.run(
            ["bash", "-c", self.function + '\ncapture_phase_receipts "$@"',
             "receipt-test", str(self.directory), self.pid, self.token,
             str(self.output), *self.phases],
            text=True, capture_output=True, timeout=6, check=False
        )

    def assert_rejected(self):
        result = self.aggregate()
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse(self.output.exists())
        self.assertFalse(self.output.with_suffix(".receipts.tmp").exists())

    def test_native_receipts_are_archived_verbatim_in_order(self):
        result = self.aggregate()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(
            self.output.read_bytes(),
            b"".join((self.directory / phase).read_bytes() for phase in self.phases)
        )

    def test_missing_phase_invalidates_previous_accepted_receipts(self):
        self.assertEqual(self.aggregate().returncode, 0)
        (self.directory / "complete").unlink()
        self.assert_rejected()

    def test_wrong_pid_or_uuid_is_rejected(self):
        for replacement in ({"pid": "31416"}, {"token": "other"}):
            with self.subTest(replacement=replacement):
                self.receipt("complete", **replacement)
                self.assert_rejected()

    def test_malformed_receipt_is_rejected_even_with_right_first_line(self):
        with (self.directory / "complete").open("a") as stream:
            stream.write("\n")
        self.assert_rejected()

    def test_failure_flag_overrules_complete_receipts(self):
        self.receipt("failure")
        self.assert_rejected()

    def test_paused_adjustment_requires_all_actual_phases_and_safe_return(self):
        self.phases = ("paused-adjustment-start", "paused-adjustment-mounted",
                       "paused-adjustment-cancelled", "paused-adjustment-changed",
                       "paused-adjustment-restored", "paused-adjustment-complete",
                       "paused-adjustment-safe")
        for phase in self.phases:
            self.receipt(phase)

        def verify():
            return subprocess.run(
                ["bash", "-c", self.function + '\nverify_paused_adjustment_receipts "$@"',
                 "receipt-test", str(self.directory), self.pid, self.token,
                 str(self.output)],
                text=True, capture_output=True, timeout=6, check=False
            )

        def rejected():
            self.assertNotEqual(verify().returncode, 0)
            self.assertFalse(self.output.exists())
            self.assertFalse(self.output.with_suffix(".receipts.tmp").exists())

        self.assertEqual(verify().returncode, 0)
        self.assertEqual(self.output.read_bytes(),
                         b"".join((self.directory / phase).read_bytes() for phase in self.phases))
        for phase in self.phases:
            (self.directory / phase).unlink()
            rejected()
            self.receipt(phase)
            self.receipt(phase, token="wrong-token")
            rejected()
            self.receipt(phase)
        self.receipt("paused-adjustment-rejected")
        rejected()
        (self.directory / "paused-adjustment-rejected").unlink()
        self.receipt("failure")
        rejected()
        (self.directory / "failure").unlink()
        self.assertEqual(verify().returncode, 0)
        script = (ROOT / "Scripts" / "simulator-smoke.sh").read_text()
        start = script.index("arrival_task_ready_limit=$((SECONDS+190))")
        gate = script[start:script.index('bounded_host 45 xcrun simctl io "$device" screenshot "$arrival_task_shot"', start)]
        self.assertIn('verify_paused_adjustment_receipts "$completion_task_folder"', gate)
        self.assertIn('[[ "$paused_adjustment_safe" == true ]] && (( arrival_task_ready_left > 0 ))', gate)
        self.assertIn('arrival-task-ready "$arrival_task_ready_left"', gate)
        self.assertNotIn('arrival-task-ready 190', gate)

    def test_utility_plan_requires_open_mount_capture_and_postcapture_state(self):
        self.phases = ("utility-plan-opened", "utility-plan-mounted",
                       "utility-plan-captured", "utility-plan-complete")
        for phase in self.phases:
            self.receipt(phase)
        self.assertEqual(self.aggregate().returncode, 0)
        for phase in self.phases:
            (self.directory / phase).unlink()
            self.assert_rejected()
            self.receipt(phase)
        self.receipt("utility-plan-complete", token="wrong-token")
        self.assert_rejected()

    def test_timed_sitting_requires_all_real_confirmation_and_stop_phases(self):
        self.phases = ("timed-sitting-start", "timed-sitting-kept", "timed-sitting-warning-ready",
                       "timed-sitting-warning-captured", "timed-sitting-warning-accepted",
                       "timed-sitting-playing", "timed-sitting-stopped", "timed-sitting-complete")
        script = (ROOT / "Scripts" / "simulator-smoke.sh").read_text()
        call = script.index('$OUT/$family-sleep-timed-sitting.receipts')
        gate = script[call:script.index("; then",call)]
        for phase in self.phases:
            self.assertIn(phase,gate)
            self.receipt(phase)
        self.assertEqual(self.aggregate().returncode,0)
        for phase in self.phases:
            (self.directory / phase).unlink()
            self.assert_rejected()
            self.receipt(phase)
        self.receipt("timed-sitting-warning-accepted",token="wrong-token")
        self.assert_rejected()

    def test_upcoming_station_swap_requires_real_preview_change_and_restore(self):
        self.phases = ("route-station-swap-mounted", "route-station-swap-previewed",
                       "route-station-swap-changed", "route-station-swap-restored",
                       "route-station-swap-complete")
        script = (ROOT / "Scripts" / "simulator-smoke.sh").read_text()
        call = script.index('$OUT/$family-station-swap.receipts')
        gate = script[call:script.index("; then",call)]
        for phase in self.phases:
            self.assertIn(phase,gate)
            self.receipt(phase)
        self.assertEqual(self.aggregate().returncode,0)
        for phase in self.phases:
            (self.directory / phase).unlink()
            self.assert_rejected()
            self.receipt(phase)
        self.receipt("route-station-swap-restored",pid="31416")
        self.assert_rejected()

    def test_study_desk_requires_real_picker_capture_and_restore(self):
        self.phases = ("study-desk-start", "study-desk-picker-mounted", "study-desk-ready",
                       "study-desk-captured", "study-desk-accepted", "study-desk-complete")
        script = (ROOT / "Scripts" / "simulator-smoke.sh").read_text()
        call = script.index('$OUT/$family-study-desk.receipts')
        gate = script[call:script.index("; then",call)]
        for phase in self.phases:
            self.assertIn(phase,gate)
            self.receipt(phase)
        self.assertEqual(self.aggregate().returncode,0)
        for phase in self.phases:
            (self.directory / phase).unlink()
            self.assert_rejected()
            self.receipt(phase)
        self.receipt("study-desk-complete",token="wrong-token")
        self.assert_rejected()

    def test_final_dim_preview_requires_original_render_capture_and_restore(self):
        self.phases=("final-dim-preview-start","final-dim-preview-original","final-dim-preview-ready",
                     "final-dim-preview-captured","final-dim-preview-accepted","final-dim-preview-restored",
                     "final-dim-preview-complete")
        script=(ROOT / "Scripts" / "simulator-smoke.sh").read_text()
        call=script.index('$OUT/sleep-final-dim-preview.receipts')
        for phase in self.phases:
            self.assertIn(phase,script[call:script.index("; then",call)])
            self.receipt(phase)
        self.assertEqual(self.aggregate().returncode,0)
        for phase in self.phases:
            (self.directory / phase).unlink()
            self.assert_rejected()
            self.receipt(phase)
        self.receipt("final-dim-preview-accepted",token="wrong-token")
        self.assert_rejected()

    def test_stopover_lounge_requires_original_capture_and_real_study_restore(self):
        self.phases=("stopover-lounge-ready","captured","stopover-lounge-accepted","stopover-lounge-complete")
        script=(ROOT / "Scripts" / "simulator-smoke.sh").read_text()
        call=script.index('$OUT/$family-stopover-lounge.receipts')
        for phase in self.phases:
            self.assertIn(phase,script[call:script.index("; then",call)])
            self.receipt(phase)
        self.assertEqual(self.aggregate().returncode,0)
        for phase in self.phases:
            (self.directory / phase).unlink()
            self.assert_rejected()
            self.receipt(phase)
        self.receipt("stopover-lounge-ready",token="wrong-token")
        self.assert_rejected()
        self.assertIn('stopover_lounge_before=true',script)
        self.assertIn('stopover_lounge_before=false\n    # A failed command',script)

    def test_departure_window_requires_actual_current_board_and_restore(self):
        self.phases=("departure-window-start","departure-window-previewed","departure-window-cancelled",
                     "departure-window-ready","departure-window-captured","departure-window-accepted",
                     "departure-window-complete")
        script=(ROOT / "Scripts" / "simulator-smoke.sh").read_text()
        call=script.index('$OUT/$family-departure-window.receipts')
        for phase in self.phases:
            self.assertIn(phase,script[call:script.index("; then",call)])
            self.receipt(phase)
        self.assertEqual(self.aggregate().returncode,0)
        for phase in self.phases:
            (self.directory / phase).unlink()
            self.assert_rejected()
            self.receipt(phase)
        self.receipt("departure-window-accepted",token="wrong-token")
        self.assert_rejected()

    def test_paused_study_rest_requires_all_real_prepare_cancel_start_and_return(self):
        self.phases = ("paused-rest-start", "paused-rest-prepared", "paused-rest-cancelled",
                       "paused-rest-ready", "paused-rest-captured", "paused-rest-accepted",
                       "paused-rest-started", "paused-rest-returned", "paused-rest-complete")
        script = (ROOT / "Scripts" / "simulator-smoke.sh").read_text()
        call = script.index('$OUT/$family-paused-study-rest.receipts')
        gate = script[call:script.index("; then", call)]
        for phase in self.phases:
            self.assertIn(phase, gate)
            self.receipt(phase)
        self.assertEqual(self.aggregate().returncode, 0)
        self.assertEqual(self.output.read_bytes(),
                         b"".join((self.directory / phase).read_bytes() for phase in self.phases))
        for phase in self.phases:
            (self.directory / phase).unlink()
            self.assert_rejected()
            self.receipt(phase)
            self.receipt(phase, token="wrong-token")
            self.assert_rejected()
            self.receipt(phase)
        self.receipt("paused-rest-returned", pid="31416")
        self.assert_rejected()
        self.receipt("paused-rest-returned")
        self.receipt("failure")
        self.assert_rejected()

    def test_stopwatch_next_requires_real_paused_review_and_separate_departure(self):
        self.phases=("stopwatch-next-start","stopwatch-next-paused","stopwatch-next-cancelled",
                     "stopwatch-next-preview-ready","stopwatch-next-preview-captured","stopwatch-next-accepted",
                     "stopwatch-next-prepared","stopwatch-next-departed","stopwatch-next-complete")
        script=(ROOT / "Scripts" / "simulator-smoke.sh").read_text()
        call=script.index('$OUT/$family-stopwatch-next.receipts')
        for phase in self.phases:
            self.assertIn(phase,script[call:script.index("; then",call)])
            self.receipt(phase)
        self.assertEqual(self.aggregate().returncode,0)
        for phase in self.phases:
            (self.directory / phase).unlink()
            self.assert_rejected()
            self.receipt(phase)
        self.receipt("stopwatch-next-prepared",token="wrong-token")
        self.assert_rejected()

    def test_night_sleeper_requires_idle_actual_capture_orientation_and_restore(self):
        self.phases=("sleeper-start","sleeper-idle-selected","sleeper-portrait-ready","sleeper-portrait-captured",
                     "sleeper-portrait-accepted","sleeper-landscape-verified","sleeper-portrait-returned",
                     "sleeper-restored","sleeper-complete")
        script=(ROOT / "Scripts" / "simulator-smoke.sh").read_text()
        call=script.index('$OUT/$family-night-sleeper.receipts')
        for phase in self.phases:
            self.assertIn(phase,script[call:script.index("; then",call)])
            self.receipt(phase)
        self.assertEqual(self.aggregate().returncode,0)
        for phase in self.phases:
            (self.directory / phase).unlink()
            self.assert_rejected()
            self.receipt(phase)
        self.receipt("sleeper-landscape-verified",pid="31416")
        self.assert_rejected()

    def test_full_desk_cabin_requires_real_independent_capture_return(self):
        self.phases = ("desk-cabin-start","desk-cabin-entered","desk-cabin-ready",
                       "desk-cabin-captured","desk-cabin-accepted","desk-cabin-returned","desk-cabin-complete")
        script = (ROOT / "Scripts" / "simulator-smoke.sh").read_text()
        call = script.index('$OUT/$family-desk-cabin.receipts')
        gate = script[call:script.index("; then",call)]
        for phase in self.phases:
            self.assertIn(phase,gate)
            self.receipt(phase)
        self.assertEqual(self.aggregate().returncode,0)
        for phase in self.phases:
            (self.directory / phase).unlink()
            self.assert_rejected()
            self.receipt(phase)
        self.receipt("desk-cabin-returned",token="wrong-token")
        self.assert_rejected()

    def test_clock_capture_staging_preserves_original_bytes(self):
        script = (ROOT / "Scripts" / "simulator-smoke.sh").read_text()
        start = script.index("stage_clock_captures() {")
        end = script.index("\nwind_capture_phase() {", start)
        function = script[start:end]
        first, second = self.directory / "first.png", self.directory / "second.png"
        first.write_bytes(b"original first frame")
        second.write_bytes(b"original second frame")
        self.receipt("clock-ready")
        self.receipt("portrait-ready")
        result = subprocess.run(
            ["bash","-c",function+'\nstage_clock_captures "$@"',"clock-test",
             str(self.directory),self.pid,self.token,str(first),str(second)],
            capture_output=True,timeout=6,check=False)
        self.assertEqual(result.returncode,0,result.stderr)
        self.assertEqual((self.directory/"actual-clock-first.png").read_bytes(),first.read_bytes())
        self.assertEqual((self.directory/"actual-clock-second.png").read_bytes(),second.read_bytes())

    def test_clock_capture_staging_rejects_stale_or_failed_native_mount(self):
        script = (ROOT / "Scripts" / "simulator-smoke.sh").read_text()
        start = script.index("stage_clock_captures() {")
        end = script.index("\nwind_capture_phase() {", start)
        function = script[start:end]
        first, second = self.directory / "first.png", self.directory / "second.png"
        first.write_bytes(b"original first frame")
        second.write_bytes(b"original second frame")
        self.receipt("portrait-ready")
        self.receipt("clock-ready",pid="wrong")
        def run():
            result = subprocess.run(
                ["bash","-c",function+'\nstage_clock_captures "$@"',"clock-test",
                 str(self.directory),self.pid,self.token,str(first),str(second)],
                capture_output=True,timeout=6,check=False)
            self.assertNotEqual(result.returncode,0)
            self.assertFalse((self.directory/"actual-clock-first.png").exists())
            self.assertFalse((self.directory/"actual-clock-second.png").exists())
        run()
        self.receipt("clock-ready")
        self.receipt("failure")
        run()

    def test_actual_local_movie_shell_call_requires_every_phase(self):
        # Execute the actual multi-line call. bash -n alone accepts a split
        # phase list as two syntactically valid commands.
        script = (ROOT / "Scripts" / "simulator-smoke.sh").read_text()
        anchor = 'capture_phase_receipts "$movie_folder" "$pid" "$local_movie_token"'
        self.assertEqual(script.count(anchor), 1)
        start = script.index(anchor)
        end = script.index("; then", start)
        call = script[start:end]
        phases = (
            "captured", "local-cabin-captured", "local-source-status",
            "local-inspection-ready", "local-inspection-captured",
            "local-inspection-accepted", "local-inspection-revoked",
            "local-inspection-complete", "local-still-fit-verified",
            "local-still-ready", "local-still-captured",
            "local-still-quiet-verified", "local-still-complete",
        )
        for phase in phases:
            self.receipt(phase)
        target = self.directory / "iPhone-local-movie-still.receipts"
        command = (
            self.function + "\n"
            'movie_folder="$1"; pid="$2"; local_movie_token="$3"; OUT="$4"; family=iPhone\n'
            "if " + call + "; then exit 0; else exit 1; fi"
        )
        def run():
            return subprocess.run(
                ["bash", "-c", command, "local-movie-test",
                 str(self.directory), self.pid, self.token, str(self.directory)],
                text=True, capture_output=True, timeout=6, check=False
            )
        result = run()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(target.read_bytes(), b"".join(
            (self.directory / phase).read_bytes() for phase in phases))
        for phase in phases:
            with self.subTest(missing=phase):
                (self.directory / phase).unlink()
                self.assertNotEqual(run().returncode, 0)
                self.assertFalse(target.exists())
                self.receipt(phase)


    def test_actual_snow_layout_requires_original_and_separated_native_receipts(self):
        # Real shell call and strict same-PID/token aggregation. These are
        # synthetic *receipt files*, not simulated application/UI evidence.
        script = (ROOT / "Scripts" / "simulator-smoke.sh").read_text()
        anchor = 'capture_phase_receipts "$standard_video_folder" "$pid" "$standard_video_token" "$OUT/$family-snow-train.receipts"'
        self.assertEqual(script.count(anchor), 1)
        start = script.index(anchor)
        end = script.index("; then", start)
        call = script[start:end]
        phases = (
            "snow-train-start", "snow-train-original", "snow-train-portrait-ready",
            "snow-train-portrait-captured", "snow-train-portrait-accepted",
            "snow-train-separated-ready", "snow-train-landscape-ready", "snow-train-landscape-captured",
            "snow-train-separated-accepted", "snow-train-landscape-accepted",
            "snow-train-unframed", "snow-train-quiet-released", "snow-train-complete",
        )
        for phase in phases:
            self.receipt(phase)
        target = self.directory / "iPhone-snow-train.receipts"
        command = (self.function + "\n"
                   'standard_video_folder="$1"; pid="$2"; standard_video_token="$3"; OUT="$4"; family=iPhone\n'
                   "if " + call + "; then exit 0; else exit 1; fi")
        def run():
            return subprocess.run(
                ["bash", "-c", command, "snow-test", str(self.directory), self.pid,
                 self.token, str(self.directory)], text=True, capture_output=True,
                timeout=6, check=False)
        self.assertEqual(run().returncode, 0)
        self.assertEqual(target.read_bytes(), b"".join(
            (self.directory / phase).read_bytes() for phase in phases))
        for phase in ("snow-train-portrait-accepted", "snow-train-separated-ready",
                      "snow-train-separated-accepted", "snow-train-quiet-released"):
            with self.subTest(missing=phase):
                (self.directory / phase).unlink()
                self.assertNotEqual(run().returncode, 0)
                self.assertFalse(target.exists())
                self.receipt(phase)
        self.receipt("snow-train-separated-accepted", token="stale")
        self.assertNotEqual(run().returncode, 0)
        self.assertFalse(target.exists())


    def test_actual_bedroom_details_receipts_require_original_and_new_phases(self):
        script = (ROOT / "Scripts" / "simulator-smoke.sh").read_text()
        old_anchor = 'capture_phase_receipts "$folder" "$pid" "$token" "$OUT/$family-sleep-bedroom-original.receipts"'
        new_anchor = 'capture_phase_receipts "$folder" "$pid" "$token" "$OUT/$family-sleep-bedroom-details.receipts"'
        def actual_call(anchor):
            self.assertEqual(script.count(anchor), 1)
            start = script.index(anchor)
            return script[start:script.index("; then",start)]
        old_call,new_call=actual_call(old_anchor),actual_call(new_anchor)
        old_phases=tuple(old_call.split('"$OUT/$family-sleep-bedroom-original.receipts"',1)[1].replace("\\\n","").split())
        new_phases=("bedroom-details-start","bedroom-details-baseline","bedroom-details-ready",
                    "bedroom-details-captured","bedroom-details-accepted","bedroom-details-scrolled",
                    "bedroom-details-restored","bedroom-details-unframed","bedroom-details-complete")
        self.assertIn("snow-bedroom-portrait-accepted",old_phases)
        self.assertIn("snow-bedroom-quiet-accepted",old_phases)
        self.assertEqual(old_phases[-1],"snow-bedroom-complete")
        self.assertFalse(set(old_phases)&set(new_phases))
        self.assertEqual(tuple(new_call.split('"$OUT/$family-sleep-bedroom-details.receipts"',1)[1].replace("\\\n","").split()),new_phases)
        for phase in old_phases + new_phases:
            self.receipt(phase)
        def run(call):
            command=self.function+'\nfolder="$1"; pid="$2"; token="$3"; OUT="$4"; family=iPhone\n'+call
            return subprocess.run(["bash","-c",command,"bedroom-test",str(self.directory),self.pid,
                                   self.token,str(self.directory)],text=True,capture_output=True,timeout=6)
        old_target=self.directory/"iPhone-sleep-bedroom-original.receipts"
        new_target=self.directory/"iPhone-sleep-bedroom-details.receipts"
        self.assertEqual(run(old_call).returncode,0)
        accepted_old=old_target.read_bytes()
        self.assertEqual(run(new_call).returncode,0)
        for phase in new_phases:
            with self.subTest(missing=phase):
                (self.directory/phase).unlink()
                self.assertNotEqual(run(new_call).returncode,0)
                self.assertFalse(new_target.exists())
                self.assertEqual(old_target.read_bytes(),accepted_old)
                self.receipt(phase)
        self.receipt("bedroom-details-scrolled",token="stale")
        self.assertNotEqual(run(new_call).returncode,0)
        self.assertEqual(old_target.read_bytes(),accepted_old)
        (self.directory/"snow-bedroom-quiet-accepted").unlink()
        self.assertNotEqual(run(old_call).returncode,0)
        self.assertFalse(old_target.exists())

        # Source contracts only: actual app geometry still requires native proof.
        sleep=(ROOT/"App/UI/SleepStudioView.swift").read_text()
        self.assertIn("if roomBottom != nil,bedroomDetailsAvailable",sleep)
        self.assertIn("expandedBedroomDetails(diameter:CGFloat(SnowBedroomPolicy.detailsClockDiameter))",sleep)
        self.assertIn("ordinarySleepContent(size:size,wideAndShort:wideAndShort)",sleep)
        self.assertIn("sleepDock(maxHeight:nil,bedroom:true,includesDetails:false)",sleep)
        self.assertIn("if nightDetails && includesDetails {sleepNightDetailsContent()}",sleep)
        self.assertIn("!stopView.isDescendant(of:scroll)",sleep)
        self.assertIn("NativeSmokeScrollVisibility.visible(stopView)",sleep)

    def test_native_case_container_cache_only_current_installed_identity(self):
        script=(ROOT/"Scripts/simulator-smoke.sh").read_text()
        start=script.index("resolve_verified_case_container() {")
        end=script.index("\nbatch_capture() {",start)
        helper=script[start:end]
        cached=self.directory/"actual data"
        (cached/"tmp").mkdir(parents=True)
        fallback=self.directory/"resolved"
        fallback.mkdir()
        stub='bounded_host() { [[ "$*" == "$budget xcrun simctl get_app_container device bundle data" ]] || return 3; printf "%s\\n" "$fallback"; }'
        def run(device,bundle,path,budget):
            return subprocess.run(["bash","-c",helper+'\n'+stub+'\n'
                'device=device; BUNDLE=bundle; fallback="$1"; verified_case_container_cache_device="$2"; '
                'verified_case_container_cache_bundle="$3"; verified_case_container_cache_path="$4"; budget="$5"; resolve_verified_case_container "$budget"',
                "container-test",str(fallback),device,bundle,str(path),str(budget)],
                capture_output=True,text=True,timeout=4)
        for device,bundle,path,expected in [
                ("device","bundle",cached,cached),
                ("another","bundle",cached,fallback),
                ("device","another",cached,fallback),
                ("device","bundle",self.directory/"missing",fallback),
                ("device","bundle","",fallback),
                ("","",cached,fallback)]:
            for budget in (15,45):
                with self.subTest(device=device,bundle=bundle,path=path,budget=budget):
                    result=run(device,bundle,path,budget)
                    self.assertEqual(result.returncode,0,result.stderr)
                    self.assertEqual(result.stdout.strip(),str(expected))

    def test_independent_diagnostic_uses_current_identity_and_prefers_terminal_detail(self):
        script=(ROOT/"Scripts/simulator-smoke.sh").read_text()
        start=script.index("capture_independent_diagnostic() {")
        end=script.index("\ncapture_rejected_phase_log()",start)
        helper=script[start:end]
        output=self.directory/"diagnostic.txt"
        pending=self.directory/"diagnostic-desk-cabin-pending"
        rejected=self.directory/"diagnostic-desk-cabin-rejected"
        def run():
            return subprocess.run(["bash","-c",helper+'\ncapture_independent_diagnostic "$@"',
                "diagnostic-test",str(self.directory),self.pid,self.token,str(output),
                "desk-cabin-rejected","desk-cabin-pending"],capture_output=True,text=True,timeout=4)
        pending.write_text(f"{self.pid} {self.token} desk-cabin-pending\nactual waiting\n")
        rejected.write_text(f"{self.pid} stale desk-cabin-rejected\nwrong token\n")
        self.assertEqual(run().returncode,0)
        self.assertEqual(output.read_bytes(),pending.read_bytes())
        rejected.write_text(f"{self.pid} {self.token} desk-cabin-rejected\nactual rejection\n")
        self.assertEqual(run().returncode,0)
        self.assertEqual(output.read_bytes(),rejected.read_bytes())
        rejected.unlink()
        pending.write_text(f"0 {self.token} desk-cabin-pending\nwrong PID\n")
        output.unlink()
        self.assertNotEqual(run().returncode,0)
        self.assertFalse(output.exists())

    def test_independent_bedroom_rejection_interrupts_only_its_own_wait(self):
        script=(ROOT/"Scripts/simulator-smoke.sh").read_text()
        start=script.index("wind_wait_phase() {")
        end=script.index("\ncapture_rejected_phase_log()",start)
        wait=script[start:end]
        for phase in ("bedroom-details-ready","bedroom-details-complete","snow-bedroom-complete"):
            self.receipt(phase)
            for stale in (False, True):
                self.receipt("bedroom-details-rejected",token="stale" if stale else self.token)
                result=subprocess.run(["bash","-c",wait+'\nwind_wait_phase "$@"',"wait-test",
                    str(self.directory),self.pid,self.token,phase,"2","native"],
                    text=True,capture_output=True,timeout=5)
                expected=phase=="snow-bedroom-complete" or stale
                self.assertEqual(result.returncode==0,expected)

    def test_independent_sill_predecessor_requires_complete_same_launch_archives(self):
        script=(ROOT/"Scripts"/"simulator-smoke.sh").read_text()
        start=script.index("verify_independent_bedroom_predecessor() {")
        end=script.index("\nrun_snow_sill_case()",start)
        actual=script[start:end]
        anchor='capture_phase_receipts "$folder" "$pid" "$token" "$OUT/$family-sleep-bedroom-original.receipts"'
        start=script.index(anchor)
        call=script[start:script.index("; then",start)]
        phases=tuple(call.split('"$OUT/$family-sleep-bedroom-original.receipts"',1)[1].replace("\\\n","").split())
        bedroom=self.directory/"iPhone-sleep-bedroom-original.receipts"
        sanctuary=self.directory/"iPhone-sleep-original.receipts"
        original=("sleep-original-ready","original-captured","sleep-original-accepted","snow-original-ready")
        def write(path,seq,token=None):
            path.write_text("".join(f"{self.pid} {token or self.token} {phase}\n" for phase in seq))
        for suffix in ("bedroom","bedroom-landscape","bedroom-still","bedroom-still-second",
                       "bedroom-curtain","bedroom-curtain-landscape-clear","bedroom-curtain-landscape"):
            (self.directory/f"FocusHaven-iPhone-sleep-{suffix}.png").write_bytes(b"portable file fixture")
        def run():
            return subprocess.run(["bash","-c",actual+'\nOUT="$1"; verify_independent_bedroom_predecessor',
                                    "sill-test",str(self.directory)],text=True,capture_output=True,timeout=6)
        write(bedroom,phases)
        write(sanctuary,original)
        self.assertEqual(run().returncode,0)
        write(sanctuary,original[:-1]+("original-retry-request","original-retry-ready",original[-1]))
        self.assertEqual(run().returncode,0)
        for bad in (phases[:-1], phases+("bedroom-details-rejected",), phases[:3]+phases[4:]):
            write(bedroom,bad)
            self.assertNotEqual(run().returncode,0)
        write(bedroom,phases)
        write(sanctuary,original,token="deadbeef-1234-4321-9876-123456789abd")
        self.assertNotEqual(run().returncode,0)
        write(sanctuary,original)
        (self.directory/"FocusHaven-iPhone-sleep-bedroom-curtain-landscape.png").unlink()
        self.assertNotEqual(run().returncode,0)

    def test_actual_host_capture_one_retry_only_for_command_failure(self):
        script=(ROOT/"Scripts/simulator-smoke.sh").read_text()
        start=script.index("capture_ready_portrait_host_retry() {")
        end=script.index("\ncapture_independent_bedroom_details()",start)
        actual=script[start:end]
        harness=r'''
device=simulator
attempts=0
scenario="$1"
shift
bounded_host() {
  attempts=$((attempts+1))
  echo "capture $attempts budget=$1"
  if [[ "$attempts" == 1 && "$scenario" != ok && "$scenario" != pixel ]]; then
    if [[ "$scenario" == late ]]; then SECONDS=$((SECONDS+65)); else SECONDS=$((SECONDS+45)); fi
    return 124
  fi
  [[ "$scenario" != second-fails ]]
}
python3() {
  echo pixel-check
  [[ "$scenario" != pixel ]]
}
wind_send_phase() { echo "request $4 pid=$2 token=$3"; }
wind_wait_phase() {
  echo "recheck $4 pid=$2 token=$3"
  [[ "$scenario" != stale ]]
}
''' + actual + '''
if capture_ready_portrait_host_retry "$@" 80; then outcome=success; else outcome=failed; fi
printf 'outcome=%s attempts=%s\n' "$outcome" "$attempts"
printf 'receipt=%s\n' "${capture_ready_receipts[@]}"
'''
        for scenario,outcome,attempts,recheck in (
            ("ok","success",1,False),("pixel","failed",1,False),
            ("retry","success",2,True),("late","failed",1,False),
            ("stale","failed",1,True),("second-fails","failed",2,True)):
            with self.subTest(scenario=scenario):
                result=subprocess.run(["bash","-c",harness,"retry-test",scenario,
                    str(self.directory),self.pid,self.token,"pair-portrait",str(self.directory/"frame.png")],
                    text=True,capture_output=True,timeout=6,check=True)
                self.assertIn(f"outcome={outcome} attempts={attempts}",result.stdout)
                self.assertEqual("request pair-portrait-retry-request" in result.stdout,recheck)
                if scenario=="retry":
                    self.assertIn("capture 2 budget=20",result.stdout)
                    self.assertIn("receipt=pair-portrait-retry-ready",result.stdout)


class NativeQualityContractTests(unittest.TestCase):
    """Portable shell control-flow and source contracts; not native proof."""

    def test_pair_source_prevalidation_requires_exact_silent_native_dimensions(self):
        import json
        import os
        script = (ROOT / "Scripts" / "simulator-smoke.sh").read_text()
        start = script.index("validate_pair_source_probe() {")
        end = script.index("\nprepare_pair_source() {", start)
        helper = script[start:end]
        valid={"codec_type":"video","codec_name":"h264","pix_fmt":"yuv420p",
               "width":180,"height":320,"r_frame_rate":"24/1","avg_frame_rate":"24/1",
               "nb_read_frames":"96","duration":"4.000000"}
        for label,stream,extra,format_duration in (
            ("actual-contract",valid,[],"4.000000"),
            ("audio",valid,[{"codec_type":"audio"}],"4.000000"),
            ("wrong-axis",dict(valid,width=320,height=180),[],"4.000000"),
            ("wrong-codec",dict(valid,codec_name="hevc"),[],"4.000000"),
            ("wrong-rate",dict(valid,r_frame_rate="30/1"),[],"4.000000"),
            ("wrong-frames",dict(valid,nb_read_frames="95"),[],"4.000000"),
            ("wrong-duration",dict(valid,duration="3.900000"),[],"4.000000"),
            ("wrong-container-duration",valid,[],"4.200000"),
        ):
            with self.subTest(case=label):
                data=json.dumps({"streams":[stream]+extra,"format":{"duration":format_duration}})
                result=subprocess.run(["bash","-c",helper+'\nvalidate_pair_source_probe "$1" 180 320',
                                       "pair-probe",data],text=True,capture_output=True,timeout=6,
                                      env=dict(os.environ,PYTHONOPTIMIZE="1"))
                self.assertEqual(result.returncode==0,label=="actual-contract")
        body=script[script.index("run_local_movie_pair_case() {"):script.index("run_completed_route_case() {")]
        self.assertLess(body.index("prepare_pair_source "),body.index("xcrun simctl launch"))
        self.assertLess(body.index('cmp -s "$source_dir/horizontal.mp4"'),body.index("pair-source-ready"))

    def test_token_pad_plan_requires_original_shared_checked_and_after_capture(self):
        script = (ROOT / "Scripts" / "simulator-smoke.sh").read_text()
        start = script.index("run_original_pad_plan_proof() {")
        end = script.index("\nwind_send_phase() {", start)
        helper = script[start:end]
        harness = r'''
device=simulator
BUNDLE=com.focushaven.study
OUT="$1"
case_kind="$2"
pid=31415
token=01234567-89ab-cdef-0123-456789abcdef
target="$OUT/native.png"
folder="$OUT/tmp/immersive-pad-plan-$token"
mkdir -p "$folder"
printf '%s %s plan-shared-checked\n' "$pid" "$token" > "$folder/plan-shared-checked"
if [[ "$case_kind" == wrong-shared ]]; then
  printf '%s %s plan-shared-checked\n' 31416 "$token" > "$folder/plan-shared-checked"
fi
bounded_host() {
  shift
  if [[ "$*" == *get_app_container* ]]; then printf '%s\n' "$OUT"; return 0; fi
  if [[ "$*" == *screenshot* ]]; then echo capture; printf 'original' > "$target"; return 0; fi
  if [[ "$*" == *verify_simulator_shots.py* ]]; then [[ "$case_kind" != bad-pixels ]]; return $?; fi
  return 1
}
wind_wait_phase() {
  echo "wait $4"
  if [[ "$4" == plan-original-ready ]]; then [[ "$case_kind" != missing-ready ]]; return $?; fi
  [[ "$4" == plan-original-complete && "$case_kind" != missing-complete ]]
}
wind_send_phase() { echo "ack $4"; }
capture_phase_receipts() {
  [[ "$1" == "$folder" && "$2" == "$pid" && "$3" == "$token" &&
     "$5 $6 $7 $8" == "plan-shared-checked plan-original-ready plan-original-captured plan-original-complete" &&
     "$case_kind" != wrong-final ]]
}
''' + helper + r'''
if run_original_pad_plan_proof "$pid" "$token" "$target"; then echo accepted; else echo rejected; fi
'''
        for case_kind in ("current", "wrong-shared", "missing-ready", "bad-pixels", "missing-complete", "wrong-final"):
            with self.subTest(case_kind=case_kind), tempfile.TemporaryDirectory() as directory:
                result = subprocess.run(["bash", "-c", harness, "pad-proof", directory, case_kind],
                                        text=True, capture_output=True, timeout=6, check=True)
                self.assertIn("accepted" if case_kind == "current" else "rejected", result.stdout)
                self.assertEqual("capture" in result.stdout, case_kind not in ("wrong-shared", "missing-ready"))
                self.assertEqual("ack plan-original-captured" in result.stdout,
                                 case_kind not in ("wrong-shared", "missing-ready", "bad-pixels"))

    def test_non_token_plan_requires_its_pid_marker_before_capture(self):
        script = (ROOT / "Scripts" / "simulator-smoke.sh").read_text()
        start = script.index('        if [[ "${FOCUSHAVEN_IMMERSIVE_PLAN_SMOKE:-false}" == true ]] &&\n'
                             '           ! wait_for_marker ImmersivePlanSmoke')
        end = script.index('\n      fi\n      if [[ "${FOCUSHAVEN_SLEEP_WORKSPACE_SMOKE:-false}"', start)
        actual_branch = script[start:end]
        harness = r'''
FOCUSHAVEN_IMMERSIVE_PLAN_SMOKE=true
scene_pid=31415
device=simulator
family=iPad
OUT=/tmp
target=/tmp/unused-native.png
display=
failures=0
wait_for_marker() {
  printf 'marker %s|%s|%s|%s\n' "$1" "$2" "$3" "$5"
  [[ "$1" == ImmersivePlanSmoke && "$2" == 31415 &&
     "$3" == "plan shared task checked" && "$5" == 45 &&
     "$RECEIPT" == current ]]
}
xcrun() { echo canonical-capture; return 0; }
RECEIPT="$1"
''' + actual_branch + '\nprintf "failures=%s\\n" "$failures"'
        for receipt in ("current", "wrong-pid", "missing"):
            with self.subTest(receipt=receipt):
                result = subprocess.run(["bash", "-c", harness, "plan-test", receipt],
                                        text=True, capture_output=True, timeout=6, check=False)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertIn("marker ImmersivePlanSmoke|31415|plan shared task checked|45", result.stdout)
                if receipt == "current":
                    self.assertIn("canonical-capture", result.stdout)
                    self.assertIn("failures=0", result.stdout)
                else:
                    self.assertNotIn("canonical-capture", result.stdout)
                    self.assertIn("failures=1", result.stdout)
        self.assertIn('if [[ "$category" == ImmersivePlanSmoke ]]; then lookback=5m; fi', script)
        self.assertIn('grep -F "FocusHaven[$pid:" "$logfile" | grep -F "$marker"', script)

    def test_continuity_source_contract_preserves_live_owner_and_shared_native_budget(self):
        # Static source regression only; iOS still has to prove actual
        # stable native views, real clock, exact records and each receipt.
        immersive = (ROOT / "App/UI/ImmersiveView.swift").read_text()
        start = immersive.index("private func currentStableContinuityOwner()")
        end = immersive.index("private var pausedAdjustmentAction", start)
        stopwatch = immersive[start:end]
        self.assertIn("_=pausedRestStableOwner", stopwatch)
        self.assertIn("return actionWindow.currentCoverOwner(requiresStable:true)", stopwatch)
        self.assertIn("let owner=currentStableContinuityOwner()", stopwatch)
        self.assertIn("actionWindow.currentCoverOwner(requiresStable:true)==owner", stopwatch)
        self.assertIn("displayedRevision==revision", stopwatch)
        start = immersive.index("private var pausedStudyRestEntry:")
        end = immersive.index("private func pausedStudyRestButton", start)
        rest = immersive[start:end]
        self.assertIn("let owner=currentStableContinuityOwner()", rest)
        self.assertIn("actionWindow.currentCoverOwner(requiresStable:true)==owner", rest)
        self.assertIn("availablePausedStudyRest?()==request", rest)
        self.assertNotIn("pausedRestStableOwner==owner", stopwatch + rest)

        driver = (ROOT / "App/UI/WorkspacePreviewDriver.swift").read_text()
        start = driver.index("private func verifyUpcomingStudyAdjustment")
        end = driver.index("private func verifyUpcomingStationSwap", start)
        route = driver[start:end]
        self.assertIn("readyClock.now.advanced(by:.seconds(145))", route)
        self.assertIn("let departedAt=Date.now", route)
        self.assertIn("store.startRoute(plan,at:departedAt)", route)
        self.assertNotIn("addingTimeInterval(-57)", route)
        self.assertIn("firstCutoff==departedAt.addingTimeInterval(60)", route)
        self.assertIn("Array(records.dropLast())==prefix", route)
        self.assertIn("firstRecord.start==departedAt,firstRecord.end==firstCutoff", route)
        self.assertIn("min(readyLimit,readyClock.now.advanced(by:.seconds(15)))", route)
        self.assertIn("readyLimit:readyLimit", route)
        start = driver.index("private func verifyActualRemainingRoute")
        end = driver.index('bridge.publish("route-ticket-ready")', start)
        pre_ready = driver[start:end]
        self.assertIn("readyClock.now.duration(to:readyLimit)", pre_ready)
        self.assertIn("await untilReady(35,", pre_ready)
        self.assertIn("await untilReady(25,", pre_ready)
        self.assertNotIn("await bridge.wait(seconds:35", pre_ready)
        self.assertNotIn("await bridge.wait(seconds:25", pre_ready)
        script = (ROOT / "Scripts" / "simulator-smoke.sh").read_text()
        self.assertIn('route-ticket-ready 155 "Actual revised remaining journey ticket"', script)
        self.assertIn('rest_final_limit=$((SECONDS+55))', script)
        self.assertIn('paused-rest-ready "$rest_left"', script)
        self.assertIn('stopwatch-next-preview-ready "$stopwatch_left"', script)
        dashboard = (ROOT / "App/UI/Dashboard.swift").read_text()
        self.assertIn('let restFinalLimit=restFinalClock.now.advanced(by:.seconds(25))', dashboard)

    def test_actual_v2281_quality_source_contracts_remain_strict(self):
        sleep = (ROOT / "App/UI/SleepStudioView.swift").read_text()
        driver = (ROOT / "App/UI/WorkspacePreviewDriver.swift").read_text()
        video = (ROOT / "App/UI/RainVideoBackdrop.swift").read_text()
        bedroom = (ROOT / "App/UI/SleepBedroomBackdrop.swift").read_text()
        self.assertIn("if wasActive,nativeOrdinaryEvidence,SleepDirectClosedStartSmoke.requested", sleep)
        self.assertIn("matching.count==1,let entry=matching.first,let view=entry.view,view.window===window", sleep)
        begin = driver.index("let previousTasks=store.tasks,previousHistory=store.session.history,previousTotal=")
        end = driver.index("let terminal=store.session", begin)
        arrival = driver[begin:end]
        self.assertIn("store.session.completedFocusSessions==previousTotal,store.tasks==previousTasks+[target]", arrival)
        self.assertNotIn("completedFocusSessions==previousTotal+1", arrival)
        self.assertIn("newRecord.start==start,newRecord.end==cutoff", arrival)
        self.assertIn("newRecord.taskID==target.id,store.session.history==Optional((previousHistory ?? [])+[newRecord])", arrival)
        self.assertIn("originalEnvironment(),let ticket=FocusArrivalTicket", arrival)
        start = sleep.index("private func verifyIdleSleepGallery")
        end = sleep.index("/// Real preference control", start)
        gallery = sleep[start:end]
        self.assertIn("actualScene()==wanted && sound.previewSleepControlStopped() && sound.permitsIdleSleepGallery", gallery)
        self.assertIn("request.scene==original && unchanged(scene:original) && media.sameOriginalPlainReady", gallery)
        self.assertIn("media.gallerySnowReleased && selectedMedia.sleepGalleryWindowReady", gallery)
        self.assertIn("!useIdleGallery(firstRequest,scene:original)", gallery)
        self.assertIn("sound.sleepScheduleRevision==revision", gallery)
        self.assertIn("view.isDescendant(of:coverView)", video)
        self.assertIn("asset.url.standardizedFileURL==bundled.standardizedFileURL", video)
        self.assertIn("ready(filename:expected)", video)
        self.assertIn("(originalPlayer?.items().isEmpty ?? true)", bedroom)


if __name__ == "__main__":
    unittest.main()
