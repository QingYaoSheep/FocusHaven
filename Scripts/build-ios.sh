#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
xcodebuild -version
if ! xcodebuild -version | head -n 1 | grep -Eq '^Xcode 27([.]|$)'; then
  echo 'ERROR: Xcode 27 is required; refusing to build with older SDK' >&2
  exit 1
fi
sdk="$(xcrun --sdk iphoneos --show-sdk-version)"
[[ "$sdk" == 27.* || "$sdk" == 27 ]] || { echo "ERROR: iOS 27 SDK required (found $sdk)" >&2; exit 1; }
mkdir -p build
bash Scripts/check-core.sh
xcodebuild -project FocusHaven.xcodeproj -scheme FocusHaven -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build
test -f build/DerivedData/Build/Products/Release-iphoneos/FocusHaven.app/PlugIns/FocusHavenWidgets.appex/Info.plist
rm -rf build/Payload
mkdir -p build/Payload
ditto build/DerivedData/Build/Products/Release-iphoneos/FocusHaven.app build/Payload/FocusHaven.app
rm -f build/FocusHaven-unsigned.ipa
(cd build && zip -qry FocusHaven-unsigned.ipa Payload)
unzip -t build/FocusHaven-unsigned.ipa
python3 - <<'SIZEPY'
from pathlib import Path
from collections import defaultdict
import json
totals=defaultdict(int)
for file in Path("App/Resources").rglob("*"):
    if file.is_file(): totals[file.suffix.lower()]+=file.stat().st_size
report={"ipa_bytes":Path("build/FocusHaven-unsigned.ipa").stat().st_size,
        "resource_bytes":sum(totals.values()),"resource_bytes_by_extension":dict(sorted(totals.items()))}
print("FocusHaven resource budget:",json.dumps(report,sort_keys=True))
SIZEPY
echo 'Unsigned IPA built. It must be signed before installing on a device.'
