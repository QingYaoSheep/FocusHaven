# FocusHaven — workspace architecture (0.40)

The product has two primary experiences: **focus** and **sleep**. Homework is a supporting checklist, not a separate productivity product.

## Boundaries and ownership

| Module | Owner and behavior |
|---|---|
| `FocusSession` / `StudyStore` | One absolute-deadline focus state machine, task attribution, focus history, persistence, reminder and ActivityKit adapters. |
| `FocusProgram` | Pure routine policy changes the existing focus state machine only on explicit start. Reject running replacement and preserve recorded history. |
| `SleepTimerState` / `SleepRoutine` | Independent absolute-deadline sleep duration, remaining progress, and fade policy. |
| `AmbientSound` | Owns the audio players, mix and sleep timer, interruption/route handling. No duplicate player per screen; a visual mode change cannot initiate playback. |
| `FocusWorkspaceMode` | Local presentation preference only. Selecting a workspace never mutates the other workspace's timer. |
| `WorkspaceColumns` / `WorkspaceSwitcher` | Responsive layout and native glass navigation; no domain-side mutations. |
| `SleepStudioView`, `SleepClockFace`, `SleepSessionControls`, `SleepImmersiveView` | Present the same audio and absolute deadline; explicit start/stop only. App-local dimming and optional rest animation never change hardware brightness or Apple Music. |
| `SceneBackdrop` / `RainVideoBackdrop` | A single visible video decoder when possible, quality-aware offline media and cached fallback frames, background/reduced-motion/power stop behavior. |
| `ScenePreset` / `ScenePresetStore` / `ScenePresetCoordinator` | Validated local favorites; persistence and visual preference gateway separated from a single atomic audio apply operation. Built-in locations only, no private media paths. |
| `Dashboard` / `ImmersiveView` | Compose the focus/sleep environments, keep music and auxiliary task controls in the existing data flow. |

## Skill-guided engineering

- Matt Pocock: `codebase-design` (deep boundaries, locality), `tdd` (behavior tests through state-machine interfaces), `code-review` (reversible changes and regression checks).
- Emil Kowalski: `apple-design` (hierarchy, native materials), `animate` and `choreograph` (short interruptible mode selection and restrained success feedback), `animation-performance` (opacity/transform, isolated optional decorative animation), `review-animations`, `write-swift`.

## Regression contract

Core tests cover independent focus and sleep deadlines, clamping, progress, fading, interruption and mixer gain; UI smoke tests cover both workspace layouts and real sleep playback without mutating the study session. Verify actual iPhone/iPad simulator screenshots and timing on the Xcode 27.1 GitHub workflow using `[preview] [immersive] [sleep-workspace]`. Source syntax validation is not a substitute for compiler or real-device verification.

### Portable core checks

Run `bash Scripts/check-core.sh` with Swift on macOS or Linux. The same script is called by the iOS workflow before Xcode compilation. The project uses a workspace-local module cache; no system-wide Swift installation is required on CI. During a GitHub build outage, the Linux Swift 6.4.4 release compiler verified by the official Swift release key successfully compiled and executed the core regression checks for 0.31 and 0.32. Native UIKit/SwiftUI and real-device behavior still require Xcode 27.1.

### Batched release verification

A release commit containing `[preview] [batch-smoke]` performs a single signed-disabled iOS build, a single simulator-app build, and reuses each booted iPhone/iPad for the integrated smoke suite: shared plan, native HD scenes, sleep home and sanctuary, presets/mixer, focus routine, and real countdown completion/halo. Intermediate local iterations run portable tests and syntax checks, never start redundant build jobs.

SleepWindDownPolicy is pure and derives dim and curtain state from the same real sleep deadline; the UI does not create another timer or modify device brightness. The curtain is explicit opt-in and dismisses each unique completion event.

Photographic backplates use ImageIO thumbnail decoding capped by viewport pixels (4,096 maximum, 2,200 in economy/low-power mode). The cache accounts for decoded row bytes, not the JPEG file size; original HD media remains unchanged.

On an audio interruption or slow audio-player setup, a captured sleep deadline is reconciled before automatic playback can proceed. The original deadline, not the arrival time of a callback, identifies the completion curtain.

The batch screenshot gate requires every expected iPhone and iPad capture, active/black/dismissed sleep states, and distinct same-size HD frame pairs. Missing artifacts fail smoke rather than silently accepting the files that happened to exist.

Resource pressure is centralized through BackgroundRenderBudget for offline/imported and Bilibili video lifecycles. The UI keeps the chosen scene, audio and timer independent, deallocates decoder/web view when suspended, and uses reduced/static photography as appropriate.

DeadlineWakePolicy defines a single pure wake-delay policy for the focus and sleep modules. Visual timelines do not drive domain-state reconciliation: a stopwatch needs no deadline worker, a running countdown caps sleep at 60 seconds, and a steady sleep session caps sleep at 30 seconds until the fade window. Immediate clock-change reconciliation and task cancellation invalidate stale workers. Task edits and manual reorder publish one array mutation instead of several persistence writes.

FocusJourney is a read-only projection of FocusSession and the optional local intention/selected task. There is no separate trip clock, map, location permission or fabricated distance. The same JourneyRoute renders the goal and actual progress on the dashboard and immersive screen, preserving timer transitions, audio and statistics. A stopwatch has no endpoint, a paused timer does not advance, and Pomodoro rest is a stopover.

The v0.37 integrated smoke hit its 12-minute limit just as iPad started; the iPhone and release tests passed, but the full two-device gate did not complete. v0.38 gives the combined suite a 28-minute step budget with a 45-minute job cap, removes continue-on-error, and still uploads partial diagnostic previews on failure. The next batch must finish both device families, validate screenshots and report the true outcome.

Quiet-window preferences belong to their separate focus/sleep presentation modes. BackgroundRenderBudget.sceneLayersAllowed gates the actual visual tree and online player, and SceneBackdrop renders only black, cancels transitions and purges photo caches. No preference changes timer, audio playback intent, chosen scene or stored quality. In quiet mode the route and sleep time update at one second; visual photo/video decoding and the animated breathing layer are not instantiated. Music metadata remains, but its periodic mini-bar progress is removed.

The screenshot gate excludes the status bar and home indicator when checking nonblank app content; v0.37 actually produced one white launch screen despite a nonuniform status bar. A bounded initial capture retry allows genuine rendering, and failure remains explicit. New standard HEVC paths must produce real AVPlayerLayer readiness logs and corresponding screenshots, not just a parsed file.

The v0.40.0 first Xcode release build and core checks succeeded, but macOS xcodebuild -version aborted on a pipe closed by head at simulator startup. Both release and simulator now use one captured-output SDK gate (no early-closed pipe), with command-stub regression tests. Full Xcode/simulator execution is still checked by real CI.
