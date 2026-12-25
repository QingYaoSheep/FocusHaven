#!/usr/bin/env bash
# Actual iOS 27 simulator launch and screenshots, not a fabricated mockup.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="$PWD/build/simulator-shots"
mkdir -p "$OUT"
exec > >(tee "$OUT/smoke.log") 2>&1
xcodebuild -version
xcodebuild -version | head -1 | grep -Eq '^Xcode 27([.]|$)' || { echo "Xcode 27 required"; exit 1; }
sdk="$(xcrun --sdk iphonesimulator --show-sdk-version)"
[[ "$sdk" == 27.* || "$sdk" == 27 ]] || { echo "iOS 27 simulator SDK required"; exit 1; }
xcodebuild -project FocusHaven.xcodeproj -scheme FocusHaven -configuration Debug \
  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build/SimulatorDerivedData CODE_SIGNING_ALLOWED=NO build
APP="$PWD/build/SimulatorDerivedData/Build/Products/Debug-iphonesimulator/FocusHaven.app"
[[ -d "$APP" ]]
BUNDLE="com.focushaven.study"
xcrun simctl list devices available -j > "$OUT/available.json"
python3 - "$OUT/available.json" > "$OUT/targets.tsv" <<'PY'
import json, re, sys
data=json.load(open(sys.argv[1]))
for family in ('iPhone','iPad'):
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
while IFS=$'\t' read -r family device state model; do
  echo "Starting $family simulation ($model)"
  if [[ "$state" != Booted ]]; then
    if ! xcrun simctl boot "$device"; then failures=$((failures+1)); continue; fi
  fi
  if ! xcrun simctl bootstatus "$device" -b; then
    failures=$((failures+1)); continue
  fi
  xcrun simctl status_bar "$device" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 --batteryState discharging --batteryLevel 100 || true
  if ! xcrun simctl install "$device" "$APP"; then
    failures=$((failures+1)); continue
  fi
  if [[ "${FOCUSHAVEN_RUNNING_SMOKE:-false}" == true ]]; then
    launch="$(xcrun simctl launch "$device" "$BUNDLE" --preview-running)" || { failures=$((failures+1)); continue; }
  elif [[ "${FOCUSHAVEN_TIMER_SMOKE:-false}" == true ]]; then
    # First validate a normal fresh launch to distinguish preview setup issues.
    baseline="$(xcrun simctl launch "$device" "$BUNDLE")" || { failures=$((failures+1)); continue; }
    sleep 8
    baseline_file="$OUT/FocusHaven-$family-baseline.png"
    xcrun simctl io "$device" screenshot "$baseline_file" || { failures=$((failures+1)); }
    xcrun simctl terminate "$device" "$BUNDLE" || true
    launch="$(xcrun simctl launch "$device" "$BUNDLE" --preview-timer-duration)" || { failures=$((failures+1)); continue; }
  elif [[ "${FOCUSHAVEN_MIXER_SMOKE:-false}" == true ]]; then
    launch="$(xcrun simctl launch "$device" "$BUNDLE" --preview-mixer)" || { failures=$((failures+1)); continue; }
  elif [[ "${FOCUSHAVEN_SLEEP_SMOKE:-false}" == true ]]; then
    launch="$(xcrun simctl launch "$device" "$BUNDLE" --preview-sleep-settings)" || { failures=$((failures+1)); continue; }
  elif [[ "${FOCUSHAVEN_PLANNER_SMOKE:-false}" == true ]]; then
    launch="$(xcrun simctl launch "$device" "$BUNDLE" --preview-planner)" || { failures=$((failures+1)); continue; }
  elif ! launch="$(xcrun simctl launch "$device" "$BUNDLE")"; then
    failures=$((failures+1)); continue
  fi
  printf '%s\n' "$launch"
  pid="${launch##*: }"
  if [[ "${FOCUSHAVEN_SLEEP_SMOKE:-false}" == true || "${FOCUSHAVEN_TIMER_SMOKE:-false}" == true || "${FOCUSHAVEN_MIXER_SMOKE:-false}" == true ]]; then sleep 12; else sleep 4; fi
  if [[ "${FOCUSHAVEN_MIXER_SMOKE:-false}" == true ]]; then
    xcrun simctl spawn "$device" log show --last 2m --info --style compact --predicate 'subsystem == "com.focushaven.study" AND category == "MixerSmoke"' > "$OUT/$family-mixer-smoke.log" 2>&1 || true
    cat "$OUT/$family-mixer-smoke.log"
    if ! grep -F 'both layers playing' "$OUT/$family-mixer-smoke.log" || ! grep -F 'both layers stopped' "$OUT/$family-mixer-smoke.log"; then
      echo "Two-layer playback not verified"
      failures=$((failures+1))
    fi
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
  if [[ ! -s "$file" ]]; then failures=$((failures+1)); else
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
    if [[ "$family" == iPhone && "${FOCUSHAVEN_SHOWCASE_SMOKE:-false}" == true ]]; then immersive_args+=(--preview-motion-showcase); fi
    if [[ "${FOCUSHAVEN_GALLERY_SMOKE:-false}" == true ]]; then immersive_args+=(--preview-scene-gallery); fi
    if [[ "${FOCUSHAVEN_IMMERSIVE_PLAN_SMOKE:-false}" == true ]]; then immersive_args+=(--preview-immersive-plan); fi
    if [[ "$family" == iPhone && "${FOCUSHAVEN_COMPLETION_SMOKE:-false}" == true ]]; then immersive_args+=(--preview-completion); fi
    if launch="$(xcrun simctl launch "$device" "$BUNDLE" "${immersive_args[@]}")"; then
      if [[ "${FOCUSHAVEN_GALLERY_SMOKE:-false}" == true || "${FOCUSHAVEN_IMMERSIVE_PLAN_SMOKE:-false}" == true ]]; then sleep 8; else sleep 4; fi
      if ! xcrun simctl io "$device" screenshot "$target"; then
        if [[ -n "${display:-}" ]]; then xcrun simctl io "$device" screenshot --display="$display" "$target" || true; fi
      fi
      if [[ "${FOCUSHAVEN_IMMERSIVE_PLAN_SMOKE:-false}" == true ]]; then
        xcrun simctl spawn "$device" log show --last 2m --info --style compact --predicate 'subsystem == "com.focushaven.study" AND category == "ImmersivePlanSmoke"' > "$OUT/$family-immersive-plan.log" 2>&1 || true
        cat "$OUT/$family-immersive-plan.log"
        if ! grep -F 'plan shared task checked' "$OUT/$family-immersive-plan.log"; then failures=$((failures+1)); fi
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
        xcrun simctl io "$device" recordVideo --codec=h264 --force "$motion" &
        recorder=$!
        if [[ "${FOCUSHAVEN_SHOWCASE_SMOKE:-false}" == true || "${FOCUSHAVEN_COMPLETION_SMOKE:-false}" == true ]]; then sleep 13; else sleep 6; fi
        kill -INT "$recorder" 2>/dev/null || true
        wait "$recorder" || true
        if [[ "${FOCUSHAVEN_COMPLETION_SMOKE:-false}" == true ]]; then
          after="$OUT/FocusHaven-iPhone-completion-final.png"
          xcrun simctl io "$device" screenshot "$after" || true
          xcrun simctl spawn "$device" log show --last 2m --info --style compact --predicate 'subsystem == "com.focushaven.study" AND category == "CompletionSmoke"' > "$OUT/completion-smoke.log" 2>&1 || true
          cat "$OUT/completion-smoke.log"
          if [[ ! -s "$after" ]] || ! grep -F 'completion UI state committed' "$OUT/completion-smoke.log" || ! grep -F 'completion halo began' "$OUT/completion-smoke.log"; then
            echo "Completion smoke did not verify deadline and halo"
            # If the UI is blocked, capture host process stacks for diagnosis.
            if [[ "$scene_pid" =~ ^[0-9]+$ ]]; then
              /usr/bin/sample "$scene_pid" 1 1 -file "$OUT/completion-sample.txt" || true
            fi
            failures=$((failures+1))
          fi
        fi
        if [[ -s "$motion" ]] && ffprobe -v error -select_streams v:0 -show_entries stream=duration -of csv=p=0 "$motion"; then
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
        xcrun simctl spawn "$device" log show --last 1m --info --style compact --predicate 'subsystem == "com.focushaven.study" AND category == "HDSceneSmoke"' > "$OUT/HD-$scene.log" 2>&1 || true
        cat "$OUT/HD-$scene.log"
        if [[ "$scene" == rain ]]; then expected='HD fog photo rendered'; else expected="HD ready: $scene-hd-loop.mp4"; fi
        if [[ ! -s "$target" || ! -s "$second" ]] || ! grep -F "$expected" "$OUT/HD-$scene.log"; then
          echo "HD scene not verified: $scene"; failures=$((failures+1))
        fi
        xcrun simctl terminate "$device" "$BUNDLE" || true
      else failures=$((failures+1))
      fi
    done
  fi
  if [[ "$state" != Booted ]]; then xcrun simctl shutdown "$device" || true; fi
done < "$OUT/targets.tsv"
# Check the screenshots really contain varied pixels rather than blank screens.
python3 - "$OUT" <<'PYVERIFY'
from pathlib import Path
from PIL import Image, ImageStat
p=Path(__import__('sys').argv[1])
for target in sorted(p.glob('FocusHaven-*.png')):
    kind=target.stem
    if not target.exists():
        print(f'{kind}: screenshot unavailable')
        continue
    im=Image.open(target).convert('RGB')
    assert min(im.size) > 500, (kind, im.size)
    assert max(ImageStat.Stat(im).stddev) > 8, f'{kind}: blank or low-information capture'
    print(f'{kind}: {im.size}, screenshot written')
PYVERIFY
echo "Simulator smoke finished with $failures capture/setup failures."
[[ "$failures" == 0 ]]
