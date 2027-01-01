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
        start = script.index("sleep_receipts+=(snow-original-ready")
        end = script.index(")\n      fi", start) + 1
        actual_phase_array = script[start:end]
        result = subprocess.run(
            ["bash", "-c", "sleep_receipts=()\n" + actual_phase_array +
             '\nprintf "%s\\n" "${sleep_receipts[@]}"'],
            text=True, capture_output=True, timeout=6, check=True)
        self.phases = tuple(result.stdout.splitlines())
        retained = ("snow-bedroom-portrait-accepted", "bedroom-details-ready",
                    "bedroom-details-captured", "bedroom-details-accepted",
                    "bedroom-details-scrolled", "bedroom-details-restored",
                    "half-curtain-portrait-dynamic", "snow-bedroom-landscape-ready")
        index = self.phases.index(retained[0])
        self.assertEqual(self.phases[index:index+len(retained)], retained)
        self.assertIn("snow-bedroom-complete", self.phases)
        self.assertIn("snow-bedroom-quiet-accepted", self.phases)
        for phase in self.phases:
            self.receipt(phase)
        self.assertEqual(self.aggregate().returncode, 0)
        for phase in retained:
            with self.subTest(missing=phase):
                (self.directory / phase).unlink()
                self.assert_rejected()
                self.receipt(phase)
        self.receipt("bedroom-details-scrolled", token="stale")
        self.assert_rejected()

        # Keep the product's measured fallback and one real existing Stop;
        # Linux host semantics do not pretend to be SwiftUI measurements.
        sleep = (ROOT / "App/UI/SleepStudioView.swift").read_text()
        self.assertIn("if roomBottom != nil,bedroomDetailsAvailable", sleep)
        self.assertIn("expandedBedroomDetails(diameter:CGFloat(SnowBedroomPolicy.detailsClockDiameter))", sleep)
        self.assertIn("ordinarySleepContent(size:size,wideAndShort:wideAndShort)", sleep)
        self.assertIn("sleepDock(maxHeight:nil,bedroom:true,includesDetails:false)", sleep)
        self.assertIn("if nightDetails && includesDetails {sleepNightDetailsContent()}", sleep)
        self.assertIn("!stopView.isDescendant(of:scroll)", sleep)
        self.assertIn("NativeSmokeScrollVisibility.visible(stopView)", sleep)


class NativeQualityContractTests(unittest.TestCase):
    """Portable shell control-flow and source contracts; not native proof."""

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
