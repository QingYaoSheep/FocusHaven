#!/usr/bin/env bash
# Actual iOS 27 simulator launch and screenshots, not a fabricated mockup.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="$PWD/build/simulator-shots"
mkdir -p "$PWD/build"
# A local rerun must not count any previous PNG or marker as evidence. Archive
# the previous generated directory intact; CI still uploads the same fresh path.
if [[ -e "$OUT" || -L "$OUT" ]]; then
  previous="$(mktemp -d "$PWD/build/simulator-shots.previous.XXXXXX")"
  mv "$OUT" "$previous/simulator-shots"
  echo "Preserved previous simulator artifacts: $previous/simulator-shots"
fi
mkdir -p "$OUT"
exec > >(tee "$OUT/smoke.log") 2>&1
bash Scripts/require-xcode27.sh iphonesimulator
xcodebuild -project FocusHaven.xcodeproj -scheme FocusHaven -configuration Debug \
  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build/SimulatorDerivedData CODE_SIGNING_ALLOWED=NO build
APP="$PWD/build/SimulatorDerivedData/Build/Products/Debug-iphonesimulator/FocusHaven.app"
[[ -d "$APP" ]]
BUNDLE="com.focushaven.study"
xcrun simctl list devices available -j > "$OUT/available.json"
python3 - "$OUT/available.json" > "$OUT/targets.tsv" <<'PY'
import json, os, re, sys
data=json.load(open(sys.argv[1]))
requested=os.environ.get('FOCUSHAVEN_DEVICE_FAMILY','')
if requested not in ('','iPhone','iPad'): raise SystemExit('Unknown simulator family')
for family in ([requested] if requested else ('iPhone','iPad')):
    matches=[]
    for runtime,devices in data['devices'].items():
        if not re.search(r'\.iOS-27(?:-|$)', runtime): continue
        rev=tuple(int(x) for x in re.findall(r'\d+',runtime))
        for d in devices:
            if d.get('isAvailable',True) and d['name'].startswith(family):
                # Prefer newest runtime, then a large Pro model, then an available family device.
                matches.append(('Duo' not in d['name'], rev, 'Pro' in d['name'], '13-inch' in d['name'], d['name'], d['udid'], d['state']))
    if matches:
        _,_,_,_,name,udid,state=max(matches)
        print(family,udid,state,name,sep='\t')
PY
[[ -s "$OUT/targets.tsv" ]] || { echo "No available iOS 27 simulator"; exit 1; }
failures=0
# A batch release builds the simulator app once and reuses each booted device.
# Additional core experiences receive their own real launches and screenshots.
if [[ "${FOCUSHAVEN_BATCH_SMOKE:-false}" == true ]]; then
  # A matrix leg must actually verify its selected device; running locally
  # without a family still requires both.
  if [[ -n "${FOCUSHAVEN_DEVICE_FAMILY:-}" ]]; then
    if ! grep -q "^${FOCUSHAVEN_DEVICE_FAMILY}"$'\t' "$OUT/targets.tsv"; then
      echo "Missing required simulator: $FOCUSHAVEN_DEVICE_FAMILY" >&2; exit 1
    fi
  elif ! grep -q $'^iPhone\t' "$OUT/targets.tsv" || ! grep -q $'^iPad\t' "$OUT/targets.tsv"; then
    echo "Batch smoke requires both iPhone and iPad simulators" >&2; exit 1
  fi
  FOCUSHAVEN_IMMERSIVE_SMOKE=true
  FOCUSHAVEN_IMMERSIVE_PLAN_SMOKE=true
  FOCUSHAVEN_HD_SMOKE=true
fi
# The simulator's unified-log rendering is a host command and can itself
# stall. Keep query/diagnostic deadlines real, independently of job timeout.
bounded_host() {
  python3 Scripts/run_bounded.py "$@"
}
# Initial simulator setup must not consume the entire native smoke action
# without identifying the blocking host operation. Keep command stdout
# intact (especially simctl's launch PID); stage evidence is diagnostic only.
setup_stage() {
  local stage="$1" budget="$2" status
  shift 2
  printf 'Simulator setup %s %s %s begin (%ss)\n' "$family" "$device" "$stage" "$budget" >&2
  if bounded_host "$budget" "$@"; then
    printf 'Simulator setup %s %s %s completed (status 0)\n' "$family" "$device" "$stage" >&2
    return 0
  else
    status=$?
    printf 'Simulator setup %s %s %s failed (status %s)\n' "$family" "$device" "$stage" "$status" >&2
    return "$status"
  fi
}
# A real screen recording must stop and finalize within a bounded lifetime.
# Reject partial/unbounded output before uploading or using it as evidence.
record_motion() {
  local seconds="$1" target="$2" report="$2.probe.json" startup_grace="${3:-0}"
  # The command's launch consumes part of its bounded lifetime. Preserve
  # the original content-duration/frames/geometry probe below, but allow
  # a small explicit launch margin for the completion regression only.
  local interrupt_after=$((seconds+startup_grace))
  local limit=$((interrupt_after+10))
  if ! python3 Scripts/run_bounded.py --interrupt-after "$interrupt_after" "$limit" \
       xcrun simctl io "$device" recordVideo --codec=h264 --force "$target"; then
    echo "Actual motion recording failed or exceeded its bounded lifetime" >&2
    rm -f "$target"
    return 1
  fi
  if ! python3 - "$target" <<'PY_RECORD_SIZE'
from pathlib import Path
import sys
p=Path(sys.argv[1])
if not p.is_file() or not 0 < p.stat().st_size <= 200*1024*1024:
    raise SystemExit("Actual recording missing or larger than the 200 MiB safety cap")
PY_RECORD_SIZE
  then
    rm -f "$target"
    return 1
  fi
  if ! bounded_host 45 ffprobe -v error -count_frames -select_streams v:0 \
       -show_entries stream=width,height,nb_read_frames,duration:format=duration -of json "$target" > "$report"; then
    rm -f "$target"
    return 1
  fi
  if ! python3 - "$report" "$seconds" <<'PY_RECORD_PROBE'
import json, math, sys
data=json.load(open(sys.argv[1]))
requested=float(sys.argv[2])
streams=data.get("streams",[])
if not streams:
    raise SystemExit("Actual recording contains no decoded video stream")
video=streams[0]
def number(value):
    try: return float(value)
    except (TypeError,ValueError): return 0
duration=number(video.get("duration")) or number(data.get("format",{}).get("duration"))
frames=int(number(video.get("nb_read_frames")))
width=int(video.get("width") or 0)
height=int(video.get("height") or 0)
if not (math.isfinite(duration) and max(1,requested-4)<=duration<=requested+10
        and frames>1 and width>500 and height>500):
    raise SystemExit("Actual recording duration, frame count or native geometry invalid")
print(f"Actual bounded recording verified: {duration:.2f}s, {frames} frames, {width}x{height}")
PY_RECORD_PROBE
  then
    rm -f "$target"
    return 1
  fi
}
# Keep complete successful queries from this fresh case; an older marker
# remains evidence even if it later ages out of the rolling two-minute query.
# Failed/partial command output is deliberately isolated from accepted evidence.
refresh_case_log() {
  local category="$1" pid="$2" logfile="$3" budget="$4"
  local query="$logfile.query" status lookback=2m
  # Slow native rotation can spend >60s on host log queries alone. Keep
  # the original launch marker in reach without accepting another PID.
  if [[ "$category" == RainOrientationSmoke ]]; then lookback=3m; fi
  # HD rain's two actual captures alone took >60s in v2.13. Its
  # launch-time marker remains required, with the exact original PID.
  if [[ "$category" == HDSceneSmoke ]]; then lookback=5m; fi
  # v2.28.1 iPad's real host launch/capture gap exceeded two minutes.
  # Preserve its original plan checkoff event and require the exact PID.
  if [[ "$category" == ImmersivePlanSmoke ]]; then lookback=5m; fi
  # The two captured pure-size phases may outlive the normal two-minute
  # log window. Only this named launch gets a larger bounded lookback;
  # accepted markers still require its exact PID and successful query.
  if [[ -n "${pure_controls_token:-}" ]]; then lookback=6m; fi
  if [[ -n "${stopover_token:-}" && "$category" == MultiRouteSmoke ]]; then lookback=8m; fi
  if [[ -n "${cabin_tone_token:-}" && "$category" == RainOrientationSmoke ]]; then lookback=6m; fi
  if [[ -n "${night_controls_token:-}" && "$category" == SleepTimelineSmoke ]]; then lookback=6m; fi
  if bounded_host "$budget" xcrun simctl spawn "$device" log show --last "$lookback" --info --style compact \
      --predicate "subsystem == \"com.focushaven.study\" AND category == \"$category\"" > "$query" 2>&1; then
    if [[ -f "$logfile" ]]; then
      awk '!seen[$0]++' "$logfile" "$query" > "$logfile.merged" && mv "$logfile.merged" "$logfile" || return 1
      rm -f "$query"
    else
      mv "$query" "$logfile" || return 1
    fi
  else
    status=$?
    printf 'Log query failed (%s, PID %s, host status %s)\n' "$category" "$pid" "$status" >> "$logfile.query-errors"
    cat "$query" >> "$logfile.query-errors"
    rm -f "$query"
    return 1
  fi
}
# Await actual markers for this PID, never accept a prior run's artefacts.
wait_for_marker() {
  local category="$1" pid="$2" marker="$3" logfile="$4" seconds="$5"
  local until=$((SECONDS+seconds)) remaining budget query_cap=25
  # A v0.79 runner killed three consecutive 25s log queries before any
  # successful evidence. Allow a real query to finish rather than restart
  # it repeatedly; an absent marker still fails within the case deadline.
  if [[ "$category" == RainOrientationSmoke ]]; then query_cap=40; fi
  [[ "$pid" =~ ^[0-9]+$ ]] || { echo "Invalid simulator PID: $pid" >&2; return 1; }
  while :; do
    if [[ -s "$logfile" ]] && grep -F "FocusHaven[$pid:" "$logfile" | grep -F "$marker"; then return 0; fi
    remaining=$((until-SECONDS))
    if (( remaining <= 0 )); then
      echo "Timed out waiting for $category: $marker (PID $pid)" >&2
      if [[ -f "$logfile" ]]; then cat "$logfile"; fi
      # Diagnostics are intentionally NOT accepted by the screenshot gate.
      # Capture the original process's state, not a fresh launch or stale marker.
      local diag="${logfile%.log}-timeout-${pid}"
      ps -p "$pid" -o pid,stat,etime,comm > "$diag-process.txt" 2>&1 || true
      bounded_host 8 xcrun simctl spawn "$device" launchctl list > "$diag-launchctl.txt" 2>&1 || true
      bounded_host 15 xcrun simctl spawn "$device" log show --last 3m --info --style compact --predicate 'process == "FocusHaven"' > "$diag-runtime.log" 2>&1 || true
      bounded_host 15 xcrun simctl io "$device" screenshot "$diag.png" || true
      if ps -p "$pid" -o comm= | grep -F FocusHaven; then
        bounded_host 8 /usr/bin/sample "$pid" 1 1 -file "$diag-sample.txt" || true
      fi
      return 1
    fi
    budget=$((remaining<query_cap ? remaining:query_cap))
    refresh_case_log "$category" "$pid" "$logfile" "$budget" || true
    if [[ -s "$logfile" ]] && grep -F "FocusHaven[$pid:" "$logfile" | grep -F "$marker"; then return 0; fi
    remaining=$((until-SECONDS))
    if (( remaining>0 )); then sleep "$((remaining<2 ? remaining:2))"; fi
  done
}
# Wind-down is time-sensitive: poll per-launch app-sandbox acknowledgements
# instead of blocking the critical capture window on a unified-log query.
wind_wait_phase() {
  local dir="$1" pid="$2" token="$3" phase="$4" seconds="$5" label="${6:-Wind-down}"
  local until=$((SECONDS+seconds))
  while (( SECONDS < until )); do
    if [[ -s "$dir/failure" ]] && [[ "$(cat "$dir/failure")" == "$pid $token failure" ]]; then
      echo "$label app rejected phase $phase (PID $pid)" >&2
      if [[ -s "$dir/failure-detail" ]] &&
         [[ "$(head -n 1 "$dir/failure-detail")" == "$pid $token failure" ]]; then
        tail -n +2 "$dir/failure-detail" >&2
      fi
      return 1
    fi
    if [[ "$phase" == bedroom-details-ready || "$phase" == bedroom-details-complete ]] &&
       [[ -s "$dir/bedroom-details-rejected" ]] &&
       [[ "$(cat "$dir/bedroom-details-rejected")" == "$pid $token bedroom-details-rejected" ]]; then
      echo "$label independent bedroom details rejected (PID $pid)" >&2
      return 1
    fi
    if [[ "$phase" == completed-plan-ready || "$phase" == completed-plan-complete ]] &&
       [[ -s "$dir/completed-plan-rejected" ]] &&
       [[ "$(cat "$dir/completed-plan-rejected")" == "$pid $token completed-plan-rejected" ]]; then
      echo "$label independent completed plan rejected (PID $pid)" >&2
      return 1
    fi
    if [[ "$phase" == paused-rest-ready || "$phase" == paused-rest-complete ]] &&
       [[ -s "$dir/paused-rest-rejected" ]] &&
       [[ "$(cat "$dir/paused-rest-rejected")" == "$pid $token paused-rest-rejected" ]]; then
      echo "$label independent paused-study rest rejected (PID $pid)" >&2
      return 1
    fi
    if [[ "$phase" == arrival-window-ready || "$phase" == arrival-window-complete ]] &&
       [[ -s "$dir/arrival-window-rejected" ]] &&
       [[ "$(cat "$dir/arrival-window-rejected")" == "$pid $token arrival-window-rejected" ]]; then
      echo "$label independent arrival window rejected (PID $pid)" >&2
      return 1
    fi
    if [[ -s "$dir/$phase" ]] && [[ "$(cat "$dir/$phase")" == "$pid $token $phase" ]]; then
      echo "$label app verified $phase (PID $pid)"
      return 0
    fi
    sleep 0.25
  done
  echo "$label phase timeout: $phase (PID $pid)" >&2
  return 1
}
# Diagnostics are never accepted phase evidence. A pending snapshot is
# useful if the host's existing deadline expires before the app can reject.
capture_independent_diagnostic() {
  local dir="$1" pid="$2" token="$3" output="$4"
  shift 4
  local phase source
  for phase in "$@"; do
    source="$dir/diagnostic-$phase"
    if [[ -s "$source" ]] && [[ "$(head -n 1 "$source")" == "$pid $token $phase" ]]; then
      cat "$source" > "$output"
      return $?
    fi
  done
  return 1
}
capture_rejected_phase_log() {
  local category="$1" pid="$2" output="$3"
  local raw="$output.raw"
  # Best-effort diagnostics only; failure remains failure and no other
  # process can supply accepted evidence.
  bounded_host 20 xcrun simctl spawn "$device" log show --last 8m --info --style compact \
    --predicate "subsystem == \"com.focushaven.study\" AND category == \"$category\"" > "$raw" 2>&1 || true
  grep -F "FocusHaven[$pid:" "$raw" > "$output" || true
  cat "$output"
}
# Native diagnostic receipts are not success evidence. Preserve actual
# same-launch geometry details even when a congested log query fails.
archive_continuation_diagnostics() {
  local dir="$1" pid="$2" token="$3" output="$4" phase file
  for phase in portrait-mounted portrait-input portrait-edited landscape-request landscape-denied landscape-result \
      landscape-focused portrait-return-request portrait-return-denied portrait-return-result portrait-return-focused; do
    file="$dir/diagnostic-$phase"
    if [[ -s "$file" ]] && [[ "$(head -n 1 "$file")" == "$pid $token $phase" ]]; then
      cat "$file" >> "$output" || true
    fi
  done
  if [[ -s "$dir/failure-detail" ]] && [[ "$(head -n 1 "$dir/failure-detail")" == "$pid $token failure" ]]; then
    cat "$dir/failure-detail" >> "$output" || true
  fi
}
# Archive actual app/host files, never reconstructed log strings.
# Every required native screenshot and state acknowledgment is checked
# first. Missing, malformed, stale or failed phases remain failures.
capture_phase_receipts() {
  local dir="$1" pid="$2" token="$3" output="$4" phase
  shift 4
  rm -f "$output" "$output.tmp"
  if [[ -e "$dir/failure" ]]; then
    echo "Native case reported failure (PID $pid)" >&2
    return 1
  fi
  for phase in "$@"; do
    if ! cmp -s "$dir/$phase" <(printf '%s %s %s\n' "$pid" "$token" "$phase"); then
      echo "Missing or invalid native receipt: $phase (PID $pid)" >&2
      rm -f "$output.tmp"
      return 1
    fi
    cat "$dir/$phase" >> "$output.tmp" || { rm -f "$output.tmp"; return 1; }
  done
  mv "$output.tmp" "$output" || return 1
  cat "$output"
}
# New paused review has no independent screenshot or timer. Its exact
# seven-phase same-process receipt must include actual safe restoration.
# A genuine rejected stage cannot be accepted even if files overlap.
verify_paused_adjustment_receipts() {
  local dir="$1" pid="$2" token="$3" output="$4"
  rm -f "$output" "$output.tmp"
  if [[ -e "$dir/paused-adjustment-rejected" ]]; then
    echo "Native paused adjustment rejected (PID $pid)" >&2
    return 1
  fi
  capture_phase_receipts "$dir" "$pid" "$token" "$output" \
    paused-adjustment-start paused-adjustment-mounted paused-adjustment-cancelled \
    paused-adjustment-changed paused-adjustment-restored paused-adjustment-complete paused-adjustment-safe
}
# One original iPad photo, real app receipt, and host acknowledgement
# share the old 45-second marker budget; no extra wait or screenshot retry.
run_original_pad_plan_proof() {
  local pid="$1" token="$2" target="$3" container folder remaining
  local deadline=$((SECONDS+45))
  [[ "$pid" =~ ^[0-9]+$ && -n "$token" ]] || return 1
  container="$(bounded_host 25 xcrun simctl get_app_container "$device" "$BUNDLE" data)" || return 1
  folder="$container/tmp/immersive-pad-plan-$token"
  remaining=$((deadline-SECONDS))
  if (( remaining > 0 )) &&
     wind_wait_phase "$folder" "$pid" "$token" plan-original-ready "$remaining" "Actual iPad original plan" &&
     remaining=$((deadline-SECONDS)) && (( remaining > 0 )) &&
     cmp -s "$folder/plan-shared-checked" <(printf '%s %s plan-shared-checked\n' "$pid" "$token") &&
     bounded_host "$remaining" xcrun simctl io "$device" screenshot "$target" &&
     remaining=$((deadline-SECONDS)) && (( remaining > 0 )) &&
     bounded_host "$remaining" python3 Scripts/verify_simulator_shots.py "$target" --single &&
     wind_send_phase "$folder" "$pid" "$token" plan-original-captured &&
     remaining=$((deadline-SECONDS)) && (( remaining > 0 )) &&
     wind_wait_phase "$folder" "$pid" "$token" plan-original-complete "$remaining" "Actual iPad original plan after capture" &&
     (( SECONDS < deadline )) &&
     capture_phase_receipts "$folder" "$pid" "$token" "$OUT/iPad-immersive-plan.receipts" \
       plan-shared-checked plan-original-ready plan-original-captured plan-original-complete; then
    return 0
  fi
  if [[ -s "$folder/failure-detail" ]] &&
     [[ "$(head -n 1 "$folder/failure-detail")" == "$pid $token failure" ]]; then
    cp "$folder/failure-detail" "$OUT/iPad-immersive-plan-diagnostic.txt" || true
    cat "$folder/failure-detail"
  fi
  return 1
}
wind_send_phase() {
  local dir="$1" pid="$2" token="$3" phase="$4"
  printf '%s %s %s\n' "$pid" "$token" "$phase" > "$dir/.$phase.tmp" &&
    mv "$dir/.$phase.tmp" "$dir/$phase"
}
# Only copy the exact original captured bytes into this same-launch native
# proof directory. Never generate, crop or replace a host screenshot.
stage_clock_captures() {
  local dir="$1" pid="$2" token="$3" first="$4" second="$5"
  local a="$dir/actual-clock-first.png" b="$dir/actual-clock-second.png"
  [[ "$first" != "$second" && -s "$first" && -s "$second" && ! -e "$dir/failure" ]] &&
    cmp -s "$dir/clock-ready" <(printf '%s %s clock-ready\n' "$pid" "$token") &&
    cmp -s "$dir/portrait-ready" <(printf '%s %s portrait-ready\n' "$pid" "$token") &&
    [[ ! -e "$a" && ! -e "$b" ]] || return 1
  if cp "$first" "$a.tmp" && cp "$second" "$b.tmp" &&
     cmp -s "$first" "$a.tmp" && cmp -s "$second" "$b.tmp" &&
     mv "$a.tmp" "$a" && mv "$b.tmp" "$b"; then return 0; fi
  rm -f "$a.tmp" "$b.tmp" "$a" "$b"
  return 1
}
wind_capture_phase() {
  local dir="$1" pid="$2" token="$3" name="$4" wait_seconds="$5"
  local target="$OUT/FocusHaven-iPhone-wind-down-$name.png"
  local attempt
  if ! wind_wait_phase "$dir" "$pid" "$token" "$name-ready" "$wait_seconds"; then return 1; fi
  for attempt in 1 2 3; do
    if [[ -s "$dir/failure" ]]; then return 1; fi
    if xcrun simctl io "$device" screenshot "$target" &&
       python3 Scripts/verify_simulator_shots.py "$target" --single; then
      # The app, not just the screenshot heuristic, checks the real state
      # again AFTER the host has captured and verified the image.
      wind_send_phase "$dir" "$pid" "$token" "$name-ack"
      return $?
    fi
    sleep 1
  done
  echo "Wind-down screenshot failed strict single-image validation: $name" >&2
  return 1
}
# Independent native snow sill proof: the original snow bedroom and
# effective dim groups must already have their accepted archives.
run_pause_cabin_case() {
  # The prior genuine running/paused focus archive and original rain cabin
  # image must already exist; the independent fixture does not use the new gallery.
  [[ -s "$OUT/iPhone-immersive-clean.receipts" && -s "$OUT/FocusHaven-iPhone-immersive-clean.png" ]] &&
    grep -Eq '^[0-9]+ [0-9a-f-]+ complete$' "$OUT/iPhone-immersive-clean.receipts" || return 1
  local token launch pid container folder running paused resumed passed=false
  token="$(python3 -c 'import uuid; print(uuid.uuid4())')" || return 1
  launch="$(bounded_host 45 xcrun simctl launch --terminate-running-process "$device" "$BUNDLE" \
    --preview-immersive --preview-pause-cabin --pause-cabin-token "$token" \
    -scene.v1 rain -rain.useVideo NO -rain.useBilibili NO -appearance.trainJourney YES \
    -appearance.photoScenes YES -appearance.hdScenes YES -rain.bundledVideo YES \
    -appearance.economyRendering NO -focus.stillScene NO -appearance.immersivePlan NO \
    -appearance.immersiveDial journey -appearance.rainLighting overcast)" || return 1
  echo "$launch"; pid="${launch##*: }"
  [[ "$pid" =~ ^[0-9]+$ ]] || return 1
  container="$(bounded_host 30 xcrun simctl get_app_container "$device" "$BUNDLE" data)" || return 1
  folder="$container/tmp/pause-cabin-$token"
  running="$OUT/FocusHaven-iPhone-focus-pause-cabin-running.png"
  paused="$OUT/FocusHaven-iPhone-focus-pause-cabin-paused.png"
  resumed="$OUT/FocusHaven-iPhone-focus-pause-cabin-resumed.png"
  if wind_wait_phase "$folder" "$pid" "$token" pause-cabin-running-ready 80 "Actual running original cabin" &&
     bounded_host 45 xcrun simctl io "$device" screenshot "$running" &&
     python3 Scripts/verify_simulator_shots.py "$running" --single &&
     wind_send_phase "$folder" "$pid" "$token" pause-cabin-running-captured &&
     wind_wait_phase "$folder" "$pid" "$token" pause-cabin-paused-ready 45 "Actual native Pause cabin" &&
     bounded_host 45 xcrun simctl io "$device" screenshot "$paused" &&
     python3 Scripts/verify_simulator_shots.py "$paused" --single &&
     wind_send_phase "$folder" "$pid" "$token" pause-cabin-paused-captured &&
     wind_wait_phase "$folder" "$pid" "$token" pause-cabin-resumed-ready 45 "Actual native Resume cabin" &&
     bounded_host 45 xcrun simctl io "$device" screenshot "$resumed" &&
     python3 Scripts/verify_simulator_shots.py "$running" --pause-cabin-pair "$paused" "$resumed" &&
     wind_send_phase "$folder" "$pid" "$token" pause-cabin-resumed-captured &&
     wind_wait_phase "$folder" "$pid" "$token" pause-cabin-complete 190 "Actual landscape AV, portrait return and quiet invalidation" &&
     capture_phase_receipts "$folder" "$pid" "$token" "$OUT/pause-cabin.receipts" \
       pause-cabin-running-ready pause-cabin-running-captured pause-cabin-paused-ready pause-cabin-paused-captured \
       pause-cabin-paused-accepted pause-cabin-resumed-ready pause-cabin-resumed-captured pause-cabin-resumed-accepted \
       pause-cabin-landscape-held pause-cabin-landscape-restored pause-cabin-portrait-returned \
       pause-cabin-quiet-cleared pause-cabin-complete; then
    passed=true
  else
    local target
    for target in "$running" "$paused" "$resumed"; do
      if [[ -s "$target" ]]; then mv "$target" "${target%.png}-unverified.png"; fi
    done
    bounded_host 20 xcrun simctl io "$device" screenshot "$OUT/iPhone-pause-cabin-diagnostic-unverified.png" || true
    capture_rejected_phase_log PauseCabinSmoke "$pid" "$OUT/pause-cabin-diagnostic.log"
  fi
  bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
  [[ "$passed" == true ]]
}

# A later independent case can fail after every old bedroom receipt
# and old original capture has already been strictly archived. Require
# those complete verbatim same-launch archives, not a partial marker.
verify_independent_bedroom_predecessor() {
  local bedroom="$OUT/iPhone-sleep-bedroom-original.receipts"
  local sanctuary="$OUT/iPhone-sleep-original.receipts"
  local pid token first phase suffix
  [[ -s "$bedroom" && -s "$sanctuary" ]] || return 1
  read -r pid token first < "$bedroom" || return 1
  [[ "$pid" =~ ^[0-9]+$ && "$token" =~ ^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$ ]] || return 1
  local old_phases=(snow-bedroom-dynamic-ready snow-bedroom-dynamic-captured snow-bedroom-portrait-accepted
    half-curtain-portrait-dynamic snow-bedroom-landscape-ready snow-bedroom-landscape-captured
    snow-bedroom-landscape-accepted half-curtain-landscape-dynamic snow-bedroom-still-ready snow-bedroom-still-captured
    snow-bedroom-still-accepted half-curtain-portrait-on-ready half-curtain-portrait-on-captured
    half-curtain-portrait-on-accepted half-curtain-portrait-restored
    half-curtain-landscape-off-ready half-curtain-landscape-off-captured half-curtain-landscape-off-accepted
    half-curtain-landscape-on-ready half-curtain-landscape-on-captured half-curtain-landscape-on-accepted half-curtain-landscape-restored
    half-curtain-lights-out-released half-curtain-lights-out-restored
    half-curtain-quiet-released snow-bedroom-quiet-accepted snow-bedroom-complete)
  cmp -s "$bedroom" <(for phase in "${old_phases[@]}"; do printf '%s %s %s\n' "$pid" "$token" "$phase"; done) || return 1
  local original=(sleep-original-ready original-captured sleep-original-accepted)
  if ! cmp -s "$sanctuary" <(for phase in "${original[@]}" snow-original-ready; do printf '%s %s %s\n' "$pid" "$token" "$phase"; done); then
    cmp -s "$sanctuary" <(for phase in "${original[@]}" original-retry-request original-retry-ready snow-original-ready; do printf '%s %s %s\n' "$pid" "$token" "$phase"; done) || return 1
  fi
  for suffix in bedroom bedroom-landscape bedroom-still bedroom-still-second bedroom-curtain bedroom-curtain-landscape-clear bedroom-curtain-landscape; do
    [[ -s "$OUT/FocusHaven-iPhone-sleep-$suffix.png" ]] || return 1
  done
}

run_snow_sill_case() {
  [[ -s "$OUT/FocusHaven-iPhone-sleep-bedroom.png" &&
     -s "$OUT/FocusHaven-iPhone-night-timeline-steady.png" &&
     -s "$OUT/iPhone-night-timeline-adjustment.receipts" ]] || return 1
  if [[ -s "$OUT/iPhone-sleep-sanctuary.receipts" ]] &&
     grep -Eq '^[0-9]+ [0-9a-f-]+ snow-bedroom-complete$' "$OUT/iPhone-sleep-sanctuary.receipts"; then
    : # Original complete predecessor unchanged.
  elif ! verify_independent_bedroom_predecessor; then
    return 1
  fi
  local token launch pid container folder clear shaded passed=false
  token="$(python3 -c 'import uuid; print(uuid.uuid4())')" || return 1
  launch="$(bounded_host 45 xcrun simctl launch --terminate-running-process "$device" "$BUNDLE" \
    --preview-sleep-immersive --preview-snow-bedroom --preview-snow-sill --snow-sill-token "$token" \
    -scene.v1 snow -appearance.photoScenes YES -appearance.liveSceneVideos YES -appearance.economyRendering NO \
    -appearance.cinematicMotion YES -appearance.sleepDim 0.24 -sleep.nightWindowLead 0 -sleep.blankOnComplete NO)" || return 1
  echo "$launch"; pid="${launch##*: }"
  [[ "$pid" =~ ^[0-9]+$ ]] || return 1
  container="$(bounded_host 30 xcrun simctl get_app_container "$device" "$BUNDLE" data)" || return 1
  folder="$container/tmp/snow-sill-$token"
  clear="$OUT/FocusHaven-iPhone-sleep-bedroom-sill-clear.png"
  shaded="$OUT/FocusHaven-iPhone-sleep-bedroom-sill-dim.png"
  if wind_wait_phase "$folder" "$pid" "$token" sill-clear-ready 85 "Actual clear bedroom sill" &&
     bounded_host 45 xcrun simctl io "$device" screenshot "$clear" &&
     python3 Scripts/verify_simulator_shots.py "$clear" --single &&
     wind_send_phase "$folder" "$pid" "$token" sill-clear-captured &&
     wind_wait_phase "$folder" "$pid" "$token" sill-clear-accepted 20 "Actual unchanged clear sill" &&
     wind_wait_phase "$folder" "$pid" "$token" sill-dim-ready 30 "Actual original dimmer and local sill" &&
     bounded_host 45 xcrun simctl io "$device" screenshot "$shaded" &&
     python3 Scripts/verify_simulator_shots.py "$clear" --snow-sill-pair "$shaded" &&
     wind_send_phase "$folder" "$pid" "$token" sill-dim-captured &&
     wind_wait_phase "$folder" "$pid" "$token" sill-complete 50 "Actual original dim state and explicit stop" &&
     capture_phase_receipts "$folder" "$pid" "$token" "$OUT/snow-sill.receipts" \
       sill-clear-ready sill-clear-captured sill-clear-accepted sill-dim-ready sill-dim-captured sill-dim-accepted sill-restored sill-complete; then
    passed=true
  else
    local target
    for target in "$clear" "$shaded"; do
      if [[ -s "$target" ]]; then mv "$target" "${target%.png}-unverified.png"; fi
    done
    bounded_host 20 xcrun simctl io "$device" screenshot "$OUT/iPhone-snow-sill-diagnostic-unverified.png" || true
    capture_rejected_phase_log SnowSillSmoke "$pid" "$OUT/snow-sill-diagnostic.log"
  fi
  bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
  [[ "$passed" == true ]]
}

