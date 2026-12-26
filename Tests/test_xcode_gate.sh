#!/usr/bin/env bash
# Command-stub tests: verify script behavior without claiming installed SDK.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cat > "$tmp/xcodebuild" <<'STUB'
#!/usr/bin/env bash
[[ "$1" == "-version" ]] || exit 3
printf 'Xcode %s\n' "${MOCK_XCODE:-27.1}"
sleep 0.01
printf 'Build version 27A9275\n'
STUB
cat > "$tmp/xcrun" <<'STUB'
#!/usr/bin/env bash
[[ "$1" == "--sdk" && ( "$2" == "iphoneos" || "$2" == "iphonesimulator" ) && "$3" == "--show-sdk-version" ]] || exit 3
printf '%s\n' "${MOCK_SDK:-27.1}"
STUB
chmod +x "$tmp/xcodebuild" "$tmp/xcrun"
export PATH="$tmp:$PATH"
MOCK_XCODE=27.1 MOCK_SDK=27.1 bash Scripts/require-xcode27.sh iphoneos
MOCK_XCODE=27 MOCK_SDK=27 bash Scripts/require-xcode27.sh iphonesimulator
if MOCK_XCODE=26.4 MOCK_SDK=27.1 bash Scripts/require-xcode27.sh iphoneos; then exit 1; fi
if MOCK_XCODE=27.1 MOCK_SDK=26.4 bash Scripts/require-xcode27.sh iphonesimulator; then exit 1; fi
echo "Xcode 27 captured-output gate tests passed"
