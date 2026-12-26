# Resource budget, v0.36

Measured compressed media payload, not an IPA or runtime memory measurement. File-by-file resource total: 174,349,685 → 132,688,467 bytes; 23.90% less. All resource filenames are preserved; only two videos and attribution text differ.

| Scene | Previous H.264 bytes | HEVC bytes | Reduction | Native decoded SSIM |
|---|---:|---:|---:|---:|
| window | 32,439,086 | 7,010,892 | 78.4% | 0.9890 |
| creek | 35,097,165 | 18,863,903 | 46.3% | 0.8974 |

Net video-byte saving: 41,661,456 (41.66 MB). Compared full native decoded timelines and matched visual frames; HEVC is lossy, especially turbulent waterfall detail, not pixel-identical or claimed lossless. Both retain original native 3840×2160, 24 fps, frame count, duration, and silent loop. Original rain clip preserved because compressed trial softened fine raindrops; six ALAC tracks and all stills unchanged.

At runtime the budget suppresses video under economy, low-power, serious/critical thermal pressure, inactive scene, or Reduce Motion. Critical thermal stops weather animation, and inactive cached photographs are purged under memory warning or resource pressure. Actual device RAM, battery and HEVC playback need Xcode/iOS verification.

## v0.37: deadline-driven wake budget

The old focus reconciler polled every 200 ms (approximately 7,500 checks per 25 minutes). The new foreground deadline worker sleeps at most 60 seconds, then precisely to the deadline (approximately 25 checks barring clock changes/user actions; a stopwatch has no deadline worker). A 30-minute sleep with a 30-second fade changes from about 1,800 checks to about 89 checks (59 steady checks, 30 fade checks), with the original absolute deadline preserved. These are calculated scheduling counts, not measured iOS CPU/power results. Visual timelines remain independent; significant system clock changes reschedule both workers.

## v0.39: quiet listening
Independent focus and sleep quiet-window modes skip the entire scene render tree (including photo decodes, video, Canvas weather and online video web view). Remove the unused backplate/thumbnail cache; keep a lightweight, black time/goal display. Focus and sleep drawing use a one-second schedule rather than high-frequency animations. Resource use and battery still require actual device measurements. No new media is bundled.

## v0.40: standard HEVC comparison
Each accepted standard video retained its native dimensions, 24 fps, exact frame count and duration. Measured all-frame native SSIM with visual comparison of identical frames and native pixel crops. HEVC is lossy; small texture softening is visible at native pixel sizes (particularly droplets and moving flame). No quality-loss claim. Alternatives that grew in size or compromised priority details were rejected, including standard creek at CRF32 and rain re-encoding. All stills and six ALAC recordings remain byte-identical to the local baseline.

| Scene | Before bytes | After bytes | Full native SSIM |
|---|---:|---:|---:|
| window | 4,298,116 | 3,359,674 | 0.966300 |
| snow | 4,743,945 | 2,171,558 | 0.978816 |
| fireplace | 5,129,404 | 2,545,025 | 0.979973 |
| ocean | 5,129,397 | 788,206 | 0.991643 |

Raw video bytes saved in this iteration: 10,436,399 (10.44 MB). This is not a signed IPA or measured runtime power value. Do not force the aspirational 120 MB threshold at the expense of scene detail or sound. Runtime actual scene issue is tested via AVPlayer readiness in CI.

Total actual local embedded resource size including updated credits: 132,688,467 → 122,252,487 bytes (10,435,980 bytes net), down roughly 29.9% versus the earlier 174,349,685-byte source baseline. CI reports the real IPA bytes separately; it is not yet built at this version.