run_wind_down_case() {
  local wind_token wind_launch wind_pid wind_container dir marker
  wind_token="$(python3 -c 'import uuid; print(uuid.uuid4())')" || return 1
  wind_launch="$(xcrun simctl launch --terminate-running-process "$device" "$BUNDLE" \
    --preview-sleep-immersive --preview-wind-down --wind-down-token "$wind_token" \
    -sleep.quietWindow NO -sleep.nightWindowLead 0 -ambient.sleepFadeSeconds 30 \
    -ambient.volume 0.36 -ambient.blendFraction 0.35)" || return 1
  echo "$wind_launch"; wind_pid="${wind_launch##*: }"
  [[ "$wind_pid" =~ ^[0-9]+$ ]] || return 1
  wind_container="$(xcrun simctl get_app_container "$device" "$BUNDLE" data)" || return 1
  dir="$wind_container/tmp/wind-down-$wind_token"
  local passed=true
  if ! wind_wait_phase "$dir" "$wind_pid" "$wind_token" ready 90 ||
     ! wind_send_phase "$dir" "$wind_pid" "$wind_token" start ||
     ! wind_capture_phase "$dir" "$wind_pid" "$wind_token" active 45 ||
     ! wind_wait_phase "$dir" "$wind_pid" "$wind_token" active-accepted 20 ||
     ! wind_capture_phase "$dir" "$wind_pid" "$wind_token" curtain 105 ||
     ! wind_capture_phase "$dir" "$wind_pid" "$wind_token" dismissed 45 ||
     ! wind_wait_phase "$dir" "$wind_pid" "$wind_token" complete 210 ||
     ! capture_phase_receipts "$dir" "$wind_pid" "$wind_token" "$OUT/wind-down.receipts" \
       ready start ordinary-mounted active-ready active-ack active-accepted ordinary-unmounted \
       curtain-ready curtain-ack ordinary-restored dismissed-ready dismissed-ack \
       closed-natural-active closed-natural-curtain closed-natural-restored \
       lights-out-natural-active lights-out-natural-curtain lights-out-natural-restored complete \
       event-deadline-started event-old-play-rejected event-active-acknowledged event-expired-players-stopped \
       event-old-stop-rejected event-real-gain-ramps event-curtain-appeared event-curtain-acknowledged \
       event-curtain-dismissed event-dismissed-acknowledged; then
    passed=false
  fi
  # Every original business event now also writes an independent receipt
  # at its genuine old assertion site (including the actual AV ramp).
  # Keep unified logs as additional diagnostics: delayed logd queries
  # cannot erase or substitute for exact PID/token receipts.
  if ! bounded_host 40 xcrun simctl spawn "$device" log show --last 10m --info --style compact --predicate 'subsystem == "com.focushaven.study" AND category == "WindDownSmoke"' > "$OUT/wind-down.log" 2>&1; then
    echo "Wind-down unified-log diagnostic unavailable; real original event receipts remain mandatory."
  fi
  cat "$OUT/wind-down.log"
  for marker in "precise sleep deadline started" \
                "old Play rejected without stopping either original player or changing active deadline" \
                "active screenshot acknowledged while both players and original deadline active" \
                "sleep expired and both players stopped" \
                "old Stop rejected after actual cutoff without restarting audio or clearing curtain" \
                "actual deadline-aligned gain ramps issued to both original players before natural cutoff" "sleep curtain appeared" \
                "curtain screenshot acknowledged while original deadline completed" \
                "sleep curtain dismissed" \
                "dismissed screenshot acknowledged with completed timer and stopped players"; do
    if ! grep -F "FocusHaven[$wind_pid:" "$OUT/wind-down.log" | grep -F "$marker"; then
      echo "Unavailable supplemental same-PID unified log: $marker" >&2
    fi
  done
  if [[ "$passed" != true ]]; then
    # Keep suspect images for diagnostics, but never as accepted phase frames.
    local name target
    for name in active curtain dismissed; do
      target="$OUT/FocusHaven-iPhone-wind-down-$name.png"
      if [[ -s "$target" ]]; then mv "$target" "$OUT/wind-down-unverified-$name.png"; fi
    done
  fi
  # Only after the old three original frames AND full genuine business
  # event archive passed, authorize a separate real natural cutoff receipt.
  local receipt_passed=false receipt_target="$OUT/FocusHaven-iPhone-sleep-stop-receipt.png"
  if [[ "$passed" == true ]]; then
    if wind_send_phase "$dir" "$wind_pid" "$wind_token" stop-receipt-start &&
       wind_wait_phase "$dir" "$wind_pid" "$wind_token" stop-receipt-ready 140 "Actual quiet stop receipt" &&
       bounded_host 45 xcrun simctl io "$device" screenshot "$receipt_target" &&
       python3 Scripts/verify_simulator_shots.py "$receipt_target" --single &&
       wind_send_phase "$dir" "$wind_pid" "$wind_token" stop-receipt-captured &&
       wind_wait_phase "$dir" "$wind_pid" "$wind_token" stop-receipt-complete 90 "Actual receipt closed and original scene restored" &&
       capture_phase_receipts "$dir" "$wind_pid" "$wind_token" "$OUT/sleep-stop-receipt.receipts" \
         stop-receipt-start stop-receipt-active stop-receipt-default-black stop-receipt-ready stop-receipt-captured \
         stop-receipt-accepted stop-receipt-closed stop-receipt-restored stop-receipt-complete; then
      receipt_passed=true
    elif [[ -s "$receipt_target" ]]; then
      mv "$receipt_target" "${receipt_target%.png}-unverified.png"
    fi
  fi
  local direct_passed=false direct_target="$OUT/FocusHaven-iPhone-sleep-direct-closed-start.png" direct_final_end=0
  if [[ "$receipt_passed" == true ]]; then
    if wind_send_phase "$dir" "$wind_pid" "$wind_token" direct-closed-start &&
       wind_wait_phase "$dir" "$wind_pid" "$wind_token" direct-closed-ready 110 "Actual direct timed closed-eye command" &&
       bounded_host 45 xcrun simctl io "$device" screenshot "$direct_target" &&
       python3 Scripts/verify_simulator_shots.py "$direct_target" --single &&
       direct_final_end=$((SECONDS+70)) &&
       wind_send_phase "$dir" "$wind_pid" "$wind_token" direct-closed-captured &&
       wind_wait_phase "$dir" "$wind_pid" "$wind_token" direct-closed-complete 70 "Actual restored and stopped direct night" &&
       capture_phase_receipts "$dir" "$wind_pid" "$wind_token" "$OUT/sleep-direct-closed-start.receipts" \
         direct-closed-start direct-closed-old-duration-rejected direct-closed-idle direct-closed-ready direct-closed-captured \
         direct-closed-accepted direct-closed-restored direct-closed-stopped direct-closed-complete; then
      direct_passed=true
    else
      if [[ -s "$direct_target" ]]; then mv "$direct_target" "${direct_target%.png}-unverified.png"; fi
      bounded_host 20 xcrun simctl io "$device" screenshot "$OUT/iPhone-direct-closed-diagnostic-unverified.png" || true
      capture_rejected_phase_log WindDownSmoke "$wind_pid" "$OUT/direct-closed-diagnostic.log"
    fi
  fi
  local dim_preview_passed=false dim_preview_target="$OUT/FocusHaven-iPhone-sleep-final-dim-preview.png"
  if [[ "$direct_passed" == true ]]; then
    local dim_preview_left=$((direct_final_end-SECONDS))
    if (( dim_preview_left>0 )) &&
       wind_send_phase "$dir" "$wind_pid" "$wind_token" final-dim-preview-start &&
       dim_preview_left=$((direct_final_end-SECONDS)) && (( dim_preview_left>0 )) &&
       wind_wait_phase "$dir" "$wind_pid" "$wind_token" final-dim-preview-ready "$dim_preview_left" "Actual final darkness preview without sleep" &&
       dim_preview_left=$((direct_final_end-SECONDS)) && (( dim_preview_left>0 )) &&
       bounded_host "$((dim_preview_left<45 ? dim_preview_left:45))" xcrun simctl io "$device" screenshot "$dim_preview_target" &&
       python3 Scripts/verify_simulator_shots.py "$dim_preview_target" --single &&
       (( SECONDS<direct_final_end )) &&
       wind_send_phase "$dir" "$wind_pid" "$wind_token" final-dim-preview-captured &&
       dim_preview_left=$((direct_final_end-SECONDS)) && (( dim_preview_left>0 )) &&
       wind_wait_phase "$dir" "$wind_pid" "$wind_token" final-dim-preview-complete "$dim_preview_left" "Actual original brightness restored" &&
       (( SECONDS<direct_final_end )) &&
       capture_phase_receipts "$dir" "$wind_pid" "$wind_token" "$OUT/sleep-final-dim-preview.receipts" \
         final-dim-preview-start final-dim-preview-original final-dim-preview-ready final-dim-preview-captured \
         final-dim-preview-accepted final-dim-preview-restored final-dim-preview-complete; then
      dim_preview_passed=true
    else
      if [[ -s "$dim_preview_target" ]]; then mv "$dim_preview_target" "${dim_preview_target%.png}-unverified.png"; fi
      capture_independent_diagnostic "$dir" "$wind_pid" "$wind_token" "$OUT/final-dim-preview-diagnostic.txt" \
        final-dim-rejected final-dim-pending || true
    fi
  fi
  xcrun simctl terminate "$device" "$BUNDLE" || true
  [[ "$passed" == true && "$receipt_passed" == true && "$direct_passed" == true && "$dim_preview_passed" == true ]]
}
capture_pure_toolbar_stress() {
  local folder="$1" pid="$2" token="$3" target="$4"
  if [[ "$family" != iPhone ]]; then return 0; fi
  if wind_wait_phase "$folder" "$pid" "$token" stress-ready 45 "AX5 toolbar" &&
     bounded_host 45 xcrun simctl io "$device" screenshot "$target" &&
     python3 Scripts/verify_simulator_shots.py "$target" --single &&
     wind_send_phase "$folder" "$pid" "$token" stress-captured; then
    return 0
  fi
  # A failed phase cannot stand in for a required, known-stage image.
  if [[ -s "$target" ]]; then mv "$target" "${target%.png}-unverified.png"; fi
  return 1
}

capture_window_glance_phase() {
  local folder="$1" pid="$2" token="$3" direction="$4" target="$5"
  local prefix="glance-$direction"
  wind_wait_phase "$folder" "$pid" "$token" "$prefix-ready" 125 "Actual window glance" || return 1
  if ! { bounded_host 45 xcrun simctl io "$device" screenshot "$target" &&
         python3 Scripts/verify_simulator_shots.py "$target" --single; }; then
    if [[ -s "$target" ]]; then mv "$target" "${target%.png}-first-unverified.png"; fi
    if [[ "$direction" == portrait ]]; then glance_portrait_retried=true; else glance_landscape_retried=true; fi
    wind_send_phase "$folder" "$pid" "$token" "$prefix-retry-request" &&
      wind_wait_phase "$folder" "$pid" "$token" "$prefix-retry-ready" 20 "Actual window glance retry" &&
      bounded_host 45 xcrun simctl io "$device" screenshot "$target" &&
      python3 Scripts/verify_simulator_shots.py "$target" --single || return 1
  fi
  wind_send_phase "$folder" "$pid" "$token" "$prefix-captured" &&
    wind_wait_phase "$folder" "$pid" "$token" "$prefix-restored" 40 "Actual original layout restore"
}

capture_reading_lamp_phase() {
  local folder="$1" pid="$2" token="$3" direction="$4" original="$5" target="$6"
  local prefix="lamp-$direction"
  wind_wait_phase "$folder" "$pid" "$token" "$prefix-ready" 100 "Actual reading light" &&
    bounded_host 45 xcrun simctl io "$device" screenshot "$target" &&
    python3 Scripts/verify_simulator_shots.py "$original" --reading-lamp-capture "$target" &&
    wind_send_phase "$folder" "$pid" "$token" "$prefix-captured" &&
    wind_wait_phase "$folder" "$pid" "$token" "$prefix-restored" 100 "Actual original cabin light restore"
}

# The two portrait captures use the original real static HD photo. Pixel
# attribution must pass before the app acknowledges the actual on phase.
# The landscape receipt additionally keeps the real playing AV identity.
capture_rain_glass_phase() {
  local folder="$1" pid="$2" token="$3" direction="$4" clear="$5" target="$6"
  local prefix="glass-$direction"
  if [[ "$direction" == portrait ]]; then
    wind_wait_phase "$folder" "$pid" "$token" "$prefix-off-ready" 100 "Actual clear static glass" &&
      bounded_host 45 xcrun simctl io "$device" screenshot "$clear" &&
      python3 Scripts/verify_simulator_shots.py "$clear" --single &&
      wind_send_phase "$folder" "$pid" "$token" "$prefix-off-captured" &&
      wind_wait_phase "$folder" "$pid" "$token" "$prefix-off-accepted" 30 "Actual clear static photo accepted" || return 1
  fi
  wind_wait_phase "$folder" "$pid" "$token" "$prefix-on-ready" 125 "Actual water marks" &&
    bounded_host 45 xcrun simctl io "$device" screenshot "$target" &&
    { if [[ "$direction" == portrait ]]; then
        python3 Scripts/verify_simulator_shots.py "$clear" --rain-glass-capture "$target"
      else
        python3 Scripts/verify_simulator_shots.py "$target" --single
      fi; } &&
    wind_send_phase "$folder" "$pid" "$token" "$prefix-on-captured" &&
    wind_wait_phase "$folder" "$pid" "$token" "$prefix-restored" 180 "Actual clear dynamic window restored"
}

capture_sleep_breathing() {
  local folder="$1" pid="$2" token="$3" target="$4"
  if [[ "$family" != iPhone || "$name" != sleep-sanctuary ]]; then return 0; fi
  wind_wait_phase "$folder" "$pid" "$token" breathing-ready 165 "Actual native breathing cue phases" &&
    bounded_host 45 xcrun simctl io "$device" screenshot "$target" &&
    python3 Scripts/verify_simulator_shots.py "$target" --single &&
    wind_send_phase "$folder" "$pid" "$token" breathing-captured &&
    wind_wait_phase "$folder" "$pid" "$token" breathing-restored 260 "Actual static/pure/closed cue suppression and explicit off" &&
    capture_phase_receipts "$folder" "$pid" "$token" "$OUT/$family-sleep-breathing-original.receipts" \
      breathing-both-real-phases breathing-ready breathing-captured breathing-accepted \
      breathing-economy-static breathing-pure-hidden breathing-closed-hidden breathing-restored &&
    sleep_breathing_archived=true
}

capture_snow_bedroom() {
  local folder="$1" pid="$2" token="$3" original="$4"
  if [[ "$family" != iPhone || "$name" != sleep-sanctuary ]]; then return 0; fi
  local dynamic="$OUT/FocusHaven-iPhone-sleep-bedroom.png"
  local landscape="$OUT/FocusHaven-iPhone-sleep-bedroom-landscape.png"
  local still="$OUT/FocusHaven-iPhone-sleep-bedroom-still.png"
  local second="$OUT/FocusHaven-iPhone-sleep-bedroom-still-second.png"
  local curtain="$OUT/FocusHaven-iPhone-sleep-bedroom-curtain.png"
  local curtain_landscape_clear="$OUT/FocusHaven-iPhone-sleep-bedroom-curtain-landscape-clear.png"
  local curtain_landscape="$OUT/FocusHaven-iPhone-sleep-bedroom-curtain-landscape.png"
  if wind_wait_phase "$folder" "$pid" "$token" snow-bedroom-dynamic-ready 60 "Snow bedroom" &&
     bounded_host 45 xcrun simctl io "$device" screenshot "$dynamic" &&
     python3 Scripts/verify_simulator_shots.py "$dynamic" --single &&
     wind_send_phase "$folder" "$pid" "$token" snow-bedroom-dynamic-captured &&
     wind_wait_phase "$folder" "$pid" "$token" half-curtain-portrait-dynamic 85 "Same original portrait AV with temporary curtain" &&
     wind_wait_phase "$folder" "$pid" "$token" snow-bedroom-landscape-ready 55 "Snow bedroom landscape" &&
     bounded_host 45 xcrun simctl io "$device" screenshot "$landscape" &&
     python3 Scripts/verify_simulator_shots.py "$landscape" --single &&
     wind_send_phase "$folder" "$pid" "$token" snow-bedroom-landscape-captured &&
     wind_wait_phase "$folder" "$pid" "$token" half-curtain-landscape-dynamic 85 "Same original landscape AV with temporary curtain" &&
     wind_wait_phase "$folder" "$pid" "$token" snow-bedroom-still-ready 75 "Snow bedroom" &&
     bounded_host 45 xcrun simctl io "$device" screenshot "$still" &&
     python3 Scripts/verify_simulator_shots.py "$still" --single &&
     sleep 2 &&
     bounded_host 45 xcrun simctl io "$device" screenshot "$second" &&
     python3 Scripts/verify_simulator_shots.py "$second" --single &&
     python3 Scripts/verify_simulator_shots.py "$original" --snow-bedroom-captures "$dynamic" "$still" "$second" &&
     wind_send_phase "$folder" "$pid" "$token" snow-bedroom-still-captured &&
     wind_wait_phase "$folder" "$pid" "$token" half-curtain-portrait-on-ready 55 "Actual half curtain with original static portrait" &&
     bounded_host 45 xcrun simctl io "$device" screenshot "$curtain" &&
     python3 Scripts/verify_simulator_shots.py "$second" --half-curtain-capture "$curtain" &&
     wind_send_phase "$folder" "$pid" "$token" half-curtain-portrait-on-captured &&
     wind_wait_phase "$folder" "$pid" "$token" half-curtain-portrait-restored 45 "Actual portrait curtain reopened" &&
     wind_wait_phase "$folder" "$pid" "$token" half-curtain-landscape-off-ready 55 "Actual landscape static clear window" &&
     bounded_host 45 xcrun simctl io "$device" screenshot "$curtain_landscape_clear" &&
     python3 Scripts/verify_simulator_shots.py "$curtain_landscape_clear" --single &&
     wind_send_phase "$folder" "$pid" "$token" half-curtain-landscape-off-captured &&
     wind_wait_phase "$folder" "$pid" "$token" half-curtain-landscape-on-ready 55 "Actual half curtain with original static landscape" &&
     bounded_host 45 xcrun simctl io "$device" screenshot "$curtain_landscape" &&
     python3 Scripts/verify_simulator_shots.py "$curtain_landscape_clear" --half-curtain-capture "$curtain_landscape" &&
     wind_send_phase "$folder" "$pid" "$token" half-curtain-landscape-on-captured &&
     wind_wait_phase "$folder" "$pid" "$token" half-curtain-landscape-restored 45 "Actual landscape curtain reopened" &&
     wind_wait_phase "$folder" "$pid" "$token" half-curtain-lights-out-released 100 "Actual blackout tears down selected curtain" &&
     wind_wait_phase "$folder" "$pid" "$token" half-curtain-lights-out-restored 55 "Actual blackout restoration stays open" &&
     wind_wait_phase "$folder" "$pid" "$token" half-curtain-quiet-released 75 "Actual quiet tears down room and curtain" &&
     wind_wait_phase "$folder" "$pid" "$token" snow-bedroom-complete 80 "Snow bedroom" &&
     capture_phase_receipts "$folder" "$pid" "$token" "$OUT/$family-sleep-bedroom-original.receipts" \
       snow-bedroom-dynamic-ready snow-bedroom-dynamic-captured snow-bedroom-portrait-accepted \
       half-curtain-portrait-dynamic snow-bedroom-landscape-ready snow-bedroom-landscape-captured \
       snow-bedroom-landscape-accepted half-curtain-landscape-dynamic snow-bedroom-still-ready snow-bedroom-still-captured \
       snow-bedroom-still-accepted half-curtain-portrait-on-ready half-curtain-portrait-on-captured \
       half-curtain-portrait-on-accepted half-curtain-portrait-restored \
       half-curtain-landscape-off-ready half-curtain-landscape-off-captured half-curtain-landscape-off-accepted \
       half-curtain-landscape-on-ready half-curtain-landscape-on-captured half-curtain-landscape-on-accepted half-curtain-landscape-restored \
       half-curtain-lights-out-released half-curtain-lights-out-restored \
       half-curtain-quiet-released snow-bedroom-quiet-accepted snow-bedroom-complete; then
    sleep_bedroom_archived=true
    return 0
  fi
  # A rejected landscape remains the real native scene only briefly so
  # capture its diagnostic frame, never a required accepted image.
  if [[ -s "$folder/failure-detail" ]] &&
     [[ "$(head -n 1 "$folder/failure-detail")" == "$pid $token failure" ]] &&
     grep -q '^bedroom landscape ' "$folder/failure-detail"; then
    cp "$folder/failure-detail" "$OUT/$family-bedroom-landscape-diagnostic-$pid.txt" || true
    bounded_host 15 xcrun simctl io "$device" screenshot "$OUT/$family-bedroom-landscape-diagnostic-$pid.png" || true
    wind_send_phase "$folder" "$pid" "$token" snow-bedroom-diagnostic-captured || true
  fi
  local failed
  for failed in "$dynamic" "$landscape" "$still" "$second" "$curtain" "$curtain_landscape_clear" "$curtain_landscape"; do
    if [[ -s "$failed" ]]; then mv "$failed" "${failed%.png}-unverified.png"; fi
  done
  return 1
}

# Only a host screenshot command failure can request a fresh, same-PID
# capture. Pixel validation failure never retries. The app independently
# rechecks actual owner/source/state and its original absolute ACK deadline.
capture_ready_portrait_host_retry() {
  local folder="$1" pid="$2" token="$3" prefix="$4" target="$5" ack_seconds="$6"
  local host_until=$((SECONDS+ack_seconds-5)) remaining budget
  capture_ready_receipts=("$prefix-ready")
  if bounded_host 45 xcrun simctl io "$device" screenshot "$target"; then
    python3 Scripts/verify_simulator_shots.py "$target" --single
    return $?
  fi
  if [[ -s "$target" ]]; then mv "$target" "${target%.png}-first-unverified.png"; fi
  remaining=$((host_until-SECONDS))
  if (( remaining < 25 )); then
    echo "Original $prefix ACK window insufficient for host retry (PID $pid)" >&2
    return 1
  fi
  wind_send_phase "$folder" "$pid" "$token" "$prefix-retry-request" &&
    wind_wait_phase "$folder" "$pid" "$token" "$prefix-retry-ready" 8 "Actual $prefix host retry" || return 1
  remaining=$((host_until-SECONDS))
  budget=20
  if (( remaining < budget )); then budget=$remaining; fi
  if (( budget < 1 )); then return 1; fi
  capture_ready_receipts+=("$prefix-retry-request" "$prefix-retry-ready")
  bounded_host "$budget" xcrun simctl io "$device" screenshot "$target" &&
    python3 Scripts/verify_simulator_shots.py "$target" --single
}

capture_independent_bedroom_details() {
  local folder="$1" pid="$2" token="$3"
  if [[ "$family" != iPhone || "$name" != sleep-sanctuary ]]; then return 0; fi
  local original="$OUT/FocusHaven-iPhone-sleep-bedroom.png"
  local target="$OUT/FocusHaven-iPhone-sleep-bedroom-details.png"
  if [[ "$sleep_bedroom_archived" == true ]] &&
     wind_send_phase "$folder" "$pid" "$token" bedroom-details-start &&
     wind_wait_phase "$folder" "$pid" "$token" bedroom-details-ready 85 "Actual new bedroom details and fixed Stop" &&
     bounded_host 45 xcrun simctl io "$device" screenshot "$target" &&
     python3 Scripts/verify_simulator_shots.py "$original" --snow-bedroom-details "$target" &&
     wind_send_phase "$folder" "$pid" "$token" bedroom-details-captured &&
     wind_wait_phase "$folder" "$pid" "$token" bedroom-details-complete 75 "Actual deep scroll, collapse and current AV return" &&
     [[ ! -e "$folder/bedroom-details-rejected" ]] &&
     capture_phase_receipts "$folder" "$pid" "$token" "$OUT/$family-sleep-bedroom-details.receipts" \
       bedroom-details-start bedroom-details-baseline bedroom-details-ready bedroom-details-captured bedroom-details-accepted \
       bedroom-details-scrolled bedroom-details-restored bedroom-details-unframed bedroom-details-complete; then
    sleep_bedroom_details_archived=true
    return 0
  fi
  # The new case is still a mandatory failure, even when the actual app
  # can return safely to run the remaining old sleep evidence.
  failures=$((failures+1))
  if [[ -s "$target" ]]; then mv "$target" "${target%.png}-unverified.png"; fi
  wind_send_phase "$folder" "$pid" "$token" bedroom-details-host-abort || true
  bounded_host 15 xcrun simctl io "$device" screenshot "$OUT/$family-bedroom-details-diagnostic-unverified.png" || true
  wind_send_phase "$folder" "$pid" "$token" bedroom-details-diagnostic-captured || true
  local detail="$folder/diagnostic-bedroom-details-rejected"
  if [[ -s "$detail" ]] && [[ "$(head -n 1 "$detail")" == "$pid $token bedroom-details-rejected" ]]; then
    cp "$detail" "$OUT/$family-bedroom-details-diagnostic-$pid.txt" || true
  fi
  if wind_wait_phase "$folder" "$pid" "$token" bedroom-details-rejected-restored 65 "Actual safe return after rejected new details"; then
    if [[ -s "$detail" ]] && [[ "$(head -n 1 "$detail")" == "$pid $token bedroom-details-rejected" ]]; then
      cp "$detail" "$OUT/$family-bedroom-details-diagnostic-$pid.txt" || true
    fi
    echo "New bedroom details failed; original actual scene and controls restored for remaining old cases."
    return 0
  fi
  return 1
}

# Generate the same silent native geometry test clips before launching the
# app, so a real AV/rendering workload cannot contend with fixture encoding.
# Each source retains its original 30-second total budget including probe.
validate_pair_source_probe() {
  python3 -c 'import json,sys
data=json.loads(sys.argv[1]); width,height=map(int,sys.argv[2:4])
streams=data["streams"]
if len(streams)!=1: raise ValueError("expected exactly one silent video stream")
v=streams[0]
if not (v["codec_type"]=="video" and v["codec_name"]=="h264" and v["pix_fmt"]=="yuv420p"): raise ValueError("wrong encoded video format")
if not (v["width"]==width and v["height"]==height): raise ValueError("wrong native fixture axis")
if not (v["r_frame_rate"]=="24/1" and v["avg_frame_rate"]=="24/1" and int(v["nb_read_frames"])==96): raise ValueError("wrong actual frame count or rate")
if not (abs(float(v["duration"])-4.0)<0.001 and abs(float(data["format"]["duration"])-4.0)<0.001): raise ValueError("wrong duration")' "$1" "$2" "$3"
}
prepare_pair_source() {
  local output="$1" width="$2" height="$3" remaining probe
  local deadline=$((SECONDS+30))
  bounded_host 30 ffmpeg -hide_banner -loglevel error -f lavfi -i "testsrc2=size=${width}x${height}:rate=24" \
    -t 4 -an -c:v libx264 -pix_fmt yuv420p -threads 2 -movflags +faststart "$output" || return 1
  remaining=$((deadline-SECONDS))
  (( remaining > 0 )) && [[ -s "$output" ]] || return 1
  probe="$(bounded_host "$remaining" ffprobe -v error -count_frames -show_streams -show_format -of json "$output")" || return 1
  (( SECONDS < deadline )) && validate_pair_source_probe "$probe" "$width" "$height" &&
    (( SECONDS < deadline ))
}

run_local_movie_pair_case() {
  local capture_ready_receipts=(pair-portrait-ready)
  local token launch pid container folder source_dir passed=true
  local vertical="$OUT/FocusHaven-iPhone-local-movie-pair-portrait.png"
  local horizontal="$OUT/FocusHaven-iPhone-local-movie-pair-landscape.png"
  token="$(python3 -c 'import uuid; print(uuid.uuid4())')" || return 1
  source_dir="$(mktemp -d "${TMPDIR:-/tmp}/FocusHaven-pair.XXXXXX")" || return 1
  if ! prepare_pair_source "$source_dir/vertical.mp4" 180 320; then
    echo "Actual portrait geometry fixture encoding or prevalidation failed before app launch" >&2
    rm -rf "$source_dir"
    return 1
  fi
  if ! prepare_pair_source "$source_dir/horizontal.mp4" 320 180; then
    echo "Actual landscape geometry fixture encoding or prevalidation failed before app launch" >&2
    rm -rf "$source_dir"
    return 1
  fi
  echo "Actual both silent geometry fixtures prevalidated before app launch"
  launch="$(bounded_host 60 xcrun simctl launch --terminate-running-process "$device" "$BUNDLE" \
    --movie-pair-token "$token" -workspace.mode focus \
    -scene.v1 rain -appearance.trainJourney YES -appearance.hdScenes YES -appearance.photoScenes YES \
    -rain.bundledVideo YES -appearance.economyRendering NO -appearance.immersivePlan NO)" || { rm -rf "$source_dir"; return 1; }
  echo "$launch"; pid="${launch##*: }"
  if [[ ! "$pid" =~ ^[0-9]+$ ]]; then
    bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
    rm -rf "$source_dir"
    return 1
  fi
  if ! container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
    bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
    rm -rf "$source_dir"
    return 1
  fi
  folder="$container/tmp/movie-pair-$token"
  # Original synthetic, silent geometry fixtures only; no user or external
  # content, no app asset changes. Both native dimensions are actually encoded.
  if ! mkdir -p "$folder" ||
     ! cp "$source_dir/vertical.mp4" "$folder/vertical.mp4" ||
     ! cp "$source_dir/horizontal.mp4" "$folder/horizontal.mp4" ||
     ! cmp -s "$source_dir/vertical.mp4" "$folder/vertical.mp4" ||
     ! cmp -s "$source_dir/horizontal.mp4" "$folder/horizontal.mp4" ||
     ! wind_send_phase "$folder" "$pid" "$token" pair-source-ready ||
     ! wind_wait_phase "$folder" "$pid" "$token" pair-portrait-ready 150 "Actual paired portrait native video" ||
     ! capture_ready_portrait_host_retry "$folder" "$pid" "$token" pair-portrait "$vertical" 80 ||
     ! wind_send_phase "$folder" "$pid" "$token" pair-portrait-captured ||
     ! wind_wait_phase "$folder" "$pid" "$token" pair-landscape-ready 85 "Actual companion landscape video with old AV released" ||
     ! bounded_host 45 xcrun simctl io "$device" screenshot "$horizontal" ||
     ! python3 Scripts/verify_simulator_shots.py "$horizontal" --single ||
     ! wind_send_phase "$folder" "$pid" "$token" pair-landscape-captured ||
     ! wind_wait_phase "$folder" "$pid" "$token" pair-complete 210 "Actual paired static/black/return and explicit unlink" ||
     ! capture_phase_receipts "$folder" "$pid" "$token" "$OUT/iPhone-local-movie-pair.receipts" \
        pair-source-ready pair-invalid-stale-rejected pair-copied pair-primary-protected "${capture_ready_receipts[@]}" \
        pair-portrait-captured pair-portrait-accepted pair-landscape-ready pair-landscape-captured \
        pair-landscape-accepted pair-still pair-black pair-returned pair-unlinked pair-complete; then
    passed=false
    if [[ -s "$vertical" ]]; then mv "$vertical" "${vertical%.png}-unverified.png"; fi
    if [[ -s "$horizontal" ]]; then mv "$horizontal" "${horizontal%.png}-unverified.png"; fi
    if [[ -s "$folder/failure-detail" ]] && [[ "$(head -n 1 "$folder/failure-detail")" == "$pid $token failure" ]]; then
      cp "$folder/failure-detail" "$OUT/iPhone-local-movie-pair-native-diagnostic.txt"
    fi
    bounded_host 25 xcrun simctl io "$device" screenshot "$OUT/iPhone-local-movie-pair-diagnostic-unverified.png" || true
    # The failed phase stays failed. Only allow fixture-owned cleanup after
    # the diagnostic attempt finishes, even if the host could not capture a
    # frame; this is not a screenshot acknowledgment or evidence of success.
    if [[ -e "$folder/failure" ]]; then
      if wind_send_phase "$folder" "$pid" "$token" pair-failure-diagnostic-finished; then
        for ((cleanup_wait=0; cleanup_wait<100; cleanup_wait++)); do
          if [[ -s "$folder/pair-failure-cleaned" ]] &&
             [[ "$(cat "$folder/pair-failure-cleaned")" == "$pid $token pair-failure-cleaned" ]]; then
            echo "Failed pair fixture cleaned only its own generated app copies"; break
          fi
          sleep 0.25
        done
      fi
    fi
    capture_rejected_phase_log MoviePairSmoke "$pid" "$OUT/iPhone-local-movie-pair-diagnostic.log"
  fi
  rm -rf "$source_dir"
  bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
  [[ "$passed" == true ]]
}

run_completed_route_case() {
  local token launch pid container folder
  local target="$OUT/FocusHaven-iPhone-completed-route.png" passed=true
  local completed_plan_limit
  token="$(python3 -c 'import uuid; print(uuid.uuid4())')" || return 1
  launch="$(bounded_host 60 xcrun simctl launch --terminate-running-process "$device" "$BUNDLE" \
    --completed-route-token "$token" --preview-route-ticket -workspace.mode focus -focus.quietWindow NO -focus.stillScene NO \
    -scene.v1 rain -appearance.trainJourney YES -appearance.hdScenes YES -appearance.photoScenes YES \
    -rain.bundledVideo YES -rain.useVideo NO -rain.useBilibili NO -appearance.economyRendering NO -appearance.immersivePlan NO)" || return 1
  echo "$launch"; pid="${launch##*: }"
  if [[ ! "$pid" =~ ^[0-9]+$ ]]; then
    bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
    return 1
  fi
  if ! container="$(resolve_verified_case_container 45)" || [[ ! -d "$container/tmp" ]]; then
    bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
    return 1
  fi
  folder="$container/tmp/completed-route-$token"
  if ! wind_wait_phase "$folder" "$pid" "$token" journey-ready 250 "Actual complete natural route ticket" ||
     ! bounded_host 45 xcrun simctl io "$device" screenshot "$target" ||
     ! python3 Scripts/verify_simulator_shots.py "$target" --single ||
     ! { wind_send_phase "$folder" "$pid" "$token" journey-captured &&
         completed_plan_limit=$((SECONDS+60)); } ||
     ! wind_wait_phase "$folder" "$pid" "$token" journey-complete 60 "Actual receipt closure" ||
     ! capture_phase_receipts "$folder" "$pid" "$token" "$OUT/iPhone-completed-route.receipts" \
        journey-departed journey-first-natural journey-real-shortened journey-terminal-natural journey-entry journey-model-native journey-ready journey-captured journey-accepted journey-complete; then
    passed=false
    if [[ -s "$target" ]]; then mv "$target" "${target%.png}-unverified.png"; fi
    bounded_host 20 xcrun simctl io "$device" screenshot "$OUT/iPhone-completed-route-diagnostic-unverified.png" || true
    if [[ -s "$folder/failure-detail" ]] &&
       [[ "$(head -n 1 "$folder/failure-detail")" == "$pid $token failure" ]]; then
      cat "$folder/failure-detail" > "$OUT/iPhone-completed-route-native-failure.log" || true
    fi
    capture_rejected_phase_log CompletedRouteSmoke "$pid" "$OUT/iPhone-completed-route-diagnostic.log"
  else
    # Original ten receipt phases already archived. The new independent
    # plan capture must fit the same 60-second final host budget.
    local plan_target="$OUT/FocusHaven-iPhone-completed-route-plan.png"
    local plan_left=$((completed_plan_limit-SECONDS))
    if (( plan_left > 0 )) &&
       wind_send_phase "$folder" "$pid" "$token" completed-plan-start &&
       plan_left=$((completed_plan_limit-SECONDS)) && (( plan_left > 0 )) &&
       wind_wait_phase "$folder" "$pid" "$token" completed-plan-ready "$plan_left" "Actual completed route plan preview" &&
       plan_left=$((completed_plan_limit-SECONDS)) && (( plan_left > 0 )) &&
       bounded_host "$plan_left" xcrun simctl io "$device" screenshot "$plan_target" &&
       plan_left=$((completed_plan_limit-SECONDS)) && (( plan_left > 0 )) &&
       bounded_host "$plan_left" python3 Scripts/verify_simulator_shots.py "$plan_target" --single &&
       wind_send_phase "$folder" "$pid" "$token" completed-plan-captured &&
       plan_left=$((completed_plan_limit-SECONDS)) && (( plan_left > 0 )) &&
       wind_wait_phase "$folder" "$pid" "$token" completed-plan-complete "$plan_left" "Actual exact local save, undo and original closure" &&
       (( SECONDS < completed_plan_limit )) &&
       capture_phase_receipts "$folder" "$pid" "$token" "$OUT/iPhone-completed-route-plan.receipts" \
         completed-plan-start completed-plan-ready completed-plan-captured completed-plan-accepted completed-plan-saved \
         completed-plan-undone completed-plan-complete; then
      echo "Actual completed-route original planned minutes, exact local collection and terminal receipt verified"
    else
      passed=false
      if [[ -s "$plan_target" ]]; then mv "$plan_target" "${plan_target%.png}-unverified.png"; fi
      if [[ -s "$folder/diagnostic-completed-plan-rejected" ]] &&
         [[ "$(head -n 1 "$folder/diagnostic-completed-plan-rejected")" == "$pid $token completed-plan-rejected" ]]; then
        cat "$folder/diagnostic-completed-plan-rejected" > "$OUT/iPhone-completed-route-plan-diagnostic.txt" || true
      fi
    fi
  fi
  bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
  [[ "$passed" == true ]]
}

