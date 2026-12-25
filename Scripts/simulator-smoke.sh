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
                matches.append((rev, 'Pro' in d['name'], '13-inch' in d['name'], d['name'], d['udid'], d['state']))
    if matches:
        _,_,_,name,udid,state=max(matches)
        print(family,udid,state,name,sep='\t')
PY
[[ -s "$OUT/targets.tsv" ]] || { echo "No available iOS 27 simulator"; exit 1; }
while IFS=$'\t' read -r family device state model; do
  echo "Starting $family simulation ($model)"
  if [[ "$state" != Booted ]]; then xcrun simctl boot "$device"; fi
  xcrun simctl bootstatus "$device" -b
  xcrun simctl status_bar "$device" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 --batteryState unplugged --batteryLevel 100 || true
  xcrun simctl install "$device" "$APP"
  xcrun simctl launch "$device" "$BUNDLE"
  # Allow SwiftUI first presentation and the scene's initial display.
  sleep 4
  xcrun simctl io "$device" screenshot "$OUT/FocusHaven-$family.png"
  test -s "$OUT/FocusHaven-$family.png"
  # Confirm the app's foreground process is present following capture.
  xcrun simctl spawn "$device" launchctl list | grep -F "$BUNDLE" || {
     echo "Could not confirm app process via launchctl after screenshot"; exit 1;
  }
  xcrun simctl terminate "$device" "$BUNDLE" || true
  if [[ "$state" != Booted ]]; then xcrun simctl shutdown "$device" || true; fi
done < "$OUT/targets.tsv"
echo "Simulator smoke completed."
