#!/usr/bin/env python3
"""Check actual simulator captures; never infer a missing screenshot passed."""
from pathlib import Path
import argparse
from PIL import Image, ImageChops, ImageStat


def required_batch_shots(family=None):
    required = {
        f"FocusHaven-{family}{suffix}.png"
        for family in ("iPhone", "iPad")
        for suffix in ("", "-immersive", "-immersive-clean", "-focus-pure", "-utility-plan", "-sleep-home", "-sleep-sanctuary", "-sleep-pure", "-multi-route", "-night-window-immersive")
    }
    required |= {
        f"FocusHaven-iPhone-{suffix}.png"
        for suffix in (
            "wind-down-active", "wind-down-curtain", "wind-down-dismissed",
            "focus-pure-large", "sleep-pure-large",
            "soundscapes", "mixer", "focus-routine", "focus-routine-running",
            "batch-completion-final", "homeward", "quiet-focus", "quiet-sleep", "multi-route-shortened",
            "multi-route-editor-landscape",
            "focus-ticket", "quick-shortcut", "protected-shortcut",
            "night-window-home", "night-window-restored", "night-timeline", "reset-protection",
            "standard-window", "standard-snow", "standard-ocean", "standard-fireplace",
            "rain-landscape", "rain-portrait", "rain-portrait-second",
            "train-landscape", "train-portrait", "train-portrait-second", "train-still", "train-still-second",
            "local-movie-fit", "local-movie-train",
        )
    }
    for scene in ("window", "creek", "rain"):
        required |= {
            f"FocusHaven-iPhone-HD-{scene}.png",
            f"FocusHaven-iPhone-HD-{scene}-second.png",
        }
    if family is not None:
        if family not in ("iPhone","iPad"): raise ValueError("Invalid device family")
        required = {name for name in required if name.startswith(f"FocusHaven-{family}")}
    return required


def verify_capture(path: Path):
    with Image.open(path) as source:
        im = source.convert("RGB")
    if min(im.size) <= 500:
        raise ValueError(f"{path.name}: unexpectedly small screenshot {im.size}")
    w, h = im.size
    if path.stem.endswith(("-rain-landscape","-train-landscape","-multi-route-editor-landscape")) and w <= h:
        raise ValueError(f"{path.name}: expected actual landscape screenshot")
    if path.stem.endswith(("-rain-portrait", "-rain-portrait-second","-train-portrait","-train-portrait-second","-train-still","-train-still-second","-local-movie-fit","-local-movie-train","-multi-route-shortened","-focus-pure","-sleep-pure","-focus-pure-large","-sleep-pure-large")) and h <= w:
        raise ValueError(f"{path.name}: expected actual portrait screenshot")
    if path.stem.endswith("wind-down-curtain"):
        if max(ImageStat.Stat(im).mean) >= 18:
            raise ValueError(f"{path.name}: expected intentionally dark completion curtain")
    else:
        # Status bar icons and the home indicator alone can make a white
        # launch screen look nonuniform. Evaluate actual content, not chrome.
        w, h = im.size
        content = im.crop((int(w*.05), int(h*.10), int(w*.95), int(h*.90)))
        if max(ImageStat.Stat(content).stddev) <= 8:
            raise ValueError(f"{path.name}: blank or low-information app content")
        if path.stem.endswith(("quiet-focus", "quiet-sleep", "night-window-immersive")):
            # Fixed separated margin bands on both sides. Legitimate central
            # action/dock controls may extend into the 52–70% height region.
            # v0.47's real quiet-focus capture is black in the other two bands.
            # Every band must pass the original threshold, not an average.
            for top, bottom in ((.15, .52), (.75, .85)):
                left = im.crop((int(w*.02), int(h*top), int(w*.13), int(h*bottom)))
                right = im.crop((int(w*.87), int(h*top), int(w*.98), int(h*bottom)))
                if max(ImageStat.Stat(left).mean + ImageStat.Stat(right).mean) >= 16:
                    raise ValueError(f"{path.name}: expected black quiet-mode background (margin {top:.2f}–{bottom:.2f})")
    print(f"{path.name}: {im.size}, screenshot verified")


def verify_rain_portrait_weather(a, b):
    # The v0.54 actual 1320×2868 captures changed ≥4 RGB levels in
    # 0.73–2.03% of these side pixels. Comparing the whole image alone
    # could pass on a changing central timer. Keep separated fixed scenic
    # bands and require actual change on BOTH sides, away from UI text.
    w, h = a.size
    diff = ImageChops.difference(a, b)
    red, green, blue = diff.split()
    maximum = ImageChops.lighter(ImageChops.lighter(red, green), blue)
    for left, right in ((.02,.14),(.86,.98)):
        fractions = []
        for top, bottom in ((.18,.43),(.70,.82)):
            roi = maximum.crop((int(w*left),int(h*top),int(w*right),int(h*bottom)))
            fractions.append(sum(roi.histogram()[4:])/(roi.width*roi.height))
        if max(fractions) < .003:
            raise ValueError("rain-portrait: expected real weather changes on both unobstructed background sides")
        print(f"rain-portrait background {left:.2f}–{right:.2f}: {max(fractions):.3%} changed pixels")


def verify_rain_portrait_pair(first, second):
    if first.size != second.size or first.height <= first.width:
        raise ValueError("rain-portrait: expected same-size native portrait pair")
    if ImageChops.difference(first, second).getbbox() is None:
        raise ValueError("rain-portrait: expected two distinct same-size frames")
    verify_rain_portrait_weather(first, second)