run_mixer_audition_case() {
  local token launch pid container folder
  local target="$OUT/FocusHaven-iPhone-mixer-audition.png" passed=true
  token="$(python3 -c 'import uuid; print(uuid.uuid4())')" || return 1
  launch="$(bounded_host 60 xcrun simctl launch --terminate-running-process "$device" "$BUNDLE" \
    --preview-mixer --mixer-audition-token "$token" -workspace.mode focus -focus.quietWindow NO -focus.stillScene NO \
    -scene.v1 rain -appearance.trainJourney YES -appearance.hdScenes YES -appearance.photoScenes YES \
    -rain.bundledVideo YES -rain.useVideo NO -rain.useBilibili NO -appearance.economyRendering NO \
    -ambient.volume 0.36 -ambient.blendFraction 0.35)" || return 1
  echo "$launch"; pid="${launch##*: }"
  if [[ ! "$pid" =~ ^[0-9]+$ ]]; then
    bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
    return 1
  fi
  if ! container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
    bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
    return 1
  fi
  folder="$container/tmp/mixer-audition-$token"
  if ! wind_wait_phase "$folder" "$pid" "$token" audition-primary-ready 100 "Actual mounted dual-player audition" ||
     ! bounded_host 45 xcrun simctl io "$device" screenshot "$target" ||
     ! python3 Scripts/verify_simulator_shots.py "$target" --single ||
     ! wind_send_phase "$folder" "$pid" "$token" audition-primary-captured ||
     ! wind_wait_phase "$folder" "$pid" "$token" audition-complete 90 "Actual mixer return and original stop" ||
     ! capture_phase_receipts "$folder" "$pid" "$token" "$OUT/iPhone-mixer-audition.receipts" \
        audition-idle audition-dual audition-primary-ready audition-primary-captured audition-primary-accepted \
        audition-secondary audition-original audition-dismissed audition-stopped audition-complete; then
    passed=false
    if [[ -s "$target" ]]; then mv "$target" "${target%.png}-unverified.png"; fi
    capture_rejected_phase_log MixerAuditionSmoke "$pid" "$OUT/iPhone-mixer-audition-diagnostic.log"
  fi
  bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
  [[ "$passed" == true ]]
}

# Independently exercise the original master control in the real mixer.
# No argument-domain value pins the master or blend during the two actual
# zero/restore actions. The old audition and stereo cases remain separate.
run_mixer_quick_mute_case() {
  local token launch pid container folder
  local target="$OUT/FocusHaven-iPhone-mixer-quick-mute.png" passed=true
  token="$(python3 -c 'import uuid; print(uuid.uuid4())')" || return 1
  launch="$(bounded_host 60 xcrun simctl launch --terminate-running-process "$device" "$BUNDLE" \
    --preview-mixer --mixer-audition-token "$token" --preview-quick-mute -workspace.mode focus -focus.quietWindow NO -focus.stillScene NO \
    -scene.v1 rain -appearance.trainJourney YES -appearance.hdScenes YES -appearance.photoScenes YES \
    -rain.bundledVideo YES -rain.useVideo NO -rain.useBilibili NO -appearance.economyRendering NO)" || return 1
  echo "$launch"; pid="${launch##*: }"
  if [[ ! "$pid" =~ ^[0-9]+$ ]]; then
    bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
    return 1
  fi
  if ! container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
    bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
    return 1
  fi
  folder="$container/tmp/mixer-audition-$token"
  if ! wind_wait_phase "$folder" "$pid" "$token" quick-muted-ready 110 "Actual mounted quick mute" ||
     ! bounded_host 45 xcrun simctl io "$device" screenshot "$target" ||
     ! python3 Scripts/verify_simulator_shots.py "$target" --single ||
     ! wind_send_phase "$folder" "$pid" "$token" quick-muted-captured ||
     ! wind_wait_phase "$folder" "$pid" "$token" quick-complete 150 "Actual zero master restoration and revoked owner" ||
     ! capture_phase_receipts "$folder" "$pid" "$token" "$OUT/iPhone-mixer-quick-mute.receipts" \
        quick-idle-rejected quick-dual quick-muted-ready quick-muted-captured quick-muted-accepted \
        quick-restored quick-old-cutoff-rejected quick-new-cutoff quick-dismissed-zero \
        quick-stale-owner-rejected quick-stopped quick-complete; then
    passed=false
    if [[ -s "$target" ]]; then mv "$target" "${target%.png}-unverified.png"; fi
    bounded_host 25 xcrun simctl io "$device" screenshot "$OUT/iPhone-mixer-quick-mute-diagnostic-unverified.png" || true
    capture_rejected_phase_log MixerQuickMuteSmoke "$pid" "$OUT/iPhone-mixer-quick-mute-diagnostic.log"
  fi
  bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
  [[ "$passed" == true ]]
}

# Separate genuine native stereo case; the original v1.76 audition
# receipt/photo/Stop sequence remains mandatory and unchanged above.
run_mixer_stereo_case() {
  local token launch pid container folder
  local target="$OUT/FocusHaven-iPhone-mixer-stereo-balance.png" passed=true
  token="$(python3 -c 'import uuid; print(uuid.uuid4())')" || return 1
  launch="$(bounded_host 60 xcrun simctl launch --terminate-running-process "$device" "$BUNDLE" \
    --preview-mixer --mixer-audition-token "$token" --preview-stereo-balance -workspace.mode focus -focus.quietWindow NO -focus.stillScene NO \
    -scene.v1 rain -appearance.trainJourney YES -appearance.hdScenes YES -appearance.photoScenes YES \
    -rain.bundledVideo YES -rain.useVideo NO -rain.useBilibili NO -appearance.economyRendering NO \
    -ambient.volume 0.36 -ambient.blendFraction 0.35)" || return 1
  echo "$launch"; pid="${launch##*: }"
  if [[ ! "$pid" =~ ^[0-9]+$ ]]; then
    bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
    return 1
  fi
  if ! container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
    bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
    return 1
  fi
  folder="$container/tmp/mixer-audition-$token"
  if ! wind_wait_phase "$folder" "$pid" "$token" stereo-ready 125 "Actual verified stereo balance on both original players" ||
     ! bounded_host 45 xcrun simctl io "$device" screenshot "$target" ||
     ! python3 Scripts/verify_simulator_shots.py "$target" --single ||
     ! wind_send_phase "$folder" "$pid" "$token" stereo-captured ||
     ! wind_wait_phase "$folder" "$pid" "$token" stereo-complete 150 "Actual same playback close, real fade and hard cutoff" ||
     ! capture_phase_receipts "$folder" "$pid" "$token" "$OUT/iPhone-mixer-stereo-balance.receipts" \
        stereo-idle-rejected stereo-dual-eligible stereo-left-stale-rejected stereo-solo-centers stereo-mix-no-replay \
        stereo-ready stereo-captured stereo-accepted stereo-explicit-cancel-centers stereo-new-cutoff-explicit \
        stereo-dismissed-current-playback stereo-real-fade-centered stereo-natural-cutoff-stopped stereo-complete; then
    passed=false
    if [[ -s "$target" ]]; then mv "$target" "${target%.png}-unverified.png"; fi
    # A genuinely unknown/mono simulator output is an unavailable negative,
    # not the positive pan screenshot or proof of acoustic hearing.
    bounded_host 20 xcrun simctl io "$device" screenshot "$OUT/iPhone-mixer-stereo-diagnostic-unverified.png" || true
    if [[ -f "$folder/stereo-actual-output-unavailable" ]] &&
       cmp -s "$folder/stereo-actual-output-unavailable" <(printf '%s %s %s\n' "$pid" "$token" stereo-actual-output-unavailable); then
      echo "Actual simulator stereo output unavailable; positive stereo native gate remains failed."
    fi
    capture_rejected_phase_log MixerStereoSmoke "$pid" "$OUT/iPhone-mixer-stereo-balance-diagnostic.log"
  fi
  bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
  [[ "$passed" == true ]]
}

run_day_trace_case() {
  local trace_token trace_launch trace_pid trace_container trace_folder
  local target="$OUT/FocusHaven-iPhone-day-trace.png" passed=true
  trace_token="$(python3 -c 'import uuid; print(uuid.uuid4())')" || return 1
  trace_launch="$(bounded_host 60 xcrun simctl launch --terminate-running-process "$device" "$BUNDLE" \
    --day-trace-token "$trace_token" -workspace.mode focus -focus.quietWindow NO -focus.stillScene NO \
    -scene.v1 rain -appearance.trainJourney YES -appearance.hdScenes YES -appearance.photoScenes YES \
    -rain.bundledVideo YES -rain.useVideo NO -rain.useBilibili NO -appearance.economyRendering NO)" || return 1
  echo "$trace_launch"; trace_pid="${trace_launch##*: }"
  if [[ ! "$trace_pid" =~ ^[0-9]+$ ]]; then
    bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
    return 1
  fi
  if ! trace_container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
    bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
    return 1
  fi
  trace_folder="$trace_container/tmp/day-trace-$trace_token"
  if ! wind_wait_phase "$trace_folder" "$trace_pid" "$trace_token" trace-ready 160 "Actual daily focus trace" ||
     ! bounded_host 45 xcrun simctl io "$device" screenshot "$target" ||
     ! python3 Scripts/verify_simulator_shots.py "$target" --single ||
     ! wind_send_phase "$trace_folder" "$trace_pid" "$trace_token" trace-captured ||
     ! wind_wait_phase "$trace_folder" "$trace_pid" "$trace_token" trace-complete 55 "Actual daily trace closure" ||
     ! capture_phase_receipts "$trace_folder" "$trace_pid" "$trace_token" "$OUT/iPhone-day-trace.receipts" \
        trace-recorded trace-active trace-entry trace-requested trace-model-verified trace-sheet-mounted \
        trace-ready trace-captured trace-accepted trace-complete; then
    passed=false
    if [[ -s "$target" ]]; then mv "$target" "${target%.png}-unverified.png"; fi
    # Failure diagnostics never replace a canonical actual accepted frame.
    if [[ -s "$trace_folder/failure-detail" ]] &&
       [[ "$(head -n 1 "$trace_folder/failure-detail")" == "$trace_pid $trace_token failure" ]]; then
      cp "$trace_folder/failure-detail" "$OUT/iPhone-day-trace-native-diagnostic.txt"
    fi
    bounded_host 25 xcrun simctl io "$device" screenshot "$OUT/iPhone-day-trace-diagnostic-unverified.png" || true
    capture_rejected_phase_log DayTraceSmoke "$trace_pid" "$OUT/iPhone-day-trace-diagnostic.log"
  else
    # Actual trace frame and all ten same-launch receipts passed in the
    # installed app immediately before the completed route case.
    if [[ -d "$trace_container/tmp" ]]; then
      verified_case_container_cache_device="$device"
      verified_case_container_cache_bundle="$BUNDLE"
      verified_case_container_cache_path="$trace_container"
    fi
  fi
  bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
  [[ "$passed" == true ]]
}

# A preceding authenticated trace or original focus case may cache its
# installed app's data directory. Each following case's fresh token/PID
# must publish every actual receipt; this directory is not app evidence.
resolve_verified_case_container() {
  local budget="$1"
  if [[ "${verified_case_container_cache_device:-}" == "$device" &&
        "${verified_case_container_cache_bundle:-}" == "$BUNDLE" &&
        -n "${verified_case_container_cache_path:-}" &&
        -d "$verified_case_container_cache_path/tmp" ]]; then
    printf '%s\n' "$verified_case_container_cache_path"
    return
  fi
  if ! bounded_host "$budget" xcrun simctl get_app_container "$device" "$BUNDLE" data; then
    echo "Native case host data container resolution failed" >&2
    return 1
  fi
}

