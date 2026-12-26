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
