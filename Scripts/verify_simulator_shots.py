#!/usr/bin/env python3
"""Check actual simulator captures; never infer a missing screenshot passed."""
from pathlib import Path
import argparse
from PIL import Image, ImageChops, ImageStat


def required_batch_shots():
    required = {
        f"FocusHaven-{family}{suffix}.png"
        for family in ("iPhone", "iPad")
        for suffix in ("", "-immersive", "-sleep-home", "-sleep-sanctuary")
    }
    required |= {
        f"FocusHaven-iPhone-{suffix}.png"
        for suffix in (
            "wind-down-active", "wind-down-curtain", "wind-down-dismissed",
            "soundscapes", "mixer", "focus-routine", "focus-routine-running",
            "batch-completion-final",
        )
    }
    for scene in ("window", "creek", "rain"):
        required |= {
            f"FocusHaven-iPhone-HD-{scene}.png",
            f"FocusHaven-iPhone-HD-{scene}-second.png",
        }
    return required


def verify(directory: Path, *, batch=False):
    captures = {p.name: p for p in directory.glob("FocusHaven-*.png")}
    if not captures:
        raise ValueError("No simulator screenshots produced")
    if batch:
        missing = required_batch_shots() - captures.keys()
        if missing:
            raise ValueError("Missing required batch screenshots: " + ", ".join(sorted(missing)))
    for name, path in sorted(captures.items()):
        with Image.open(path) as source:
            im = source.convert("RGB")
        if min(im.size) <= 500:
            raise ValueError(f"{name}: unexpectedly small screenshot {im.size}")
        stats = ImageStat.Stat(im)
        if path.stem.endswith("wind-down-curtain"):
            if max(stats.mean) >= 18:
                raise ValueError(f"{name}: expected intentionally dark completion curtain")
        elif max(stats.stddev) <= 8:
            raise ValueError(f"{name}: blank or low-information capture")
        print(f"{name}: {im.size}, screenshot verified")
    if batch:
        # Two actual frames must differ, not merely be two filenames. A tiny
        # difference is not asserted to prove good motion; inspect previews too.
        for scene in ("window", "creek", "rain"):
            stem = f"FocusHaven-iPhone-HD-{scene}"
            with Image.open(captures[f"{stem}.png"]) as first, Image.open(captures[f"{stem}-second.png"]) as second:
                a, b = first.convert("RGB"), second.convert("RGB")
                if a.size != b.size or ImageChops.difference(a, b).getbbox() is None:
                    raise ValueError(f"{stem}: expected two distinct same-size frames")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--batch", action="store_true")
    args = parser.parse_args()
    try:
        verify(args.directory, batch=args.batch)
    except (ValueError, OSError) as error:
        parser.exit(1, f"Simulator screenshot verification failed: {error}\n")