batch_capture() {
  local name="$1" delay="$2" category="$3" expected="$4"
  shift 4
  local target="$OUT/FocusHaven-$family-$name.png"
  local launch pid logpath stage night_controls_token="" local_movie_token="" still_scene_token="" stopover_token="" pure_controls_token="" pure_container="" pure_folder="" cabin_tone_token="" rain_portrait_token="" portrait_folder="" portrait_phase_complete=false portrait_retried=false sleep_original_complete=false sleep_original_retried=false night_window_token="" night_window_folder="" departure_token="" departure_folder="" preparation_token="" preparation_folder="" preparation_phase_complete=false sleep_pure_phase_complete=false focus_pure_phase_complete=false sleep_breathing_archived=false sleep_bedroom_archived=false sleep_bedroom_details_archived=false ticket_token="" ticket_folder="" ticket_phase_complete=false
  local rain_landscape_token="" landscape_folder="" landscape_retried=false landscape_phase_complete=false landscape_lighting_complete=false
  local homeward_token="" homeward_folder="" homeward_phase_complete=false
  local utility_plan_token=""
  local stopover_lounge_before=false
  local ticket_final_end=0
  if [[ "$name" == utility-plan && "$category" == FocusStageSmoke ]]; then
    if ! utility_plan_token="$(python3 -c 'import uuid; print(uuid.uuid4())')"; then failures=$((failures+1)); return; fi
    set -- "$@" --utility-plan-token "$utility_plan_token"
  fi
  if [[ "$category" == HomewardSmoke ]]; then
    if ! homeward_token="$(python3 -c 'import uuid; print(uuid.uuid4())')"; then failures=$((failures+1)); return; fi
    set -- "$@" --homeward-token "$homeward_token"
  fi
  if [[ "$name" == rain-landscape || "$name" == train-landscape ]]; then
    if ! rain_landscape_token="$(python3 -c 'import uuid; print(uuid.uuid4())')"; then failures=$((failures+1)); return; fi
    set -- "$@" --rain-landscape-token "$rain_landscape_token" -focus.stillScene NO
  fi
  local quiet_sleep_token="" quiet_sleep_folder="" quiet_sleep_retried=false
  local standard_video_token="" standard_video_folder="" standard_video_retried=false
  if [[ "$category" == StandardVideoSmoke ]]; then
    if ! standard_video_token="$(python3 -c 'import uuid; print(uuid.uuid4())')"; then failures=$((failures+1)); return; fi
    set -- "$@" --standard-video-token "$standard_video_token" --standard-video-file "${name#standard-}-live-loop.mp4" -focus.stillScene NO
  fi
  if [[ "$name" == quiet-sleep ]]; then
    if ! quiet_sleep_token="$(python3 -c 'import uuid; print(uuid.uuid4())')"; then failures=$((failures+1)); return; fi
    set -- "$@" --quiet-sleep-token "$quiet_sleep_token"
  fi
  if [[ "$name" == focus-ticket ]]; then
    if ! ticket_token="$(python3 -c 'import uuid; print(uuid.uuid4())')"; then failures=$((failures+1)); return; fi
    set -- "$@" --ticket-token "$ticket_token"
  fi
  if [[ "$name" == sleep-home ]]; then
    if ! preparation_token="$(python3 -c 'import uuid; print(uuid.uuid4())')"; then failures=$((failures+1)); return; fi
    set -- "$@" --sleep-preparation-token "$preparation_token"
  fi
  if [[ "$name" == focus-routine ]]; then
    if ! departure_token="$(python3 -c 'import uuid; print(uuid.uuid4())')"; then failures=$((failures+1)); return; fi
    set -- "$@" --departure-board-token "$departure_token"
  fi
  if [[ "$name" == rain-portrait ]]; then
    if ! rain_portrait_token="$(python3 -c 'import uuid; print(uuid.uuid4())')"; then failures=$((failures+1)); return; fi
    set -- "$@" --standalone-rain-portrait-token "$rain_portrait_token" -ambient.volume 0.36 -ambient.blendFraction 0.35 -appearance.immersiveDial journey
  fi
  if [[ "$name" == immersive-clean || "$name" == sleep-sanctuary ]]; then
    if ! pure_controls_token="$(python3 -c 'import uuid; print(uuid.uuid4())')"; then failures=$((failures+1)); return; fi
    set -- "$@" --pure-controls-token "$pure_controls_token"
    if [[ "$name" == immersive-clean ]]; then
      set -- "$@" --preview-window-glance -appearance.economyRendering NO -appearance.cinematicMotion YES
    fi
    # One actual iPhone narrow/AX5 toolbar phase follows the ordinary
    # pure image in the same running process. iPad ordinary gates remain.
    if [[ "$family" == iPhone ]]; then set -- "$@" --pure-toolbar-stress; fi
    if [[ "$family" == iPhone && "$name" == sleep-sanctuary ]]; then
      # Genuine original snow first, then the optional room in this actual
      # sleep sanctuary PID. Existing standard-snow fixture stays separate.
      # Its actual scene preference is seeded by the Debug app before the
      # view mounts; a command-line override would mask later scene edits.
      set -- "$@" --preview-snow-bedroom -appearance.photoScenes YES \
        -appearance.liveSceneVideos YES -appearance.sleepDim 0.24 -appearance.cinematicMotion YES
    fi
  fi
  local night_window_home=false night_black_retried=false night_restored_retried=false
  if [[ "$name" == night-window-home ]]; then
    night_window_home=true
    if ! night_window_token="$(python3 -c 'import uuid; print(uuid.uuid4())')"; then failures=$((failures+1)); return; fi
    set -- "$@" --night-window-home-token "$night_window_token"
  elif [[ "$name" == night-window-immersive && "$family" == iPhone ]]; then
    if ! night_window_token="$(python3 -c 'import uuid; print(uuid.uuid4())')"; then failures=$((failures+1)); return; fi
    set -- "$@" --night-window-token "$night_window_token"
  fi
  if [[ "$name" == multi-route && "$family" == iPhone ]]; then
    if ! stopover_token="$(python3 -c 'import uuid; print(uuid.uuid4())')"; then failures=$((failures+1)); return; fi
    set -- "$@" --stopover-token "$stopover_token" --preview-continuation-resize --preview-route-ticket \
      -scene.v1 rain -appearance.trainJourney YES -appearance.hdScenes YES -appearance.photoScenes YES \
      -rain.bundledVideo YES -rain.useVideo NO -rain.useBilibili NO -focus.quietWindow NO -focus.stillScene NO -appearance.economyRendering NO
  fi
  if [[ "$name" == train-portrait ]]; then
    if ! still_scene_token="$(python3 -c 'import uuid; print(uuid.uuid4())')"; then failures=$((failures+1)); return; fi
    set -- "$@" --still-scene-token "$still_scene_token"
  fi
  if [[ "$name" == train-portrait || "$name" == train-landscape ]]; then
    if ! cabin_tone_token="$(python3 -c 'import uuid; print(uuid.uuid4())')"; then failures=$((failures+1)); return; fi
    set -- "$@" --cabin-tone-token "$cabin_tone_token"
  fi
  if [[ "$category" == LocalMovieSmoke ]]; then
    if ! local_movie_token="$(python3 -c 'import uuid; print(uuid.uuid4())')"; then failures=$((failures+1)); return; fi
    set -- "$@" --local-movie-token "$local_movie_token"
  fi
  if [[ "$category" == SleepTimelineSmoke && "$name" == night-timeline ]]; then
    if ! night_controls_token="$(python3 -c 'import uuid; print(uuid.uuid4())')"; then failures=$((failures+1)); return; fi
    set -- "$@" --night-controls-token "$night_controls_token"
  fi
  if ! launch="$(bounded_host 60 xcrun simctl launch --terminate-running-process "$device" "$BUNDLE" "$@")"; then
    echo "Native launch failed before authenticated PID for $name; no app state or screenshot is asserted." >&2
    failures=$((failures+1)); bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return
  fi
  echo "$launch"; pid="${launch##*: }"
  if [[ ! "$pid" =~ ^[0-9]+$ ]]; then
    echo "Invalid launch PID for $name: $pid" >&2
    failures=$((failures+1)); xcrun simctl terminate "$device" "$BUNDLE" || true; return
  fi
  if [[ -n "$utility_plan_token" ]]; then
    # Original 35s open +15s mounted +2s settle +45s capture budget.
    # No log query is substituted for the actual native plan and unchanged state.
    local utility_end=$((SECONDS+97)) utility_ready_end=$((SECONDS+50))
    local utility_container utility_folder utility_left
    if utility_container="$(resolve_verified_case_container 15)" &&
       [[ -d "$utility_container/tmp" ]]; then
      utility_folder="$utility_container/tmp/utility-plan-$utility_plan_token"
      utility_left=$((utility_ready_end-SECONDS))
      if (( utility_left>0 )) &&
         wind_wait_phase "$utility_folder" "$pid" "$utility_plan_token" utility-plan-mounted "$utility_left" "Actual utility plan mount" &&
         utility_left=$((utility_end-SECONDS)) && (( utility_left>0 )) &&
         bounded_host "$((utility_left<45 ? utility_left : 45))" xcrun simctl io "$device" screenshot "$target" &&
         utility_left=$((utility_end-SECONDS)) && (( utility_left>0 )) &&
         bounded_host "$utility_left" python3 Scripts/verify_simulator_shots.py "$target" --single &&
         wind_send_phase "$utility_folder" "$pid" "$utility_plan_token" utility-plan-captured &&
         utility_left=$((utility_end-SECONDS)) && (( utility_left>0 )) &&
         wind_wait_phase "$utility_folder" "$pid" "$utility_plan_token" utility-plan-complete "$utility_left" "Actual unchanged utility plan after capture" &&
         (( SECONDS<utility_end )) &&
         capture_phase_receipts "$utility_folder" "$pid" "$utility_plan_token" "$OUT/$family-$name.receipts" \
           utility-plan-opened utility-plan-mounted utility-plan-captured utility-plan-complete; then
        echo "Actual unchanged utility plan and native capture verified (PID $pid)"
        bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
        return
      fi
    fi
    failures=$((failures+1))
    if [[ -s "$target" ]]; then mv "$target" "${target%.png}-unverified.png"; fi
    bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
    return
  fi
  if [[ -n "$standard_video_token" ]]; then
    local standard_container
    # Standards share the installed data container on this exact device.
    # Cache only a successfully resolved existing path; the fresh token and
    # actual launch PID still authenticate each independent native phase.
    if [[ "${standard_container_cache_device:-}" == "$device" &&
          "${standard_container_cache_bundle:-}" == "$BUNDLE" &&
          -d "${standard_container_cache_path:-}" ]]; then
      standard_container="$standard_container_cache_path"
    elif standard_container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)" &&
         [[ -d "$standard_container" ]]; then
      standard_container_cache_device="$device"
      standard_container_cache_bundle="$BUNDLE"
      standard_container_cache_path="$standard_container"
    else
      standard_container=""
    fi
    if [[ -n "$standard_container" ]]; then
      standard_video_folder="$standard_container/tmp/standard-video-$standard_video_token"
      if ! wind_wait_phase "$standard_video_folder" "$pid" "$standard_video_token" standard-native-ready 75 "Actual standard native video"; then
        failures=$((failures+1))
        bounded_host 20 xcrun simctl io "$device" screenshot "$OUT/$family-$name-diagnostic-unverified.png" || true
        capture_rejected_phase_log "$category" "$pid" "$OUT/$family-$name-diagnostic.log"
        bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return
      fi
    else failures=$((failures+1)); bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return; fi
  elif [[ -n "$quiet_sleep_token" ]]; then
    local quiet_container
    if quiet_container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
      quiet_sleep_folder="$quiet_container/tmp/quiet-sleep-$quiet_sleep_token"
      if ! wind_wait_phase "$quiet_sleep_folder" "$pid" "$quiet_sleep_token" quiet-ready 60 "Actual quiet sleep"; then
        failures=$((failures+1)); bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return
      fi
    else failures=$((failures+1)); bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return; fi
  elif [[ "$category" == QuietWindowSmoke ]]; then
    logpath="$OUT/$family-$name.log"
    if [[ "$name" == quiet-focus ]]; then stage=focus; else stage=sleep; fi
    if ! wait_for_marker "$category" "$pid" "$expected" "$logpath" 35 ||
       ! wait_for_marker "$category" "$pid" "$stage scene render tree replaced by black window" "$logpath" 20; then
      echo "Quiet state was not verified before capture: $name"
      failures=$((failures+1))
      xcrun simctl terminate "$device" "$BUNDLE" || true
      return
    fi
    sleep 2
  elif [[ "$category" == MultiRouteSmoke ]]; then
    logpath="$OUT/$family-$name.log"
    # Separate UI startup, optional real modal resize and the original
    # actual deadline/reconcile budget. No previous route proof is replaced.
    if [[ -z "$stopover_token" ]] && ! wait_for_marker "$category" "$pid" "multi-route debug hook entered" "$logpath" 45; then
      failures=$((failures+1)); xcrun simctl terminate "$device" "$BUNDLE" || true; return
    fi
    local stop_budget=30
    if [[ -n "$stopover_token" ]]; then
      local editor_container editor_folder editor_target="$OUT/FocusHaven-$family-multi-route-editor-landscape.png"
      if editor_container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
        editor_folder="$editor_container/tmp/early-stop-$stopover_token"
        if wind_wait_phase "$editor_folder" "$pid" "$stopover_token" route-entered 45 "Actual route entry" &&
           wind_wait_phase "$editor_folder" "$pid" "$stopover_token" continuation-ready 120 "Continuation editor" &&
           bounded_host 45 xcrun simctl io "$device" screenshot "$editor_target" &&
           python3 Scripts/verify_simulator_shots.py "$editor_target" --single &&
           wind_send_phase "$editor_folder" "$pid" "$stopover_token" continuation-captured; then
          # Only after returning to true portrait and cancelling may the
          # existing fixture explicitly start its original actual stop.
          stop_budget=65
        else
          if [[ -s "$editor_target" ]]; then mv "$editor_target" "$OUT/$family-multi-route-editor-unverified.png"; fi
          archive_continuation_diagnostics "$editor_folder" "$pid" "$stopover_token" "$OUT/$family-$name-continuation-native.txt"
          # Actual failed state for diagnosis only, never counted as a
          # canonical required landscape image or accepted draft proof.
          bounded_host 20 xcrun simctl io "$device" screenshot "$OUT/$family-$name-continuation-rejected.png" || true
          capture_rejected_phase_log "$category" "$pid" "$OUT/$family-$name-continuation-diagnostic.log"
          failures=$((failures+1)); xcrun simctl terminate "$device" "$BUNDLE" || true; return
        fi
      else
        failures=$((failures+1)); xcrun simctl terminate "$device" "$BUNDLE" || true; return
      fi
    fi
    if { [[ -n "$stopover_token" ]] &&
         ! wind_wait_phase "$editor_folder" "$pid" "$stopover_token" route-stop-started "$stop_budget" "Actual first stop"; } ||
       { [[ -z "$stopover_token" ]] && ! wait_for_marker "$category" "$pid" "$expected" "$logpath" "$stop_budget"; }; then
      if [[ -n "$stopover_token" ]]; then
        archive_continuation_diagnostics "$editor_folder" "$pid" "$stopover_token" "$OUT/$family-$name-continuation-native.txt"
      fi
      failures=$((failures+1)); xcrun simctl terminate "$device" "$BUNDLE" || true; return
    fi
    if [[ -n "$stopover_token" ]]; then
      # Capture the real one-minute stop immediately, not after host log polling.
      if ! wind_wait_phase "$editor_folder" "$pid" "$stopover_token" route-stop-clock 15 "Actual mounted stop clock" ||
         ! wind_wait_phase "$editor_folder" "$pid" "$stopover_token" route-glance 10 "Actual mounted stop glance" ||
         ! wind_wait_phase "$editor_folder" "$pid" "$stopover_token" route-cutoff-mounted 10 "Actual stop cutoff"; then
        failures=$((failures+1)); bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return
      fi
      archive_continuation_diagnostics "$editor_folder" "$pid" "$stopover_token" "$OUT/$family-$name-continuation-native.txt"
    else sleep 2; fi
  elif [[ "$category" == NightWindowSmoke && -n "$night_window_token" ]]; then
    logpath="$OUT/$family-$name.log"
    local night_window_container
    if night_window_container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
      night_window_folder="$night_window_container/tmp/night-window-$night_window_token"
      if ! wind_wait_phase "$night_window_folder" "$pid" "$night_window_token" night-black-ready 75 "Actual night black window"; then
        failures=$((failures+1)); capture_rejected_phase_log "$category" "$pid" "$OUT/$family-$name-diagnostic.log"
        bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return
      fi
    else failures=$((failures+1)); bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return; fi
  elif [[ "$category" == NightWindowSmoke ]]; then
    logpath="$OUT/$family-$name.log"
    sleep 4
    if ! wait_for_marker "$category" "$pid" "$expected" "$logpath" 40 ||
       ! wait_for_marker "$category" "$pid" "night window scene render tree removed" "$logpath" 15; then
      failures=$((failures+1)); xcrun simctl terminate "$device" "$BUNDLE" || true; return
    fi
    sleep 2
  elif [[ "$category" == FocusStageSmoke && "$name" == immersive-clean && -n "$pure_controls_token" ]]; then
    # Actual clean stage, cabin, running/covered readout and dock below
    # supply same-process readiness instead of a fragile initial query.
    logpath="$OUT/$family-$name.log"
  elif [[ "$category" == FocusStageSmoke ]]; then
    logpath="$OUT/$family-$name.log"
    if ! wait_for_marker "$category" "$pid" "$expected" "$logpath" 35; then
      failures=$((failures+1)); xcrun simctl terminate "$device" "$BUNDLE" || true; return
    fi
    if [[ "$name" == utility-plan ]] && ! wait_for_marker "$category" "$pid" "plan utility visibly mounted" "$logpath" 15; then
      failures=$((failures+1)); xcrun simctl terminate "$device" "$BUNDLE" || true; return
    fi
    if [[ "$name" == immersive-clean ]]; then
      for marker in "visible immersive focus readout using real running session" "covered home focus readout has periodic schedule paused" "clean immersive train cabin mounted"; do
        if ! wait_for_marker "$category" "$pid" "$marker" "$logpath" 20; then
          failures=$((failures+1)); xcrun simctl terminate "$device" "$BUNDLE" || true; return
        fi
      done
    fi
    sleep 2
  elif [[ "$category" == SleepWorkspaceSmoke && -n "$pure_controls_token" ]]; then
    # The app combines real start/focus and actual mounted cutoff receipts
    # for the same live deadline with both playing native audio sources.
    # No initial image is accepted from a congested host log query alone.
    logpath="$OUT/$family-$name.log"
    if pure_container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
      pure_folder="$pure_container/tmp/pure-controls-$pure_controls_token"
      if ! wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" sleep-original-ready 105 "Original sleep sanctuary"; then
        failures=$((failures+1))
        capture_rejected_phase_log "$category" "$pid" "$OUT/$family-$name-original-diagnostic.log"
        bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return
      fi
    else failures=$((failures+1)); bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return; fi
  elif [[ "$category" == SoundscapeSmoke ]]; then
    logpath="$OUT/$family-$name.log"
    if ! wait_for_marker "$category" "$pid" "$expected" "$logpath" 100 ||
       ! wait_for_marker "$category" "$pid" "actual favorite only-window action mounted" "$logpath" 40 ||
       ! wait_for_marker "$category" "$pid" "actual favorite selective menu mounted with only-nature action available" "$logpath" 40 ||
       ! wait_for_marker "$category" "$pid" "actual original soundscape library remounted with silent preparation after night menu verification" "$logpath" 40; then
      failures=$((failures+1)); bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return
    fi
    sleep 2
  elif [[ "$category" == MixerSmoke ]]; then
    logpath="$OUT/$family-$name.log"
    if ! wait_for_marker "$category" "$pid" "$expected" "$logpath" 60; then
      failures=$((failures+1)); xcrun simctl terminate "$device" "$BUNDLE" || true; return
    fi
    sleep 2
  elif [[ "$category" == LocalMovieSmoke ]]; then
    logpath="$OUT/$family-$name.log"
    if ! wait_for_marker "$category" "$pid" "$expected" "$logpath" 85; then
      # Exact same-launch progress files only diagnose the unresolved
      # fixture. They never substitute for its real original native marker.
      local trace_container trace_dir trace_phase trace_file
      if [[ -n "$local_movie_token" ]] && trace_container="$(bounded_host 15 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
        trace_dir="$trace_container/tmp/local-movie-$local_movie_token"
        for trace_phase in local-launch-entered local-first-copy-start local-first-copy-ready local-mixer-setup local-mixer-prepared local-audio-wait local-audio-ready local-invalid-copy-start local-invalid-copy-rejected local-stale-copy-start local-stale-copy-rejected local-revocation-copy-start local-revocation-copy-rejected local-accepted-copy-start local-accepted-copy-ready local-framing-cycle-ready; do
          trace_file="$trace_dir/diagnostic-$trace_phase"
          if [[ -s "$trace_file" ]] && [[ "$(head -n 1 "$trace_file")" == "$pid $local_movie_token $trace_phase" ]]; then
            cat "$trace_file" >> "$OUT/$family-$name-progress-$pid.txt"
          fi
        done
      fi
      failures=$((failures+1)); bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return
    fi
    sleep 2
  elif [[ "$category" == RainOrientationSmoke ]]; then
    logpath="$OUT/$family-$name.log"
    # The v0.84 standalone portrait actually emitted its native marker;
    # two host log queries timed out before the two captures. Only that
    # case uses a real mounted-renderer, same-PID/token file receipt.
    if [[ -n "$rain_portrait_token" ]]; then
      local portrait_container
      if portrait_container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
        portrait_folder="$portrait_container/tmp/rain-portrait-$rain_portrait_token"
      fi
      if [[ -z "$portrait_folder" ]] ||
         ! wind_wait_phase "$portrait_folder" "$pid" "$rain_portrait_token" portrait-ready 100 "Native portrait" ||
         ! wind_wait_phase "$portrait_folder" "$pid" "$rain_portrait_token" clock-ready 5 "Actual complete clock"; then
        failures=$((failures+1))
        bounded_host 15 xcrun simctl io "$device" screenshot "$OUT/$family-$name-unverified.png" || true
        refresh_case_log "$category" "$pid" "$logpath" 20 || true
        bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
        return
      fi
    elif [[ -n "$rain_landscape_token" ]]; then
      local landscape_container
      if landscape_container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
        landscape_folder="$landscape_container/tmp/rain-landscape-$rain_landscape_token"
      fi
      if [[ -z "$landscape_folder" ]] ||
         ! wind_wait_phase "$landscape_folder" "$pid" "$rain_landscape_token" landscape-ready 110 "Native landscape layer"; then
        failures=$((failures+1))
        bounded_host 20 xcrun simctl io "$device" screenshot "$OUT/$family-$name-unverified.png" || true
        capture_rejected_phase_log "$category" "$pid" "$OUT/$family-$name-diagnostic.log"
        bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
        return
      fi
    else
      # All other direction/video/photo cases retain their actual log gates.
      if ! wait_for_marker "$category" "$pid" "$expected" "$logpath" 120; then
        failures=$((failures+1)); xcrun simctl terminate "$device" "$BUNDLE" || true; return
      fi
    fi
    if [[ -z "$rain_landscape_token" && ( "$name" == rain-landscape || "$name" == train-landscape ) ]]; then
      for marker in "rain landscape stage clock and primary action are within safe viewport" "rain landscape covered poster render tree removed"; do
        if ! wait_for_marker "$category" "$pid" "$marker" "$logpath" 25; then
          failures=$((failures+1)); xcrun simctl terminate "$device" "$BUNDLE" || true; return
        fi
      done
    fi
    if [[ -z "$rain_landscape_token" && ( "$name" == train-portrait || "$name" == train-landscape ) ]]; then
      local orientation="${name#train-}"
      for marker in "train ${orientation} aperture mounted with native window geometry" "train ${orientation} exterior receives actual aperture size" \
          "train vertical rail mounted from actual focus journey" "train concise actual station count and next planned stop summary mounted" \
          "train fixture real running multi-station route; independent audio and sleep unchanged"; do
        if ! wait_for_marker "$category" "$pid" "$marker" "$logpath" 25; then
          failures=$((failures+1)); xcrun simctl terminate "$device" "$BUNDLE" || true; return
        fi
      done
      if [[ "$name" == train-landscape ]] &&
         ! wait_for_marker "$category" "$pid" "train landscape side rail clock and main action separated within viewport" "$logpath" 25; then
        failures=$((failures+1)); xcrun simctl terminate "$device" "$BUNDLE" || true; return
      fi
    fi
    sleep 2
  elif [[ "$category" == ResetProtectionSmoke ]]; then
    logpath="$OUT/$family-$name.log"
    if ! wait_for_marker "$category" "$pid" "$expected" "$logpath" 45; then
      failures=$((failures+1)); xcrun simctl terminate "$device" "$BUNDLE" || true; return
    fi
    sleep 1
  elif [[ "$category" == SleepTimelineSmoke ]]; then
    logpath="$OUT/$family-$name.log"
    # Main-stage actual clock/dimmer phases precede the compact utility's
    # separate actual timeline. All waits stay bounded.
    if ! wait_for_marker "$category" "$pid" "$expected" "$logpath" 105; then
      capture_rejected_phase_log "$category" "$pid" "$OUT/$family-$name-main-dim-diagnostic.log"
      failures=$((failures+1)); xcrun simctl terminate "$device" "$BUNDLE" || true; return
    fi
    sleep 2
  elif [[ "$category" == HomewardSmoke ]]; then
    local homeward_container
    if homeward_container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
      homeward_folder="$homeward_container/tmp/homeward-$homeward_token"
      if ! wind_wait_phase "$homeward_folder" "$pid" "$homeward_token" homeward-ready 100 "Actual homeward sleep workspace"; then
        failures=$((failures+1)); capture_rejected_phase_log "$category" "$pid" "$OUT/$family-$name-diagnostic.log"
        bounded_host 15 xcrun simctl io "$device" screenshot "$OUT/$family-$name-diagnostic-$pid.png" || true
        bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return
      fi
    else failures=$((failures+1)); bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return; fi
  elif [[ "$category" == FocusTicketSmoke && -n "$ticket_token" ]]; then
    local ticket_container
    if ticket_container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
      ticket_folder="$ticket_container/tmp/ticket-capture-$ticket_token"
      if ! wind_wait_phase "$ticket_folder" "$pid" "$ticket_token" ticket-ready 100 "Actual ticket departure"; then
        failures=$((failures+1))
        capture_rejected_phase_log "$category" "$pid" "$OUT/$family-$name-ticket-diagnostic.log"
        bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return
      fi
      ticket_final_end=$((SECONDS+100))
    else failures=$((failures+1)); bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return; fi
  elif [[ "$category" == FocusTicketSmoke || "$category" == ShortcutSmoke ]]; then
    logpath="$OUT/$family-$name.log"
    local entered
    if [[ "$category" == FocusTicketSmoke ]]; then entered="ticket debug hook entered"; else entered="shortcut debug hook entered"; fi
    if ! wait_for_marker "$category" "$pid" "$entered" "$logpath" 45 ||
       ! wait_for_marker "$category" "$pid" "$expected" "$logpath" 30; then
      failures=$((failures+1)); xcrun simctl terminate "$device" "$BUNDLE" || true; return
    fi
    if [[ "$name" == protected-shortcut ]] &&
       { ! wait_for_marker "$category" "$pid" "live activity return kept actual focus sleep and audio unchanged" "$logpath" 50 ||
         ! wait_for_marker "$category" "$pid" "inactive sleep workspace actual deadline signal mounted after focus return" "$logpath" 15; }; then
      failures=$((failures+1)); xcrun simctl terminate "$device" "$BUNDLE" || true; return
    fi
    sleep 2
  else
    sleep "$delay"
  fi
  if [[ -n "$preparation_token" ]]; then
    local preparation_container
    if preparation_container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
      preparation_folder="$preparation_container/tmp/sleep-preparation-$preparation_token"
      if ! wind_wait_phase "$preparation_folder" "$pid" "$preparation_token" preparation-ready 75 "Original sleep preparation"; then
        failures=$((failures+1))
        capture_rejected_phase_log "$category" "$pid" "$OUT/$family-$name-preparation-diagnostic.log"
        bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return
      fi
    else failures=$((failures+1)); bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return; fi
  fi
  if [[ -n "$departure_token" ]]; then
    local departure_container
    if departure_container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
      departure_folder="$departure_container/tmp/departure-board-$departure_token"
      if ! wind_wait_phase "$departure_folder" "$pid" "$departure_token" departure-ready 55 "Original departure board"; then
        failures=$((failures+1))
        capture_rejected_phase_log "$category" "$pid" "$OUT/$family-$name-board-diagnostic.log"
        bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return
      fi
    else failures=$((failures+1)); bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return; fi
  fi
  if [[ "$name" == immersive-clean && -n "$pure_controls_token" ]]; then
    # The normal picture must also be from the same actual mounted dock and
    # running session, not a still-settling ViewThatFits alternative.
    if pure_container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
      pure_folder="$pure_container/tmp/pure-controls-$pure_controls_token"
      if ! wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" focus-original-ready 60 "Original focus dock"; then
        failures=$((failures+1)); bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return
      fi
      # Independently authenticated real native readiness from this same
      # installed device. The next utility case uses its own fresh token.
      if [[ -d "$pure_container/tmp" ]]; then
        verified_case_container_cache_device="$device"
        verified_case_container_cache_bundle="$BUNDLE"
        verified_case_container_cache_path="$pure_container"
      fi
    else failures=$((failures+1)); bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return; fi
  fi
  if [[ "$family" == iPhone && "$name" == sleep-sanctuary ]]; then
    if ! wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" snow-original-ready 60 "Original snow sanctuary"; then
      failures=$((failures+1)); bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true; return
    fi
  fi
  if [[ -n "$stopover_token" && -f "$editor_folder/stopover-lounge-ready" ]] &&
     cmp -s "$editor_folder/stopover-lounge-ready" <(printf '%s %s %s\n' "$pid" "$stopover_token" stopover-lounge-ready); then
    stopover_lounge_before=true
  fi
  if ! { bounded_host 45 xcrun simctl io "$device" screenshot "$target" &&
         { [[ -z "$night_window_token" ]] || [[ -s "$target" ]]; }; }; then
    stopover_lounge_before=false
    # A failed command cannot leave a partial file eligible for a gate.
    rm -f "$target"
    if [[ "$category" == SleepWorkspaceSmoke && -n "$pure_controls_token" ]]; then
      # v1.29 both genuine original readiness receipts existed but the
      # screenshot host command timed out with no file. Reconfirm the SAME
      # live phase in the app before one bounded repeat, never a relaunch.
      if wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" original-retry-request &&
         wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" original-retry-ready 20 "Original sleep capture retry" &&
         bounded_host 45 xcrun simctl io "$device" screenshot "$target"; then
        sleep_original_retried=true
      else
        rm -f "$target"
      fi
    elif [[ -n "$rain_landscape_token" ]]; then
      if wind_send_phase "$landscape_folder" "$pid" "$rain_landscape_token" landscape-retry-request &&
         wind_wait_phase "$landscape_folder" "$pid" "$rain_landscape_token" landscape-retry-ready 20 "Actual landscape retry" &&
         bounded_host 45 xcrun simctl io "$device" screenshot "$target"; then
        landscape_retried=true
      else rm -f "$target"; fi
    elif [[ -n "$rain_portrait_token" ]]; then
      if wind_send_phase "$portrait_folder" "$pid" "$rain_portrait_token" portrait-retry-request &&
         wind_wait_phase "$portrait_folder" "$pid" "$rain_portrait_token" portrait-retry-ready 20 "Actual original portrait retry" &&
         bounded_host 45 xcrun simctl io "$device" screenshot "$target"; then
        portrait_retried=true
      else rm -f "$target"; fi
    elif [[ -n "$standard_video_token" ]]; then
      if wind_send_phase "$standard_video_folder" "$pid" "$standard_video_token" standard-retry-request &&
         wind_wait_phase "$standard_video_folder" "$pid" "$standard_video_token" standard-retry-ready 20 "Actual standard video retry" &&
         bounded_host 45 xcrun simctl io "$device" screenshot "$target"; then
        standard_video_retried=true
      else rm -f "$target"; fi
    elif [[ -n "$quiet_sleep_token" ]]; then
      if wind_send_phase "$quiet_sleep_folder" "$pid" "$quiet_sleep_token" quiet-retry-request &&
         wind_wait_phase "$quiet_sleep_folder" "$pid" "$quiet_sleep_token" quiet-retry-ready 20 "Actual quiet sleep retry" &&
         bounded_host 45 xcrun simctl io "$device" screenshot "$target"; then
        quiet_sleep_retried=true
      else rm -f "$target"; fi
    elif [[ -n "$night_window_token" ]]; then
      # Actual v1.79.1 black-ready followed by a missing host PNG. Never
      # take the generic unacknowledged display fallback for this phase.
      if wind_send_phase "$night_window_folder" "$pid" "$night_window_token" night-black-retry-request &&
         wind_wait_phase "$night_window_folder" "$pid" "$night_window_token" night-black-retry-ready 20 "Actual black window retry" &&
         bounded_host 45 xcrun simctl io "$device" screenshot "$target" && [[ -s "$target" ]]; then
        night_black_retried=true
      else rm -f "$target"; fi
    elif [[ -n "${display:-}" ]] && ! bounded_host 45 xcrun simctl io "$device" screenshot --display="$display" "$target"; then rm -f "$target"; fi
  fi
  if [[ ! -s "$target" ]]; then failures=$((failures+1)); fi
  if [[ -n "$homeward_token" ]]; then
    if python3 Scripts/verify_simulator_shots.py "$target" --single &&
       wind_send_phase "$homeward_folder" "$pid" "$homeward_token" homeward-captured &&
       wind_wait_phase "$homeward_folder" "$pid" "$homeward_token" homeward-complete 30 "Actual homeward unchanged state"; then
      homeward_phase_complete=true
    fi
  fi
  if [[ -n "$ticket_token" ]]; then
    if python3 Scripts/verify_simulator_shots.py "$target" --single &&
       wind_send_phase "$ticket_folder" "$pid" "$ticket_token" ticket-captured &&
       wind_wait_phase "$ticket_folder" "$pid" "$ticket_token" ticket-complete 100 "Actual ticket departure"; then
      ticket_phase_complete=true
    else
      failures=$((failures+1))
      if [[ -s "$target" ]]; then mv "$target" "$OUT/$family-$name-ticket-unverified.png"; fi
      capture_rejected_phase_log "$category" "$pid" "$OUT/$family-$name-ticket-diagnostic.log"
    fi
  fi
  local preparation_final_end=0
  if [[ -n "$preparation_token" ]]; then
    if python3 Scripts/verify_simulator_shots.py "$target" --single &&
       preparation_final_end=$((SECONDS+100)) &&
       wind_send_phase "$preparation_folder" "$pid" "$preparation_token" preparation-captured &&
       wind_wait_phase "$preparation_folder" "$pid" "$preparation_token" preparation-complete 100 "Original sleep preparation"; then
      preparation_phase_complete=true
    else
      failures=$((failures+1))
      if [[ -s "$target" ]]; then mv "$target" "$OUT/$family-$name-preparation-unverified.png"; fi
      capture_rejected_phase_log "$category" "$pid" "$OUT/$family-$name-preparation-diagnostic.log"
    fi
  fi
  if [[ -n "$departure_token" ]]; then
    local route_ticket_target="$OUT/FocusHaven-$family-focus-route-ticket.png" departure_final_end=0
    if python3 Scripts/verify_simulator_shots.py "$target" --single &&
       wind_send_phase "$departure_folder" "$pid" "$departure_token" departure-captured &&
       wind_wait_phase "$departure_folder" "$pid" "$departure_token" route-ticket-preview-ready 320 "Actual local multistation ticket preview" &&
       bounded_host 45 xcrun simctl io "$device" screenshot "$route_ticket_target" &&
       python3 Scripts/verify_simulator_shots.py "$route_ticket_target" --single &&
       departure_final_end=$((SECONDS+100)) &&
       wind_send_phase "$departure_folder" "$pid" "$departure_token" route-ticket-preview-captured &&
       wind_wait_phase "$departure_folder" "$pid" "$departure_token" departure-complete 100 "Original board and route ticket restoration" &&
       capture_phase_receipts "$departure_folder" "$pid" "$departure_token" "$OUT/$family-$name.receipts" \
         departure-ready departure-captured departure-remaining-verified departure-local-time-verified \
         route-name-cancel-mounted route-name-cancelled route-name-cancel-dismissed \
         route-name-save-mounted route-name-saved route-name-save-dismissed departure-named-route-verified \
         route-ticket-save-open route-ticket-cancelled route-ticket-saved route-ticket-preview-ready \
         route-ticket-preview-captured route-ticket-prepared route-ticket-complete departure-complete; then
      # The independent budget preview must not retire the now complete
      # original canonical departure and saved route ticket evidence.
      if ! capture_phase_receipts "$departure_folder" "$pid" "$departure_token" "$OUT/$family-budget-route.receipts" \
           budget-preview budget-cancelled budget-adopted budget-restored; then
        failures=$((failures+1))
        local budget_detail="$departure_folder/diagnostic-budget-rejected"
        if [[ -s "$budget_detail" ]] && [[ "$(head -n 1 "$budget_detail")" == "$pid $departure_token budget-rejected" ]]; then
          cat "$budget_detail" > "$OUT/$family-budget-route-diagnostic.txt" || true
        fi
      fi
      # Old actual board and ticket evidence is already independently
      # accepted. This new inspection consumes only its original remainder.
      local departure_window_target="$OUT/FocusHaven-$family-departure-window.png"
      local departure_left=$((departure_final_end-SECONDS))
      if (( departure_left>0 )) &&
         wind_send_phase "$departure_folder" "$pid" "$departure_token" departure-window-start &&
         departure_left=$((departure_final_end-SECONDS)) && (( departure_left>0 )) &&
         wind_wait_phase "$departure_folder" "$pid" "$departure_token" departure-window-ready "$departure_left" "Actual selected departure window and preserved board" &&
         departure_left=$((departure_final_end-SECONDS)) && (( departure_left>0 )) &&
         bounded_host "$((departure_left<45 ? departure_left:45))" xcrun simctl io "$device" screenshot "$departure_window_target" &&
         python3 Scripts/verify_simulator_shots.py "$departure_window_target" --single &&
         (( SECONDS<departure_final_end )) &&
         wind_send_phase "$departure_folder" "$pid" "$departure_token" departure-window-captured &&
         departure_left=$((departure_final_end-SECONDS)) && (( departure_left>0 )) &&
         wind_wait_phase "$departure_folder" "$pid" "$departure_token" departure-window-complete "$departure_left" "Actual original window and draft restored" &&
         (( SECONDS<departure_final_end )) &&
         capture_phase_receipts "$departure_folder" "$pid" "$departure_token" "$OUT/$family-departure-window.receipts" \
          departure-window-start departure-window-previewed departure-window-cancelled departure-window-ready \
          departure-window-captured departure-window-accepted departure-window-complete; then
        echo "Actual preparation window selection and original draft restoration verified"
      else
        failures=$((failures+1))
        if [[ -s "$departure_window_target" ]]; then mv "$departure_window_target" "${departure_window_target%.png}-unverified.png"; fi
        capture_independent_diagnostic "$departure_folder" "$pid" "$departure_token" "$OUT/$family-departure-window-diagnostic.txt" \
          departure-window-rejected departure-window-pending || true
      fi
    else
      failures=$((failures+1))
      if [[ -s "$target" ]]; then mv "$target" "$OUT/$family-$name-board-unverified.png"; fi
      if [[ -s "$route_ticket_target" ]]; then mv "$route_ticket_target" "$OUT/$family-focus-route-ticket-unverified.png"; fi
      capture_rejected_phase_log "$category" "$pid" "$OUT/$family-$name-board-diagnostic.log"
    fi
  fi
  if [[ -n "$pure_controls_token" ]]; then
    local pure_name pure_target stress_target
    local closed_target="$OUT/FocusHaven-$family-sleep-closed-eyes.png" closed_eyes_retried=false
    local breathing_target="$OUT/FocusHaven-$family-sleep-breathing.png"
    local lights_target="$OUT/FocusHaven-$family-sleep-lights-out.png"
    local appointment_target="$OUT/FocusHaven-$family-sleep-lights-out-appointment.png"
    local untimed_target="$OUT/FocusHaven-$family-sleep-untimed.png"
    local ordinary_night_target="$OUT/FocusHaven-$family-sleep-ordinary-untimed.png"
    local glance_portrait="$OUT/FocusHaven-$family-focus-window-glance.png" glance_portrait_retried=false
    local glance_landscape="$OUT/FocusHaven-$family-focus-window-glance-landscape.png" glance_landscape_retried=false
    local lamp_portrait="$OUT/FocusHaven-$family-focus-window-glance-lamp.png"
    local lamp_landscape="$OUT/FocusHaven-$family-focus-window-glance-landscape-lamp.png"
    local glass_clear="$OUT/FocusHaven-$family-focus-window-glance-glass-clear.png"
    local glass_portrait="$OUT/FocusHaven-$family-focus-window-glance-glass.png"
    local glass_landscape="$OUT/FocusHaven-$family-focus-window-glance-landscape-glass.png"
    local destination_portrait="$OUT/FocusHaven-$family-focus-destination-only.png"
    local destination_landscape="$OUT/FocusHaven-$family-focus-destination-only-landscape.png"
    local seat_away="$OUT/FocusHaven-$family-focus-seat-away.png"
    if [[ "$name" == immersive-clean ]]; then pure_name=focus-pure; else pure_name=sleep-pure; fi
    pure_target="$OUT/FocusHaven-$family-$pure_name.png"
    stress_target="$OUT/FocusHaven-$family-$pure_name-large.png"
    # Keep the old real screenshot and markers. Hidden dock evidence and
    # the captured new phase must come from this same mounted process.
    local pure_complete_budget=125
    # The same sleep process now additionally verifies real exception
    # transitions and mounted captions after all original capture gates.
    if [[ "$name" == sleep-sanctuary ]]; then pure_complete_budget=190; fi
    if python3 Scripts/verify_simulator_shots.py "$target" --single &&
       { [[ -n "$pure_container" ]] ||
         pure_container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; }; then
      pure_folder="$pure_container/tmp/pure-controls-$pure_controls_token"
      if mkdir -p "$pure_folder" &&
         wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" original-captured &&
         { [[ "$name" != sleep-sanctuary ]] ||
           { wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" sleep-original-accepted 90 "Original sleep sanctuary" &&
             { local original_sleep_receipts=(sleep-original-ready original-captured sleep-original-accepted)
               if [[ "$sleep_original_retried" == true ]]; then original_sleep_receipts+=(original-retry-request original-retry-ready); fi
               if [[ "$family" == iPhone ]]; then original_sleep_receipts+=(snow-original-ready); fi
               capture_phase_receipts "$pure_folder" "$pid" "$pure_controls_token" "$OUT/$family-sleep-original.receipts" "${original_sleep_receipts[@]}"; } &&
             sleep_original_complete=true; }; } &&
         capture_sleep_breathing "$pure_folder" "$pid" "$pure_controls_token" "$breathing_target" &&
         capture_snow_bedroom "$pure_folder" "$pid" "$pure_controls_token" "$target" &&
         capture_independent_bedroom_details "$pure_folder" "$pid" "$pure_controls_token" &&
         { [[ "$name" != sleep-sanctuary ]] ||
           { wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" closed-eyes-ready 125 "Actual closed eyes" &&
             { { bounded_host 45 xcrun simctl io "$device" screenshot "$closed_target" &&
                 python3 Scripts/verify_simulator_shots.py "$closed_target" --single; } ||
               { if [[ -s "$closed_target" ]]; then mv "$closed_target" "${closed_target%.png}-first-unverified.png"; fi
                 closed_eyes_retried=true
                 wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" closed-eyes-retry-request &&
                 wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" closed-eyes-retry-ready 20 "Actual closed eyes retry" &&
                 bounded_host 45 xcrun simctl io "$device" screenshot "$closed_target" &&
                 python3 Scripts/verify_simulator_shots.py "$closed_target" --single; }; } &&
             wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" closed-eyes-captured &&
             wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" closed-eyes-restored 35 "Actual closed eyes restore"; }; } &&
         { [[ "$name" != sleep-sanctuary || "$family" != iPhone ]] ||
           { wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" lights-out-ready 80 "Actual lights-out scene release" &&
             bounded_host 45 xcrun simctl io "$device" screenshot "$lights_target" &&
             python3 Scripts/verify_simulator_shots.py "$lights_target" --single &&
             wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" lights-out-captured &&
             wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" lights-out-complete 155 "Actual ordinary and closed-eye restoration" &&
             capture_phase_receipts "$pure_folder" "$pid" "$pure_controls_token" "$OUT/$family-sleep-lights-out-original.receipts" \
               lights-out-ready lights-out-captured lights-out-accepted lights-out-restored \
               lights-out-from-closed lights-out-closed-restored lights-out-complete &&
             wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" blackout-appointment-start &&
             wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" blackout-appointment-ready 65 "Actual static timed blackout appointment" &&
             bounded_host 45 xcrun simctl io "$device" screenshot "$appointment_target" &&
             python3 Scripts/verify_simulator_shots.py "$appointment_target" --single &&
             wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" blackout-appointment-captured &&
             wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" blackout-appointment-restored 55 "Actual appointment caption removed and original night restored"; }; } &&
         wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" pure-ready 90 "Pure controls" &&
         bounded_host 45 xcrun simctl io "$device" screenshot "$pure_target" &&
         python3 Scripts/verify_simulator_shots.py "$pure_target" --single &&
         wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" pure-captured &&
         capture_pure_toolbar_stress "$pure_folder" "$pid" "$pure_controls_token" "$stress_target" &&
         { [[ "$name" != immersive-clean || "$family" != iPhone ]] ||
           { wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" seat-away-portrait-ready 85 "Actual paused seat with window tree removed" &&
             bounded_host 45 xcrun simctl io "$device" screenshot "$seat_away" &&
             python3 Scripts/verify_simulator_shots.py "$seat_away" --single &&
             wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" seat-away-portrait-captured &&
             wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" seat-away-portrait-restored 60 "Actual still-paused seat restored" &&
             wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" seat-away-landscape-released 110 "Actual landscape AV released" &&
             wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" seat-away-landscape-restored 60 "Actual landscape AV rebuilt, still paused" &&
             wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" seat-away-portrait-returned 65 "Actual original portrait returned"; }; } &&
         { [[ "$name" != immersive-clean ]] ||
           { capture_window_glance_phase "$pure_folder" "$pid" "$pure_controls_token" portrait "$glance_portrait" &&
             { [[ "$family" != iPhone ]] ||
               { capture_reading_lamp_phase "$pure_folder" "$pid" "$pure_controls_token" portrait "$glance_portrait" "$lamp_portrait" &&
                 capture_rain_glass_phase "$pure_folder" "$pid" "$pure_controls_token" portrait "$glass_clear" "$glass_portrait" &&
                 capture_window_glance_phase "$pure_folder" "$pid" "$pure_controls_token" landscape "$glance_landscape" &&
                 capture_reading_lamp_phase "$pure_folder" "$pid" "$pure_controls_token" landscape "$glance_landscape" "$lamp_landscape" &&
                 capture_rain_glass_phase "$pure_folder" "$pid" "$pure_controls_token" landscape "$glass_clear" "$glass_landscape" &&
                 wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" glance-portrait-returned 55 "Actual original portrait return" &&
                 wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" destination-only-portrait-ready 100 "Actual destination only without timeline" &&
                 bounded_host 45 xcrun simctl io "$device" screenshot "$destination_portrait" &&
                 python3 Scripts/verify_simulator_shots.py "$destination_portrait" --single &&
                 wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" destination-only-portrait-captured &&
                 wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" destination-only-portrait-restored 45 "Actual restored portrait clock" &&
                 wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" destination-only-landscape-ready 100 "Actual horizontal destination only" &&
                 bounded_host 45 xcrun simctl io "$device" screenshot "$destination_landscape" &&
                 python3 Scripts/verify_simulator_shots.py "$destination_landscape" --single &&
                 wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" destination-only-landscape-captured &&
                 wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" destination-only-landscape-restored 45 "Actual restored horizontal clock" &&
                 wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" destination-only-pause-restored 125 "Actual pause returns normal clock" &&
                 wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" destination-only-natural-ready 60 "Actual next one-minute leg" &&
                 wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" destination-only-natural-restored 100 "Actual natural station arrival and history"; }; }; }; } &&
         { [[ "$name" != sleep-sanctuary || "$family" != iPhone ]] ||
           { wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" untimed-playing 240 "Actual untimed sitting with two natural players" &&
             bounded_host 45 xcrun simctl io "$device" screenshot "$untimed_target" &&
             python3 Scripts/verify_simulator_shots.py "$untimed_target" --single &&
             wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" untimed-captured &&
             wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" untimed-complete 170 "Actual untimed stop, restore, and later real cutoff" &&
             wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" ordinary-night-untimed-ready 85 "Actual ordinary no-cutoff readout and original playing pair" &&
             bounded_host 45 xcrun simctl io "$device" screenshot "$ordinary_night_target" &&
             python3 Scripts/verify_simulator_shots.py "$ordinary_night_target" --single &&
             wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" ordinary-night-untimed-captured &&
             wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" ordinary-night-untimed-accepted 30 "Actual ordinary no-cutoff capture" &&
             wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" ordinary-night-idle-restored 45 "Actual ordinary stop restored numeric preparation" &&
             wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" ordinary-night-held 80 "Actual held no-cutoff readout" &&
             wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" ordinary-night-complete 45 "Actual held cancel restored idle preparation"; }; } &&
         wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" complete "$pure_complete_budget" "Pure controls"; then
        if [[ "$name" == sleep-sanctuary ]]; then sleep_pure_phase_complete=true; fi
        if [[ "$name" == immersive-clean ]]; then focus_pure_phase_complete=true; fi
      else
        failures=$((failures+1))
        if [[ -s "$pure_target" ]]; then mv "$pure_target" "$OUT/$family-$pure_name-unverified.png"; fi
        if [[ -s "$stress_target" ]]; then mv "$stress_target" "${stress_target%.png}-unverified.png"; fi
        if [[ "$name" == sleep-sanctuary && -s "$closed_target" ]]; then mv "$closed_target" "${closed_target%.png}-unverified.png"; fi
        if [[ "$name" == sleep-sanctuary && "$sleep_breathing_archived" != true && -s "$breathing_target" ]]; then
          mv "$breathing_target" "${breathing_target%.png}-unverified.png"
        fi
        if [[ "$name" == sleep-sanctuary && -s "$lights_target" ]]; then mv "$lights_target" "${lights_target%.png}-unverified.png"; fi
        if [[ "$name" == sleep-sanctuary && -s "$appointment_target" ]]; then mv "$appointment_target" "${appointment_target%.png}-unverified.png"; fi
        if [[ "$name" == sleep-sanctuary && -s "$untimed_target" ]]; then mv "$untimed_target" "${untimed_target%.png}-unverified.png"; fi
        if [[ "$name" == sleep-sanctuary && -s "$ordinary_night_target" ]]; then mv "$ordinary_night_target" "${ordinary_night_target%.png}-unverified.png"; fi
        if [[ "$name" == immersive-clean ]]; then
          if [[ -s "$glance_portrait" ]]; then mv "$glance_portrait" "${glance_portrait%.png}-unverified.png"; fi
          if [[ -s "$glance_landscape" ]]; then mv "$glance_landscape" "${glance_landscape%.png}-unverified.png"; fi
          if [[ -s "$lamp_portrait" ]]; then mv "$lamp_portrait" "${lamp_portrait%.png}-unverified.png"; fi
          if [[ -s "$lamp_landscape" ]]; then mv "$lamp_landscape" "${lamp_landscape%.png}-unverified.png"; fi
          local glass_rejected
          for glass_rejected in "$glass_clear" "$glass_portrait" "$glass_landscape" "$destination_portrait" "$destination_landscape" "$seat_away"; do
            if [[ -s "$glass_rejected" ]]; then mv "$glass_rejected" "${glass_rejected%.png}-unverified.png"; fi
          done
        fi
      fi
    else failures=$((failures+1)); fi
    if [[ "$name" == sleep-sanctuary && "$sleep_original_complete" != true && -s "$target" ]]; then
      mv "$target" "$OUT/$family-$name-original-unverified.png"
      capture_rejected_phase_log "$category" "$pid" "$OUT/$family-$name-original-diagnostic.log"
    fi
  fi
  if [[ "$category" == MultiRouteSmoke && "$family" == iPhone ]]; then
    local early_target="$OUT/FocusHaven-$family-multi-route-shortened.png"
    local ticket_target="$OUT/FocusHaven-$family-multi-route-remaining.png"
    if python3 Scripts/verify_simulator_shots.py "$target" --single &&
       wind_send_phase "$editor_folder" "$pid" "$stopover_token" captured &&
       wind_wait_phase "$editor_folder" "$pid" "$stopover_token" route-early-started 85 "Actual shortened stop" &&
       wind_wait_phase "$editor_folder" "$pid" "$stopover_token" route-shortened-rail 25 "Actual shortened rail" &&
       wind_wait_phase "$editor_folder" "$pid" "$stopover_token" route-named-next 10 "Actual named next study station" &&
       bounded_host 45 xcrun simctl io "$device" screenshot "$early_target" &&
       python3 Scripts/verify_simulator_shots.py "$early_target" --single &&
       wind_send_phase "$editor_folder" "$pid" "$stopover_token" route-early-captured &&
       wind_wait_phase "$editor_folder" "$pid" "$stopover_token" route-ticket-ready 155 "Actual revised remaining journey ticket" &&
       bounded_host 45 xcrun simctl io "$device" screenshot "$ticket_target" &&
       python3 Scripts/verify_simulator_shots.py "$ticket_target" --single &&
       wind_send_phase "$editor_folder" "$pid" "$stopover_token" route-ticket-captured &&
       wind_wait_phase "$editor_folder" "$pid" "$stopover_token" route-complete 55 "Actual route and upcoming study complete" &&
       capture_phase_receipts "$editor_folder" "$pid" "$stopover_token" "$OUT/$family-$name.receipts" \
         route-entered route-ticker route-departed route-waiting route-named-waiting route-cue-saved route-cue-mounted route-wait-mounted \
         route-editor-focused route-editor-inserted route-editor-landscape continuation-ready continuation-captured route-editor-portrait route-editor-cancelled \
         route-cue-cleared route-stop-started route-stop-clock route-named-glance route-glance route-cutoff-mounted captured route-stop-captured \
         route-early-action route-early-confirmation route-early-modal-restored route-early-started route-shortened-rail route-named-next route-early-captured \
         route-adjust-next-mounted route-adjust-next-verified route-adjust-next-departed \
         route-ticket-entry route-ticket-model-native route-ticket-ready route-ticket-captured route-ticket-accepted route-ticket-restored route-complete; then
      if [[ "$stopover_lounge_before" == true ]] &&
         capture_phase_receipts "$editor_folder" "$pid" "$stopover_token" "$OUT/$family-stopover-lounge.receipts" \
           stopover-lounge-ready captured stopover-lounge-accepted stopover-lounge-complete; then
        echo "Actual quiet stopover layout and original following study verified on the same original capture"
      else
        failures=$((failures+1))
        echo "Independent quiet stopover layout did not complete; original route proof retained."
        if [[ -s "$editor_folder/diagnostic-stopover-lounge-rejected" ]] &&
           [[ "$(head -n 1 "$editor_folder/diagnostic-stopover-lounge-rejected")" == "$pid $stopover_token stopover-lounge-rejected" ]]; then
          cat "$editor_folder/diagnostic-stopover-lounge-rejected" > "$OUT/$family-stopover-lounge-diagnostic.txt" || true
        fi
      fi
      if ! capture_phase_receipts "$editor_folder" "$pid" "$stopover_token" "$OUT/$family-next-stop-adjustment.receipts" \
         route-next-stop-mounted route-next-stop-adjusted route-next-stop-restored route-next-stop-complete; then
        failures=$((failures+1))
        echo "Independent next-stop adjustment did not complete; original route proof retained."
        if [[ -s "$editor_folder/diagnostic-route-next-stop-rejected" ]] &&
           [[ "$(head -n 1 "$editor_folder/diagnostic-route-next-stop-rejected")" == "$pid $stopover_token route-next-stop-rejected" ]]; then
          cat "$editor_folder/diagnostic-route-next-stop-rejected" > "$OUT/$family-next-stop-adjustment-diagnostic.txt" || true
        fi
      fi
      if ! capture_phase_receipts "$editor_folder" "$pid" "$stopover_token" "$OUT/$family-station-swap.receipts" \
         route-station-swap-mounted route-station-swap-previewed route-station-swap-changed route-station-swap-restored route-station-swap-complete; then
        failures=$((failures+1))
        echo "Independent upcoming station swap did not complete; original route proof retained."
        if [[ -s "$editor_folder/diagnostic-route-station-swap-rejected" ]] &&
           [[ "$(head -n 1 "$editor_folder/diagnostic-route-station-swap-rejected")" == "$pid $stopover_token route-station-swap-rejected" ]]; then
          cat "$editor_folder/diagnostic-route-station-swap-rejected" > "$OUT/$family-station-swap-diagnostic.txt" || true
        fi
      fi
    else
      failures=$((failures+1))
      local rejected
      for rejected in "$target" "$early_target" "$ticket_target" "$OUT/FocusHaven-$family-multi-route-editor-landscape.png"; do
        if [[ -s "$rejected" ]]; then mv "$rejected" "${rejected%.png}-unverified.png"; fi
      done
      bounded_host 20 xcrun simctl io "$device" screenshot "$OUT/$family-$name-ticket-diagnostic-unverified.png" || true
      capture_rejected_phase_log "$category" "$pid" "$OUT/$family-$name-diagnostic.log"
    fi
    if ! refresh_case_log "$category" "$pid" "$OUT/$family-$name.log" 20; then
      echo "Route unified-log diagnostic unavailable; all exact native receipts remain required."
    fi
    if [[ -f "$OUT/$family-$name.log" ]]; then cat "$OUT/$family-$name.log"; fi
    bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
    return
  fi
  if [[ -n "$quiet_sleep_token" ]]; then
    local quiet_receipts=(quiet-black-mounted quiet-ready quiet-captured quiet-complete)
    if [[ "$quiet_sleep_retried" == true ]]; then quiet_receipts+=(quiet-retry-request quiet-retry-ready); fi
    if ! python3 Scripts/verify_simulator_shots.py "$target" --single ||
       ! wind_send_phase "$quiet_sleep_folder" "$pid" "$quiet_sleep_token" quiet-captured ||
       ! wind_wait_phase "$quiet_sleep_folder" "$pid" "$quiet_sleep_token" quiet-complete 30 "Actual quiet sleep" ||
       ! capture_phase_receipts "$quiet_sleep_folder" "$pid" "$quiet_sleep_token" "$OUT/$family-$name.receipts" "${quiet_receipts[@]}"; then
      failures=$((failures+1))
      if [[ -s "$target" ]]; then mv "$target" "${target%.png}-unverified.png"; fi
      capture_rejected_phase_log "$category" "$pid" "$OUT/$family-$name-diagnostic.log"
    fi
    if ! refresh_case_log "$category" "$pid" "$OUT/$family-$name.log" 20; then
      echo "Quiet sleep unified-log diagnostic unavailable; exact actual native receipts remain required."
    fi
    if [[ -f "$OUT/$family-$name.log" ]]; then cat "$OUT/$family-$name.log"; fi
    bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
    return
  fi
  if [[ "$category" == LocalMovieSmoke ]]; then
    local movie_container movie_folder cabin_target="$OUT/FocusHaven-$family-local-movie-train.png"
    local still_target="$OUT/FocusHaven-$family-local-movie-still.png"
    local still_second="$OUT/FocusHaven-$family-local-movie-still-second.png"
    local inspection_target="$OUT/FocusHaven-$family-local-movie-inspection.png"
    if python3 Scripts/verify_simulator_shots.py "$target" --single &&
       movie_container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
      movie_folder="$movie_container/tmp/local-movie-$local_movie_token"
      if mkdir -p "$movie_folder" &&
         printf '%s %s captured\n' "$pid" "$local_movie_token" > "$movie_folder/.captured.tmp" &&
         mv "$movie_folder/.captured.tmp" "$movie_folder/captured" &&
         wait_for_marker "$category" "$pid" "actual local movie cabin cycle kept focus sleep and audio unchanged" "$OUT/$family-$name.log" 85; then
        if bounded_host 45 xcrun simctl io "$device" screenshot "$cabin_target" &&
           python3 Scripts/verify_simulator_shots.py "$cabin_target" --single &&
           wind_send_phase "$movie_folder" "$pid" "$local_movie_token" local-cabin-captured &&
           wind_wait_phase "$movie_folder" "$pid" "$local_movie_token" local-inspection-ready 90 "Actual local original movie inspection" &&
           bounded_host 45 xcrun simctl io "$device" screenshot "$inspection_target" &&
           python3 Scripts/verify_simulator_shots.py "$inspection_target" --single &&
           wind_send_phase "$movie_folder" "$pid" "$local_movie_token" local-inspection-captured &&
           wind_wait_phase "$movie_folder" "$pid" "$local_movie_token" local-inspection-complete 150 "Actual inspection close and stale result revoked" &&
           wind_wait_phase "$movie_folder" "$pid" "$local_movie_token" local-still-ready 80 "Actual own static cabin" &&
           bounded_host 45 xcrun simctl io "$device" screenshot "$still_target" &&
           sleep 2 &&
           bounded_host 45 xcrun simctl io "$device" screenshot "$still_second" &&
           python3 Scripts/verify_simulator_shots.py "$still_target" --local-movie-still-pair "$still_second" &&
           wind_send_phase "$movie_folder" "$pid" "$local_movie_token" local-still-captured &&
           wind_wait_phase "$movie_folder" "$pid" "$local_movie_token" local-still-complete 90 "Actual own static cabin" &&
           capture_phase_receipts "$movie_folder" "$pid" "$local_movie_token" "$OUT/$family-local-movie-still.receipts" \
             captured local-cabin-captured local-source-status local-inspection-ready local-inspection-captured local-inspection-accepted \
             local-inspection-revoked local-inspection-complete local-still-fit-verified local-still-ready local-still-captured local-still-quiet-verified local-still-complete; then
          :
        else
          failures=$((failures+1))
          if [[ -s "$still_target" ]]; then mv "$still_target" "${still_target%.png}-unverified.png"; fi
          if [[ -s "$still_second" ]]; then mv "$still_second" "${still_second%.png}-unverified.png"; fi
          if [[ -s "$inspection_target" ]]; then mv "$inspection_target" "${inspection_target%.png}-unverified.png"; fi
          # A repeated rejected quiet mount needs an honest picture of the
          # actual current app, never a replacement for the canonical pair.
          bounded_host 30 xcrun simctl io "$device" screenshot "$OUT/$family-local-movie-postquiet-unverified.png" || true
          capture_rejected_phase_log "$category" "$pid" "$OUT/$family-local-movie-still-diagnostic.log"
        fi
      else failures=$((failures+1)); fi
    else failures=$((failures+1)); fi
  fi
  if [[ "$category" == SleepTimelineSmoke && "$name" == night-timeline ]]; then
    local night_container night_folder
    # Preserve the active real timeline image before the app invokes the same
    # cancel-only and stop handlers. Token/PID prevents stale acknowledgments.
    if python3 Scripts/verify_simulator_shots.py "$target" --single &&
       night_container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
      night_folder="$night_container/tmp/night-controls-$night_controls_token"
      if mkdir -p "$night_folder" &&
         printf '%s %s captured\n' "$pid" "$night_controls_token" > "$night_folder/.captured.tmp" &&
         mv "$night_folder/.captured.tmp" "$night_folder/captured"; then
        local steady_dim_target="$OUT/FocusHaven-$family-night-timeline-steady.png"
        if wind_wait_phase "$night_folder" "$pid" "$night_controls_token" dim-steady-ready 70 "Effective dim" &&
           bounded_host 45 xcrun simctl io "$device" screenshot "$steady_dim_target" &&
           python3 Scripts/verify_simulator_shots.py "$steady_dim_target" --single &&
           wind_send_phase "$night_folder" "$pid" "$night_controls_token" dim-steady-captured &&
           wind_wait_phase "$night_folder" "$pid" "$night_controls_token" dim-restored 45 "Effective dim" &&
           wind_wait_phase "$night_folder" "$pid" "$night_controls_token" cutoff-adjustment-restored 90 "Actual adjusted sleep cutoff" &&
           capture_phase_receipts "$night_folder" "$pid" "$night_controls_token" "$OUT/$family-$name-adjustment.receipts" \
             cutoff-adjustment-mounted cutoff-adjustment-extended cutoff-adjustment-restored; then
          if ! wait_for_marker "$category" "$pid" "night controls retained independent running focus and manual quiet preferences" "$OUT/$family-$name.log" 45 ||
             ! wait_for_marker "$category" "$pid" "safety-stop fixture finished with independent focus scene and manual quiet unchanged" "$OUT/$family-$name.log" 45; then
            failures=$((failures+1))
          fi
        else
          failures=$((failures+1))
          if [[ -s "$steady_dim_target" ]]; then mv "$steady_dim_target" "${steady_dim_target%.png}-unverified.png"; fi
          capture_rejected_phase_log "$category" "$pid" "$OUT/$family-$name-dim-diagnostic.log"
        fi
      else failures=$((failures+1)); fi
    else failures=$((failures+1)); fi
  fi
  if [[ "$category" == RainOrientationSmoke ]]; then
    if ! python3 Scripts/verify_simulator_shots.py "$target" --single; then failures=$((failures+1)); fi
    if [[ "$name" == rain-portrait || "$name" == train-portrait ]]; then
      sleep 2
      local second="$OUT/FocusHaven-$family-$name-second.png"
      if ! bounded_host 45 xcrun simctl io "$device" screenshot "$second"; then
        rm -f "$second"
        if [[ -n "$rain_portrait_token" && "$portrait_retried" == false && -s "$target" ]] &&
           wind_send_phase "$portrait_folder" "$pid" "$rain_portrait_token" portrait-retry-request &&
           wind_wait_phase "$portrait_folder" "$pid" "$rain_portrait_token" portrait-retry-ready 20 "Actual second portrait retry" &&
           bounded_host 45 xcrun simctl io "$device" screenshot "$second"; then
          portrait_retried=true
        else rm -f "$second"; fi
      fi
      if ! python3 Scripts/verify_simulator_shots.py "$second" --single; then
        failures=$((failures+1))
      elif [[ -n "$rain_portrait_token" ]]; then
        # The same strict native two-side weather comparison is checked
        # before acknowledgment as well as at the final batch gate.
        if python3 Scripts/verify_simulator_shots.py "$target" --rain-portrait-pair "$second" &&
           stage_clock_captures "$portrait_folder" "$pid" "$rain_portrait_token" "$target" "$second" &&
           wind_send_phase "$portrait_folder" "$pid" "$rain_portrait_token" portrait-pair-captured &&
           wind_wait_phase "$portrait_folder" "$pid" "$rain_portrait_token" complete 35 "Native portrait"; then
          local portrait_receipts=(clock-ready portrait-ready)
          if [[ "$portrait_retried" == true ]]; then portrait_receipts+=(portrait-retry-request portrait-retry-ready); fi
          portrait_receipts+=(portrait-pair-captured clock-pair-verified complete)
          if capture_phase_receipts "$portrait_folder" "$pid" "$rain_portrait_token" "$OUT/$family-$name.receipts" "${portrait_receipts[@]}"; then
            portrait_phase_complete=true
            # The original actual weather/OCR pair and all prior phase
            # receipts are already archived. The separate new perspective
            # cannot promote or demote those original screenshots.
            local elapsed_target="$OUT/FocusHaven-iPhone-focus-elapsed.png"
            local elapsed_copy="$portrait_folder/actual-clock-elapsed.png"
            if wind_send_phase "$portrait_folder" "$pid" "$rain_portrait_token" elapsed-start &&
               wind_wait_phase "$portrait_folder" "$pid" "$rain_portrait_token" elapsed-ready 45 "Actual elapsed perspective" &&
               bounded_host 45 xcrun simctl io "$device" screenshot "$elapsed_target" &&
               python3 Scripts/verify_simulator_shots.py "$elapsed_target" --single &&
               [[ ! -e "$elapsed_copy" ]] &&
               cp "$elapsed_target" "$elapsed_copy.tmp" &&
               cmp -s "$elapsed_target" "$elapsed_copy.tmp" &&
               mv "$elapsed_copy.tmp" "$elapsed_copy" &&
               wind_send_phase "$portrait_folder" "$pid" "$rain_portrait_token" elapsed-captured &&
               wind_wait_phase "$portrait_folder" "$pid" "$rain_portrait_token" elapsed-complete 35 "Actual elapsed restore" &&
               capture_phase_receipts "$portrait_folder" "$pid" "$rain_portrait_token" "$OUT/$family-focus-elapsed.receipts" \
                 elapsed-start elapsed-ready elapsed-captured elapsed-ocr-verified elapsed-restored elapsed-complete; then
              echo "Actual elapsed perspective and original independent timers and dual audio verified"
            else
              failures=$((failures+1))
              if [[ -s "$elapsed_target" ]]; then mv "$elapsed_target" "${elapsed_target%.png}-unverified.png"; fi
              rm -f "$elapsed_copy.tmp" "$elapsed_copy"
              capture_rejected_phase_log "$category" "$pid" "$OUT/$family-focus-elapsed-diagnostic.log"
            fi
            local elapsed_detail="$portrait_folder/diagnostic-elapsed-ocr-verified"
            if [[ -s "$elapsed_detail" ]] &&
               [[ "$(head -n 1 "$elapsed_detail")" == "$pid $rain_portrait_token elapsed-ocr-verified" ]]; then
              cat "$elapsed_detail" >> "$OUT/$family-focus-elapsed-diagnostic.log" || true
            fi
          else failures=$((failures+1)); fi
        else failures=$((failures+1)); fi
      elif [[ "$name" == train-portrait ]]; then
        local still_container still_folder still_first="$OUT/FocusHaven-$family-train-still.png"
        local still_second="$OUT/FocusHaven-$family-train-still-second.png"
        if still_container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
          still_folder="$still_container/tmp/still-scene-$still_scene_token"
          if mkdir -p "$still_folder" &&
             printf '%s %s dynamic\n' "$pid" "$still_scene_token" > "$still_folder/.dynamic.tmp" &&
             mv "$still_folder/.dynamic.tmp" "$still_folder/dynamic" &&
             wait_for_marker "$category" "$pid" "train still actual native photo aperture mounted without weather timeline" "$OUT/$family-$name.log" 45 &&
             bounded_host 45 xcrun simctl io "$device" screenshot "$still_first" &&
             python3 Scripts/verify_simulator_shots.py "$still_first" --single; then
            sleep 2
            if bounded_host 45 xcrun simctl io "$device" screenshot "$still_second" &&
               python3 Scripts/verify_simulator_shots.py "$still_second" --single &&
               printf '%s %s still\n' "$pid" "$still_scene_token" > "$still_folder/.still.tmp" &&
               mv "$still_folder/.still.tmp" "$still_folder/still" &&
               wait_for_marker "$category" "$pid" "train still and dynamic restoration preserved actual focus sleep audio source and other workspace preference" "$OUT/$family-$name.log" 45; then
              :
            else failures=$((failures+1)); fi
          else failures=$((failures+1)); fi
        else failures=$((failures+1)); fi
      fi
    fi
  fi
  if [[ -n "$rain_landscape_token" ]]; then
    local landscape_receipts=(landscape-first-frame landscape-poster-removed landscape-safe-stage)
    if [[ "$name" == train-landscape ]]; then
      landscape_receipts+=(landscape-train-exterior landscape-train-aperture landscape-train-safe-rail
        landscape-train-summary landscape-train-rail landscape-train-route)
    fi
    landscape_receipts+=(landscape-ready)
    if [[ "$landscape_retried" == true ]]; then landscape_receipts+=(landscape-retry-request landscape-retry-ready); fi
    landscape_receipts+=(landscape-captured landscape-complete)
    if python3 Scripts/verify_simulator_shots.py "$target" --single &&
       wind_send_phase "$landscape_folder" "$pid" "$rain_landscape_token" landscape-captured &&
       wind_wait_phase "$landscape_folder" "$pid" "$rain_landscape_token" landscape-complete 35 "Native landscape capture" &&
       capture_phase_receipts "$landscape_folder" "$pid" "$rain_landscape_token" "$OUT/$family-$name.receipts" "${landscape_receipts[@]}"; then
      landscape_phase_complete=true
    else
      failures=$((failures+1))
      if [[ -s "$target" ]]; then mv "$target" "${target%.png}-unverified.png"; fi
      capture_rejected_phase_log "$category" "$pid" "$OUT/$family-$name-native-diagnostic.log"
    fi
  fi
  if [[ -n "$cabin_tone_token" ]]; then
    local cabin_container cabin_folder night_target="$OUT/FocusHaven-$family-$name-night.png"
    local seat_target="$OUT/FocusHaven-$family-$name-seat-left.png"
    local cabin_final_end=0
    # Only after the original landscape photo (or portrait dynamic and still
    # restoration gate) may the same actual cabin use the original light control.
    if python3 Scripts/verify_simulator_shots.py "$target" --single &&
       cabin_container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
      cabin_folder="$cabin_container/tmp/cabin-tone-$cabin_tone_token"
      if mkdir -p "$cabin_folder" &&
         wind_send_phase "$cabin_folder" "$pid" "$cabin_tone_token" base-captured &&
         wind_wait_phase "$cabin_folder" "$pid" "$cabin_tone_token" night-ready 90 "Cabin lighting" &&
         bounded_host 45 xcrun simctl io "$device" screenshot "$night_target" &&
         python3 Scripts/verify_simulator_shots.py "$night_target" --single &&
         wind_send_phase "$cabin_folder" "$pid" "$cabin_tone_token" night-captured &&
         wind_wait_phase "$cabin_folder" "$pid" "$cabin_tone_token" seat-left-ready 110 "Cabin perspective" &&
         bounded_host 45 xcrun simctl io "$device" screenshot "$seat_target" &&
         python3 Scripts/verify_simulator_shots.py "$seat_target" --single &&
         cabin_final_end=$((SECONDS+85)) &&
         wind_send_phase "$cabin_folder" "$pid" "$cabin_tone_token" seat-left-captured &&
         wind_wait_phase "$cabin_folder" "$pid" "$cabin_tone_token" complete 85 "Cabin perspective"; then
        local lighting_phases=(base-captured night-ready night-captured)
        if [[ -n "$rain_landscape_token" ]]; then
          lighting_phases+=(lighting-night-verified lighting-dim-verified lighting-restored)
        fi
        lighting_phases+=(seat-left-ready seat-left-captured seat-left-verified seat-window-verified seat-original-restored complete)
        if capture_phase_receipts "$cabin_folder" "$pid" "$cabin_tone_token" "$OUT/$family-$name-lighting.receipts" "${lighting_phases[@]}"; then
          if [[ -n "$rain_landscape_token" ]]; then landscape_lighting_complete=true; fi
          if [[ "$family" == iPhone && "$name" == train-portrait ]]; then
            # Old light and three perspective receipts are independently
            # complete. Only the remainder of the old 85s capture window
            # may prove the new real selection and source-identical portrait.
            local desk_target="$OUT/FocusHaven-iPhone-train-study-desk.png"
            local desk_left=$((cabin_final_end-SECONDS))
            if (( desk_left>0 )) &&
               wind_send_phase "$cabin_folder" "$pid" "$cabin_tone_token" study-desk-start &&
               desk_left=$((cabin_final_end-SECONDS)) && (( desk_left>0 )) &&
               wind_wait_phase "$cabin_folder" "$pid" "$cabin_tone_token" study-desk-ready "$desk_left" "Actual study desk material and original photo" &&
               desk_left=$((cabin_final_end-SECONDS)) && (( desk_left>0 )) &&
               bounded_host "$((desk_left<45 ? desk_left : 45))" xcrun simctl io "$device" screenshot "$desk_target" &&
               desk_left=$((cabin_final_end-SECONDS)) && (( desk_left>0 )) &&
               bounded_host "$desk_left" python3 Scripts/verify_simulator_shots.py "$target" --study-desk-capture "$desk_target" &&
               wind_send_phase "$cabin_folder" "$pid" "$cabin_tone_token" study-desk-captured &&
               desk_left=$((cabin_final_end-SECONDS)) && (( desk_left>0 )) &&
               wind_wait_phase "$cabin_folder" "$pid" "$cabin_tone_token" study-desk-complete "$desk_left" "Actual original seat restored" &&
               (( SECONDS<cabin_final_end )) &&
               capture_phase_receipts "$cabin_folder" "$pid" "$cabin_tone_token" "$OUT/$family-study-desk.receipts" \
                 study-desk-start study-desk-picker-mounted study-desk-ready study-desk-captured study-desk-accepted study-desk-complete; then
              echo "Actual original portrait source retained during study desk selection and restoration"
              # The previous desk6 archive is already strict and complete.
              # The full cabin has only the SAME original 85s remainder.
              local cabin_target="$OUT/FocusHaven-iPhone-train-study-desk-cabin.png"
              desk_left=$((cabin_final_end-SECONDS))
              if (( desk_left>0 )) &&
                 wind_send_phase "$cabin_folder" "$pid" "$cabin_tone_token" desk-cabin-start &&
                 desk_left=$((cabin_final_end-SECONDS)) && (( desk_left>0 )) &&
                 wind_wait_phase "$cabin_folder" "$pid" "$cabin_tone_token" desk-cabin-ready "$desk_left" "Actual full study desk cabin and original controls" &&
                 desk_left=$((cabin_final_end-SECONDS)) && (( desk_left>0 )) &&
                 bounded_host "$((desk_left<45 ? desk_left : 45))" xcrun simctl io "$device" screenshot "$cabin_target" &&
                 desk_left=$((cabin_final_end-SECONDS)) && (( desk_left>0 )) &&
                 bounded_host "$desk_left" python3 Scripts/verify_simulator_shots.py "$cabin_target" --desk-cabin &&
                 (( SECONDS<cabin_final_end )) &&
                 wind_send_phase "$cabin_folder" "$pid" "$cabin_tone_token" desk-cabin-captured &&
                 desk_left=$((cabin_final_end-SECONDS)) && (( desk_left>0 )) &&
                 wind_wait_phase "$cabin_folder" "$pid" "$cabin_tone_token" desk-cabin-complete "$desk_left" "Actual full desk portrait returned" &&
                 (( SECONDS<cabin_final_end )) &&
                 capture_phase_receipts "$cabin_folder" "$pid" "$cabin_tone_token" "$OUT/$family-desk-cabin.receipts" \
                   desk-cabin-start desk-cabin-entered desk-cabin-ready desk-cabin-captured desk-cabin-accepted desk-cabin-returned desk-cabin-complete; then
                echo "Actual full study desk separated window, table and original controls"
              else
                failures=$((failures+1))
                if [[ -s "$cabin_target" ]]; then mv "$cabin_target" "${cabin_target%.png}-unverified.png"; fi
                capture_independent_diagnostic "$cabin_folder" "$pid" "$cabin_tone_token" "$OUT/$family-desk-cabin-diagnostic.txt" \
                  desk-cabin-rejected desk-cabin-pending || true
              fi
            else
              failures=$((failures+1))
              if [[ -s "$desk_target" ]]; then mv "$desk_target" "${desk_target%.png}-unverified.png"; fi
              if [[ -s "$cabin_folder/failure-detail" ]] &&
                 [[ "$(head -n 1 "$cabin_folder/failure-detail")" == "$pid $cabin_tone_token failure" ]]; then
                cat "$cabin_folder/failure-detail" > "$OUT/$family-study-desk-diagnostic.txt" || true
              elif [[ -s "$cabin_folder/diagnostic-study-desk-rejected" ]] &&
                   [[ "$(head -n 1 "$cabin_folder/diagnostic-study-desk-rejected")" == "$pid $cabin_tone_token study-desk-rejected" ]]; then
                cat "$cabin_folder/diagnostic-study-desk-rejected" > "$OUT/$family-study-desk-diagnostic.txt" || true
              fi
            fi
          fi
        else
          failures=$((failures+1))
          if [[ -s "$seat_target" ]]; then mv "$seat_target" "${seat_target%.png}-unverified.png"; fi
        fi
      else
        failures=$((failures+1))
        if [[ -s "$night_target" ]]; then mv "$night_target" "$OUT/$family-$name-night-unverified.png"; fi
        if [[ -s "$seat_target" ]]; then mv "$seat_target" "${seat_target%.png}-unverified.png"; fi
      fi
    else failures=$((failures+1)); fi
  fi
  if [[ -n "$standard_video_token" ]]; then
    local standard_receipts=(standard-native-ready standard-captured standard-complete)
    local standard_window_end=$((SECONDS+50))
    if [[ "$standard_video_retried" == true ]]; then standard_receipts+=(standard-retry-request standard-retry-ready); fi
    if ! python3 Scripts/verify_simulator_shots.py "$target" --single ||
       ! wind_send_phase "$standard_video_folder" "$pid" "$standard_video_token" standard-captured ||
       ! wind_wait_phase "$standard_video_folder" "$pid" "$standard_video_token" standard-complete 30 "Actual standard video" ||
       ! capture_phase_receipts "$standard_video_folder" "$pid" "$standard_video_token" "$OUT/$family-$name.receipts" "${standard_receipts[@]}"; then
      failures=$((failures+1))
      if [[ -s "$target" ]]; then mv "$target" "${target%.png}-unverified.png"; fi
      capture_rejected_phase_log "$category" "$pid" "$OUT/$family-$name-diagnostic.log"
    fi
    if [[ "$name" == standard-window && -s "$target" && -s "$OUT/$family-$name.receipts" ]]; then
      local pane_target="$OUT/FocusHaven-$family-rain-pane-portrait.png"
      local pane_left=$((standard_window_end-SECONDS))
      if (( pane_left>0 )) &&
         wind_send_phase "$standard_video_folder" "$pid" "$standard_video_token" rain-pane-start &&
         pane_left=$((standard_window_end-SECONDS)) && (( pane_left>0 )) &&
         wind_wait_phase "$standard_video_folder" "$pid" "$standard_video_token" rain-pane-portrait-ready "$pane_left" "Actual rain pane native portrait" &&
         pane_left=$((standard_window_end-SECONDS)) && (( pane_left>0 )) &&
         bounded_host "$((pane_left<45 ? pane_left : 45))" xcrun simctl io "$device" screenshot "$pane_target" &&
         pane_left=$((standard_window_end-SECONDS)) && (( pane_left>0 )) &&
         bounded_host "$pane_left" python3 Scripts/verify_simulator_shots.py "$pane_target" --single &&
         wind_send_phase "$standard_video_folder" "$pid" "$standard_video_token" rain-pane-portrait-captured &&
         pane_left=$((standard_window_end-SECONDS)) && (( pane_left>0 )) &&
         wind_wait_phase "$standard_video_folder" "$pid" "$standard_video_token" rain-pane-complete "$pane_left" "Actual rain pane landscape and portrait restored" &&
         (( SECONDS<standard_window_end )) &&
         capture_phase_receipts "$standard_video_folder" "$pid" "$standard_video_token" "$OUT/$family-rain-pane.receipts" \
           rain-pane-start rain-pane-original rain-pane-portrait-ready rain-pane-portrait-captured rain-pane-portrait-accepted \
           rain-pane-landscape-verified rain-pane-complete; then
        echo "Actual rain pane same standard player in both orientations and restored original state"
      else
        failures=$((failures+1))
        if [[ -s "$pane_target" ]]; then mv "$pane_target" "${pane_target%.png}-unverified.png"; fi
        if [[ -s "$standard_video_folder/failure-detail" ]] &&
           [[ "$(head -n 1 "$standard_video_folder/failure-detail")" == "$pid $standard_video_token failure" ]]; then
          cat "$standard_video_folder/failure-detail" > "$OUT/$family-rain-pane-diagnostic.txt" || true
        fi
      fi
    fi
    if [[ "$name" == standard-snow && -s "$target" && -s "$OUT/$family-$name.receipts" ]]; then
      local snow_portrait="$OUT/FocusHaven-$family-snow-train-portrait.png"
      local snow_landscape="$OUT/FocusHaven-$family-snow-train-landscape.png"
      if wind_send_phase "$standard_video_folder" "$pid" "$standard_video_token" snow-train-start &&
         wind_wait_phase "$standard_video_folder" "$pid" "$standard_video_token" snow-train-portrait-ready 115 "Actual full snow side-window portrait" &&
         bounded_host 45 xcrun simctl io "$device" screenshot "$snow_portrait" &&
         python3 Scripts/verify_simulator_shots.py "$snow_portrait" --single &&
         wind_send_phase "$standard_video_folder" "$pid" "$standard_video_token" snow-train-portrait-captured &&
         wind_wait_phase "$standard_video_folder" "$pid" "$standard_video_token" snow-train-landscape-ready 65 "Actual full snow side-window landscape" &&
         bounded_host 45 xcrun simctl io "$device" screenshot "$snow_landscape" &&
         python3 Scripts/verify_simulator_shots.py "$snow_landscape" --single &&
         wind_send_phase "$standard_video_folder" "$pid" "$standard_video_token" snow-train-landscape-captured &&
         wind_wait_phase "$standard_video_folder" "$pid" "$standard_video_token" snow-train-complete 240 "Actual snow restore and quiet decoder release" &&
         capture_phase_receipts "$standard_video_folder" "$pid" "$standard_video_token" "$OUT/$family-snow-train.receipts" \
           snow-train-start snow-train-original snow-train-portrait-ready snow-train-portrait-captured snow-train-portrait-accepted \
           snow-train-separated-ready snow-train-landscape-ready snow-train-landscape-captured snow-train-separated-accepted snow-train-landscape-accepted snow-train-unframed \
           snow-train-quiet-released snow-train-complete; then
        echo "Actual snow side window retained the full original portrait source in both device orientations"
      else
        failures=$((failures+1))
        local rejected_snow
        for rejected_snow in "$snow_portrait" "$snow_landscape"; do
          if [[ -s "$rejected_snow" ]]; then mv "$rejected_snow" "${rejected_snow%.png}-unverified.png"; fi
        done
        bounded_host 20 xcrun simctl io "$device" screenshot "$OUT/$family-snow-train-diagnostic-unverified.png" || true
        capture_rejected_phase_log "$category" "$pid" "$OUT/$family-snow-train-diagnostic.log"
      fi
    fi
    if [[ "$name" == standard-ocean && -s "$target" && -s "$OUT/$family-$name.receipts" ]]; then
      local coast_portrait="$OUT/FocusHaven-$family-coast-portrait.png"
      local coast_landscape="$OUT/FocusHaven-$family-coast-landscape.png"
      if ! wind_send_phase "$standard_video_folder" "$pid" "$standard_video_token" coast-start ||
         ! wind_wait_phase "$standard_video_folder" "$pid" "$standard_video_token" coast-portrait-ready 115 "Actual panoramic coast portrait" ||
         ! bounded_host 45 xcrun simctl io "$device" screenshot "$coast_portrait" ||
         ! python3 Scripts/verify_simulator_shots.py "$coast_portrait" --single ||
         ! wind_send_phase "$standard_video_folder" "$pid" "$standard_video_token" coast-portrait-captured ||
         ! wind_wait_phase "$standard_video_folder" "$pid" "$standard_video_token" coast-landscape-ready 65 "Actual panoramic coast landscape" ||
         ! bounded_host 45 xcrun simctl io "$device" screenshot "$coast_landscape" ||
         ! python3 Scripts/verify_simulator_shots.py "$coast_landscape" --single ||
         ! wind_send_phase "$standard_video_folder" "$pid" "$standard_video_token" coast-landscape-captured ||
         ! wind_wait_phase "$standard_video_folder" "$pid" "$standard_video_token" coast-complete 240 "Actual coastal restoration and quiet release" ||
         ! capture_phase_receipts "$standard_video_folder" "$pid" "$standard_video_token" "$OUT/$family-coast.receipts" \
            coast-start coast-original coast-portrait-ready coast-portrait-captured coast-portrait-accepted \
            coast-landscape-ready coast-landscape-captured coast-landscape-accepted coast-unframed coast-quiet-released coast-complete; then
        failures=$((failures+1))
        for rejected in "$coast_portrait" "$coast_landscape"; do
          if [[ -s "$rejected" ]]; then mv "$rejected" "${rejected%.png}-unverified.png"; fi
        done
        if [[ -s "$standard_video_folder/failure-detail" ]] &&
           [[ "$(head -n 1 "$standard_video_folder/failure-detail")" == "$pid $standard_video_token failure" ]]; then
          cat "$standard_video_folder/failure-detail" > "$OUT/$family-coast-native-failure.log" || true
        fi
        capture_rejected_phase_log "$category" "$pid" "$OUT/$family-coast-diagnostic.log"
      else
        # The original coast portrait, landscape and exact quiet release
        # are already archived before this independent compact presentation.
        local coastal_glance="$OUT/FocusHaven-iPhone-coast-glance-portrait.png"
        if wind_send_phase "$standard_video_folder" "$pid" "$standard_video_token" coast-glance-start &&
           wind_wait_phase "$standard_video_folder" "$pid" "$standard_video_token" coast-glance-portrait-ready 120 "Actual compact coastal portrait" &&
           bounded_host 45 xcrun simctl io "$device" screenshot "$coastal_glance" &&
           python3 Scripts/verify_simulator_shots.py "$coastal_glance" --single &&
           wind_send_phase "$standard_video_folder" "$pid" "$standard_video_token" coast-glance-portrait-captured &&
           wind_wait_phase "$standard_video_folder" "$pid" "$standard_video_token" coast-glance-complete 190 "Actual coastal restore and wider-window fallback" &&
           capture_phase_receipts "$standard_video_folder" "$pid" "$standard_video_token" "$OUT/$family-coast-glance.receipts" \
             coast-glance-start coast-glance-original coast-glance-portrait-ready coast-glance-portrait-captured \
             coast-glance-portrait-accepted coast-glance-restored coast-glance-landscape-fallback coast-glance-complete; then
          echo "Actual panoramic coastal small clock and original source and timers verified"
        else
          failures=$((failures+1))
          if [[ -s "$coastal_glance" ]]; then mv "$coastal_glance" "${coastal_glance%.png}-unverified.png"; fi
          bounded_host 20 xcrun simctl io "$device" screenshot "$OUT/$family-coast-glance-diagnostic-unverified.png" || true
          capture_rejected_phase_log "$category" "$pid" "$OUT/$family-coast-glance-diagnostic.log"
        fi
      fi
    fi
    local standard_diagnostic_budget=20
    if [[ "$name" == standard-window ]]; then
      standard_diagnostic_budget=$((standard_window_end-SECONDS))
      if (( standard_diagnostic_budget>20 )); then standard_diagnostic_budget=20; fi
    fi
    if (( standard_diagnostic_budget>0 )); then
      if ! refresh_case_log "$category" "$pid" "$OUT/$family-$name.log" "$standard_diagnostic_budget"; then
        echo "Standard video unified-log diagnostic unavailable; actual native full frame and same player capture receipts remain required."
      fi
    fi
    if [[ -f "$OUT/$family-$name.log" ]]; then cat "$OUT/$family-$name.log"; fi
    bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
    return
  fi
  if [[ -n "$night_window_token" ]]; then
    local night_receipts=(night-black-mounted night-black-ready night-black-captured night-black-accepted)
    if [[ "$night_black_retried" == true ]]; then night_receipts+=(night-black-retry-request night-black-retry-ready); fi
    if [[ "$night_window_home" == true ]]; then
      if ! python3 Scripts/verify_simulator_shots.py "$target" --single ||
         ! wind_send_phase "$night_window_folder" "$pid" "$night_window_token" night-black-captured ||
         ! wind_wait_phase "$night_window_folder" "$pid" "$night_window_token" night-window-home-complete 30 "Actual night home black window" ||
         ! capture_phase_receipts "$night_window_folder" "$pid" "$night_window_token" "$OUT/$family-$name.receipts" \
           "${night_receipts[@]}" night-window-home-complete; then
        failures=$((failures+1))
        if [[ -s "$target" ]]; then mv "$target" "${target%.png}-unverified.png"; fi
        capture_rejected_phase_log "$category" "$pid" "$OUT/$family-$name-diagnostic.log"
      fi
      if ! refresh_case_log "$category" "$pid" "$OUT/$family-$name.log" 20; then
        echo "Night home unified-log diagnostic unavailable; exact actual native receipts remain required."
      fi
      if [[ -f "$OUT/$family-$name.log" ]]; then cat "$OUT/$family-$name.log"; fi
      bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
      return
    fi
    local night_restored_target="$OUT/FocusHaven-iPhone-night-window-restored.png"
    if python3 Scripts/verify_simulator_shots.py "$target" --single &&
       wind_send_phase "$night_window_folder" "$pid" "$night_window_token" night-black-captured &&
       wind_wait_phase "$night_window_folder" "$pid" "$night_window_token" night-restored-ready 40 "Actual restored night window" &&
       { { bounded_host 45 xcrun simctl io "$device" screenshot "$night_restored_target" && [[ -s "$night_restored_target" ]]; } ||
         { rm -f "$night_restored_target"
           wind_send_phase "$night_window_folder" "$pid" "$night_window_token" night-restored-retry-request &&
           wind_wait_phase "$night_window_folder" "$pid" "$night_window_token" night-restored-retry-ready 20 "Actual restored window retry" &&
           bounded_host 45 xcrun simctl io "$device" screenshot "$night_restored_target" && [[ -s "$night_restored_target" ]] &&
           { night_restored_retried=true; }; }; } &&
       python3 Scripts/verify_simulator_shots.py "$night_restored_target" --single &&
       wind_send_phase "$night_window_folder" "$pid" "$night_window_token" night-restored-captured &&
       wind_wait_phase "$night_window_folder" "$pid" "$night_window_token" night-window-complete 30 "Actual restored night window" &&
       { if [[ "$night_restored_retried" == true ]]; then night_receipts+=(night-restored-retry-request night-restored-retry-ready); fi; } &&
       capture_phase_receipts "$night_window_folder" "$pid" "$night_window_token" "$OUT/$family-$name.receipts" \
         "${night_receipts[@]}" night-live-mounted night-restored-ready night-restored-captured night-window-complete; then
      :
    else
      failures=$((failures+1))
      if [[ -s "$target" ]]; then mv "$target" "${target%.png}-unverified.png"; fi
      if [[ -s "$night_restored_target" ]]; then mv "$night_restored_target" "${night_restored_target%.png}-unverified.png"; fi
      capture_rejected_phase_log "$category" "$pid" "$OUT/$family-$name-diagnostic.log"
    fi
    if ! refresh_case_log "$category" "$pid" "$OUT/$family-$name.log" 20; then
      echo "Night window unified-log diagnostic unavailable; exact actual native receipts remain required."
    fi
    if [[ -f "$OUT/$family-$name.log" ]]; then cat "$OUT/$family-$name.log"; fi
    bounded_host 15 xcrun simctl terminate "$device" "$BUNDLE" || true
    return
  fi
  if [[ -n "$category" ]]; then
    if [[ "$category" == HomewardSmoke && -n "$homeward_token" ]]; then
      # Same real original mounted action, request, binding, confirmed
      # dismissal, clear presenter, sleep stage and unchanged postcapture state.
      if [[ "$homeward_phase_complete" != true ]] ||
         ! capture_phase_receipts "$homeward_folder" "$pid" "$homeward_token" "$OUT/$family-$name.receipts" \
           homeward-action-mounted homeward-requested homeward-binding-written homeward-cover-dismissed \
           homeward-presenter-clear homeward-ready homeward-captured homeward-complete; then
        failures=$((failures+1))
        if [[ -s "$target" ]]; then mv "$target" "${target%.png}-unverified.png"; fi
      fi
      if [[ "$homeward_phase_complete" == true && -s "$target" ]]; then
        local rest_target="$OUT/FocusHaven-$family-arrival-rest.png"
        local rest_final_limit
        if wind_send_phase "$homeward_folder" "$pid" "$homeward_token" rest-proceed &&
           wind_wait_phase "$homeward_folder" "$pid" "$homeward_token" rest-ready 270 "Actual one-time arrival rest preparation" &&
           bounded_host 45 xcrun simctl io "$device" screenshot "$rest_target" &&
           python3 Scripts/verify_simulator_shots.py "$rest_target" --single &&
           wind_send_phase "$homeward_folder" "$pid" "$homeward_token" rest-captured &&
           rest_final_limit=$((SECONDS+55)) &&
           wind_wait_phase "$homeward_folder" "$pid" "$homeward_token" rest-complete 55 "Actual explicit arrival rest Start" &&
           capture_phase_receipts "$homeward_folder" "$pid" "$homeward_token" "$OUT/$family-arrival-rest.receipts" \
             rest-proceed rest-idle-original rest-idle-menu-mounted rest-idle-prepared rest-idle-cancelled \
             rest-dual-original rest-dual-menu-mounted rest-stale-start-rejected rest-ready rest-captured rest-started rest-complete; then
          local paused_rest_target="$OUT/FocusHaven-$family-paused-study-rest.png"
          local rest_left=$((rest_final_limit-SECONDS))
          if (( rest_left > 0 )) &&
             wind_send_phase "$homeward_folder" "$pid" "$homeward_token" paused-rest-start &&
             rest_left=$((rest_final_limit-SECONDS)) && (( rest_left > 0 )) &&
             wind_wait_phase "$homeward_folder" "$pid" "$homeward_token" paused-rest-ready "$rest_left" "Actual paused-study rest preparation" &&
             rest_left=$((rest_final_limit-SECONDS)) && (( rest_left > 0 )) &&
             bounded_host "$rest_left" xcrun simctl io "$device" screenshot "$paused_rest_target" &&
             rest_left=$((rest_final_limit-SECONDS)) && (( rest_left > 0 )) &&
             bounded_host "$rest_left" python3 Scripts/verify_simulator_shots.py "$paused_rest_target" --single &&
             wind_send_phase "$homeward_folder" "$pid" "$homeward_token" paused-rest-captured &&
             rest_left=$((rest_final_limit-SECONDS)) && (( rest_left > 0 )) &&
             wind_wait_phase "$homeward_folder" "$pid" "$homeward_token" paused-rest-complete "$rest_left" "Actual unchanged paused session return" &&
             (( SECONDS < rest_final_limit )) &&
             capture_phase_receipts "$homeward_folder" "$pid" "$homeward_token" "$OUT/$family-paused-study-rest.receipts" \
               paused-rest-start paused-rest-prepared paused-rest-cancelled paused-rest-ready paused-rest-captured \
               paused-rest-accepted paused-rest-started paused-rest-returned paused-rest-complete; then
            echo "Actual explicit paused-study rest and original paused return verified"
          else
            failures=$((failures+1))
            if [[ -s "$paused_rest_target" ]]; then mv "$paused_rest_target" "${paused_rest_target%.png}-unverified.png"; fi
            local paused_rest_detail="$homeward_folder/diagnostic-paused-rest-rejected"
            if [[ -s "$paused_rest_detail" ]] &&
               [[ "$(head -n 1 "$paused_rest_detail")" == "$pid $homeward_token paused-rest-rejected" ]]; then
              cat "$paused_rest_detail" > "$OUT/$family-paused-study-rest-diagnostic.txt" || true
            fi
          fi
        else
          failures=$((failures+1))
          if [[ -s "$rest_target" ]]; then mv "$rest_target" "${rest_target%.png}-unverified.png"; fi
          capture_rejected_phase_log "$category" "$pid" "$OUT/$family-arrival-rest-diagnostic.log"
        fi
      fi
      if ! refresh_case_log "$category" "$pid" "$OUT/$family-$name.log" 20; then
        echo "Homeward unified-log diagnostic unavailable; exact mounted same-process receipts remain required."
      fi
      if [[ -f "$OUT/$family-$name.log" ]]; then cat "$OUT/$family-$name.log"; fi
    elif [[ "$category" == FocusTicketSmoke && -n "$ticket_token" ]]; then
      if [[ "$ticket_phase_complete" != true ]] ||
         ! capture_phase_receipts "$ticket_folder" "$pid" "$ticket_token" "$OUT/$family-$name.receipts" \
           ticket-entered ticket-saved ticket-stale-confirmation-verified ticket-one-off-verified ticket-fresh-confirmation-verified \
           ticket-task-attribution-verified ticket-started ticket-visible-clock ticket-ready ticket-captured ticket-complete; then
        failures=$((failures+1))
        if [[ -s "$target" ]]; then mv "$target" "$OUT/$family-$name-ticket-unverified.png"; fi
      elif [[ "$family" == iPhone ]]; then
        # The original real ticket11 is archived before another actual
        # stopwatch is allowed to start. No extension of its 100s window.
        local stopwatch_target="$OUT/FocusHaven-iPhone-stopwatch-next.png"
        local stopwatch_left=$((ticket_final_end-SECONDS))
        if (( stopwatch_left>0 )) &&
           wind_send_phase "$ticket_folder" "$pid" "$ticket_token" stopwatch-next-start &&
           stopwatch_left=$((ticket_final_end-SECONDS)) && (( stopwatch_left>0 )) &&
           wind_wait_phase "$ticket_folder" "$pid" "$ticket_token" stopwatch-next-preview-ready "$stopwatch_left" "Actual paused stopwatch and explicit next journey review" &&
           stopwatch_left=$((ticket_final_end-SECONDS)) && (( stopwatch_left>0 )) &&
           bounded_host "$((stopwatch_left<45 ? stopwatch_left : 45))" xcrun simctl io "$device" screenshot "$stopwatch_target" &&
           stopwatch_left=$((ticket_final_end-SECONDS)) && (( stopwatch_left>0 )) &&
           bounded_host "$stopwatch_left" python3 Scripts/verify_simulator_shots.py "$stopwatch_target" --single &&
           (( SECONDS<ticket_final_end )) &&
           wind_send_phase "$ticket_folder" "$pid" "$ticket_token" stopwatch-next-preview-captured &&
           stopwatch_left=$((ticket_final_end-SECONDS)) && (( stopwatch_left>0 )) &&
           wind_wait_phase "$ticket_folder" "$pid" "$ticket_token" stopwatch-next-complete "$stopwatch_left" "Actual exact ready countdown and later explicit departure" &&
           (( SECONDS<ticket_final_end )) &&
           capture_phase_receipts "$ticket_folder" "$pid" "$ticket_token" "$OUT/$family-stopwatch-next.receipts" \
             stopwatch-next-start stopwatch-next-paused stopwatch-next-cancelled stopwatch-next-preview-ready \
             stopwatch-next-preview-captured stopwatch-next-accepted stopwatch-next-prepared stopwatch-next-departed stopwatch-next-complete; then
          echo "Actual paused free-study records retained and next real countdown explicitly prepared and started"
        else
          failures=$((failures+1))
          if [[ -s "$stopwatch_target" ]]; then mv "$stopwatch_target" "${stopwatch_target%.png}-unverified.png"; fi
          capture_independent_diagnostic "$ticket_folder" "$pid" "$ticket_token" "$OUT/$family-stopwatch-next-diagnostic.txt" \
            stopwatch-next-rejected stopwatch-next-pending || true
        fi
      fi
      if ! refresh_case_log "$category" "$pid" "$OUT/$family-$name.log" 20; then
        echo "Ticket unified-log diagnostic unavailable; exact actual native receipts remain required."
      fi
      if [[ -f "$OUT/$family-$name.log" ]]; then cat "$OUT/$family-$name.log"; fi
    elif [[ "$category" == SleepPreparationSmoke && -n "$preparation_token" ]]; then
      # Actual ready Text, draft change/restoration and stale rejection
      # with no cutoff/audio changes, then independent real running focus.
      if [[ "$preparation_phase_complete" != true ]] ||
         ! capture_phase_receipts "$preparation_folder" "$pid" "$preparation_token" "$OUT/$family-$name.receipts" \
           preparation-baseline preparation-ready preparation-captured preparation-stale-values-rejected preparation-restored preparation-complete; then
        failures=$((failures+1))
        if [[ -s "$target" ]]; then mv "$target" "$OUT/$family-$name-preparation-unverified.png"; fi
      elif [[ "$family" == iPhone ]]; then
        # Old actual six prep phases were independently archived. The
        # sleeper cannot consume more than the original 100s remainder.
        local sleeper_target="$OUT/FocusHaven-iPhone-sleep-night-sleeper.png"
        local sleeper_left=$((preparation_final_end-SECONDS))
        if (( sleeper_left>0 )) &&
           wind_send_phase "$preparation_folder" "$pid" "$preparation_token" sleeper-start &&
           sleeper_left=$((preparation_final_end-SECONDS)) && (( sleeper_left>0 )) &&
           wind_wait_phase "$preparation_folder" "$pid" "$preparation_token" sleeper-portrait-ready "$sleeper_left" "Actual active portrait sleeper pane and original sleep controls" &&
           sleeper_left=$((preparation_final_end-SECONDS)) && (( sleeper_left>0 )) &&
           bounded_host "$((sleeper_left<45 ? sleeper_left : 45))" xcrun simctl io "$device" screenshot "$sleeper_target" &&
           sleeper_left=$((preparation_final_end-SECONDS)) && (( sleeper_left>0 )) &&
           bounded_host "$sleeper_left" python3 Scripts/verify_simulator_shots.py "$sleeper_target" --night-sleeper &&
           (( SECONDS<preparation_final_end )) &&
           wind_send_phase "$preparation_folder" "$pid" "$preparation_token" sleeper-portrait-captured &&
           sleeper_left=$((preparation_final_end-SECONDS)) && (( sleeper_left>0 )) &&
           wind_wait_phase "$preparation_folder" "$pid" "$preparation_token" sleeper-complete "$sleeper_left" "Actual landscape decoder, portrait return, explicit Stop and exit" &&
           (( SECONDS<preparation_final_end )) &&
           capture_phase_receipts "$preparation_folder" "$pid" "$preparation_token" "$OUT/$family-night-sleeper.receipts" \
             sleeper-start sleeper-idle-selected sleeper-portrait-ready sleeper-portrait-captured sleeper-portrait-accepted \
             sleeper-landscape-verified sleeper-portrait-returned sleeper-restored sleeper-complete; then
          echo "Actual night sleeper retained the same independent focus and true active sleep and sound through both original orientations"
        else
          failures=$((failures+1))
          if [[ -s "$sleeper_target" ]]; then mv "$sleeper_target" "${sleeper_target%.png}-unverified.png"; fi
          capture_independent_diagnostic "$preparation_folder" "$pid" "$preparation_token" "$OUT/$family-night-sleeper-diagnostic.txt" \
            sleeper-rejected sleeper-cover-pending sleeper-entry-pending || true
        fi
      fi
      if ! refresh_case_log "$category" "$pid" "$OUT/$family-$name.log" 20; then
        echo "Sleep preparation unified-log diagnostic unavailable; exact native receipts remain required."
      fi
      if [[ -f "$OUT/$family-$name.log" ]]; then cat "$OUT/$family-$name.log"; fi
    elif [[ "$category" == FocusStageSmoke && "$name" == immersive-clean && -n "$pure_controls_token" ]]; then
      local focus_receipts=(focus-clean-stage focus-clean-cabin focus-visible-clock focus-covered-clock
        focus-original-ready original-captured focus-original-accepted focus-paused-readout pure-ready pure-captured)
      if [[ "$family" == iPhone ]]; then
        focus_receipts+=(toolbar-stress-layout stress-ready stress-captured focus-stress-accepted
          seat-away-portrait-ready seat-away-portrait-captured seat-away-portrait-accepted seat-away-portrait-restored
          seat-away-landscape-released seat-away-landscape-restored seat-away-portrait-returned seat-away-real-resume-rejected)
      fi
      focus_receipts+=(focus-calm-readout focus-resume-accepted departure-hidden-not-replayed departure-native-once
        glance-portrait-ready glance-portrait-captured glance-portrait-accepted glance-portrait-restored)
      if [[ "$glance_portrait_retried" == true ]]; then
        focus_receipts+=(glance-portrait-retry-request glance-portrait-retry-ready)
      fi
      if [[ "$family" == iPhone ]]; then
        focus_receipts+=(source-rain-portrait source-rain-static-portrait source-rain-landscape
          lamp-portrait-on lamp-portrait-ready lamp-portrait-captured lamp-portrait-accepted lamp-portrait-restored
          glass-portrait-off-ready glass-portrait-off-captured glass-portrait-off-accepted glass-portrait-selected
          glass-portrait-on-ready glass-portrait-on-captured glass-portrait-on-accepted glass-portrait-restored
          glance-landscape-ready glance-landscape-captured glance-landscape-accepted glance-landscape-restored
          lamp-landscape-on lamp-landscape-ready lamp-landscape-captured lamp-landscape-accepted lamp-landscape-restored
          glass-landscape-selected glass-landscape-on-ready glass-landscape-on-captured glass-landscape-on-accepted
          glass-landscape-quiet-released glass-landscape-restored glance-portrait-returned
          destination-only-portrait-ready destination-only-portrait-captured destination-only-portrait-accepted destination-only-portrait-restored
          destination-only-landscape-ready destination-only-landscape-captured destination-only-landscape-accepted destination-only-landscape-restored
          destination-only-pause-restored destination-only-natural-ready destination-only-natural-restored)
        if [[ "$glance_landscape_retried" == true ]]; then
          focus_receipts+=(glance-landscape-retry-request glance-landscape-retry-ready)
        fi
      fi
      focus_receipts+=(departure-still-once-after-glance complete)
      if [[ "$focus_pure_phase_complete" != true ]] ||
         ! capture_phase_receipts "$pure_folder" "$pid" "$pure_controls_token" "$OUT/$family-$name.receipts" "${focus_receipts[@]}"; then
        failures=$((failures+1))
        local rejected
        for rejected in "$target" "$OUT/FocusHaven-$family-focus-pure.png" "$OUT/FocusHaven-$family-focus-pure-large.png" \
          "$OUT/FocusHaven-$family-focus-window-glance.png" "$OUT/FocusHaven-$family-focus-window-glance-landscape.png" \
          "$OUT/FocusHaven-$family-focus-window-glance-lamp.png" "$OUT/FocusHaven-$family-focus-window-glance-landscape-lamp.png" \
          "$glass_clear" "$glass_portrait" "$glass_landscape" "$destination_portrait" "$destination_landscape" "$seat_away"; do
          if [[ -s "$rejected" ]]; then mv "$rejected" "${rejected%.png}-unverified.png"; fi
        done
      elif [[ "$family" == iPhone ]]; then
        local gallery_target="$OUT/FocusHaven-iPhone-focus-gallery-first-look.png"
        local capture_ready_receipts=(gallery-first-look-ready)
        if wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" gallery-first-look-start &&
           wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" gallery-first-look-ready 35 "Actual scene-first gallery" &&
           capture_ready_portrait_host_retry "$pure_folder" "$pid" "$pure_controls_token" gallery-first-look "$gallery_target" 85 &&
           wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" gallery-first-look-captured &&
           wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" gallery-first-look-complete 45 "Actual gallery close" &&
           capture_phase_receipts "$pure_folder" "$pid" "$pure_controls_token" "$OUT/$family-focus-gallery-first-look.receipts" \
             gallery-first-look-start "${capture_ready_receipts[@]}" gallery-first-look-captured gallery-first-look-accepted gallery-first-look-complete; then
          echo "Actual scene-first gallery and original focus/sleep/audio/media verified"
          local artwork_upright="$OUT/FocusHaven-iPhone-focus-gallery-artwork-upright.png"
          local artwork_wide="$OUT/FocusHaven-iPhone-focus-gallery-artwork-wide.png"
          if wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" gallery-artwork-start &&
             wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" gallery-artwork-upright-ready 55 "Actual bundled upright fit" &&
             bounded_host 45 xcrun simctl io "$device" screenshot "$artwork_upright" &&
             python3 Scripts/verify_simulator_shots.py "$artwork_upright" --single &&
             wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" gallery-artwork-upright-captured &&
             wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" gallery-artwork-wide-ready 35 "Actual bundled wide fit" &&
             bounded_host 45 xcrun simctl io "$device" screenshot "$artwork_wide" &&
             python3 Scripts/verify_simulator_shots.py "$artwork_upright" --gallery-artwork-pair "$artwork_wide" &&
             wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" gallery-artwork-wide-captured &&
             wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" gallery-artwork-complete 65 "Actual artwork return and original selection" &&
             capture_phase_receipts "$pure_folder" "$pid" "$pure_controls_token" "$OUT/$family-focus-gallery-artwork.receipts" \
               gallery-artwork-start gallery-artwork-upright-ready gallery-artwork-upright-captured gallery-artwork-upright-accepted \
               gallery-artwork-wide-ready gallery-artwork-wide-captured gallery-artwork-wide-accepted gallery-artwork-returned \
               gallery-artwork-original-selected gallery-artwork-complete; then
            echo "Actual same-owner bundled portrait/wide photography fit and original selection verified"
            local wait_stop="$OUT/FocusHaven-iPhone-focus-window-glance-stopover-wait.png"
            local wait_study="$OUT/FocusHaven-iPhone-focus-window-glance-study-wait.png"
            local route_terminal_limit
            if wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" route-glance-wait-start &&
               wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" route-glance-running 65 "Actual running opted-in route glance" &&
               wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" route-glance-stopover-ready 105 "Actual natural intermediate study receipt without periodic readout" &&
               bounded_host 45 xcrun simctl io "$device" screenshot "$wait_stop" &&
               python3 Scripts/verify_simulator_shots.py "$wait_stop" --single &&
               wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" route-glance-stopover-captured &&
               wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" route-glance-stopover-started 45 "Actual explicit next stop" &&
               wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" route-glance-study-ready 105 "Actual natural stopover and history unchanged" &&
               bounded_host 45 xcrun simctl io "$device" screenshot "$wait_study" &&
               python3 Scripts/verify_simulator_shots.py "$wait_study" --single &&
               wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" route-glance-study-captured &&
               wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" route-glance-study-started 45 "Actual explicit named next study" &&
               route_terminal_limit=$((SECONDS+105)) &&
               wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" route-glance-wait-complete 105 "Actual final arrival restored ordinary controls" &&
               capture_phase_receipts "$pure_folder" "$pid" "$pure_controls_token" "$OUT/$family-route-glance-wait.receipts" \
                 route-glance-wait-start route-glance-running route-glance-stopover-ready route-glance-stopover-captured \
                 route-glance-stopover-accepted route-glance-stopover-started route-glance-study-ready route-glance-study-captured \
                 route-glance-study-accepted route-glance-study-started route-glance-terminal-restored route-glance-wait-complete; then
              echo "Actual natural intermediate route waiting, explicit starts, unchanged stopover history and final restoration verified"
              # The old group above is already independently complete.
              # Use the same absolute host final-arrival budget, never
              # extend it to acquire the new optional window proof.
              local arrival_window_shot="$OUT/FocusHaven-iPhone-focus-arrival-window.png"
              local arrival_window_left=$((route_terminal_limit-SECONDS))
              if (( arrival_window_left > 0 )) &&
                 wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" arrival-window-start &&
                 arrival_window_left=$((route_terminal_limit-SECONDS)) && (( arrival_window_left > 0 )) &&
                 wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" arrival-window-ready "$arrival_window_left" "Actual final arrival window" &&
                 arrival_window_left=$((route_terminal_limit-SECONDS)) && (( arrival_window_left > 0 )) &&
                 bounded_host "$arrival_window_left" xcrun simctl io "$device" screenshot "$arrival_window_shot" &&
                 arrival_window_left=$((route_terminal_limit-SECONDS)) && (( arrival_window_left > 0 )) &&
                 bounded_host "$arrival_window_left" python3 Scripts/verify_simulator_shots.py "$arrival_window_shot" --single &&
                 wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" arrival-window-captured &&
                 arrival_window_left=$((route_terminal_limit-SECONDS)) && (( arrival_window_left > 0 )) &&
                 wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" arrival-window-complete "$arrival_window_left" "Actual final receipt restored" &&
                 (( SECONDS < route_terminal_limit )) &&
                 capture_phase_receipts "$pure_folder" "$pid" "$pure_controls_token" "$OUT/$family-arrival-window.receipts" \
                   arrival-window-start arrival-window-ready arrival-window-captured arrival-window-accepted arrival-window-restored arrival-window-complete; then
                echo "Actual quiet final window and exact original terminal receipt restored"
              else
                failures=$((failures+1))
                if [[ -s "$arrival_window_shot" ]]; then mv "$arrival_window_shot" "${arrival_window_shot%.png}-unverified.png"; fi
                local arrival_window_detail="$pure_folder/diagnostic-arrival-window-rejected"
                if [[ -s "$arrival_window_detail" ]] &&
                   [[ "$(head -n 1 "$arrival_window_detail")" == "$pid $pure_controls_token arrival-window-rejected" ]]; then
                  cat "$arrival_window_detail" > "$OUT/$family-arrival-window-diagnostic.txt" || true
                fi
              fi
            else
              failures=$((failures+1))
              local wait_failed
              for wait_failed in "$wait_stop" "$wait_study"; do
                if [[ -s "$wait_failed" ]]; then mv "$wait_failed" "${wait_failed%.png}-unverified.png"; fi
              done
              bounded_host 20 xcrun simctl io "$device" screenshot "$OUT/$family-route-glance-wait-diagnostic-unverified.png" || true
              capture_rejected_phase_log "$category" "$pid" "$OUT/$family-route-glance-wait-diagnostic.log"
            fi
          else
            failures=$((failures+1))
            local artwork_failed
            for artwork_failed in "$artwork_upright" "$artwork_wide"; do
              if [[ -s "$artwork_failed" ]]; then mv "$artwork_failed" "${artwork_failed%.png}-unverified.png"; fi
            done
            bounded_host 20 xcrun simctl io "$device" screenshot "$OUT/$family-focus-gallery-artwork-diagnostic-unverified.png" || true
            capture_rejected_phase_log "$category" "$pid" "$OUT/$family-focus-gallery-artwork-diagnostic.log"
          fi
        else
          failures=$((failures+1))
          if [[ -s "$gallery_target" ]]; then mv "$gallery_target" "${gallery_target%.png}-unverified.png"; fi
          bounded_host 20 xcrun simctl io "$device" screenshot "$OUT/$family-focus-gallery-first-look-diagnostic-unverified.png" || true
          capture_rejected_phase_log "$category" "$pid" "$OUT/$family-focus-gallery-first-look-diagnostic.log"
        fi
      fi
      if ! refresh_case_log "$category" "$pid" "$OUT/$family-$name.log" 20; then
        echo "Clean focus unified-log diagnostic unavailable; exact actual native receipts remain required."
      fi
      if [[ -f "$OUT/$family-$name.log" ]]; then cat "$OUT/$family-$name.log"; fi
    elif [[ "$category" == SleepWorkspaceSmoke && -n "$pure_controls_token" ]]; then
      # Original readiness/ack checks actual start plus actual mounted
      # exact cutoff receipts, both native players and unchanged focus.
      # pure-ready checks actual hidden dock, stop and calm readout.
      # sleep-stop-accepted follows the real stop and dock restoration.
      local sleep_receipts=(sleep-original-ready original-captured sleep-original-accepted)
      if [[ "$sleep_original_retried" == true ]]; then
        sleep_receipts+=(original-retry-request original-retry-ready)
      fi
      if [[ "$family" == iPhone ]]; then
        sleep_receipts+=(snow-original-ready breathing-both-real-phases breathing-ready breathing-captured breathing-accepted
          breathing-economy-static breathing-pure-hidden breathing-closed-hidden breathing-restored
          snow-bedroom-dynamic-ready snow-bedroom-dynamic-captured
          snow-bedroom-portrait-accepted half-curtain-portrait-dynamic snow-bedroom-landscape-ready snow-bedroom-landscape-captured
          snow-bedroom-landscape-accepted half-curtain-landscape-dynamic snow-bedroom-still-ready snow-bedroom-still-captured
          snow-bedroom-still-accepted half-curtain-portrait-on-ready half-curtain-portrait-on-captured
          half-curtain-portrait-on-accepted half-curtain-portrait-restored
          half-curtain-landscape-off-ready half-curtain-landscape-off-captured half-curtain-landscape-off-accepted
          half-curtain-landscape-on-ready half-curtain-landscape-on-captured half-curtain-landscape-on-accepted half-curtain-landscape-restored
          half-curtain-lights-out-released half-curtain-lights-out-restored
          half-curtain-quiet-released snow-bedroom-quiet-accepted snow-bedroom-complete)
      fi
      sleep_receipts+=(bedside-volume-active-requested bedside-volume-active-editor-task bedside-volume-active-mounted bedside-volume-active-zero bedside-volume-active-restored bedside-volume-active-accepted)
      sleep_receipts+=(closed-eyes-ready closed-eyes-captured closed-eyes-accepted closed-eyes-restored)
      if [[ "$closed_eyes_retried" == true ]]; then
        sleep_receipts+=(closed-eyes-retry-request closed-eyes-retry-ready)
      fi
      if [[ "$family" == iPhone ]]; then
        sleep_receipts+=(lights-out-ready lights-out-captured lights-out-accepted lights-out-restored
          lights-out-from-closed lights-out-closed-restored lights-out-complete
          blackout-appointment-start blackout-appointment-ready blackout-appointment-captured
          blackout-appointment-accepted blackout-appointment-restored blackout-appointment-stop-accepted)
      fi
      sleep_receipts+=(calm-sleep-readout pure-ready pure-captured)
      if [[ "$family" == iPhone ]]; then
        sleep_receipts+=(toolbar-stress-layout stress-ready stress-captured sleep-stress-accepted)
      fi
      sleep_receipts+=(bedside-volume-idle-requested bedside-volume-idle-editor-task bedside-volume-idle-mounted bedside-volume-idle-zero bedside-volume-idle-restored bedside-volume-idle-accepted)
      if [[ "$family" == iPhone ]]; then sleep_receipts+=(sleep-calm-scene-out sleep-calm-scene-restored); fi
      sleep_receipts+=(sleep-stop-accepted sleep-gentle-onset-verified sleep-gentle-onset-attach-verified
        sleep-gentle-onset-stop-verified closed-exception-normal-hidden closed-exception-awaiting
        closed-exception-safety-stop closed-exception-restored)
      if [[ "$family" == iPhone ]]; then
        sleep_receipts+=(untimed-original untimed-idle untimed-playing untimed-captured untimed-accepted
          untimed-stopped untimed-restored untimed-real-cutoff-restored untimed-complete
          ordinary-night-current-prepared-start ordinary-night-untimed-ready ordinary-night-untimed-captured ordinary-night-untimed-accepted
          ordinary-night-idle-restored ordinary-night-held ordinary-night-complete)
      fi
      sleep_receipts+=(complete)
      if [[ "$sleep_original_complete" != true || "$sleep_pure_phase_complete" != true ]] ||
         ! capture_phase_receipts "$pure_folder" "$pid" "$pure_controls_token" "$OUT/$family-$name.receipts" "${sleep_receipts[@]}"; then
        failures=$((failures+1))
        local rejected
        for rejected in "$target" "$OUT/FocusHaven-$family-sleep-pure.png" "$OUT/FocusHaven-$family-sleep-pure-large.png" \
          "$OUT/FocusHaven-$family-sleep-closed-eyes.png" "$OUT/FocusHaven-$family-sleep-lights-out.png" "$OUT/FocusHaven-$family-sleep-lights-out-appointment.png" "$OUT/FocusHaven-$family-sleep-untimed.png" "$OUT/FocusHaven-$family-sleep-ordinary-untimed.png" "$OUT/FocusHaven-$family-sleep-bedroom.png" "$OUT/FocusHaven-$family-sleep-bedroom-landscape.png" \
          "$OUT/FocusHaven-$family-sleep-bedroom-details.png" "$OUT/FocusHaven-$family-sleep-bedroom-still.png" "$OUT/FocusHaven-$family-sleep-bedroom-still-second.png" \
          "$OUT/FocusHaven-$family-sleep-bedroom-curtain.png" "$OUT/FocusHaven-$family-sleep-bedroom-curtain-landscape-clear.png" \
          "$OUT/FocusHaven-$family-sleep-bedroom-curtain-landscape.png" "$breathing_target"; do
          # Keep only independently complete, strictly archived same-PID
          # prior groups. A partial/rejected new group never certifies them.
          case "$rejected" in
            "$target") if [[ "$sleep_original_complete" == true ]]; then continue; fi ;;
            "$breathing_target") if [[ "$sleep_breathing_archived" == true ]]; then continue; fi ;;
            *-sleep-bedroom-details.png) if [[ "$sleep_bedroom_details_archived" == true ]]; then continue; fi ;;
            *-sleep-bedroom*.png) if [[ "$sleep_bedroom_archived" == true ]]; then continue; fi ;;
          esac
          if [[ -s "$rejected" ]]; then mv "$rejected" "${rejected%.png}-unverified.png"; fi
        done
      elif [[ "$family" == iPhone ]]; then
        # Original sleep, untimed and ordinary-night receipts/captures are
        # already archived; this independent black option cannot certify them.
        local untimed_black="$OUT/FocusHaven-iPhone-sleep-untimed-black.png"
        if wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" untimed-black-start &&
           wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" untimed-black-ready 75 "Actual untimed blackout" &&
           bounded_host 45 xcrun simctl io "$device" screenshot "$untimed_black" &&
           python3 Scripts/verify_simulator_shots.py "$untimed_black" --single &&
           wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" untimed-black-captured &&
           wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" untimed-black-complete 155 "Actual restore and new cutoff" &&
           capture_phase_receipts "$pure_folder" "$pid" "$pure_controls_token" "$OUT/$family-sleep-untimed-black.receipts" \
             untimed-black-start untimed-black-ready untimed-black-captured untimed-black-accepted \
             untimed-black-restored untimed-black-stopped untimed-black-restarted untimed-black-real-cutoff untimed-black-complete; then
          echo "Actual untimed blackout media release, original audio and real cutoff override verified"
          # The previously accepted original black case remains valid even
          # if the separate explicit untimed-to-timed action failed.
          if ! capture_phase_receipts "$pure_folder" "$pid" "$pure_controls_token" "$OUT/$family-sleep-untimed-appointment.receipts" \
               untimed-appointment-ready untimed-appointment-closed untimed-appointment-restored untimed-appointment-complete; then
            failures=$((failures+1))
            local appointment_detail="$pure_folder/diagnostic-untimed-appointment-rejected"
            if [[ -s "$appointment_detail" ]] && [[ "$(head -n 1 "$appointment_detail")" == "$pid $pure_controls_token untimed-appointment-rejected" ]]; then
              cat "$appointment_detail" > "$OUT/$family-sleep-untimed-appointment-diagnostic.txt" || true
            fi
          fi
          local sleep_gallery="$OUT/FocusHaven-iPhone-sleep-gallery-first-look.png"
          local sleep_artwork="$OUT/FocusHaven-iPhone-sleep-gallery-artwork.png"
          local sleep_gallery_final_end=0
          if wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" sleep-gallery-start &&
             wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" sleep-gallery-grid-ready 95 "Actual idle sleep visual gallery" &&
             bounded_host 45 xcrun simctl io "$device" screenshot "$sleep_gallery" &&
             python3 Scripts/verify_simulator_shots.py "$sleep_gallery" --single &&
             wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" sleep-gallery-grid-captured &&
             wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" sleep-gallery-art-ready 65 "Actual sleep original static artwork" &&
             bounded_host 45 xcrun simctl io "$device" screenshot "$sleep_artwork" &&
             python3 Scripts/verify_simulator_shots.py "$sleep_artwork" --single &&
             wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" sleep-gallery-art-captured &&
             sleep_gallery_final_end=$((SECONDS+155)) &&
             wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" sleep-gallery-complete 155 "Actual harmless preview/cancel and original idle explicit selection" &&
             capture_phase_receipts "$pure_folder" "$pid" "$pure_controls_token" "$OUT/$family-sleep-gallery.receipts" \
               sleep-gallery-active-refused sleep-gallery-start sleep-gallery-grid-ready sleep-gallery-grid-captured \
               sleep-gallery-grid-accepted sleep-gallery-art-ready sleep-gallery-art-captured sleep-gallery-art-accepted \
               sleep-gallery-cancelled sleep-gallery-chosen sleep-gallery-complete; then
            echo "Actual idle sleep gallery and explicit artwork selection verified without starting audio or changing clocks"
            local active_gallery_target="$OUT/FocusHaven-iPhone-sleep-active-gallery-artwork.png"
            local active_gallery_left=$((sleep_gallery_final_end-SECONDS))
            if (( active_gallery_left>0 )) &&
               wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" active-sleep-gallery-start &&
               active_gallery_left=$((sleep_gallery_final_end-SECONDS)) && (( active_gallery_left>0 )) &&
               wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" active-sleep-gallery-art-ready "$active_gallery_left" "Actual active sleep visual-only artwork" &&
               active_gallery_left=$((sleep_gallery_final_end-SECONDS)) && (( active_gallery_left>0 )) &&
               bounded_host "$((active_gallery_left<45 ? active_gallery_left : 45))" xcrun simctl io "$device" screenshot "$active_gallery_target" &&
               active_gallery_left=$((sleep_gallery_final_end-SECONDS)) && (( active_gallery_left>0 )) &&
               bounded_host "$active_gallery_left" python3 Scripts/verify_simulator_shots.py "$active_gallery_target" --single &&
               wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" active-sleep-gallery-art-captured &&
               active_gallery_left=$((sleep_gallery_final_end-SECONDS)) && (( active_gallery_left>0 )) &&
               wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" active-sleep-gallery-complete "$active_gallery_left" "Actual selected window only with same timed sound" &&
               (( SECONDS<sleep_gallery_final_end )) &&
               capture_phase_receipts "$pure_folder" "$pid" "$pure_controls_token" "$OUT/$family-sleep-active-gallery.receipts" \
                 active-sleep-gallery-start active-sleep-gallery-original active-sleep-gallery-grid active-sleep-gallery-art-ready \
                 active-sleep-gallery-art-captured active-sleep-gallery-art-accepted active-sleep-gallery-visual-selected active-sleep-gallery-complete; then
              echo "Actual active timed gallery retained original sound and selected only the new window"
              # The old eight-phase original has already been archived.
              # A new explicit confirmation is independent and may use only
              # the remaining original post-art deadline, including capture.
              local sitting_target="$OUT/FocusHaven-iPhone-sleep-timed-sitting-confirmation.png"
              local sitting_left=$((sleep_gallery_final_end-SECONDS))
              if (( sitting_left>0 )) &&
                 wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" timed-sitting-start &&
                 sitting_left=$((sleep_gallery_final_end-SECONDS)) && (( sitting_left>0 )) &&
                 wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" timed-sitting-warning-ready "$sitting_left" "Actual timed sitting visible warning" &&
                 sitting_left=$((sleep_gallery_final_end-SECONDS)) && (( sitting_left>0 )) &&
                 bounded_host "$((sitting_left<45 ? sitting_left : 45))" xcrun simctl io "$device" screenshot "$sitting_target" &&
                 sitting_left=$((sleep_gallery_final_end-SECONDS)) && (( sitting_left>0 )) &&
                 bounded_host "$sitting_left" python3 Scripts/verify_simulator_shots.py "$sitting_target" --single &&
                 wind_send_phase "$pure_folder" "$pid" "$pure_controls_token" timed-sitting-warning-captured &&
                 sitting_left=$((sleep_gallery_final_end-SECONDS)) && (( sitting_left>0 )) &&
                 wind_wait_phase "$pure_folder" "$pid" "$pure_controls_token" timed-sitting-complete "$sitting_left" "Actual explicit cutoff removal, retained sound and restored preparation" &&
                 (( SECONDS<sleep_gallery_final_end )) &&
                 capture_phase_receipts "$pure_folder" "$pid" "$pure_controls_token" "$OUT/$family-sleep-timed-sitting.receipts" \
                   timed-sitting-start timed-sitting-kept timed-sitting-warning-ready timed-sitting-warning-captured \
                   timed-sitting-warning-accepted timed-sitting-playing timed-sitting-stopped timed-sitting-complete; then
                echo "Actual explicit timed sitting confirmation, exact continuing pair and original Stop verified"
              else
                failures=$((failures+1))
                if [[ -s "$sitting_target" ]]; then mv "$sitting_target" "${sitting_target%.png}-unverified.png"; fi
                if [[ -s "$pure_folder/failure-detail" ]] &&
                   [[ "$(head -n 1 "$pure_folder/failure-detail")" == "$pid $pure_controls_token failure" ]]; then
                  cat "$pure_folder/failure-detail" > "$OUT/$family-sleep-timed-sitting-diagnostic.txt" || true
                elif [[ -s "$pure_folder/diagnostic-timed-sitting-rejected" ]] &&
                     [[ "$(head -n 1 "$pure_folder/diagnostic-timed-sitting-rejected")" == "$pid $pure_controls_token timed-sitting-rejected" ]]; then
                  cat "$pure_folder/diagnostic-timed-sitting-rejected" > "$OUT/$family-sleep-timed-sitting-diagnostic.txt" || true
                fi
              fi
            else
              failures=$((failures+1))
              if [[ -s "$active_gallery_target" ]]; then mv "$active_gallery_target" "${active_gallery_target%.png}-unverified.png"; fi
              if [[ -s "$pure_folder/failure-detail" ]] &&
                 [[ "$(head -n 1 "$pure_folder/failure-detail")" == "$pid $pure_controls_token failure" ]]; then
                cat "$pure_folder/failure-detail" > "$OUT/$family-sleep-active-gallery-diagnostic.txt" || true
              fi
            fi
          else
            failures=$((failures+1))
            local rejected_gallery
            for rejected_gallery in "$sleep_gallery" "$sleep_artwork"; do
              if [[ -s "$rejected_gallery" ]]; then mv "$rejected_gallery" "${rejected_gallery%.png}-unverified.png"; fi
            done
            bounded_host 20 xcrun simctl io "$device" screenshot "$OUT/$family-sleep-gallery-diagnostic-unverified.png" || true
          fi
        else
          failures=$((failures+1))
          if [[ -s "$untimed_black" ]]; then mv "$untimed_black" "${untimed_black%.png}-unverified.png"; fi
          bounded_host 20 xcrun simctl io "$device" screenshot "$OUT/$family-sleep-untimed-black-diagnostic-unverified.png" || true
          capture_rejected_phase_log "$category" "$pid" "$OUT/$family-sleep-untimed-black-diagnostic.log"
        fi
      fi
      if ! refresh_case_log "$category" "$pid" "$OUT/$family-$name.log" 20; then
        echo "Sleep sanctuary unified-log diagnostic unavailable; exact native receipts remain required."
      fi
      if [[ -f "$OUT/$family-$name.log" ]]; then cat "$OUT/$family-$name.log"; fi
    elif [[ -n "$rain_landscape_token" ]]; then
      if [[ "$landscape_phase_complete" != true || ( "$name" == train-landscape && "$landscape_lighting_complete" != true ) ]]; then
        failures=$((failures+1))
        for rejected in "$target" "$OUT/FocusHaven-$family-$name-night.png"; do
          if [[ -s "$rejected" ]]; then mv "$rejected" "${rejected%.png}-unverified.png"; fi
        done
      fi
      if ! refresh_case_log "$category" "$pid" "$OUT/$family-$name.log" 20; then
        echo "Landscape unified-log diagnostic unavailable; actual native same-player and original geometry receipts remain required."
      fi
      if [[ -f "$OUT/$family-$name.log" ]]; then cat "$OUT/$family-$name.log"; fi
    elif [[ -n "$rain_portrait_token" ]]; then
      # The exact actual native renderer, same PID, geometry-stable pair
      # and acknowledged strict ROI are the standalone gate. The original
      # unified-log marker is still emitted; its flaky query is diagnostic.
      if [[ "$portrait_phase_complete" != true ]]; then
        failures=$((failures+1))
        if [[ -s "$target" ]]; then mv "$target" "$OUT/$family-$name-unverified.png"; fi
        if [[ -s "$OUT/FocusHaven-$family-$name-second.png" ]]; then
          mv "$OUT/FocusHaven-$family-$name-second.png" "$OUT/$family-$name-second-unverified.png"
        fi
      fi
      # Archive concrete same-PID recognition/bounds or refusal even when
      # the later unified log query cannot return. Diagnostics never pass
      # a rejected native pair or replace its actual screenshot receipts.
      local clock_diagnostics="$OUT/$family-$name-clock-diagnostic.log"
      local clock_detail clock_phase
      for clock_phase in clock-pair-verified failure; do
        if [[ "$clock_phase" == failure ]]; then clock_detail="$portrait_folder/failure-detail"
        else clock_detail="$portrait_folder/diagnostic-$clock_phase"; fi
        if [[ -s "$clock_detail" ]] &&
           [[ "$(head -n 1 "$clock_detail")" == "$pid $rain_portrait_token $clock_phase" ]]; then
          cat "$clock_detail" >> "$clock_diagnostics" || true
        fi
      done
      if ! refresh_case_log "$category" "$pid" "$OUT/$family-$name.log" 20; then
        echo "Standalone portrait unified-log diagnostic unavailable; actual renderer pair receipt is independent."
      fi
      if [[ -f "$OUT/$family-$name.log" ]]; then cat "$OUT/$family-$name.log"; fi
    else
      # Every other existing case still requires a fresh successful query
      # and the same exact PID marker. No weakening of those gates.
      local refresh_budget=30
      if [[ "$category" == RainOrientationSmoke || -n "$pure_controls_token" ]]; then refresh_budget=45; fi
      if ! refresh_case_log "$category" "$pid" "$OUT/$family-$name.log" "$refresh_budget"; then
        failures=$((failures+1))
      fi
      if [[ -f "$OUT/$family-$name.log" ]]; then cat "$OUT/$family-$name.log"; fi
      if ! grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -F "$expected"; then failures=$((failures+1)); fi
    fi
    if [[ "$category" == SleepPreparationSmoke && -z "$preparation_token" ]]; then
      if ! grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" |
           grep -F "actual preparation choice updated real ready menu and clock then restored without creating a cutoff or changing sound"; then
        failures=$((failures+1))
      fi
    fi
    if [[ "$category" == RainOrientationSmoke && "$name" == train-portrait ]]; then
      for marker in "train window three-way chooser mounted actual quiet black scene" \
          "train still actual native photo aperture mounted without weather timeline" \
          "train still restored actual dynamic photo weather branch" \
          "train still and dynamic restoration preserved actual focus sleep audio source and other workspace preference"; do
        if ! grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -F "$marker"; then failures=$((failures+1)); fi
      done
    fi
    if [[ -n "$cabin_tone_token" && -z "$rain_landscape_token" ]]; then
      local tone_marker
      if [[ "$name" == train-landscape ]]; then
        tone_marker="cabin night actual landscape material and original native muted player layer unchanged"
      else
        tone_marker="cabin night actual portrait material and native photo weather aperture unchanged"
      fi
      for marker in "$tone_marker" \
          "cabin original scene dim changes actual material without changing exterior identity or independent states" \
          "cabin original lighting restored with same aperture and real focus sleep dual audio"; do
        if ! grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -F "$marker"; then failures=$((failures+1)); fi
      done
    fi
    if [[ "$category" == RainOrientationSmoke && -z "$rain_landscape_token" && ( "$name" == rain-landscape || "$name" == train-landscape ) ]]; then
      for marker in "rain landscape stage clock and primary action are within safe viewport" "rain landscape covered poster render tree removed"; do
        if ! grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -F "$marker"; then failures=$((failures+1)); fi
      done
    fi
    if [[ "$category" == RainOrientationSmoke && -z "$rain_landscape_token" && ( "$name" == train-portrait || "$name" == train-landscape ) ]]; then
      local orientation="${name#train-}"
      for marker in "train ${orientation} aperture mounted with native window geometry" "train ${orientation} exterior receives actual aperture size" \
          "train vertical rail mounted from actual focus journey" "train concise actual station count and next planned stop summary mounted" \
          "train fixture real running multi-station route; independent audio and sleep unchanged"; do
        if ! grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -F "$marker"; then failures=$((failures+1)); fi
      done
      if [[ "$name" == train-landscape ]] &&
         ! (grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -F "train landscape side rail clock and main action separated within viewport"); then
        failures=$((failures+1))
      fi
    fi
    if [[ "$category" == FocusStageSmoke && "$name" == immersive-clean && -z "$pure_controls_token" ]]; then
      for marker in "visible immersive focus readout using real running session" "covered home focus readout has periodic schedule paused" "clean immersive train cabin mounted"; do
        if ! grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -F "$marker"; then failures=$((failures+1)); fi
      done
    fi
    if [[ -n "$pure_controls_token" && "$category" != SleepWorkspaceSmoke &&
          ! ( "$category" == FocusStageSmoke && "$name" == immersive-clean ) ]]; then
      local pure_markers=()
      if [[ "$name" == immersive-clean ]]; then
        pure_markers=("original focus screenshot acknowledged with live dock and same actual running session"
                      "pure focus actual hidden dock and mounted resume reflect exact real pause"
                      "actual paused journey presents distinct pause signal with no running cutoff"
                      "actual pure running focus readout requests one second with continuous motion disabled"
                      "pure focus actual pause and resume kept independent sleep audio scene and restored normal dock")
      else
        pure_markers=("original sleep screenshot acknowledged with actual mounted cutoff and unchanged original two timers and players"
                      "pure sleep actual hidden dock and mounted stop preserve real active cutoff and both players"
                      "actual pure active sleep readout requests one second with continuous motion disabled"
                      "pure sleep actual stop released both players without false completion and retained focus restored normal dock")
      fi
      if [[ "$family" == iPhone ]]; then
        pure_markers+=("actual AX5 constrained toolbar placed all three groups without overlap")
        if [[ "$name" == immersive-clean ]]; then
          pure_markers+=("pure focus AX5 constrained toolbar screenshot acknowledged without changing real paused session")
        else
          pure_markers+=("pure sleep AX5 constrained toolbar screenshot acknowledged without changing real night deadline"
                        "bedroom snow actual original silent player and native window aperture progressed without replacing player"
                        "bedroom portrait actual clock and primary control separated below native window"
                        "bedroom landscape actual native window and separate clock and primary control kept original progressing player"
                        "bedroom snow native still photograph mounted without video or weather timeline"
                        "bedroom snow quiet window removed the actual room and both media branches"
                        "bedroom snow returned to original native full scene with exact focus sleep audio and original visual settings")
        fi
      fi
      for marker in "${pure_markers[@]}"; do
        if ! grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -F "$marker"; then failures=$((failures+1)); fi
      done
    fi
    if [[ "$category" == LocalMovieSmoke ]]; then
      for marker in "actual verified local candidate revoked after shared choice changed then restored; only uncommitted copy removed" \
          "revoked local import kept exact shared selection focus sleep and both original sound players" \
          "actual local movie transaction kept old copy on failure and stale intent then committed verified replacement" \
          "imported movie actual portrait layer displays complete original landscape frame" \
          "imported movie explicit fill covers actual viewport on the same player and layer" \
          "imported movie complete frame restored on the same actual player and layer" \
          "local movie actual cabin complete frame matches native aperture on original player and layer" \
          "local movie cabin explicit fill covers actual aperture on original player and layer" \
          "local movie cabin complete frame restored on original player and layer" \
          "actual local movie cabin cycle kept focus sleep and audio unchanged"; do
        if ! grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -F "$marker"; then failures=$((failures+1)); fi
      done
    fi
    if [[ "$category" == SoundscapeSmoke ]]; then
      for marker in "actual saved rain window restored chosen light amount and cabin without starting playback" \
          "actual saved snow room preference restored; legacy nil preserved choice and external media excluded" \
          "explicit saved room application kept exact actual sleep cutoff both sound players and independent focus" \
          "actual visual-only built-in scene change pinned original followed source; both player identities cutoff and independent focus unchanged; stale owner rejected" \
          "fixture-invoked real audio hold retained pending source and cutoff through visual-only change; no player or resumption created" \
          "actual saved window kept pending original source and real cutoff without recreating either player or applying audio defaults" \
          "actual saved window kept silent prospective source and preferences while restoring bundled room; edited deleted and stale owner rejected" \
          "actual saved window pinned original followed dual players and kept replacement real cutoff; stale schedule rejected and bundled rain restored" \
          "actual favorite only-window action mounted" \
          "actual favorite selective menu mounted with only-nature action available" \
          "explicit saved nature mix crossfaded actual dual sound on existing request; original master cutoff window focus retained and stale owner schedule rejected" \
          "explicit saved nature mix updated actual held source without starting either player or changing cutoff and window" \
          "explicit saved nature mix kept silent future recording only; edited and deleted favorite rejected" \
          "actual saved night preparation changed only next settings and revoked stale draft; active and held cutoff rejected with real audio preserved" \
          "actual mounted selective night preparation applied duration and fade while preserving legacy dim and idle state" \
          "actual original soundscape library remounted with silent preparation after night menu verification" \
          "actual native favorite old and current review cancelled and confirmed exact persisted identity; original sound and timer and library restored" \
          "preset applied without playback"; do
        if ! grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -F "$marker"; then failures=$((failures+1)); fi
      done
    fi
    if [[ "$category" == MixerSmoke ]]; then
      for marker in "mixer ambience utility mounted" "mixer source control prepared distinct silent sources" "mixer sheet mounted with distinct offline sources" "both layers playing" "both layers stopped" "generic output presentation matches actual route during playback" "generic output presentation cleared after playback stopped" \
          "actual source presentation did not infer playback from an alternate visual argument" \
          "stopped source presentation identifies next selection without playback" \
          "actual mixer configured balance distinct from real playing sources with both original players unchanged" \
          "actual mixer pending mix settings remain prospective without resuming either player or changing cutoff" \
          "actual mixer original configuration restored after read-only alternate presentation" \
          "actual mixer sheet mounted current source presentation for both recordings"; do
        if ! grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -F "$marker"; then failures=$((failures+1)); fi
      done
    fi
    if [[ "$category" == QuietWindowSmoke ]]; then
      if [[ "$name" == quiet-focus ]]; then stage=focus; else stage=sleep; fi
      if ! grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -F "$stage scene render tree replaced by black window"; then failures=$((failures+1)); fi
    fi
    if [[ "$category" == FocusTicketSmoke && -z "$ticket_token" ]]; then
      for marker in "ticket saved without changing session or audio" \
        "actual stale departure rejected changed or deleted ticket draft and newer pause without changing independent night" \
        "actual fresh exact confirmed ticket preserved original dual audio and sleep cutoff" \
        "actual task rename completion deletion rejected stale departure; new linked interval kept distinct real old and new records and next explicit unlink" \
        "actual one-time 35 minute departure preserved original real history and independent audio and created no ticket"; do
        if ! grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -F "$marker"; then failures=$((failures+1)); fi
      done
    fi
    if [[ "$category" == ResetProtectionSmoke ]] && ! (grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -F "real countdown started and unconfirmed reset rejected; sleep audio scene unchanged"); then
      failures=$((failures+1))
    fi
    if [[ "$category" == SleepTimelineSmoke ]]; then
      for marker in "actual timeline Text presents current arrangement not recorded history" \
          "actual timeline cutoff row labels the same absolute deadline not a completed event" \
          "night utility opened with real sleep while focus and scene unchanged" \
          "relative start actual cutoff and active stale rejection preserved independent timers and audio" \
          "exact local sleep cutoff committed without rounding or replacing active timer" \
          "actual main clock and dimmer verified all four ordered visual phases before compact utility" \
          "actual positive dim range entered the mounted dimming state without changing cutoff or audio" \
          "actual constant dim range removed periodic dimmer and false time axis event while user enabled choice and dual audio remained" \
          "actual original five-boundary dim timeline restored with exact deadline and original dual audio" \
          "night controls cancel-only removed cutoff and retained both original playing sources" \
          "actual old timed and untimed Stops rejected without disturbing a newer attached cutoff or either original player" \
          "actual active cutoff changed and restored same original departure and dual audio; old requests rejected" \
          "night controls immediate stop released both players without false completion" \
          "night controls retained independent running focus and manual quiet preferences" \
          "actual zero master kept both real players and exact cutoff, mounted playing-at-zero status, and restored original gain setting without new request" \
          "fixture-injected safety cause stopped two actual players and cleared the real cutoff; explanation mounted" \
          "explicit playback cleared old safety explanation with same chosen sound and no new timer" \
          "actual old timed Stop rejected after a new explicit dual audio request" \
          "fixture-injected untimed safety cause mounted explanation without inventing a cancelled timer" \
          "safety-stop fixture finished with independent focus scene and manual quiet unchanged"; do
        if ! grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -F "$marker"; then failures=$((failures+1)); fi
      done
    fi
    if [[ "$category" == ShortcutSmoke && "$name" == protected-shortcut ]]; then
      for marker in "live activity return fixture real sleep cover presented" \
          "live activity return mounted sleep cover matches original exact snapshot" \
          "live activity return navigated to focus after any actual cover dismissal" \
          "live activity return focus stage actually mounted with clear presenter" \
          "live activity return kept actual focus sleep and audio unchanged" \
          "inactive sleep workspace actual deadline signal mounted after focus return"; do
        if ! grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -F "$marker"; then failures=$((failures+1)); fi
      done
    fi
    if [[ "$category" == HomewardSmoke && -z "$homeward_token" ]]; then
      for marker in "terminal homeward action mounted in focus cover" "homeward requested by real terminal receipt; waiting for cover dismissal" "homeward dismissal binding written" "homeward focus cover dismissed before workspace switch"; do
        if ! grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -F "$marker"; then failures=$((failures+1)); fi
      done
      if ! grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -E "SwiftUI cover onDismiss received|UIKit presenter confirmed no focus cover|UIKit dismissal transition completed; presenter clear"; then
        failures=$((failures+1))
      fi
    fi
    if [[ "$category" == MultiRouteSmoke ]]; then
      for marker in "multi-route departed on real deadline" "multi-route deadline registered with foreground ticker" "multi-route waiting at first station; audio and sleep unchanged" \
          "waiting cue saved without changing real progress or audio" "actual waiting-route continuation cue control mounted" \
          "actual completed intermediate station presents explicit waiting for continuation" \
          "actual timed stopover presents calm one second clock with original cutoff" \
          "compact journey glance mounted for actual stop and next study station" \
          "explicit continuation cleared the temporary cue"; do
        if ! grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -F "$marker"; then
          failures=$((failures+1))
        fi
      done
      if ! grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -F "actual stopover deadline label mounted"; then failures=$((failures+1)); fi
      if [[ "$family" == iPhone ]]; then
        for marker in "actual continuation native text input focused in real sheet" \
            "actual continuation native text insertion matched draft binding" \
            "actual continuation draft persisted in native landscape sheet" \
            "actual continuation unsaved draft survived native portrait return" \
            "actual continuation cancelled after portrait return retained original cue focus sleep and both players" \
            "actual early stopover secondary action mounted" \
            "actual early stopover native confirmation presented" \
            "actual confirmed early stopover started next study without changing prior history or independent sleep and audio" \
            "actual shortened stop rail keeps unspent planned portion unfilled"; do
          if ! grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -F "$marker"; then failures=$((failures+1)); fi
        done
      fi
      # Both device families use the real current/next glance while resting.
      # Its same-PID proof is included above; planned rail proportions remain.
    fi
    if [[ "$category" == SleepWorkspaceSmoke && -z "$pure_controls_token" ]] && ! (grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -F "actual sleep cutoff label mounted"); then
      failures=$((failures+1))
    fi
    if [[ "$category" == NightWindowSmoke ]] && ! (grep -F "FocusHaven[$pid:" "$OUT/$family-$name.log" | grep -F "night window scene render tree removed"); then
      failures=$((failures+1))
    fi
  fi
  if [[ "$category" == NightWindowSmoke && "$family" == iPhone && "$name" == night-window-immersive ]]; then
    if wait_for_marker "$category" "$pid" "night window restored this session without changing audio, deadline or manual quiet" "$OUT/night-window-restore.log" 45 &&
       wait_for_marker "$category" "$pid" "night window live scene branch mounted after restore" "$OUT/night-window-restore.log" 15; then
      sleep 2
      bounded_host 45 xcrun simctl io "$device" screenshot "$OUT/FocusHaven-iPhone-night-window-restored.png" || failures=$((failures+1))
    else failures=$((failures+1)); fi
  fi
  xcrun simctl terminate "$device" "$BUNDLE" || true
}
while IFS=$'\t' read -r family device state model; do
  echo "Starting $family simulation ($model)"
  display=""
  if [[ "$state" != Booted ]]; then
    if ! setup_stage boot 240 xcrun simctl boot "$device"; then failures=$((failures+1)); continue; fi
  fi
  if ! setup_stage bootstatus 240 xcrun simctl bootstatus "$device" -b; then
    failures=$((failures+1)); continue
  fi
  setup_stage status-bar 30 xcrun simctl status_bar "$device" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 --batteryState discharging --batteryLevel 100 || true
  # A new installation/device invalidates any earlier resolved directory.
  verified_case_container_cache_device="" verified_case_container_cache_bundle="" verified_case_container_cache_path=""
  if ! setup_stage install 120 xcrun simctl install "$device" "$APP"; then
    failures=$((failures+1)); continue
  fi
  if [[ "${FOCUSHAVEN_RUNNING_SMOKE:-false}" == true ]]; then
    launch="$(setup_stage launch 60 xcrun simctl launch "$device" "$BUNDLE" --preview-running)" || { failures=$((failures+1)); continue; }
  elif [[ "${FOCUSHAVEN_TIMER_SMOKE:-false}" == true ]]; then
    # First validate a normal fresh launch to distinguish preview setup issues.
    baseline="$(setup_stage baseline-launch 60 xcrun simctl launch "$device" "$BUNDLE")" || { failures=$((failures+1)); continue; }
    sleep 8
    baseline_file="$OUT/FocusHaven-$family-baseline.png"
    xcrun simctl io "$device" screenshot "$baseline_file" || { failures=$((failures+1)); }
    xcrun simctl terminate "$device" "$BUNDLE" || true
    launch="$(setup_stage launch 60 xcrun simctl launch "$device" "$BUNDLE" --preview-timer-duration)" || { failures=$((failures+1)); continue; }
  elif [[ "${FOCUSHAVEN_FOCUS_ROUTINE_SMOKE:-false}" == true ]]; then
    launch="$(setup_stage launch 60 xcrun simctl launch "$device" "$BUNDLE" --preview-focus-routine)" || { failures=$((failures+1)); continue; }
  elif [[ "${FOCUSHAVEN_SOUNDSCAPE_SMOKE:-false}" == true ]]; then
    launch="$(setup_stage launch 60 xcrun simctl launch "$device" "$BUNDLE" --preview-soundscapes)" || { failures=$((failures+1)); continue; }
  elif [[ "${FOCUSHAVEN_SLEEP_WORKSPACE_SMOKE:-false}" == true ]]; then
    launch="$(setup_stage launch 60 xcrun simctl launch "$device" "$BUNDLE" --preview-sleep-workspace)" || { failures=$((failures+1)); continue; }
  elif [[ "${FOCUSHAVEN_MIXER_SMOKE:-false}" == true ]]; then
    launch="$(setup_stage launch 60 xcrun simctl launch "$device" "$BUNDLE" --preview-mixer -workspace.mode focus -focus.quietWindow NO -scene.v1 rain -ambient.volume 0.36 -ambient.blendFraction 0.35)" || { failures=$((failures+1)); continue; }
  elif [[ "${FOCUSHAVEN_SLEEP_SMOKE:-false}" == true ]]; then
    launch="$(setup_stage launch 60 xcrun simctl launch "$device" "$BUNDLE" --preview-sleep-settings)" || { failures=$((failures+1)); continue; }
  elif [[ "${FOCUSHAVEN_PLANNER_SMOKE:-false}" == true ]]; then
    launch="$(setup_stage launch 60 xcrun simctl launch "$device" "$BUNDLE" --preview-planner)" || { failures=$((failures+1)); continue; }
  elif [[ "${FOCUSHAVEN_BATCH_SMOKE:-false}" == true ]]; then
    launch="$(setup_stage launch 60 xcrun simctl launch --terminate-running-process "$device" "$BUNDLE" -workspace.mode focus -focus.quietWindow NO -sleep.quietWindow NO)" || { failures=$((failures+1));continue; }
  elif ! launch="$(setup_stage launch 60 xcrun simctl launch "$device" "$BUNDLE")"; then
    failures=$((failures+1)); continue
  fi
  printf '%s\n' "$launch"
  pid="${launch##*: }"
  if [[ "${FOCUSHAVEN_SLEEP_SMOKE:-false}" == true || "${FOCUSHAVEN_TIMER_SMOKE:-false}" == true || "${FOCUSHAVEN_MIXER_SMOKE:-false}" == true || "${FOCUSHAVEN_SOUNDSCAPE_SMOKE:-false}" == true || "${FOCUSHAVEN_FOCUS_ROUTINE_SMOKE:-false}" == true ]]; then sleep 12; else sleep 4; fi
  if [[ "${FOCUSHAVEN_MIXER_SMOKE:-false}" == true ]]; then
    if ! wait_for_marker MixerSmoke "$pid" "mixer sheet verified playback and remains mounted" "$OUT/$family-mixer-smoke.log" 60; then
      failures=$((failures+1))
    fi
    cat "$OUT/$family-mixer-smoke.log"
    for marker in "mixer ambience utility mounted" "mixer source control prepared distinct silent sources" "mixer sheet mounted with distinct offline sources" "both layers playing" "both layers stopped" "generic output presentation matches actual route during playback" "generic output presentation cleared after playback stopped" "mixer sheet verified playback and remains mounted" \
        "actual source presentation did not infer playback from an alternate visual argument" \
        "stopped source presentation identifies next selection without playback" \
        "actual mixer configured balance distinct from real playing sources with both original players unchanged" \
        "actual mixer pending mix settings remain prospective without resuming either player or changing cutoff" \
        "actual mixer original configuration restored after read-only alternate presentation" \
        "actual mixer sheet mounted current source presentation for both recordings"; do
      if ! grep -F "FocusHaven[$pid:" "$OUT/$family-mixer-smoke.log" | grep -F "$marker"; then
        echo "Two-layer mounted playback not verified: $marker"
        failures=$((failures+1))
      fi
    done
  fi
  if [[ "${FOCUSHAVEN_SOUNDSCAPE_SMOKE:-false}" == true ]]; then
    xcrun simctl spawn "$device" log show --last 2m --info --style compact --predicate 'subsystem == "com.focushaven.study" AND category == "SoundscapeSmoke"' > "$OUT/$family-soundscape.log" 2>&1 || true
    cat "$OUT/$family-soundscape.log"
    if ! grep -F 'preset applied without playback' "$OUT/$family-soundscape.log"; then failures=$((failures+1)); fi
  fi
  file="$OUT/FocusHaven-$family.png"
  # Prefer the default display, then the primary display if a foldable has two.
  if ! xcrun simctl io "$device" screenshot "$file" 2>"$OUT/$family-capture.log"; then
    cat "$OUT/$family-capture.log"
    display="$(sed -n 's/.*--display=\([0-9][0-9]*\).* (primary) .*/\1/p' "$OUT/$family-capture.log" | head -1)"
    if [[ -n "$display" ]]; then
      xcrun simctl io "$device" screenshot --display="$display" "$file" || true
    fi
  fi
  # A status-bar-only launch screen is not valid proof of the UI. Allow
  # a bounded warm-up/re-capture before failing the test, never reuse an old image.
  for attempt in 1 2 3; do
    if [[ -s "$file" ]] && python3 Scripts/verify_simulator_shots.py "$file" --single; then break; fi
    echo "Initial UI not ready; retry $attempt"
    sleep 4
    rm -f "$file"
    if [[ -n "${display:-}" ]]; then
      xcrun simctl io "$device" screenshot --display="$display" "$file" || true
    else
      xcrun simctl io "$device" screenshot "$file" || true
    fi
  done
  if [[ ! -s "$file" ]] || ! python3 Scripts/verify_simulator_shots.py "$file" --single; then failures=$((failures+1)); else
    # A host PID from simctl launch should still refer to this app after capture.
    if [[ "$pid" =~ ^[0-9]+$ ]] && ps -p "$pid" -o comm= | grep -F FocusHaven; then
      echo "Verified running $BUNDLE on $model"
    elif xcrun simctl spawn "$device" launchctl list | grep -F "$BUNDLE"; then
      echo "Verified launchctl process"
    else
      echo "Captured screenshot but could not verify process; review manually"
    fi
  fi
  if [[ "${FOCUSHAVEN_RUNNING_SMOKE:-false}" == true ]]; then
    sleep 3
    running="$OUT/FocusHaven-$family-running-second.png"
    if ! xcrun simctl io "$device" screenshot "$running"; then
      if [[ -n "${display:-}" ]]; then xcrun simctl io "$device" screenshot --display="$display" "$running" || true; fi
    fi
    if [[ ! -s "$running" ]]; then failures=$((failures+1)); fi
  fi
  xcrun simctl terminate "$device" "$BUNDLE" || true
  # Capture real immersive views in both simulator families when the layout changes.
  if [[ "${FOCUSHAVEN_IMMERSIVE_SMOKE:-false}" == true ]]; then
    target="$OUT/FocusHaven-$family-immersive.png"
    immersive_args=(--preview-immersive)
    if [[ "${FOCUSHAVEN_SLEEP_WORKSPACE_SMOKE:-false}" == true ]]; then immersive_args=(--preview-sleep-immersive --preview-sleep-running); fi
    if [[ "$family" == iPhone && "${FOCUSHAVEN_SHOWCASE_SMOKE:-false}" == true ]]; then immersive_args+=(--preview-motion-showcase); fi
    if [[ "${FOCUSHAVEN_GALLERY_SMOKE:-false}" == true ]]; then immersive_args+=(--preview-scene-gallery); fi
    if [[ "${FOCUSHAVEN_IMMERSIVE_PLAN_SMOKE:-false}" == true ]]; then immersive_args+=(--preview-immersive-plan); fi
    plan_resize_token=""
    pad_plan_token=""
    plan_receipts_verified=false
    if [[ "$family" == iPhone && "${FOCUSHAVEN_BATCH_SMOKE:-false}" == true ]]; then
      plan_resize_token="$(python3 -c 'import uuid; print(uuid.uuid4())')"
      immersive_args+=(--immersive-plan-resize-token "$plan_resize_token")
    elif [[ "$family" == iPad && "${FOCUSHAVEN_IMMERSIVE_PLAN_SMOKE:-false}" == true ]]; then
      pad_plan_token="$(python3 -c 'import uuid; print(uuid.uuid4())')"
      immersive_args+=(--immersive-pad-plan-proof-token "$pad_plan_token")
    fi
    if [[ "$family" == iPhone && "${FOCUSHAVEN_COMPLETION_SMOKE:-false}" == true ]]; then immersive_args+=(--preview-completion); fi
    if launch="$(xcrun simctl launch "$device" "$BUNDLE" "${immersive_args[@]}")"; then
      scene_pid="${launch##*: }"
      if [[ "${FOCUSHAVEN_GALLERY_SMOKE:-false}" == true || "${FOCUSHAVEN_IMMERSIVE_PLAN_SMOKE:-false}" == true || "${FOCUSHAVEN_SLEEP_WORKSPACE_SMOKE:-false}" == true ]]; then sleep 8; else sleep 4; fi
      if [[ -n "$plan_resize_token" ]]; then
        plan_landscape="$OUT/FocusHaven-iPhone-immersive-plan-landscape.png"
        if [[ "$scene_pid" =~ ^[0-9]+$ ]] &&
           plan_container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
          plan_folder="$plan_container/tmp/immersive-plan-$plan_resize_token"
          if wind_wait_phase "$plan_folder" "$scene_pid" "$plan_resize_token" plan-original-ready 45 "Actual original plan" &&
             bounded_host 45 xcrun simctl io "$device" screenshot "$target" &&
             python3 Scripts/verify_simulator_shots.py "$target" --single &&
             wind_send_phase "$plan_folder" "$scene_pid" "$plan_resize_token" plan-original-captured &&
             wind_wait_phase "$plan_folder" "$scene_pid" "$plan_resize_token" plan-landscape-ready 80 "Actual landscape plan" &&
             bounded_host 45 xcrun simctl io "$device" screenshot "$plan_landscape" &&
             python3 Scripts/verify_simulator_shots.py "$plan_landscape" --single &&
             wind_send_phase "$plan_folder" "$scene_pid" "$plan_resize_token" plan-landscape-captured &&
             wind_wait_phase "$plan_folder" "$scene_pid" "$plan_resize_token" plan-complete 220 "Actual returned portrait plan and quick task" &&
             capture_phase_receipts "$plan_folder" "$scene_pid" "$plan_resize_token" "$OUT/$family-immersive-plan.receipts" \
               plan-shared-checked plan-original-ready plan-original-captured plan-compact-choice \
               plan-landscape-ready plan-landscape-captured plan-pure-restored plan-portrait-closed \
               plan-task-active plan-task-cancel-typed plan-task-cancel-accepted plan-task-save-typed \
               plan-task-save-accepted plan-task-complete plan-complete; then
            plan_receipts_verified=true
          else
            failures=$((failures+1))
            if [[ -s "$target" ]]; then mv "$target" "${target%.png}-unverified.png"; fi
            if [[ -s "$plan_landscape" ]]; then mv "$plan_landscape" "${plan_landscape%.png}-unverified.png"; fi
            capture_rejected_phase_log ImmersivePlanSmoke "$scene_pid" "$OUT/$family-immersive-plan-diagnostic.log"
          fi
        else failures=$((failures+1)); fi
      elif [[ -n "$pad_plan_token" ]]; then
        if ! run_original_pad_plan_proof "$scene_pid" "$pad_plan_token" "$target"; then
          failures=$((failures+1))
          if [[ -s "$target" ]]; then mv "$target" "${target%.png}-unverified.png"; fi
        fi
      else
        # The non-token path still requires the original shared checkoff.
        # Verify before the possibly slow screenshot, not by a stale
        # two-minute query afterwards. A missing marker stays a hard fail.
        if [[ "${FOCUSHAVEN_IMMERSIVE_PLAN_SMOKE:-false}" == true ]] &&
           ! wait_for_marker ImmersivePlanSmoke "$scene_pid" "plan shared task checked" "$OUT/$family-immersive-plan.log" 45; then
          failures=$((failures+1))
        elif ! xcrun simctl io "$device" screenshot "$target"; then
          if [[ -n "${display:-}" ]]; then xcrun simctl io "$device" screenshot --display="$display" "$target" || true; fi
        fi
      fi
      if [[ "${FOCUSHAVEN_SLEEP_WORKSPACE_SMOKE:-false}" == true ]]; then
        xcrun simctl spawn "$device" log show --last 2m --info --style compact --predicate 'subsystem == "com.focushaven.study" AND category == "SleepWorkspaceSmoke"' > "$OUT/$family-sleep-workspace.log" 2>&1 || true
        cat "$OUT/$family-sleep-workspace.log"
        if ! grep -F 'sleep active focus untouched' "$OUT/$family-sleep-workspace.log"; then failures=$((failures+1)); fi
      fi
      if [[ "${FOCUSHAVEN_IMMERSIVE_PLAN_SMOKE:-false}" == true ]]; then
        if [[ -n "$plan_resize_token" ]]; then
          # The original checkoff marker is still emitted at the real
          # original guard; its exact same-launch receipt is now required.
          # Only an already complete, strictly accepted native receipt
          # sequence permits a shorter optional unified-log diagnostic.
          # v2.28.1 spent ~28 wall seconds on this optional failed query.
          plan_diagnostic_budget=20
          if [[ "$plan_receipts_verified" == true ]]; then plan_diagnostic_budget=8; fi
          if ! refresh_case_log ImmersivePlanSmoke "$scene_pid" "$OUT/$family-immersive-plan.log" "$plan_diagnostic_budget"; then
            echo "Actual immersed plan unified-log diagnostic unavailable; strict native receipts remain mandatory."
          fi
          if [[ -f "$OUT/$family-immersive-plan.log" ]]; then cat "$OUT/$family-immersive-plan.log"; fi
        fi
      fi
      scene_pid="${launch##*: }"
      if [[ ! -s "$target" ]] || ! ps -p "$scene_pid" -o comm= | grep -F FocusHaven; then failures=$((failures+1)); fi
      if [[ "${FOCUSHAVEN_RUNNING_SMOKE:-false}" == true ]]; then
        sleep 3
        running="$OUT/FocusHaven-$family-immersive-running-second.png"
        if ! xcrun simctl io "$device" screenshot "$running"; then
          if [[ -n "${display:-}" ]]; then xcrun simctl io "$device" screenshot --display="$display" "$running" || true; fi
        fi
        if [[ ! -s "$running" ]]; then failures=$((failures+1)); fi
      fi
      if [[ "$family" == iPhone && "${FOCUSHAVEN_MOTION_SMOKE:-false}" == true ]]; then
        motion="$OUT/FocusHaven-iPhone-motion.mp4"
        motion_seconds=6
        if [[ "${FOCUSHAVEN_SHOWCASE_SMOKE:-false}" == true || "${FOCUSHAVEN_COMPLETION_SMOKE:-false}" == true ]]; then motion_seconds=13; fi
        if ! record_motion "$motion_seconds" "$motion"; then failures=$((failures+1)); fi
        if [[ "${FOCUSHAVEN_COMPLETION_SMOKE:-false}" == true ]]; then
          after="$OUT/FocusHaven-iPhone-completion-final.png"
          if wait_for_marker CompletionSmoke "$scene_pid" "arrival receipt mounted; kind=countdown focusSeconds=60" "$OUT/completion-smoke.log" 45; then
            xcrun simctl io "$device" screenshot "$after" || true
          fi
          cat "$OUT/completion-smoke.log"
          if [[ ! -s "$after" ]] ||
             ! grep -F "FocusHaven[$scene_pid:" "$OUT/completion-smoke.log" | grep -F 'completion UI state committed; seconds=0' ||
             ! grep -F "FocusHaven[$scene_pid:" "$OUT/completion-smoke.log" | grep -F 'completion halo began' ||
             ! grep -F "FocusHaven[$scene_pid:" "$OUT/completion-smoke.log" | grep -F 'arrival receipt committed; kind=countdown focusSeconds=60 deadlineMatches=true' ||
             ! grep -F "FocusHaven[$scene_pid:" "$OUT/completion-smoke.log" | grep -F 'arrival receipt mounted; kind=countdown focusSeconds=60'; then
            echo "Completion smoke did not verify same-process deadline, halo and receipt"
            # If the UI is blocked, capture host process stacks for diagnosis.
            if [[ "$scene_pid" =~ ^[0-9]+$ ]]; then
              /usr/bin/sample "$scene_pid" 1 1 -file "$OUT/completion-sample.txt" || true
            fi
            failures=$((failures+1))
          fi
        fi
        if [[ -s "$motion" ]] && bounded_host 20 ffprobe -v error -select_streams v:0 -show_entries stream=duration -of csv=p=0 "$motion"; then
          echo "Immersive motion recording captured"
        else
          echo "Immersive motion recording unavailable"
          failures=$((failures+1))
        fi
      fi
      xcrun simctl terminate "$device" "$BUNDLE" || true
    else failures=$((failures+1))
    fi
  fi
  # Optional scene-specific shots use the process argument defaults domain.
  if [[ "$family" == iPhone && "${FOCUSHAVEN_SCENE_SMOKE:-false}" == true ]]; then
    for scene in window snow fireplace creek ocean; do
      target="$OUT/FocusHaven-iPhone-$scene.png"
      scene_args=(-scene.v1 "$scene")
      if [[ "${FOCUSHAVEN_IMMERSIVE_SMOKE:-false}" == true ]]; then scene_args+=(--preview-immersive); fi
      if launch="$(xcrun simctl launch "$device" "$BUNDLE" "${scene_args[@]}")"; then
        echo "$scene $launch"
        # Allow SwiftUI launch/full-screen transition and AVPlayer first frame to settle.
        sleep 7
        if ! xcrun simctl io "$device" screenshot "$target"; then
          if [[ -n "${display:-}" ]]; then xcrun simctl io "$device" screenshot --display="$display" "$target" || true; fi
        fi
        if [[ "${FOCUSHAVEN_MOTION_SMOKE:-false}" == true ]]; then
          sleep 2
          second="$OUT/FocusHaven-iPhone-$scene-motion-frame.png"
          if ! xcrun simctl io "$device" screenshot "$second"; then
            if [[ -n "${display:-}" ]]; then xcrun simctl io "$device" screenshot --display="$display" "$second" || true; fi
          fi
          if [[ ! -s "$second" ]]; then failures=$((failures+1)); fi
        fi
        scene_pid="${launch##*: }"
        if [[ ! -s "$target" ]] || ! ps -p "$scene_pid" -o comm= | grep -F FocusHaven; then
          echo "Scene smoke failed: $scene"
          failures=$((failures+1))
        fi
        xcrun simctl terminate "$device" "$BUNDLE" || true
      else failures=$((failures+1))
      fi
    done
  fi
  if [[ "$family" == iPhone && "${FOCUSHAVEN_HD_SMOKE:-false}" == true ]]; then
    for scene in window creek rain; do
      target="$OUT/FocusHaven-iPhone-HD-$scene.png"
      args=(-scene.v1 "$scene" -appearance.hdScenes YES --preview-immersive)
      if [[ "$scene" == rain ]]; then args+=(-rain.bundledVideo NO); fi
      if launch="$(xcrun simctl launch "$device" "$BUNDLE" "${args[@]}")"; then
        sleep 7
        xcrun simctl io "$device" screenshot "$target" || true
        sleep 2
        second="$OUT/FocusHaven-iPhone-HD-$scene-second.png"
        xcrun simctl io "$device" screenshot "$second" || true
        scene_pid="${launch##*: }"
        if [[ "$scene" == rain ]]; then expected='HD fog photo rendered'; else expected="HD ready: $scene-hd-loop.mp4"; fi
        if [[ ! "$scene_pid" =~ ^[0-9]+$ || ! -s "$target" || ! -s "$second" ]] ||
           ! refresh_case_log HDSceneSmoke "$scene_pid" "$OUT/HD-$scene.log" 45 ||
           ! grep -F "FocusHaven[$scene_pid:" "$OUT/HD-$scene.log" | grep -F "$expected"; then
          echo "HD scene not verified: $scene"; failures=$((failures+1))
        fi
        xcrun simctl terminate "$device" "$BUNDLE" || true
      else failures=$((failures+1))
      fi
    done
  fi
  if [[ "${FOCUSHAVEN_BATCH_SMOKE:-false}" == true ]]; then
    # Real recorded/current trace and complete short route use actual
    # forward wall-clock intervals before the later backdated fixtures.
    if [[ "$family" == iPhone ]]; then
      if ! run_day_trace_case; then failures=$((failures+1)); fi
      if ! run_completed_route_case; then failures=$((failures+1)); fi
      if ! run_local_movie_pair_case; then failures=$((failures+1)); fi
    fi
    # Capture clean immersive and the separate utility opened state.
    batch_capture immersive-clean 6 FocusStageSmoke "clean immersive stage mounted" --preview-immersive --preview-clean-stage --preview-running -appearance.immersivePlan NO -appearance.immersiveDial journey \
      -appearance.trainJourney YES -scene.v1 rain -rain.useVideo NO -rain.useBilibili NO -appearance.photoScenes YES -rain.bundledVideo YES
    batch_capture utility-plan 6 FocusStageSmoke "plan utility opened without changing timer or audio" --preview-planner --preview-utility-plan -workspace.mode focus -focus.quietWindow NO
    batch_capture sleep-home 6 SleepPreparationSmoke "actual sleep preparation preserved independent running focus real idle sleep audio and scene" --preview-sleep-workspace
    batch_capture sleep-sanctuary 8 SleepWorkspaceSmoke "sleep active focus untouched" --preview-sleep-immersive --preview-sleep-running
    batch_capture multi-route 12 MultiRouteSmoke "multi-route explicit stop started; study history unchanged" --preview-multi-route
    # The automatic night window must remove the scene on a real countdown
    # while the manual quiet preference remains disabled.
    if [[ "$family" == iPhone ]]; then
      batch_capture night-window-immersive 12 NightWindowSmoke "night window kept audio, deadlines and scene unchanged" --preview-sleep-immersive --preview-night-window --preview-night-window-restore -sleep.quietWindow NO
    else
      batch_capture night-window-immersive 12 NightWindowSmoke "night window kept audio, deadlines and scene unchanged" --preview-sleep-immersive --preview-night-window -sleep.quietWindow NO
    fi

    if [[ "$family" == iPhone ]]; then
      batch_capture night-window-home 12 NightWindowSmoke "night window kept audio, deadlines and scene unchanged" --preview-night-window -sleep.quietWindow NO
      batch_capture night-timeline 8 SleepTimelineSmoke "night timeline mounted with actual deadline and five ordered boundaries" --preview-night-timeline \
        -workspace.mode sleep -sleep.durationMinutes 15 -sleep.nightWindowLead 5 -ambient.sleepFadeSeconds 30 -ambient.volume 0.36 -ambient.blendFraction 0.35 -sleep.quietWindow NO
      # Real cutoff, black completion curtain and recovery, each bound to
      # a same-process state acknowledgement after its actual verified frame.
      if ! run_wind_down_case; then failures=$((failures+1)); fi
      if ! run_snow_sill_case; then failures=$((failures+1)); fi
      if ! run_pause_cabin_case; then failures=$((failures+1)); fi
      batch_capture soundscapes 7 SoundscapeSmoke "preset applied without playback" --preview-soundscapes
      batch_capture mixer 7 MixerSmoke "mixer sheet verified playback and remains mounted" --preview-mixer \
        -workspace.mode focus -focus.quietWindow NO -scene.v1 rain -ambient.volume 0.36 -ambient.blendFraction 0.35
      if ! run_mixer_audition_case; then failures=$((failures+1)); fi
      if ! run_mixer_stereo_case; then failures=$((failures+1)); fi
      if ! run_mixer_quick_mute_case; then failures=$((failures+1)); fi
      batch_capture focus-routine 6 DepartureBoardSmoke "actual departure goal 25 minute selection and action remained together in the first safe viewport without starting time or audio" --preview-focus-routine
      # Actual deadline regression with short screen recording, never just a mock.
      completion_task_token="$(python3 -c 'import uuid; print(uuid.uuid4())')"
      if completion_launch="$(xcrun simctl launch --terminate-running-process "$device" "$BUNDLE" -scene.v1 rain --preview-immersive --preview-completion --completion-task-token "$completion_task_token" \
        -appearance.trainJourney YES -appearance.hdScenes YES -appearance.economyRendering NO -appearance.photoScenes YES -rain.bundledVideo YES -rain.useVideo NO -rain.useBilibili NO -focus.quietWindow NO -focus.stillScene NO)"; then
        echo "$completion_launch"; completion_pid="${completion_launch##*: }"
        sleep 3
        completion_motion_verified=false
        if record_motion 11 "$OUT/FocusHaven-iPhone-batch-completion.mp4" 4; then completion_motion_verified=true; fi
        original_completion_verified=false
        if wait_for_marker CompletionSmoke "$completion_pid" "arrival receipt mounted; kind=countdown focusSeconds=60" "$OUT/batch-completion.log" 45; then
          if bounded_host 45 xcrun simctl io "$device" screenshot "$OUT/FocusHaven-iPhone-batch-completion-final.png" &&
             python3 Scripts/verify_simulator_shots.py "$OUT/FocusHaven-iPhone-batch-completion-final.png" --single; then
            original_completion_verified=true
          fi
        fi
        cat "$OUT/batch-completion.log"
        if [[ "$completion_motion_verified" != true || "$original_completion_verified" != true || ! -s "$OUT/FocusHaven-iPhone-batch-completion.mp4" || ! -s "$OUT/FocusHaven-iPhone-batch-completion-final.png" ]] ||
           ! grep -F "FocusHaven[$completion_pid:" "$OUT/batch-completion.log" | grep -F "completion UI state committed; seconds=0" ||
           ! grep -F "FocusHaven[$completion_pid:" "$OUT/batch-completion.log" | grep -F "completion halo began" ||
           ! grep -F "FocusHaven[$completion_pid:" "$OUT/batch-completion.log" | grep -F "arrival receipt committed; kind=countdown focusSeconds=60 deadlineMatches=true" ||
           ! grep -F "FocusHaven[$completion_pid:" "$OUT/batch-completion.log" | grep -F "arrival receipt mounted; kind=countdown focusSeconds=60"; then
          failures=$((failures+1))
        elif completion_task_container="$(bounded_host 45 xcrun simctl get_app_container "$device" "$BUNDLE" data)"; then
          # Only the already verified original picture and markers authorize
          # subsequent actual Store mutation fixtures in this same process.
          completion_task_folder="$completion_task_container/tmp/completion-task-$completion_task_token"
          if mkdir -p "$completion_task_folder" &&
             printf '%s %s captured\n' "$completion_pid" "$completion_task_token" > "$completion_task_folder/.captured.tmp" &&
             mv "$completion_task_folder/.captured.tmp" "$completion_task_folder/captured" &&
             wind_wait_phase "$completion_task_folder" "$completion_pid" "$completion_task_token" arrival-ticket-ready 80 "Actual anonymous arrival ticket" &&
             bounded_host 45 xcrun simctl io "$device" screenshot "$OUT/FocusHaven-iPhone-arrival-ticket.png" &&
             python3 Scripts/verify_simulator_shots.py "$OUT/FocusHaven-iPhone-arrival-ticket.png" --single &&
             wind_send_phase "$completion_task_folder" "$completion_pid" "$completion_task_token" arrival-ticket-captured &&
             wind_wait_phase "$completion_task_folder" "$completion_pid" "$completion_task_token" arrival-ticket-closed 40 "Actual anonymous arrival ticket closed" &&
             wind_wait_phase "$completion_task_folder" "$completion_pid" "$completion_task_token" destination-complete 140 "Actual terminal destination" &&
             wind_wait_phase "$completion_task_folder" "$completion_pid" "$completion_task_token" destination-audio-verified 20 "Actual terminal destination" &&
             wind_wait_phase "$completion_task_folder" "$completion_pid" "$completion_task_token" arrival-ticket-complete 20 "Actual anonymous arrival ticket old owner rejection" &&
             capture_phase_receipts "$completion_task_folder" "$completion_pid" "$completion_task_token" "$OUT/batch-arrival-ticket.receipts" \
               arrival-ticket-entry arrival-ticket-ready arrival-ticket-captured arrival-ticket-accepted arrival-ticket-closed arrival-ticket-old-owner-rejected arrival-ticket-complete &&
             capture_phase_receipts "$completion_task_folder" "$completion_pid" "$completion_task_token" "$OUT/batch-destination.receipts" \
               destination-action-mounted captured destination-proceed destination-cover-cleared destination-board-mounted destination-complete destination-audio-verified &&
             wait_for_marker TaskBoundarySmoke "$completion_pid" "task boundary fixture kept exact independent sleep and both original sound players" "$OUT/batch-completion-task-boundary.log" 60 &&
             wind_wait_phase "$completion_task_folder" "$completion_pid" "$completion_task_token" onward-complete 100 "Actual onward focus" &&
             capture_phase_receipts "$completion_task_folder" "$completion_pid" "$completion_task_token" "$OUT/batch-onward.receipts" \
               onward-fixture-prepared onward-menu-mounted onward-proceed onward-complete; then
            extension_previous_markers=true
            for marker in "actual previously mounted normal pause rejected after captured natural arrival without clearing receipt or starting time" \
                "actual captured natural arrival preserved across untouched old settings and stale timing confirmation" \
                "actual unchanged old settings and field-edited rule kept real cutoff; confirmed current timing reset retained real task record and both sounds" \
                "actual stale mode and custom duration rejected changed mode newer pause and natural arrival; fresh confirmation preserved real records and sound" \
                "actual due normal pause reconciled natural cutoff and preserved exact independent sound and record" \
                "actual natural rest cutoff rejected stale skip and fresh explicit rest skip preserved study and sound" \
                "actual early task checkoff split original interval without moving cutoff" \
                "actual due task checkoff and edits preserved original arrival goal and attribution" \
                "task boundary fixture kept exact independent sleep and both original sound players"; do
              if ! grep -F "FocusHaven[$completion_pid:" "$OUT/batch-completion-task-boundary.log" | grep -F "$marker"; then
                failures=$((failures+1))
                extension_previous_markers=false
              fi
            done
            if [[ "$extension_previous_markers" == true ]]; then
              extension_menu="$OUT/FocusHaven-iPhone-focus-extension.png"
              extension_active="$OUT/FocusHaven-iPhone-focus-extension-active.png"
              if ! wind_send_phase "$completion_task_folder" "$completion_pid" "$completion_task_token" extension-start ||
                 ! wind_wait_phase "$completion_task_folder" "$completion_pid" "$completion_task_token" extension-menu-ready 105 "Actual countdown extension confirmation" ||
                 ! bounded_host 45 xcrun simctl io "$device" screenshot "$extension_menu" ||
                 ! python3 Scripts/verify_simulator_shots.py "$extension_menu" --single ||
                 ! wind_send_phase "$completion_task_folder" "$completion_pid" "$completion_task_token" extension-menu-captured ||
                 ! wind_wait_phase "$completion_task_folder" "$completion_pid" "$completion_task_token" extension-active-ready 60 "Actual extended existing clock" ||
                 ! bounded_host 45 xcrun simctl io "$device" screenshot "$extension_active" ||
                 ! python3 Scripts/verify_simulator_shots.py "$extension_active" --single ||
                 ! wind_send_phase "$completion_task_folder" "$completion_pid" "$completion_task_token" extension-active-captured ||
                 ! wind_wait_phase "$completion_task_folder" "$completion_pid" "$completion_task_token" extension-complete 45 "Actual extended clock and subsequent pause" ||
                 ! capture_phase_receipts "$completion_task_folder" "$completion_pid" "$completion_task_token" "$OUT/batch-extension.receipts" \
                    extension-start extension-original extension-cancelled extension-menu-ready extension-menu-captured \
                    extension-confirmed extension-active-ready extension-active-captured extension-paused-rejected extension-complete; then
                failures=$((failures+1))
                for rejected in "$extension_menu" "$extension_active"; do
                  if [[ -s "$rejected" ]]; then mv "$rejected" "${rejected%.png}-unverified.png"; fi
                done
                if [[ -s "$completion_task_folder/failure-detail" ]] &&
                   [[ "$(head -n 1 "$completion_task_folder/failure-detail")" == "$completion_pid $completion_task_token failure" ]]; then
                  cat "$completion_task_folder/failure-detail" > "$OUT/batch-extension-native-failure.log" || true
                fi
                capture_rejected_phase_log TaskBoundarySmoke "$completion_pid" "$OUT/batch-extension-diagnostic.log"
              else
                # The real old arrival video, anonymous ticket, task boundary,
                # onward departure and extension are all archived first.
                arrival_task_shot="$OUT/FocusHaven-iPhone-arrival-task.png"
                # Charge the independent new review to the original 190s
                # arrival-ready wall budget, and the app's original 120s
                # handoff. Never restart either absolute wait.
                arrival_task_ready_limit=$((SECONDS+190))
                paused_adjustment_safe=false
                if wind_send_phase "$completion_task_folder" "$completion_pid" "$completion_task_token" paused-adjustment-start &&
                   wind_wait_phase "$completion_task_folder" "$completion_pid" "$completion_task_token" paused-adjustment-safe 24 "Actual paused adjustment exact safe return"; then
                  paused_adjustment_safe=true
                fi
                if [[ "$paused_adjustment_safe" == true ]] &&
                   verify_paused_adjustment_receipts "$completion_task_folder" "$completion_pid" "$completion_task_token" "$OUT/batch-paused-adjustment.receipts"; then
                  echo "Actual paused adjustment preview, cancel, change, restore and stale rejection verified"
                else
                  failures=$((failures+1))
                  capture_independent_diagnostic "$completion_task_folder" "$completion_pid" "$completion_task_token" "$OUT/batch-paused-adjustment-diagnostic.txt" paused-adjustment-rejected || true
                fi
                arrival_task_ready_left=$((arrival_task_ready_limit-SECONDS))
                if [[ "$paused_adjustment_safe" == true ]] && (( arrival_task_ready_left > 0 )) &&
                   wind_send_phase "$completion_task_folder" "$completion_pid" "$completion_task_token" arrival-task-start &&
                   arrival_task_ready_left=$((arrival_task_ready_limit-SECONDS)) && (( arrival_task_ready_left > 0 )) &&
                   wind_wait_phase "$completion_task_folder" "$completion_pid" "$completion_task_token" arrival-task-ready "$arrival_task_ready_left" "Actual naturally arrived linked task" &&
                   bounded_host 45 xcrun simctl io "$device" screenshot "$arrival_task_shot" &&
                   python3 Scripts/verify_simulator_shots.py "$arrival_task_shot" --single &&
                   wind_send_phase "$completion_task_folder" "$completion_pid" "$completion_task_token" arrival-task-captured &&
                   wind_wait_phase "$completion_task_folder" "$completion_pid" "$completion_task_token" arrival-task-complete 120 "Actual explicit task checkoff and retained receipt" &&
                   capture_phase_receipts "$completion_task_folder" "$completion_pid" "$completion_task_token" "$OUT/batch-arrival-task.receipts" \
                     arrival-task-start arrival-task-running arrival-task-renamed-rejected arrival-task-ready arrival-task-captured \
                     arrival-task-accepted arrival-task-checked arrival-task-receipt-retained arrival-task-complete; then
                  echo "Actual one natural arrival and explicit single linked task checkoff verified"
                  # The new real approach proof belongs to that same
                  # existing natural minute, not the seeded short video.
                  # Keep the independently completed old gate on failure.
                  if ! capture_phase_receipts "$completion_task_folder" "$completion_pid" "$completion_task_token" "$OUT/batch-arrival-approach.receipts" \
                    approach-ordinary approach-lit approach-terminal; then
                    failures=$((failures+1))
                    approach_detail="$completion_task_folder/diagnostic-approach-rejected"
                    if [[ -s "$approach_detail" ]] && [[ "$(head -n 1 "$approach_detail")" == "$completion_pid $completion_task_token approach-rejected" ]]; then
                      cat "$approach_detail" > "$OUT/batch-arrival-approach-diagnostic.txt" || true
                    fi
                  fi
                else
                  failures=$((failures+1))
                  if [[ -s "$arrival_task_shot" ]]; then mv "$arrival_task_shot" "${arrival_task_shot%.png}-unverified.png"; fi
                  bounded_host 20 xcrun simctl io "$device" screenshot "$OUT/iPhone-arrival-task-diagnostic-unverified.png" || true
                  capture_rejected_phase_log TaskBoundarySmoke "$completion_pid" "$OUT/batch-arrival-task-diagnostic.log"
                fi
              fi
            fi
          else
            # The separate ticket image is canonical only if its entire
            # actual same-process action/capture/close/stale-owner proof passed.
            if [[ ! -s "$OUT/batch-arrival-ticket.receipts" && -f "$OUT/FocusHaven-iPhone-arrival-ticket.png" ]]; then
              mv "$OUT/FocusHaven-iPhone-arrival-ticket.png" "$OUT/iPhone-arrival-ticket-unverified.png"
            fi
            failures=$((failures+1))
          fi
        else failures=$((failures+1)); fi
        xcrun simctl terminate "$device" "$BUNDLE" || true
      else failures=$((failures+1)); fi
      batch_capture homeward 8 HomewardSmoke "homeward sleep workspace mounted; focus, active sleep deadline, audio and scene unchanged" \
        --preview-immersive --preview-completion --preview-homeward --preview-arrival-rest -focus.quietWindow NO -sleep.quietWindow NO -sleep.nightWindowLead 0 \
        -scene.v1 rain -rain.useVideo NO -rain.useBilibili NO
      batch_capture focus-routine-running 8 FocusRoutineSmoke "deep focus routine started; journey goal verified" --preview-focus-routine-run
      # Actual AVPlayer readiness for every newly encoded standard HEVC scene.
      for scene in window snow ocean fireplace; do
        if [[ "$scene" == window ]]; then
          batch_capture standard-window 8 StandardVideoSmoke "Standard video ready: window-live-loop.mp4" --preview-immersive --preview-rain-pane \
            -workspace.mode focus -scene.v1 window -appearance.hdScenes NO -appearance.liveSceneVideos YES -appearance.photoScenes YES \
            -appearance.trainJourney YES -appearance.economyRendering NO -focus.quietWindow NO -rain.useVideo NO -rain.useBilibili NO
        elif [[ "$scene" == ocean ]]; then
          # Mutable quiet is seeded in the real app, not locked to an
          # argument-domain override during the later native quiet test.
          batch_capture standard-ocean 8 StandardVideoSmoke "Standard video ready: ocean-live-loop.mp4" --preview-immersive --preview-coastal-window \
            -scene.v1 ocean -appearance.hdScenes NO -appearance.liveSceneVideos YES -appearance.photoScenes YES \
            -appearance.trainJourney YES -appearance.economyRendering NO -rain.useVideo NO -rain.useBilibili NO
        elif [[ "$scene" == snow ]]; then
          # Real standard source is archived first. Mutable quiet uses the
          # same existing Debug preference seed, not a locked argument.
          batch_capture standard-snow 8 StandardVideoSmoke "Standard video ready: snow-live-loop.mp4" --preview-immersive --preview-snow-train-window \
            -workspace.mode focus -scene.v1 snow -appearance.hdScenes NO -appearance.liveSceneVideos YES -appearance.photoScenes YES \
            -appearance.trainJourney YES -appearance.economyRendering NO -rain.useVideo NO -rain.useBilibili NO
        else
          # Independent actual standard-video case, even if the earlier
          # economy-mode fixture rejected a strict later phase.
          batch_capture "standard-$scene" 8 StandardVideoSmoke "Standard video ready: $scene-live-loop.mp4" --preview-immersive \
            -workspace.mode focus -scene.v1 "$scene" -appearance.hdScenes NO -appearance.liveSceneVideos YES -appearance.photoScenes YES \
            -appearance.economyRendering NO -focus.quietWindow NO -rain.useVideo NO -rain.useBilibili NO
        fi
      done
      batch_capture reset-protection 6 ResetProtectionSmoke "protected reset confirmation actually presented without confirming reset" --preview-reset-protection -workspace.mode focus -focus.quietWindow NO
      batch_capture quiet-focus 7 QuietWindowSmoke "focus quiet window preserves timer, audio and selection" --preview-quiet-focus
      batch_capture quiet-sleep 7 QuietWindowSmoke "sleep quiet window preserves timer, audio and selection" --preview-quiet-sleep
      batch_capture focus-ticket 10 FocusTicketSmoke "custom ticket started with real countdown and private goal" --preview-focus-ticket-run
      batch_capture quick-shortcut 10 ShortcutSmoke "shortcut started 25 minute focus without changing sound or sleep" --preview-quick-shortcut
      batch_capture protected-shortcut 10 ShortcutSmoke "shortcut kept existing journey and audio unchanged" --preview-protected-shortcut --preview-live-activity-return -appearance.liveActivity YES
      # Ask UIKit to rotate the real window. Capture the resulting native
      # pixels and actual selected media, never a rotated/postprocessed image.
      # Preserve the original edge-to-edge direction and weather gate with
      # the new optional cabin explicitly off. Then separately verify the real
      # framed scene; the two modes cannot substitute for one another.
      batch_capture rain-landscape 8 RainOrientationSmoke "rain landscape video first frame ready" --preview-rain-landscape \
        -workspace.mode focus -scene.v1 rain -rain.bundledVideo YES -rain.useVideo NO -rain.useBilibili NO -appearance.photoScenes YES -appearance.economyRendering NO -focus.quietWindow NO -appearance.trainJourney NO
      batch_capture rain-portrait 8 RainOrientationSmoke "rain portrait native photo and weather branch mounted" --preview-rain-portrait \
        -workspace.mode focus -scene.v1 rain -rain.bundledVideo YES -rain.useVideo NO -rain.useBilibili NO -appearance.photoScenes YES -appearance.economyRendering NO -focus.quietWindow NO -appearance.trainJourney NO
      batch_capture train-landscape 8 RainOrientationSmoke "rain landscape video first frame ready" --preview-rain-landscape --preview-train-window \
        -workspace.mode focus -scene.v1 rain -rain.bundledVideo YES -rain.useVideo NO -rain.useBilibili NO -appearance.photoScenes YES -appearance.economyRendering NO -focus.quietWindow NO -appearance.trainJourney YES -appearance.immersiveDial journey
      batch_capture train-portrait 8 RainOrientationSmoke "rain portrait native photo and weather branch mounted" --preview-rain-portrait --preview-train-window \
        -workspace.mode focus -scene.v1 rain -rain.bundledVideo YES -rain.useVideo NO -rain.useBilibili NO -appearance.photoScenes YES -appearance.economyRendering NO -appearance.trainJourney YES -appearance.immersiveDial journey
      # The real imported fixture uses the already authorized silent bundled
      # landscape source locally, not a downloaded or substitute screenshot.
      batch_capture local-movie-fit 8 LocalMovieSmoke "actual local movie framing cycle kept focus sleep and audio unchanged" --preview-local-movie-fit \
        -workspace.mode focus -scene.v1 rain -rain.useBilibili NO -appearance.economyRendering NO -appearance.trainJourney YES
    fi
  fi
  if [[ "$state" != Booted ]]; then xcrun simctl shutdown "$device" || true; fi
done < "$OUT/targets.tsv"
# Require all batch screenshots, including both device families and the
# active/dismissed wind-down states, not merely whatever PNGs happened to exist.
verify_args=("$OUT")
if [[ "${FOCUSHAVEN_BATCH_SMOKE:-false}" == true ]]; then verify_args+=(--batch); fi
if [[ -n "${FOCUSHAVEN_DEVICE_FAMILY:-}" ]]; then verify_args+=(--family "$FOCUSHAVEN_DEVICE_FAMILY"); fi
python3 Scripts/verify_simulator_shots.py "${verify_args[@]}" || failures=$((failures+1))
echo "Simulator smoke finished with $failures capture/setup failures."
[[ "$failures" == 0 ]]
