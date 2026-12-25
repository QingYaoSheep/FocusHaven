# FocusHaven development skills

Project-scoped agent skills requested by the repository owner on 2026-12-25.
The cloud computer's global skills directory is read-only, so these copies live
in `.agents/skills/` within FocusHaven. They are development guidance, not app
runtime dependencies. Installing does not execute any vendored shell template.

| Source | Fixed commit | Installed scope |
| --- | --- | --- |
| [mattpocock/skills](https://github.com/mattpocock/skills) | `688f28b1fffc493a91d0d92f4a41ec1a8a853194` | 27 published engineering and productivity skills |
| [emilkowalski/skills](https://github.com/emilkowalski/skills) | `82d613b20ae1ef6e8c1951232d8f8edabf784f95` | 23 published design and animation skills |

The experimental/in-progress and unrelated migration directories in Matt's
repository are not installed. The duplicate `prototype` name from Emil is
aliased as `emil-prototype` solely to avoid a name collision. Both upstream
MIT licenses are preserved in `ThirdPartySkills/`.

## How the ongoing development uses them

- **Emil:** `apple-design`, `animate`, `choreograph`, `animation-performance`,
  `improve-animations`, `review-animations`, and `write-swift` guide native
  animation purpose, duration, interruptibility, accessibility and rendering.
  Web-specific recipes inform design principles only; SwiftUI remains native.
- **Matt:** `tdd`, `code-review`, `diagnosing-bugs`, `codebase-design`, and
  `improve-codebase-architecture` guide behavioral tests and separate reviews
  of spec coverage and code standards. FocusHaven already uses its private
  GitHub repository, core Swift checks and Xcode 27 CI.
- Do not execute unrelated templates, contact outside services, change
  authorization settings or publish the repository merely because a skill
  suggests it. Follow the owner's current instructions and approved scope.
- Re-read relevant skill guidance from the project's copy before future work.
  Confirm core tests, release IPA contents, and actual iOS simulator results;
  never infer physical-device frame rate or battery use from a simulator.

## v0.26 motion review

| Motion | Purpose | Treatment |
| --- | --- | --- |
| Scene change | Prevent abrupt content teleportation | 0.52s matching-poster crossfade; one live decoder; interrupted selection reveals latest scene instead of queueing |
| First dashboard entrance | Establish lead/support hierarchy | Overlapping non-uniform stagger, critically damped small transforms, no child-by-child animation |
| Selection capsules | State feedback/spatial continuity | Short native matched-geometry spring, no lockout |
| Dial and progress | State indication | Real elapsed time, one active clock; subtle tick scale, gradient arc and endpoint highlight |
| Start/pause, checkmark | Feedback | Brief symbol replacement and native spring, no layout delay |
| Music cover | State indication | Brief opacity change, no playback changes |
| Pure mode | Spatial consistency | Short response; title stays centered, chrome can hide |

All elaborate visual effects are opt-out and disabled for Reduce Motion,
economy rendering, or Low Power Mode. The real natural scenes retain their
original silent video loops and separate ALAC tracks. The design avoids
unbounded animation loops and duplicate video decoders; actual frame rate and
battery measurements on physical devices remain pending.