def train_window_regions(image):
    # The original upper regions stay exactly fixed. In genuine v0.84
    # 1320x2868 still images, the original lower-right band included the
    # large changing last digit (8.75565%); the window leaves did not move.
    # Reserve two separated regions on each side, shift the lower bands
    # inward from the rail/outward from title, and stop above the clock.
    # Actual v0.84 lower rectangles (228,954,387,1066), (989,954,1148,1066).
    w,h=image.size
    aperture_w=min(w*.86,h*.74*.78)
    aperture_h=min(h*.74,aperture_w/.61)
    x,y=(w-aperture_w)/2,(h-aperture_h)*.32
    groups=(("left",((.10,.24,.12,.30),(.12,.26,.34,.40))),
            ("right",((.76,.90,.12,.30),(.79,.93,.34,.40))))
    for side,bands in groups:
        yield side, [(l,r,t,b,(int(x+aperture_w*l),int(y+aperture_h*t),
                                    int(x+aperture_w*r),int(y+aperture_h*b))) for l,r,t,b in bands]


def verify_train_portrait_weather(a, b):
    # Exactly the four shared unobstructed regions, not the timer or seat.
    red, green, blue=ImageChops.difference(a,b).split()
    maximum=ImageChops.lighter(ImageChops.lighter(red,green),blue)
    for side,bands in train_window_regions(a):
        fractions=[]
        for _,_,_,_,box in bands:
            roi=maximum.crop(box)
            fractions.append(sum(roi.histogram()[4:])/(roi.width*roi.height))
        if max(fractions)<.003:
            raise ValueError("train-portrait: expected actual weather changes inside both window-side regions")
        print(f"train-portrait window background {side}: {max(fractions):.3%} changed pixels")


def verify_train_still(a, b):
    # Same four real background regions as dynamic; every region must still
    # pass the original strict 0.15% threshold, not an average.
    if a.size != b.size:
        raise ValueError("train-still: expected two same-size actual portrait frames")
    red,green,blue=ImageChops.difference(a,b).split()
    maximum=ImageChops.lighter(ImageChops.lighter(red,green),blue)
    for side,bands in train_window_regions(a):
        for l,r,t,bottom,box in bands:
            roi=maximum.crop(box)
            fraction=sum(roi.histogram()[4:])/(roi.width*roi.height)
            if fraction > .0015:
                raise ValueError("train-still: unexpected moving background in static photo aperture")
            print(f"train-still window background {side} {l:.2f}–{r:.2f}, {t:.2f}–{bottom:.2f}: {fraction:.3%} changed pixels")


def verify(directory: Path, *, batch=False, family=None):
    captures = {p.name: p for p in directory.glob("FocusHaven-*.png")}
    if family is not None:
        if family not in ("iPhone","iPad"): raise ValueError("Invalid device family")
        unexpected = [name for name in captures if not name.startswith(f"FocusHaven-{family}")]
        if unexpected: raise ValueError("Unexpected device screenshots: " + ", ".join(sorted(unexpected)))
    if not captures:
        raise ValueError("No simulator screenshots produced")
    if batch:
        missing = required_batch_shots(family) - captures.keys()
        if missing:
            raise ValueError("Missing required batch screenshots: " + ", ".join(sorted(missing)))
    for _, path in sorted(captures.items()):
        verify_capture(path)
    if batch and family != "iPad":
        # Two actual frames must differ, not merely be two filenames. A tiny
        # difference is not asserted to prove good motion; inspect previews too.
        stems = [f"FocusHaven-iPhone-HD-{scene}" for scene in ("window", "creek", "rain")]
        stems.extend(("FocusHaven-iPhone-rain-portrait","FocusHaven-iPhone-train-portrait"))
        for stem in stems:
            with Image.open(captures[f"{stem}.png"]) as first, Image.open(captures[f"{stem}-second.png"]) as second:
                a, b = first.convert("RGB"), second.convert("RGB")
                if a.size != b.size or ImageChops.difference(a, b).getbbox() is None:
                    raise ValueError(f"{stem}: expected two distinct same-size frames")
                if stem == "FocusHaven-iPhone-rain-portrait":
                    verify_rain_portrait_pair(a,b)
                if stem == "FocusHaven-iPhone-train-portrait":
                    verify_train_portrait_weather(a,b)
        with Image.open(captures["FocusHaven-iPhone-train-still.png"]) as first, Image.open(captures["FocusHaven-iPhone-train-still-second.png"]) as second:
            verify_train_still(first.convert("RGB"),second.convert("RGB"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--batch", action="store_true")
    parser.add_argument("--family", choices=("iPhone","iPad"), help="Enforce the selected matrix device")
    parser.add_argument("--single", action="store_true", help="Verify one screenshot during capture")
    parser.add_argument("--rain-portrait-pair",type=Path,help="Verify the actual second native portrait before capture acknowledgment")
    args = parser.parse_args()
    try:
        if args.rain_portrait_pair is not None:
            verify_capture(args.directory)
            verify_capture(args.rain_portrait_pair)
            with Image.open(args.directory) as first, Image.open(args.rain_portrait_pair) as second:
                verify_rain_portrait_pair(first.convert("RGB"),second.convert("RGB"))
        elif args.single:
            verify_capture(args.directory)
        else:
            verify(args.directory, batch=args.batch, family=args.family)
    except (ValueError, OSError) as error:
        parser.exit(1, f"Simulator screenshot verification failed: {error}\n")
