#!/usr/bin/env python3
"""Check actual simulator captures; never infer a missing screenshot passed."""
from pathlib import Path
import argparse
from PIL import Image, ImageChops, ImageStat


def required_batch_shots(family=None):
    required = {
        f"FocusHaven-{family}{suffix}.png"
        for family in ("iPhone", "iPad")
        for suffix in ("", "-immersive", "-immersive-clean", "-focus-pure", "-focus-window-glance", "-utility-plan", "-sleep-home", "-sleep-sanctuary", "-sleep-pure", "-sleep-closed-eyes", "-multi-route", "-night-window-immersive")
    }
    required |= {
        f"FocusHaven-iPhone-{suffix}.png"
        for suffix in (
            "wind-down-active", "wind-down-curtain", "wind-down-dismissed", "sleep-stop-receipt", "sleep-direct-closed-start", "sleep-final-dim-preview",
            "sleep-bedroom-sill-clear", "sleep-bedroom-sill-dim",
            "focus-pause-cabin-running", "focus-pause-cabin-paused", "focus-pause-cabin-resumed",
            "focus-pure-large", "focus-window-glance-landscape", "focus-window-glance-lamp", "focus-window-glance-landscape-lamp",
            "focus-destination-only", "focus-destination-only-landscape", "focus-seat-away", "focus-gallery-first-look",
            "focus-gallery-artwork-upright", "focus-gallery-artwork-wide", "sleep-gallery-first-look", "sleep-gallery-artwork", "sleep-active-gallery-artwork", "sleep-timed-sitting-confirmation",
            "focus-window-glance-glass-clear", "focus-window-glance-glass", "focus-window-glance-landscape-glass", "focus-window-glance-stopover-wait", "focus-window-glance-study-wait", "focus-arrival-window", "sleep-pure-large", "sleep-breathing", "sleep-bedroom", "sleep-bedroom-details", "sleep-bedroom-landscape", "sleep-bedroom-still", "sleep-bedroom-still-second",
            "sleep-bedroom-curtain", "sleep-bedroom-curtain-landscape-clear", "sleep-bedroom-curtain-landscape",
            "soundscapes", "mixer", "mixer-audition", "mixer-stereo-balance", "mixer-quick-mute", "focus-routine", "focus-routine-running", "focus-route-ticket", "departure-window",
            "batch-completion-final", "arrival-ticket", "arrival-task", "focus-extension", "focus-extension-active", "homeward", "arrival-rest", "paused-study-rest", "sleep-lights-out", "sleep-lights-out-appointment", "sleep-untimed", "sleep-untimed-black", "sleep-ordinary-untimed", "day-trace", "completed-route", "completed-route-plan", "quiet-focus", "quiet-sleep", "multi-route-shortened", "multi-route-remaining",
            "multi-route-editor-landscape", "immersive-plan-landscape",
            "focus-ticket", "stopwatch-next", "quick-shortcut", "protected-shortcut",
            "night-window-home", "night-window-restored", "night-timeline", "night-timeline-steady", "reset-protection",
            "standard-window", "standard-snow", "standard-ocean", "standard-fireplace", "rain-pane-portrait", "coast-portrait", "coast-landscape", "coast-glance-portrait",
            "snow-train-portrait", "snow-train-landscape",
            "rain-landscape", "rain-portrait", "rain-portrait-second", "focus-elapsed",
            "train-landscape", "train-portrait", "train-portrait-second", "train-still", "train-still-second",
            "train-landscape-night", "train-portrait-night", "train-landscape-seat-left", "train-portrait-seat-left", "train-study-desk", "train-study-desk-cabin", "sleep-night-sleeper",
            "local-movie-fit", "local-movie-train", "local-movie-still", "local-movie-still-second", "local-movie-inspection",
            "local-movie-pair-portrait", "local-movie-pair-landscape",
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


def verify_local_movie_inspection_diagrams(im):
    # The native receipt independently compares real source dimensions,
    # viewport geometry and both actual diagram bounds. Pixels here prove
    # the matching left wide source and right tall clipped swatch actually
    # appeared, not merely the sheet title.
    w,h=im.size
    regions=((.08,.50),(.50,.92))
    boxes=[]
    for index,(left,right) in enumerate(regions):
        region=im.crop((int(w*left),int(h*.17),int(w*right),int(h*.85)))
        r,g,b=region.split()
        if index==0:
            masks=(r.point(lambda v:255 if 22<=v<=100 else 0),
                   g.point(lambda v:255 if 145<=v<=230 else 0),
                   b.point(lambda v:255 if 125<=v<=220 else 0))
        else:
            masks=(r.point(lambda v:255 if 165<=v<=245 else 0),
                   g.point(lambda v:255 if 95<=v<=170 else 0),
                   b.point(lambda v:255 if 25<=v<=95 else 0))
        mask=ImageChops.multiply(ImageChops.multiply(*masks[:2]),masks[2])
        box=mask.getbbox()
        if box is None:
            raise ValueError("local-movie-inspection: missing real fit or fill diagram")
        x,y,x2,y2=box
        width,height=x2-x,y2-y
        if width<w*.10 or height<h*.025 or mask.histogram()[255]/(width*height)<.80:
            raise ValueError("local-movie-inspection: missing solid diagram geometry")
        boxes.append((width,height))
    fw,fh=boxes[0]
    cw,ch=boxes[1]
    if not (1.60<=fw/fh<=2.20 and .50<=cw/ch<=.63 and .85<=fw/cw<=1.15 and fh<ch*.50):
        raise ValueError("local-movie-inspection: fit/fill picture geometry does not preserve the actual landscape source")


def verify_arrival_ticket(im):
    # Native same-process receipt proves the displayed actual study value,
    # the exact live owner, and the close action. Independently require the
    # real ticket paper and its original static teal window illustration.
    w,h=im.size
    region=im.crop((int(w*.08),int(h*.10),int(w*.92),int(h*.82)))
    r,g,b=region.split()
    paper=ImageChops.multiply(
        ImageChops.multiply(r.point(lambda v:255 if 216<=v<=255 else 0),
                            g.point(lambda v:255 if 205<=v<=250 else 0)),
        b.point(lambda v:255 if 180<=v<=241 else 0))
    window=ImageChops.multiply(
        ImageChops.multiply(r.point(lambda v:255 if 18<=v<=115 else 0),
                            g.point(lambda v:255 if 48<=v<=165 else 0)),
        b.point(lambda v:255 if 43<=v<=150 else 0))
    pixels=region.width*region.height
    for name,mask,minimum in (("warm paper",paper,.115),("teal window",window,.035)):
        bbox=mask.getbbox()
        if (bbox is None or mask.histogram()[255]/pixels<minimum or
                bbox[2]-bbox[0]<w*.30 or bbox[3]-bbox[1]<h*.055):
            raise ValueError(f"arrival-ticket: missing actual {name} illustration")
    print("arrival-ticket: real warm paper and teal window areas verified")


def verify_capture(path: Path):
    with Image.open(path) as source:
        im = source.convert("RGB")
    if min(im.size) <= 500:
        raise ValueError(f"{path.name}: unexpectedly small screenshot {im.size}")
    w, h = im.size
    if path.stem.endswith(("-rain-landscape","-train-landscape","-multi-route-editor-landscape","-train-landscape-night","-train-landscape-seat-left","-focus-window-glance-landscape","-focus-window-glance-landscape-lamp","-focus-window-glance-landscape-glass","-focus-destination-only-landscape","-sleep-bedroom-landscape","-sleep-bedroom-curtain-landscape-clear","-sleep-bedroom-curtain-landscape","-immersive-plan-landscape","-local-movie-pair-landscape","-coast-landscape","-snow-train-landscape")) and w <= h:
        raise ValueError(f"{path.name}: expected actual landscape screenshot")
    if path.stem.endswith(("-rain-portrait", "-rain-portrait-second","-train-portrait","-train-portrait-second","-train-still","-train-still-second","-local-movie-fit","-local-movie-train","-local-movie-still","-local-movie-still-second","-local-movie-inspection","-local-movie-pair-portrait","-multi-route-shortened","-multi-route-remaining","-arrival-rest","-paused-study-rest","-arrival-ticket","-arrival-task","-focus-route-ticket","-departure-window","-stopwatch-next","-day-trace","-completed-route","-completed-route-plan","-mixer-audition","-mixer-stereo-balance","-mixer-quick-mute","-focus-pure","-focus-window-glance","-focus-window-glance-lamp","-focus-window-glance-glass-clear","-focus-window-glance-glass","-focus-window-glance-stopover-wait","-focus-window-glance-study-wait","-focus-arrival-window","-focus-destination-only","-focus-seat-away","-focus-gallery-first-look","-focus-gallery-artwork-upright","-focus-gallery-artwork-wide","-sleep-gallery-first-look","-sleep-gallery-artwork","-sleep-active-gallery-artwork","-sleep-timed-sitting-confirmation","-sleep-night-sleeper","-sleep-pure","-sleep-closed-eyes","-sleep-breathing","-sleep-lights-out","-sleep-lights-out-appointment","-sleep-untimed","-sleep-untimed-black","-sleep-ordinary-untimed","-focus-pure-large","-sleep-pure-large","-train-portrait-night","-train-portrait-seat-left","-train-study-desk","-train-study-desk-cabin","-sleep-bedroom","-sleep-bedroom-details","-sleep-bedroom-still","-sleep-bedroom-still-second","-sleep-bedroom-curtain","-night-timeline-steady","-coast-portrait","-snow-train-portrait","-coast-glance-portrait","-focus-extension","-focus-extension-active","-focus-elapsed","-sleep-stop-receipt","-sleep-direct-closed-start","-sleep-final-dim-preview","-sleep-bedroom-sill-clear","-sleep-bedroom-sill-dim","-focus-pause-cabin-running","-focus-pause-cabin-paused","-focus-pause-cabin-resumed")) and h <= w:
        raise ValueError(f"{path.name}: expected actual portrait screenshot")
    if path.stem.endswith("focus-seat-away"):
        # The center contains actual static goal/status only; the real
        # readout, empty exterior tree and controls have independent native
        # receipts. Every outside margin must remain black.
        for left,right in ((.02,.10),(.90,.98)):
            margin=ImageStat.Stat(im.crop((int(w*left),int(h*.20),int(w*right),int(h*.80))))
            if max(margin.mean)>=4 or max(margin.stddev)>=6:
                raise ValueError(f"{path.name}: expected black leave-seat margin")
        for box in ((.20,.34,.80,.66),(.06,.025,.94,.20),(.06,.80,.94,.965)):
            l,t,r,b=box
            content=ImageStat.Stat(im.crop((int(w*l),int(h*t),int(w*r),int(h*b))))
            if max(content.stddev)<=6:
                raise ValueError(f"{path.name}: missing visible leave-seat status, controls or music")
    elif path.stem.endswith(("sleep-lights-out","sleep-lights-out-appointment","sleep-untimed-black")):
        # Actual toolbar and music summary are permitted only at the
        # top/bottom. No scenery, timer, or decorative content in the centre.
        middle=ImageStat.Stat(im.crop((int(w*.03),int(h*.20),int(w*.97),int(h*.80))))
        if max(middle.mean)>=4 or max(middle.stddev)>=6:
            raise ValueError(f"{path.name}: expected black lights-out background")
        for top,bottom in ((.025,.20),(.80,.965)):
            controls=ImageStat.Stat(im.crop((int(w*.06),int(h*top),int(w*.94),int(h*bottom))))
            if max(controls.stddev)<=6:
                raise ValueError(f"{path.name}: missing lights-out visible controls or music summary")
    elif path.stem.endswith("sleep-final-dim-preview"):
        # Actual native shade and source identity are established by the
        # same-process receipts. This single original frame must show a
        # substantially low-light upper field and visible lower controls,
        # not an inferred before/after luminance calibration or black screen.
        background=im.crop((int(w*.08),int(h*.14),int(w*.92),int(h*.34))).convert("L")
        hist=background.histogram()
        if sum(hist[:129])/(background.width*background.height)<0.75:
            raise ValueError(f"{path.name}: final dim preview lacks low-light field")
        controls=ImageStat.Stat(im.crop((int(w*.08),int(h*.48),int(w*.92),int(h*.94))))
        if max(controls.stddev)<=6:
            raise ValueError(f"{path.name}: final dim preview lacks visible controls")
    elif path.stem.endswith("sleep-stop-receipt"):
        # Separate native exact-snapshot receipts prove the actual controls,
        # scheduled cutoff, released players and original owner. Require a
        # genuinely dark original image with visible receipt/control content.
        if max(ImageStat.Stat(im).mean) >= 18:
            raise ValueError(f"{path.name}: expected low-light stop receipt")
        for box in ((.02,.15,.10,.85),(.90,.15,.98,.85),(.10,.05,.90,.20),(.10,.80,.90,.94)):
            l,t,r,b=box
            margin=ImageStat.Stat(im.crop((int(w*l),int(h*t),int(w*r),int(h*b))))
            if max(margin.mean)>=4 or max(margin.stddev)>=6:
                raise ValueError(f"{path.name}: expected black stop-receipt margin")
        for box in ((.16,.24,.84,.56),(.16,.48,.84,.80)):
            l,t,r,b=box
            content=im.crop((int(w*l),int(h*t),int(w*r),int(h*b))).convert("L")
            visible=sum(content.histogram()[61:])/(content.width*content.height)
            if visible<.0005 or ImageStat.Stat(content).stddev[0]<=3:
                raise ValueError(f"{path.name}: missing visible stop-receipt text or controls")
    elif path.stem.endswith("wind-down-curtain"):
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
    if path.stem.endswith(("-coast-portrait","-coast-landscape","-coast-glance-portrait")):
        verify_coastal_window(im)
    if path.stem.endswith("-rain-pane-portrait"):
        if h<=w:
            raise ValueError(f"{path.name}: expected portrait rain-pane original")
        verify_coastal_window(im,subject="rain-pane")
    if path.stem.endswith(("-snow-train-portrait","-snow-train-landscape")):
        verify_snow_train_window(im)
    if path.stem.endswith("local-movie-inspection"):
        verify_local_movie_inspection_diagrams(im)
    if path.stem.endswith("arrival-ticket"):
        verify_arrival_ticket(im)
    print(f"{path.name}: {im.size}, screenshot verified")


def snow_train_window_regions(im):
    w,h=im.size
    portrait=w<=h
    aw=min(w*(.78 if portrait else .58),h*(.67 if portrait else .79)*9/16)
    ah=aw*16/9
    x,y=(w-aw)/2,(h-ah)*(.23 if portrait else .35)
    # Separated upper inside strips, avoiding the central clock. The native
    # receipt independently verifies the true 9:16 original AV rectangle.
    scenic=[(int(x+aw*l),int(y+ah*.12),int(x+aw*r),int(y+ah*.35))
            for l,r in ((.10,.33),(.67,.90))]
    outside=[(int(w*l),int(h*.68),int(w*r),int(h*.80))
             for l,r in ((.015,.065),(.935,.985))]
    return scenic,outside


def verify_snow_train_window(im):
    scenic,outside=snow_train_window_regions(im)
    if max(max(ImageStat.Stat(im.crop(box)).stddev) for box in scenic)<3:
        raise ValueError("snow-side-window: expected actual textured snow interior")
    if max(max(ImageStat.Stat(im.crop(box)).mean) for box in outside)<5:
        raise ValueError("snow-side-window: expected visible surrounding cabin")
    if max(max(ImageStat.Stat(im.crop(box)).stddev) for box in outside)<1:
        raise ValueError("snow-side-window: expected actual cabin material variation")
    print("snow-side-window: actual source texture and surrounding cabin visible")


def verify_coastal_window(im,subject="coast-window"):
    # Native receipt independently checks the exact original AV identity,
    # full 16:9 presentationSize/videoRect and actual mounted cabin bounds.
    # These original pixels must also show nonblank scenic texture and the
    # actual dark surrounding carriage, not only the old full-screen UI.
    w,h=im.size
    portrait=w<=h
    aw=min(w*(.86 if portrait else .84),h*(.40 if portrait else .76)*16/9)
    ah=aw*9/16
    x,y=(w-aw)/2,(h-ah)*(.30 if portrait else .35)
    # The upper-left and upper-right inside boxes avoid the central clock.
    scenic=[im.crop((int(x+aw*l),int(y+ah*.12),int(x+aw*r),int(y+ah*.46)))
            for l,r in ((.10,.32),(.68,.90))]
    if max(max(ImageStat.Stat(box).stddev) for box in scenic)<3:
        raise ValueError(f"{subject}: expected actual textured {'night-ocean' if subject == 'coast-window' else 'window-rain'} interior")
    # Native dimming/scrim and existing seat may darken the body; require
    # visible nonflat cabin material outside the panorama, not bright colors.
    outside=[im.crop((int(w*l),int(h*.68),int(w*r),int(h*.80)))
             for l,r in ((.015,.065),(.935,.985))]
    if max(max(ImageStat.Stat(box).mean) for box in outside)<5:
        raise ValueError(f"{subject}: expected visible surrounding carriage")
    if max(max(ImageStat.Stat(box).stddev) for box in outside)<1:
        raise ValueError(f"{subject}: expected actual cabin material variation")
    print(f"{subject}: actual source texture and surrounding cabin visible")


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


def verify_local_movie_still_pair(first, second):
    if first.size != second.size or first.height <= first.width:
        raise ValueError("local-movie-still: expected same-size native portrait pair")
    # The actual clock continues to tick, so a duplicate whole screenshot
    # cannot substitute for two native captures.
    if ImageChops.difference(first,second).getbbox() is None:
        raise ValueError("local-movie-still: expected two actual distinct frames")
    # Reuse exactly the established unobstructed window regions and static
    # 0.15% threshold. The native test explicitly requests cabin fill.
    verify_train_still(first,second)
    # At least one actual image-bearing region on each side must have real
    # nonblack texture. A dark/blank fill or merely the controls cannot pass.
    for side,bands in train_window_regions(first):
        if not any(max(stats.mean)>6 and max(stats.stddev)>1.5
                   for _,_,_,_,box in bands
                   for stats in (ImageStat.Stat(first.crop(box)),)):
            raise ValueError(f"local-movie-still: missing visible image texture on {side}")
        print(f"local-movie-still {side} actual filled window texture retained")


def verify_cabin_material(original, night, orientation):
    # The native aperture is at most 86% of the width; these two extreme
    # sidewall bands lie outside both the window and the central controls.
    # Mid-height also avoids the seat, status bar and bottom music/dock.
    # A ticking timer, dimmed film or differing exterior frame cannot alone
    # supply this cabin-material evidence. Native same-PID/identity gates
    # separately prove the original geometry and actual selected light.
    if original.size != night.size:
        raise ValueError(f"train-{orientation}-night: expected same native viewport")
    w,h=original.size
    for left,right in ((.01,.025),(.975,.99)):
        rect=(int(w*left),int(h*.27),int(w*right),int(h*.40))
        before=ImageStat.Stat(original.crop(rect).convert("L")).mean[0]
        after=ImageStat.Stat(night.crop(rect).convert("L")).mean[0]
        if before<12 or before-after<3 or after>before*.92:
            raise ValueError(f"train-{orientation}-night: expected actual dimmer cabin material on both sides")
        print(f"train-{orientation}-night cabin {left:.3f}–{right:.3f}: luma {before:.2f}→{after:.2f}")


def verify_cabin_perspective(original, alternate, orientation):
    # Extreme lower sidewalls lie outside the original centered aperture
    # (at most 86% of width). A central ticking digit or a new exterior
    # video frame cannot by itself pass these two separate foreground checks.
    # Actual same-PID receipts separately verify the unchanged native aperture,
    # decoder/photo identity, correct seat choice and both independent clocks.
    if original.size != alternate.size:
        raise ValueError(f"train-{orientation}-seat-left: expected same native viewport")
    w,h=original.size
    red,green,blue=ImageChops.difference(original,alternate).split()
    maximum=ImageChops.lighter(ImageChops.lighter(red,green),blue)
    for left,right in ((.01,.025),(.975,.99)):
        roi=maximum.crop((int(w*left),int(h*.56),int(w*right),int(h*.74)))
        changed=sum(roi.histogram()[8:])/(roi.width*roi.height)
        if changed<.10:
            raise ValueError(f"train-{orientation}-seat-left: expected alternate foreground on both sides")
        print(f"train-{orientation}-seat-left foreground {left:.3f}–{right:.3f}: {changed:.1%} materially changed pixels")


def study_desk_regions(image):
    # The same centered portrait aperture and normalized desk region as the
    # actual Canvas. Sample its exposed upper table surface, not the clock,
    # changing exterior, lower dock or music. Native geometry independently
    # establishes the actual point-sized viewport and exact desk region.
    w,h=image.size
    aperture_w=min(w*.86,h*.74*.78)
    aperture_h=min(h*.74,aperture_w/.61)
    opening_bottom=(h-aperture_h)*.32+aperture_h
    top=max(h*.785,opening_bottom+h*(18/956))
    height=min(h*(86/956),h*.90-top)
    left=w*.66
    width=w*.31
    if w>=h or height<=0 or width<=0:
        raise ValueError("study-desk: expected actual portrait desk geometry")
    y0,y1=int(top+height*.15),int(top+height*.26)
    target=(int(left+width*.46),y0,int(left+width*.79),y1)
    opposite=(int(w*.016),y0,int(w*.030),y1)
    if target[2]<=target[0] or target[3]<=target[1] or opposite[2]<=opposite[0]:
        raise ValueError("study-desk: empty original material sample")
    return target,opposite


def verify_study_desk_capture(original,desk):
    if original.size != desk.size or original.width>=original.height:
        raise ValueError("study-desk: expected same original portrait viewport")
    target,opposite=study_desk_regions(original)
    old,new=original.crop(target),desk.crop(target)
    a,b=ImageStat.Stat(old).mean,ImageStat.Stat(new).mean
    warmth=(b[0]-b[2])-(a[0]-a[2])
    def fraction(first,second):
        red,green,blue=ImageChops.difference(first,second).split()
        maximum=ImageChops.lighter(ImageChops.lighter(red,green),blue)
        return sum(maximum.histogram()[8:])/(maximum.width*maximum.height)
    changed=fraction(old,new)
    if max(a)<10 or max(b)<12 or warmth<8 or changed<.35:
        raise ValueError("study-desk: expected changed warm local tabletop material")
    other_old,other_new=original.crop(opposite),desk.crop(opposite)
    if fraction(other_old,other_new)>.02 or max(ImageStat.Stat(ImageChops.difference(other_old,other_new)).mean)>1.5:
        raise ValueError("study-desk: opposite cabin wall changed")
    print(f"study-desk: local warmth +{warmth:.2f}, materially changed {changed:.1%}")


def desk_cabin_regions(image):
    """Portrait capture ROIs within the real 440x956 route desk layout.
    Native receipts separately prove the exact safe-area geometry, owner,
    decoded portrait and visible controls; the image proves real separation.
    """
    w,h=image.size
    if h<=w or not .42<=w/h<=.52:
        raise ValueError("desk-cabin: expected tall portrait")
    def box(x,y,r,b):
        return (int(x*w),int(y*h),int(r*w),int(b*h))
    return (box(.40,.20,.60,.42),box(.07,.25,.15,.40),box(.85,.25,.93,.40),
            box(.35,.532,.54,.542),box(.12,.64,.88,.87))


def verify_desk_cabin_capture(image):
    scene,left,right,desk,controls=(image.crop(box) for box in desk_cabin_regions(image))
    stat=ImageStat.Stat(scene)
    red,green,blue=stat.mean
    if green-max(red,blue)<5 or ImageStat.Stat(scene.convert("L")).stddev[0]<10:
        raise ValueError("desk-cabin: expected textured actual green rain window")
    for wall in (left,right):
        r,g,b=ImageStat.Stat(wall).mean
        if g-max(r,b)>5:
            raise ValueError("desk-cabin: exterior extends across interior wall")
    r,g,b=ImageStat.Stat(desk).mean
    if r-b<8 or r<12:
        raise ValueError("desk-cabin: expected exposed warm tabletop below aperture")
    bright=sum(controls.convert("L").histogram()[100:])/(controls.width*controls.height)
    if bright<.01:
        raise ValueError("desk-cabin: no visible lower controls")
    print("desk-cabin: textured upper portrait, two interior walls, warm table and visible lower content")


def night_sleeper_regions(image):
    # Real tall portrait sleeper: green original pane is above its
    # distinct, quiet fabric berth; both side walls are interior.
    w,h=image.size
    if h<=w or not .42<=w/h<=.52:
        raise ValueError("night-sleeper: expected tall portrait")
    def box(x,y,r,b):
        return (int(x*w),int(y*h),int(r*w),int(b*h))
    return (box(.42,.20,.58,.38),box(.07,.24,.15,.38),box(.85,.24,.93,.38),
            box(.27,.505,.37,.535),box(.47,.505,.67,.535),box(.15,.60,.85,.89))


def verify_night_sleeper_capture(image):
    scene,left,right,pillow,blanket,controls=(image.crop(box) for box in night_sleeper_regions(image))
    r,g,b=ImageStat.Stat(scene).mean
    if g-max(r,b)<3 or ImageStat.Stat(scene.convert("L")).stddev[0]<6:
        raise ValueError("night-sleeper: missing textured original rainforest window")
    walls=[ImageStat.Stat(wall).mean for wall in (left,right)]
    if any(g-max(r,b)>4 for r,g,b in walls):
        raise ValueError("night-sleeper: rainforest extends across the interior walls")
    p=ImageStat.Stat(pillow.convert("L")).mean[0]
    side=sum(ImageStat.Stat(wall.convert("L")).mean[0] for wall in (left,right))/2
    br,bg,bb=ImageStat.Stat(blanket).mean
    if p-side<3 or br-bb<2:
        raise ValueError("night-sleeper: missing low illuminated berth material")
    bright=sum(controls.convert("L").histogram()[100:])/(controls.width*controls.height)
    if bright<.01:
        raise ValueError("night-sleeper: missing visible original lower controls")
    print("night-sleeper: real textured upper rain pane, interior walls, soft berth and lower controls")


def rain_glass_regions(image):
    # Same centered actual portrait aperture as the original train policy.
    # These upper-mid subbands are away from small clock, music, controls,
    # seat and the central clear window.
    w,h=image.size
    aperture_w=min(w*.86,h*.74*.78)
    aperture_h=min(h*.74,aperture_w/.61)
    x,y=(w-aperture_w)/2,(h-aperture_h)*.32
    def box(l,r,t,b):
        return (int(x+aperture_w*l),int(y+aperture_h*t),
                int(x+aperture_w*r),int(y+aperture_h*b))
    marked=[box(l,r,t,b) for l,r in ((.095,.22),(.78,.905))
                         for t,b in ((.13,.29),(.30,.44))]
    clear=[box(.32,.68,.14,.42),
           (int(w*.012),int(h*.28),int(w*.026),int(h*.40)),
           (int(w*.974),int(h*.28),int(w*.988),int(h*.40))]
    return marked,clear


def verify_rain_glass_capture(clear,marked):
    if clear.size!=marked.size or clear.height<=clear.width:
        raise ValueError("rain-glass: expected matching actual portrait viewport")
    rgb=ImageChops.difference(clear,marked).split()
    difference=ImageChops.lighter(ImageChops.lighter(rgb[0],rgb[1]),rgb[2])
    marks,unchanged=rain_glass_regions(clear)
    def fraction(box,threshold):
        roi=difference.crop(box)
        return sum(roi.histogram()[threshold:])/(roi.width*roi.height)
    for box in marks:
        value=fraction(box,8)
        original=ImageStat.Stat(clear.crop(box))
        if max(original.mean)<=6 or max(original.stddev)<=1.5:
            raise ValueError("rain-glass: original side must contain real scene texture")
        if not .0015<=value<=.12:
            raise ValueError("rain-glass: expected sparse local marks in all four side bands")
        print(f"rain-glass static photo side band {value:.3%}")
    for box in unchanged:
        if fraction(box,4)>.0015:
            raise ValueError("rain-glass: clear centre or untouched cabin wall changed")


def verify_cabin_reading_lamp(original, lit, orientation):
    # Original v1.69 native right-seat glance frames show stable actual
    # lower sidewalls here: both extreme bands are outside the original
    # centered aperture, far from the timer, route and music summary.
    # Never infer a light from the changing rain or a new clock digit.
    if original.size != lit.size:
        raise ValueError(f"reading-lamp-{orientation}: expected same native viewport")
    w,h=original.size
    if (orientation=="portrait" and w>=h) or (orientation=="landscape" and h>=w):
        raise ValueError(f"reading-lamp-{orientation}: expected native orientation")
    def region(left,right):
        return (int(w*left),int(h*.67),int(w*right),int(h*.77))
    def change_fraction(a,b):
        rgb=ImageChops.difference(a,b).split()
        maximum=ImageChops.lighter(ImageChops.lighter(rgb[0],rgb[1]),rgb[2])
        return sum(maximum.histogram()[8:])/(maximum.width*maximum.height)
    left=region(.01,.025)
    right=region(.975,.99)
    old_left,new_left=original.crop(left),lit.crop(left)
    old_right,new_right=original.crop(right),lit.crop(right)
    left_delta=change_fraction(old_left,new_left)
    right_delta=change_fraction(old_right,new_right)
    before=ImageStat.Stat(old_right).mean
    after=ImageStat.Stat(new_right).mean
    luma_before=ImageStat.Stat(old_right.convert("L")).mean[0]
    luma_after=ImageStat.Stat(new_right.convert("L")).mean[0]
    warmth=(after[0]-after[2])-(before[0]-before[2])
    if luma_before<12 or luma_after-luma_before<3 or warmth<4 or right_delta<.20:
        raise ValueError(f"reading-lamp-{orientation}: expected actual local warm reading light")
    if left_delta>.02 or max(ImageStat.Stat(ImageChops.difference(old_left,new_left)).mean)>1.5:
        raise ValueError(f"reading-lamp-{orientation}: opposite untouched cabin wall changed")
    print(f"reading-lamp-{orientation}: local luma {luma_before:.2f}→{luma_after:.2f}, warmth +{warmth:.2f}, right {right_delta:.1%}, opposite {left_delta:.1%}")


def verify_snow_bedroom(original, dynamic, still, second):
    # The actual tall-phone room uses the revised 1.28:1 upper aperture.
    # The real native-player/geometry receipt proves the active decoder;
    # the separate native clock and control proof excludes the exterior.
    # These independent pixel checks establish both exterior-free curtain
    # bands and genuine stillness inside the aperture, not timer digits.
    if not (original.size == dynamic.size == still.size == second.size) or dynamic.width >= dynamic.height:
        raise ValueError("sleep-bedroom: expected the same native portrait viewport in all phases")
    w,h=dynamic.size
    width=min(w*.84,h*.33*1.28)
    height=width/1.28
    x=(w-width)/2
    y=h*.14
    def changed(a,b,rect):
        diff=ImageChops.difference(a.crop(rect),b.crop(rect))
        red,green,blue=diff.split()
        peak=ImageChops.lighter(ImageChops.lighter(red,green),blue)
        return sum(peak.histogram()[4:])/(peak.width*peak.height)
    for left,right in ((.018,.045),(.955,.982)):
        wall=(int(w*left),int(h*.30),int(w*right),int(h*.38))
        if changed(original,dynamic,wall)<.015:
            raise ValueError("sleep-bedroom: original full scene did not gain the actual room on both sides")
        for shot in (dynamic,still,second):
            red,green,blue=ImageStat.Stat(shot.crop(wall)).mean
            if red-blue<3 or red<10:
                raise ValueError("sleep-bedroom: both warm interior curtain bands must be visible")
        if changed(dynamic,still,wall)>.0015 or changed(still,second,wall)>.0015:
            raise ValueError("sleep-bedroom: static room material changed between genuine phases")
    # Upper side regions of the actual opening avoid the center mullion,
    # clock, title, progress and controls. Every band is checked, not averaged.
    for left,right in ((.10,.23),(.77,.90)):
        for top,bottom in ((.12,.25),(.26,.36)):
            rect=(int(x+width*left),int(y+height*top),int(x+width*right),int(y+height*bottom))
            fraction=changed(still,second,rect)
            if fraction>.0015:
                raise ValueError("sleep-bedroom: unexpected moving background in the static snow photograph")
            print(f"sleep-bedroom original snow static aperture {left:.2f}–{right:.2f}/{top:.2f}–{bottom:.2f}: {fraction:.3%} changed pixels")


def verify_snow_bedroom_details(original, expanded):
    # Native receipts independently bind the same AV, aperture, actual
    # controls and their real scroll ownership. Pixel evidence preserves
    # the old portrait, real warm wall regions and a distinct new lower
    # interface; it does not assert that moving snow frames are identical.
    if original.size != expanded.size or original.width >= original.height:
        raise ValueError("sleep-bedroom-details: expected same native portrait viewport")
    w,h=original.size
    width=min(w*.84,h*.33*1.28)
    height=width/1.28
    x=(w-width)/2
    y=h*.14
    def changed(a,b,rect):
        red,green,blue=ImageChops.difference(a.crop(rect),b.crop(rect)).split()
        peak=ImageChops.lighter(ImageChops.lighter(red,green),blue)
        return sum(peak.histogram()[4:])/(peak.width*peak.height)
    for left,right in ((.018,.045),(.955,.982)):
        wall=(int(w*left),int(h*.30),int(w*right),int(h*.38))
        for shot in (original,expanded):
            red,green,blue=ImageStat.Stat(shot.crop(wall)).mean
            if red-blue<3 or red<10:
                raise ValueError("sleep-bedroom-details: real warm walls must remain visible")
        if changed(original,expanded,wall)>.0015:
            raise ValueError("sleep-bedroom-details: unchanged room material required")
    pane=(int(x+width*.10),int(y+height*.10),int(x+width*.90),int(y+height*.90))
    for shot in (original,expanded):
        if max(ImageStat.Stat(shot.crop(pane)).stddev)<3:
            raise ValueError("sleep-bedroom-details: exterior cannot become blank")
    lower=(int(w*.10),int(h*.52),int(w*.90),int(h*.87))
    if changed(original,expanded,lower)<.015:
        raise ValueError("sleep-bedroom-details: distinct actual lower interface required")


def half_curtain_regions(image):
    # Exactly the established normal phone aperture in each axis; actual
    # native receipts separately prove the layout and unchanged same photo.
    w,h=image.size
    if w>h:
        width=min(w*.46,h*.70*1.62)
        height=width/1.62
        x=w*.25-width/2
        y=(h-height)/2
    else:
        width=min(w*.84,h*.33*1.28)
        height=width/1.28
        x=(w-width)/2
        y=h*.14
    def box(l,r,t,b):
        return (int(x+width*l),int(y+height*t),int(x+width*r),int(y+height*b))
    sides=[box(l,r,t,b) for l,r in ((.055,.135),(.865,.945))
                         for t,b in ((.14,.28),(.29,.43))]
    untouched=[box(.31,.60,.15,.43),
               (int(w*.008),int(h*.31),int(w*.014),int(h*.38)),
               (int(w*.955),int(h*.30),int(w*.982),int(h*.38))]
    return sides,untouched


def verify_half_curtain_capture(clear,closed):
    if clear.size!=closed.size or min(clear.size)<100:
        raise ValueError("half-curtain: expected matching actual native viewport")
    sides,untouched=half_curtain_regions(clear)
    red,green,blue=ImageChops.difference(clear,closed).split()
    peak=ImageChops.lighter(ImageChops.lighter(red,green),blue)
    def changed(box,threshold):
        roi=peak.crop(box)
        return sum(roi.histogram()[threshold:])/(roi.width*roi.height)
    for box in sides:
        before=ImageStat.Stat(clear.crop(box))
        after=ImageStat.Stat(closed.crop(box))
        if max(before.mean)<=5 or max(before.stddev)<=1:
            raise ValueError("half-curtain: original side lacks real scene texture")
        if changed(box,6)<.30 or after.mean[0]-after.mean[2]<5:
            raise ValueError("half-curtain: expected warm cloth covering both real side bands")
    for box in untouched:
        if changed(box,4)>.0015:
            raise ValueError("half-curtain: clear centre or untouched room changed")


def pause_cabin_regions(image):
    w,h=image.size
    if w>=h:
        raise ValueError("pause-cabin: expected native portrait")
    aw=min(w*.86,h*.74*.78)
    ah=min(h*.74,aw/.61)
    x,y=(w-aw)/2,(h-ah)*.32
    # Actual required 440pt portrait, strictly inside the Canvas rim's
    # 5...22pt width bounds. The native proof verifies the aperture itself.
    rim=min(w,h)*.033
    left=x-rim*.70
    rw=rim*.42
    top=y+ah*.16
    rh=ah*.18
    targets=[]
    unchanged=[]
    for lx in (left,w-left-rw):
        targets.append((int(lx+rw*.24),int(top+rh*.36),int(lx+rw*.76),int(top+rh*.64)))
        unchanged.append((int(lx+rw*.24),int(y+ah*.37),int(lx+rw*.76),int(y+ah*.41)))
    exterior=(int(x+aw*.18),int(y+ah*.25),int(x+aw*.29),int(y+ah*.36))
    return targets,unchanged,exterior


def verify_pause_cabin(running,paused,resumed):
    if running.size!=paused.size or running.size!=resumed.size:
        raise ValueError("pause-cabin: expected same actual native viewport")
    targets,unchanged,exterior=pause_cabin_regions(running)
    def mean(image,box): return ImageStat.Stat(image.crop(box)).mean
    def warmth(rgb): return rgb[0]-rgb[2]
    for box in targets:
        before,held,after=(mean(image,box) for image in (running,paused,resumed))
        if warmth(held)-warmth(before)<4 or warmth(held)-warmth(after)<4:
            raise ValueError("pause-cabin: real warm stationary reflection missing")
        if max(abs(a-b) for a,b in zip(before,after))>5:
            raise ValueError("pause-cabin: original trim did not restore")
        if max(held)>175:
            raise ValueError("pause-cabin: excessive bright trim")
    for box in unchanged:
        before,held,after=(mean(image,box) for image in (running,paused,resumed))
        if max(abs(a-b) for a,b in zip(before,held))>5 or max(abs(a-b) for a,b in zip(before,after))>5:
            raise ValueError("pause-cabin: unrelated interior changed")
    for image in (running,paused,resumed):
        if max(ImageStat.Stat(image.crop(exterior)).stddev)<2:
            raise ValueError("pause-cabin: original native rain texture missing")
    print("pause-cabin: local warm pause and original material restore verified")


def snow_sill_regions(image):
    # Native portrait viewport and the exact existing windowAbove opening.
    w,h=image.size
    if w/h>.60:
        raise ValueError("snow-sill: expected native tall bedroom")
    aw=min(w*.84,h*.33*1.28)
    ah=aw/1.28
    x,y=(w-aw)/2,h*.14
    # On the required 440pt iPhone viewport the original Canvas's
    # width-dependent depth lies strictly inside its 5...14pt bounds.
    # The native receipt separately checks the actual measured geometry.
    depth=aw*.023
    top=y+ah+depth*1.02
    rh=depth*.68
    def roi(left,right):
        return (int(x+aw*left),int(top+rh*.27),int(x+aw*right),int(top+rh*.73))
    return roi(.20,.80),(roi(.025,.055),roi(.945,.975))


def verify_snow_sill_pair(clear,dimmed):
    if clear.size!=dimmed.size:
        raise ValueError("snow-sill: expected same native viewport")
    target,controls=snow_sill_regions(clear)
    def ratio(box):
        before=ImageStat.Stat(clear.crop(box).convert("L")).mean[0]
        after=ImageStat.Stat(dimmed.crop(box).convert("L")).mean[0]
        if before<8 or after<2:
            raise ValueError("snow-sill: actual visible warm sill texture required")
        return after/before
    references=[ratio(box) for box in controls]
    global_change=sum(references)/len(references)
    local_change=ratio(target)
    if not .20<=global_change<=.99 or max(references)-min(references)>.10:
        raise ValueError("snow-sill: same surrounding global dim required")
    if local_change>=min(references)*.93:
        raise ValueError("snow-sill: additional local attenuation missing")
    if local_change<=global_change*.45:
        raise ValueError("snow-sill: excessive local blackout")
    print(f"snow-sill: actual global {global_change:.3f}, local {local_change:.3f}")


def verify_snow_bedroom_landscape(image):
    # The actual landscape handshake independently proves the window and
    # primary control bounds and continuing original decoded player. Keep
    # an image-level warm right-side room check away from text/buttons.
    w,h=image.size
    if w<=h:
        raise ValueError("sleep-bedroom-landscape: expected native landscape")
    wall=image.crop((int(w*.955),int(h*.30),int(w*.982),int(h*.38)))
    red,green,blue=ImageStat.Stat(wall).mean
    if red-blue<3 or red<10:
        raise ValueError("sleep-bedroom-landscape: expected warm room at the right edge")


def verify_gallery_artwork_pair(upright, wide):
    # Both photographs are inspected in the original phone portrait picker.
    # Real source orientation, fit, native mount/owner and zero state changes
    # are independently asserted by the actual app; no invented photo ROI.
    if upright.size != wide.size or upright.height <= upright.width:
        raise ValueError("gallery-artwork: expected same native portrait screenshots")
    if ImageChops.difference(upright, wide).getbbox() is None:
        raise ValueError("gallery-artwork: expected two distinct actual frames")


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
        with Image.open(captures["FocusHaven-iPhone-local-movie-still.png"]) as first, Image.open(captures["FocusHaven-iPhone-local-movie-still-second.png"]) as second:
            verify_local_movie_still_pair(first.convert("RGB"),second.convert("RGB"))
        for orientation in ("portrait","landscape"):
            stem=f"FocusHaven-iPhone-train-{orientation}"
            with Image.open(captures[f"{stem}.png"]) as original, Image.open(captures[f"{stem}-night.png"]) as night:
                verify_cabin_material(original.convert("RGB"),night.convert("RGB"),orientation)
            with Image.open(captures[f"{stem}.png"]) as original, Image.open(captures[f"{stem}-seat-left.png"]) as alternate:
                verify_cabin_perspective(original.convert("RGB"),alternate.convert("RGB"),orientation)
        with Image.open(captures["FocusHaven-iPhone-train-portrait.png"]) as original, \
             Image.open(captures["FocusHaven-iPhone-train-study-desk.png"]) as desk:
            verify_study_desk_capture(original.convert("RGB"),desk.convert("RGB"))
        with Image.open(captures["FocusHaven-iPhone-train-study-desk-cabin.png"]) as desk_cabin:
            verify_desk_cabin_capture(desk_cabin.convert("RGB"))
        with Image.open(captures["FocusHaven-iPhone-sleep-night-sleeper.png"]) as night_sleeper:
            verify_night_sleeper_capture(night_sleeper.convert("RGB"))
        for orientation,stem in (("portrait","FocusHaven-iPhone-focus-window-glance"),
                                 ("landscape","FocusHaven-iPhone-focus-window-glance-landscape")):
            with Image.open(captures[f"{stem}.png"]) as original, Image.open(captures[f"{stem}-lamp.png"]) as lit:
                verify_cabin_reading_lamp(original.convert("RGB"),lit.convert("RGB"),orientation)
        prefix="FocusHaven-iPhone-"
        with Image.open(captures[prefix+"focus-gallery-artwork-upright.png"]) as upright, \
             Image.open(captures[prefix+"focus-gallery-artwork-wide.png"]) as wide:
            verify_gallery_artwork_pair(upright.convert("RGB"),wide.convert("RGB"))
        with Image.open(captures[prefix+"focus-window-glance-glass-clear.png"]) as clear, \
             Image.open(captures[prefix+"focus-window-glance-glass.png"]) as marked:
            verify_rain_glass_capture(clear.convert("RGB"),marked.convert("RGB"))
        with Image.open(captures[prefix+"sleep-sanctuary.png"]) as original, \
             Image.open(captures[prefix+"sleep-bedroom.png"]) as dynamic, \
             Image.open(captures[prefix+"sleep-bedroom-still.png"]) as still, \
             Image.open(captures[prefix+"sleep-bedroom-still-second.png"]) as second:
            verify_snow_bedroom(*(image.convert("RGB") for image in (original,dynamic,still,second)))
        with Image.open(captures[prefix+"sleep-bedroom-details.png"]) as details, \
             Image.open(captures[prefix+"sleep-bedroom.png"]) as dynamic:
            verify_snow_bedroom_details(dynamic.convert("RGB"),details.convert("RGB"))
        with Image.open(captures[prefix+"sleep-bedroom-landscape.png"]) as landscape:
            verify_snow_bedroom_landscape(landscape.convert("RGB"))
        with Image.open(captures[prefix+"sleep-bedroom-sill-clear.png"]) as clear, \
             Image.open(captures[prefix+"sleep-bedroom-sill-dim.png"]) as dimmed:
            verify_snow_sill_pair(clear.convert("RGB"),dimmed.convert("RGB"))
        with Image.open(captures[prefix+"focus-pause-cabin-running.png"]) as running, \
             Image.open(captures[prefix+"focus-pause-cabin-paused.png"]) as paused, \
             Image.open(captures[prefix+"focus-pause-cabin-resumed.png"]) as resumed:
            verify_pause_cabin(running.convert("RGB"),paused.convert("RGB"),resumed.convert("RGB"))
        for clear_name,closed_name in (
                ("sleep-bedroom-still-second","sleep-bedroom-curtain"),
                ("sleep-bedroom-curtain-landscape-clear","sleep-bedroom-curtain-landscape")):
            with Image.open(captures[prefix+clear_name+".png"]) as clear, Image.open(captures[prefix+closed_name+".png"]) as closed:
                verify_half_curtain_capture(clear.convert("RGB"),closed.convert("RGB"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--batch", action="store_true")
    parser.add_argument("--family", choices=("iPhone","iPad"), help="Enforce the selected matrix device")
    parser.add_argument("--single", action="store_true", help="Verify one screenshot during capture")
    parser.add_argument("--rain-portrait-pair",type=Path,help="Verify the actual second native portrait before capture acknowledgment")
    parser.add_argument("--local-movie-still-pair",type=Path,help="Verify the real local filled static native viewport pair before acknowledgment")
    parser.add_argument("--reading-lamp-capture",type=Path,help="Verify actual local cabin light against the same native unlit glance before acknowledgment")
    parser.add_argument("--study-desk-capture",type=Path,help="Verify actual local study desk material against original portrait before acknowledgment")
    parser.add_argument("--desk-cabin",action="store_true",help="Verify actual full-height portrait desk cabin pixel separation before acknowledgment")
    parser.add_argument("--night-sleeper",action="store_true",help="Verify actual portrait night sleeper pane and quiet berth before acknowledgment")
    parser.add_argument("--rain-glass-capture",type=Path,help="Verify sparse actual near-glass marks against the same original static portrait before acknowledgment")
    parser.add_argument("--half-curtain-capture",type=Path,help="Verify actual same-native static half curtain pair")
    parser.add_argument("--snow-sill-pair",type=Path,help="Verify actual local sill attenuation against surrounding global dim")
    parser.add_argument("--gallery-artwork-pair",type=Path,
                        help="Verify the two actual portrait picker frames before acknowledgment")
    parser.add_argument("--pause-cabin-pair",nargs=2,type=Path,metavar=("PAUSED","RESUMED"),
                        help="Verify actual pause reflection and original cabin restore")
    parser.add_argument("--snow-bedroom-details",type=Path,help="Verify the genuine expanded lower details capture against its original dynamic portrait")
    parser.add_argument("--snow-bedroom-captures",nargs=3,type=Path,metavar=("DYNAMIC","STILL","SECOND"),
                        help="Strictly check the actual same-process bedroom phase captures before acknowledgment")
    args = parser.parse_args()
    try:
        if args.snow_bedroom_details is not None:
            verify_capture(args.directory)
            verify_capture(args.snow_bedroom_details)
            with Image.open(args.directory) as original,Image.open(args.snow_bedroom_details) as expanded:
                verify_snow_bedroom_details(original.convert("RGB"),expanded.convert("RGB"))
        elif args.snow_bedroom_captures is not None:
            paths=(args.directory,*args.snow_bedroom_captures)
            for path in paths:
                verify_capture(path)
            images=[]
            for path in paths:
                with Image.open(path) as source:
                    images.append(source.convert("RGB"))
            verify_snow_bedroom(*images)
        elif args.pause_cabin_pair is not None:
            paths=(args.directory,*args.pause_cabin_pair)
            images=[]
            for path in paths:
                verify_capture(path)
                with Image.open(path) as source: images.append(source.convert("RGB"))
            verify_pause_cabin(*images)
        elif args.gallery_artwork_pair is not None:
            verify_capture(args.directory)
            verify_capture(args.gallery_artwork_pair)
            with Image.open(args.directory) as upright,Image.open(args.gallery_artwork_pair) as wide:
                verify_gallery_artwork_pair(upright.convert("RGB"),wide.convert("RGB"))
        elif args.snow_sill_pair is not None:
            verify_capture(args.directory)
            verify_capture(args.snow_sill_pair)
            with Image.open(args.directory) as clear,Image.open(args.snow_sill_pair) as dimmed:
                verify_snow_sill_pair(clear.convert("RGB"),dimmed.convert("RGB"))
        elif args.half_curtain_capture is not None:
            verify_capture(args.directory)
            verify_capture(args.half_curtain_capture)
            with Image.open(args.directory) as clear, Image.open(args.half_curtain_capture) as closed:
                verify_half_curtain_capture(clear.convert("RGB"),closed.convert("RGB"))
        elif args.rain_glass_capture is not None:
            verify_capture(args.directory)
            verify_capture(args.rain_glass_capture)
            with Image.open(args.directory) as clear, Image.open(args.rain_glass_capture) as marked:
                verify_rain_glass_capture(clear.convert("RGB"),marked.convert("RGB"))
        elif args.night_sleeper:
            verify_capture(args.directory)
            with Image.open(args.directory) as sleeper:
                verify_night_sleeper_capture(sleeper.convert("RGB"))
        elif args.desk_cabin:
            verify_capture(args.directory)
            with Image.open(args.directory) as cabin:
                verify_desk_cabin_capture(cabin.convert("RGB"))
        elif args.study_desk_capture is not None:
            verify_capture(args.directory)
            verify_capture(args.study_desk_capture)
            with Image.open(args.directory) as original,Image.open(args.study_desk_capture) as desk:
                verify_study_desk_capture(original.convert("RGB"),desk.convert("RGB"))
        elif args.reading_lamp_capture is not None:
            verify_capture(args.directory)
            verify_capture(args.reading_lamp_capture)
            with Image.open(args.directory) as original, Image.open(args.reading_lamp_capture) as lit:
                orientation="portrait" if original.height>original.width else "landscape"
                verify_cabin_reading_lamp(original.convert("RGB"),lit.convert("RGB"),orientation)
        elif args.local_movie_still_pair is not None:
            verify_capture(args.directory)
            verify_capture(args.local_movie_still_pair)
            with Image.open(args.directory) as first, Image.open(args.local_movie_still_pair) as second:
                verify_local_movie_still_pair(first.convert("RGB"),second.convert("RGB"))
        elif args.rain_portrait_pair is not None:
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
