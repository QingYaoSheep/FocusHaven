#!/usr/bin/env bash
# Capture full output: head may close stdout early and abort xcodebuild.
set -euo pipefail
sdk_name="${1:-iphoneos}"
version="$(xcodebuild -version)"
printf '%s\n' "$version"
first_line="${version%%$'\n'*}"
if [[ ! "$first_line" =~ ^Xcode[[:space:]]27($|\.) ]]; then
  echo "ERROR: Xcode 27 is required; refusing to build with older SDK" >&2
  exit 1
fi
sdk="$(xcrun --sdk "$sdk_name" --show-sdk-version)"
[[ "$sdk" == 27.* || "$sdk" == 27 ]] || { echo "ERROR: iOS 27 SDK required (found $sdk for $sdk_name)" >&2; exit 1; }
printf 'Verified %s SDK %s\n' "$sdk_name" "$sdk"
