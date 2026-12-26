#!/usr/bin/env bash
# Portable state-machine regression tests. Xcode is required only for app/UI build.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
mkdir -p build/SwiftModuleCache
SWIFTC="${SWIFTC:-swiftc}"
"$SWIFTC" -module-cache-path "$ROOT/build/SwiftModuleCache" -swift-version 5 \
  App/Core/FocusSession.swift App/Core/FocusProgram.swift App/Core/SleepTimer.swift App/Core/PlaybackProgress.swift App/Core/LocalMovieFileTransaction.swift \
  App/Core/TimerNotificationWorker.swift App/Core/CompletionPresentationGate.swift App/Core/StudyBackup.swift App/Core/BilibiliVideoReference.swift App/Core/ScenePreset.swift App/Services/ScenePresetStore.swift Tests/FocusSessionChecks.swift \
  -o build/FocusSessionChecks
build/FocusSessionChecks
