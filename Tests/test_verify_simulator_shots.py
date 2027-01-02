"""Synthetic fixtures test the checker, not the iOS UI or real animation."""
from contextlib import redirect_stdout
from io import StringIO
from pathlib import Path
import sys
import tempfile
import unittest
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "Scripts"))
from verify_simulator_shots import required_batch_shots, verify, verify_rain_portrait_pair, train_window_regions, verify_local_movie_still_pair, rain_glass_regions, verify_rain_glass_capture, half_curtain_regions, verify_half_curtain_capture, snow_sill_regions, verify_snow_sill_pair, pause_cabin_regions, verify_pause_cabin


class ScreenshotGateTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.directory = Path(self.temp.name)
        self.addCleanup(self.temp.cleanup)

    def fixture(self, name, *, color=(0, 0, 0), patterned=False):
        if patterned and name.endswith("-sleep-final-dim-preview.png"):
            image=Image.new("RGB",(600,1300),(36,32,29))
            draw=ImageDraw.Draw(image)
            draw.rectangle((100,650,500,1100),fill=(65,70,73))
            draw.rectangle((150,700,450,735),fill=(205,205,205))
            draw.rectangle((150,810,450,860),fill=(180,185,195))
            image.save(self.directory/name)
            return
        if patterned and name.endswith("-sleep-night-sleeper.png"):
            from verify_simulator_shots import night_sleeper_regions
            image=Image.new("RGB",(600,1300),(28,31,34))
            scene,left,right,pillow,blanket,controls=night_sleeper_regions(image)
            draw=ImageDraw.Draw(image)
            x,y,r,b=scene
            for row in range(y,b):
                shade=14+(row%16)*3
                draw.line((x,row,r-1,row),fill=(shade,shade+14,shade+4))
            draw.rectangle(pillow,fill=(47,49,45))
            draw.rectangle(blanket,fill=(38,32,28))
            x,y,r,b=controls
            draw.rectangle((x+50,y+35,r-50,y+80),fill=(155,155,155))
            image.save(self.directory/name)
            return
        if patterned and name.endswith("-train-study-desk-cabin.png"):
            from verify_simulator_shots import desk_cabin_regions
            image=Image.new("RGB",(600,1300),(41,44,47))
            scene,left,right,desk,controls=desk_cabin_regions(image)
            draw=ImageDraw.Draw(image)
            x,y,r,b=scene
            for row in range(y,b):
                value=25+(row%16)*4
                draw.line((x,row,r-1,row),fill=(value,value+24,value+6))
            draw.rectangle(desk,fill=(93,78,60))
            x,y,r,b=controls
            draw.rectangle((x+50,y+20,r-50,y+65),fill=(190,190,190))
            image.save(self.directory/name)
            return
        if patterned and name.endswith(("-focus-pause-cabin-running.png","-focus-pause-cabin-paused.png","-focus-pause-cabin-resumed.png")):
            image=Image.new("RGB",(600,1300),(45,52,58))
            draw=ImageDraw.Draw(image)
            draw.rectangle((65,210,535,990),fill=(30,80,45))
            draw.rectangle((110,295,165,650),fill=(85,125,90))
            draw.rectangle((230,390,410,530),fill=(220,220,220))
            targets,controls,exterior=pause_cabin_regions(image)
            draw.rectangle(exterior,fill=(45,100,55))
            l,t,r,b=exterior
            draw.rectangle((l,t,(l+r)//2,b),fill=(80,135,85))
            for box in controls:
                draw.rectangle(box,fill=(45,52,58))
            for box in targets:
                draw.rectangle(box,fill=(80,60,42) if name.endswith("-paused.png") else (45,52,58))
            image.save(self.directory/name)
            return
        if patterned and name.endswith(("-sleep-bedroom-sill-clear.png","-sleep-bedroom-sill-dim.png")):
            dimmed=name.endswith("-sill-dim.png")
            image=Image.new("RGB",(600,1300),(54,44,37) if dimmed else (80,65,55))
            draw=ImageDraw.Draw(image)
            draw.rectangle((70,190,530,530),fill=(105,128,145) if dimmed else (158,190,215))
            draw.rectangle((100,240,300,490),fill=(36,38,40) if dimmed else (54,57,60))
            target,_=snow_sill_regions(image)
            if dimmed:
                draw.rectangle(target,fill=(42,34,29))
            image.save(self.directory/name)
            return
        image = Image.new("RGB", (800, 600) if name.endswith(("-rain-landscape.png","-train-landscape.png","-multi-route-editor-landscape.png","-train-landscape-night.png","-train-landscape-seat-left.png","-focus-window-glance-landscape.png","-focus-window-glance-landscape-lamp.png","-focus-window-glance-landscape-glass.png","-focus-destination-only-landscape.png","-sleep-bedroom-landscape.png","-sleep-bedroom-curtain-landscape.png","-sleep-bedroom-curtain-landscape-clear.png","-immersive-plan-landscape.png","-local-movie-pair-landscape.png","-coast-landscape.png","-snow-train-landscape.png")) else (600, 800), color)
        if patterned:
            if "focus-seat-away" in name:
                draw=ImageDraw.Draw(image)
                draw.rectangle((110,45,490,105),fill=(150,150,150))
                draw.rectangle((190,340,410,365),fill=(150,150,150))
                draw.rectangle((110,665,490,745),fill=(150,150,150))
            elif "sleep-stop-receipt" in name:
                draw=ImageDraw.Draw(image)
                draw.rectangle((220,275,380,295),fill=(150,150,150))
                draw.rectangle((230,410,370,425),fill=(175,175,175))
                draw.rectangle((240,465,360,480),fill=(120,120,120))
            elif "sleep-lights-out" in name or "sleep-untimed-black" in name:
                draw=ImageDraw.Draw(image)
                draw.rectangle((110,45,490,105),fill=(150,150,150))
                draw.rectangle((110,665,490,745),fill=(150,150,150))
            elif "-quiet-" in name or "night-window-immersive" in name:
                ImageDraw.Draw(image).rectangle((150, 280, 450, 520), fill=(160, 160, 160))
            else:
                ImageDraw.Draw(image).rectangle((0, 0, 300, 800), fill=(160, 160, 160))
        if patterned and name.endswith("-focus-gallery-artwork-wide.png"):
            ImageDraw.Draw(image).rectangle((140,260,470,500),fill=(90,125,105))
        if "-second" in name:
            ImageDraw.Draw(image).rectangle((450, 450, 550, 550), fill=(220, 100, 30))
        if name.endswith("-rain-portrait-second.png"):
            draw=ImageDraw.Draw(image)
            draw.rectangle((20,170,45,200),fill=(190,185,180))
            draw.rectangle((530,170,555,200),fill=(20,30,35))
        if name.endswith("-train-portrait-second.png"):
            draw=ImageDraw.Draw(image)
            draw.rectangle((130,165,160,188),fill=(190,185,180))
            draw.rectangle((435,165,465,188),fill=(25,45,60))
        if patterned and name.endswith(("-snow-train-portrait.png","-snow-train-landscape.png")):
            from verify_simulator_shots import snow_train_window_regions
            scenic,outside=snow_train_window_regions(image)
            draw=ImageDraw.Draw(image)
            for x,y,r,b in scenic+outside:
                for row in range(y,b):
                    value=40+(row%17)*4
                    draw.line((x,row,r-1,row),fill=(value,value+5,value+10))
        if patterned and name.endswith(("-coast-portrait.png","-coast-landscape.png","-coast-glance-portrait.png","-rain-pane-portrait.png")):
            w,h=image.size
            portrait=w<=h
            aw=min(w*(.86 if portrait else .84),h*(.40 if portrait else .76)*16/9)
            ah=aw*9/16
            x,y=(w-aw)/2,(h-ah)*(.30 if portrait else .35)
            draw=ImageDraw.Draw(image)
            draw.rectangle((0,0,w,h),fill=(32,34,36))
            for row in range(int(y),int(y+ah)):
                shade=30+(row%20)*3
                draw.line((int(x),row,int(x+aw),row),fill=(shade,shade+7,shade+15))
            for row in range(int(h*.68),int(h*.80)):
                shade=22+(row%14)
                draw.line((0,row,int(w*.065),row),fill=(shade,shade,shade+2))
                draw.line((int(w*.935),row,w,row),fill=(shade,shade,shade+2))
        if patterned and "focus-window-glance" in name:
            w,h=image.size
            draw=ImageDraw.Draw(image)
            for left,right in ((.01,.025),(.975,.99)):
                color=(91,81,66) if name.endswith("-lamp.png") and left>.5 else (55,65,77)
                draw.rectangle((int(w*left),int(h*.67),int(w*right),int(h*.77)),fill=color)
        if patterned and name.endswith(("-focus-window-glance-glass-clear.png","-focus-window-glance-glass.png")):
            draw=ImageDraw.Draw(image)
            bands,_=rain_glass_regions(image)
            for x,y,r,b in bands:
                for row in range(y,b):
                    value=60+(row%9)*4
                    draw.line((x,row,r-1,row),fill=(value,value+5,value+10))
                if name.endswith("-glass.png"):
                    for i in range(3):
                        cx=x+10+i*8;cy=y+8+i*11
                        draw.ellipse((cx,cy,cx+2,cy+4),fill=(154,179,183))
        if patterned and name.endswith(("-train-landscape.png","-train-portrait.png","-train-landscape-night.png","-train-portrait-night.png")):
            w,h=image.size
            draw=ImageDraw.Draw(image)
            pigment=(70,76,80) if name.endswith("-night.png") else (105,111,118)
            for left,right in ((.01,.025),(.975,.99)):
                draw.rectangle((int(w*left),int(h*.27),int(w*right),int(h*.40)),fill=pigment)
        if patterned and name.endswith(("-train-portrait.png","-train-study-desk.png")):
            from verify_simulator_shots import study_desk_regions
            target,_=study_desk_regions(image)
            # Synthetic warm tabletop/local original seat only; real
            # native pixels and ownership are independently required.
            ImageDraw.Draw(image).rectangle(target,fill=(94,80,62) if name.endswith("-study-desk.png") else (32,44,59))
        if patterned and name.endswith(("-train-landscape-seat-left.png","-train-portrait-seat-left.png")):
            w,h=image.size
            draw=ImageDraw.Draw(image)
            for left,right in ((.01,.025),(.975,.99)):
                draw.rectangle((int(w*left),int(h*.56),int(w*right),int(h*.74)),fill=(45,64,81))
        if patterned and name.endswith(("-local-movie-still.png","-local-movie-still-second.png")):
            # Synthetic static textured window regions, distinct timer
            # rectangles outside these regions. Native state is tested elsewhere.
            draw=ImageDraw.Draw(image)
            for _,bands in train_window_regions(image):
                for _,_,_,_,box in bands:
                    x,y,r,b=box
                    for row in range(y,b):
                        value=55+(row%8)*4
                        draw.line((x,row,r-1,row),fill=(value,value+7,value+13))
        if patterned and "-sleep-bedroom" in name:
            w,h=image.size
            draw=ImageDraw.Draw(image)
            for left,right in ((.018,.045),(.955,.982)):
                draw.rectangle((int(w*left),int(h*.30),int(w*right),int(h*.38)),fill=(76,57,43))
        if patterned and name.endswith("-sleep-bedroom-details.png"):
            # Synthetic lower interface only. Actual native scroll and same
            # real timer/player evidence are separately required.
            w,h=image.size
            ImageDraw.Draw(image).rectangle((int(w*.23),int(h*.67),int(w*.77),int(h*.80)),fill=(90,118,102))
        if patterned and name.endswith(("-sleep-bedroom-still.png","-sleep-bedroom-still-second.png",
                                      "-sleep-bedroom-curtain.png","-sleep-bedroom-curtain-landscape-clear.png",
                                      "-sleep-bedroom-curtain-landscape.png")):
            draw=ImageDraw.Draw(image)
            sides,untouched=half_curtain_regions(image)
            closed=name.endswith(("-sleep-bedroom-curtain.png","-sleep-bedroom-curtain-landscape.png"))
            for x,y,r,b in sides:
                for row in range(y,b):
                    value=65+(row%9)*5
                    color=(62,43,32) if closed else (value,value+5,value+11)
                    draw.line((x,row,r-1,row),fill=color)
            # Independent stable centre and exterior texture.
            for x,y,r,b in untouched:
                draw.rectangle((x,y,r-1,b-1),fill=(76,57,43))
        if patterned and name.endswith("-arrival-ticket.png"):
            # Synthetic gate fixture only; actual production proof still
            # needs the native request, summary, capture ACK and Close.
            image=Image.new("RGB",image.size,(9,23,25))
            draw=ImageDraw.Draw(image)
            draw.rectangle((65,125,535,490),fill=(245,242,227))
            draw.rectangle((88,143,512,270),fill=(33,91,82))
            draw.rectangle((120,320,245,365),fill=(20,48,46))
        if patterned and name.endswith("-local-movie-inspection.png"):
            image=Image.new("RGB",image.size,(16,20,24))
            draw=ImageDraw.Draw(image)
            draw.rectangle((90,300,249,383),fill=(46,184,168))
            draw.rectangle((350,200,509,484),fill=(201,133,54))
        image.save(self.directory / name)

    def batch(self, family=None):
        for name in required_batch_shots(family):
            self.fixture(name, patterned=not name.endswith("wind-down-curtain.png"))

    def validate(self, *, batch=False, family=None):
        with redirect_stdout(StringIO()):
            verify(self.directory, batch=batch, family=family)

    def test_missing_or_wrong_orientation_study_desk_is_required(self):
        self.batch("iPhone")
        path=self.directory/"FocusHaven-iPhone-train-study-desk.png"
        original=path.read_bytes()
        path.unlink()
        with self.assertRaisesRegex(ValueError,"train-study-desk"):
            self.validate(batch=True,family="iPhone")
        path.write_bytes(original)
        image=Image.new("RGB",(800,600),(0,0,0))
        ImageDraw.Draw(image).rectangle((50,50,750,550),fill=(180,180,180))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"portrait"):
            self.validate(batch=True,family="iPhone")

    def test_study_desk_requires_local_changed_material_and_untouched_opposite(self):
        from verify_simulator_shots import study_desk_regions,verify_study_desk_capture
        original=Image.new("RGB",(1320,2868),(32,44,59))
        desk=original.copy()
        target,opposite=study_desk_regions(original)
        ImageDraw.Draw(desk).rectangle(target,fill=(94,80,62))
        verify_study_desk_capture(original,desk)
        with self.assertRaisesRegex(ValueError,"warm local tabletop"):
            verify_study_desk_capture(original,original)
        ImageDraw.Draw(desk).rectangle(opposite,fill=(94,80,62))
        with self.assertRaisesRegex(ValueError,"opposite cabin wall"):
            verify_study_desk_capture(original,desk)

    def test_stopwatch_next_requires_real_portrait_original(self):
        self.batch("iPhone")
        path=self.directory/"FocusHaven-iPhone-stopwatch-next.png"
        path.unlink()
        with self.assertRaisesRegex(ValueError,"stopwatch-next"):
            self.validate(batch=True,family="iPhone")
        landscape=Image.new("RGB",(800,600),(0,0,0))
        ImageDraw.Draw(landscape).rectangle((50,50,750,550),fill=(150,150,150))
        landscape.save(path)
        with self.assertRaisesRegex(ValueError,"portrait"):
            self.validate(batch=True,family="iPhone")

    def test_missing_night_sleeper_is_required(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-sleep-night-sleeper.png").unlink()
        with self.assertRaisesRegex(ValueError,"sleep-night-sleeper"):
            self.validate(batch=True,family="iPhone")

    def test_night_sleeper_requires_real_window_berth_and_controls(self):
        from verify_simulator_shots import night_sleeper_regions,verify_night_sleeper_capture
        name="FocusHaven-iPhone-sleep-night-sleeper.png"
        self.fixture(name,patterned=True)
        with Image.open(self.directory/name) as f: image=f.convert("RGB")
        verify_night_sleeper_capture(image)
        scene,left,right,pillow,blanket,controls=night_sleeper_regions(image)
        for region,color,message in ((scene,(28,31,34),"original rainforest"),
                                      (right,(20,55,25),"interior walls"),
                                      (pillow,(28,31,34),"berth material"),
                                      (blanket,(28,31,34),"berth material"),
                                      (controls,(28,31,34),"lower controls")):
            rejected=image.copy()
            ImageDraw.Draw(rejected).rectangle(region,fill=color)
            with self.assertRaisesRegex(ValueError,message):
                verify_night_sleeper_capture(rejected)
        with self.assertRaisesRegex(ValueError,"tall portrait"):
            verify_night_sleeper_capture(Image.new("RGB",(800,600)))

    def test_missing_full_desk_cabin_is_required(self):
        self.batch("iPhone")
        path=self.directory/"FocusHaven-iPhone-train-study-desk-cabin.png"
        path.unlink()
        with self.assertRaisesRegex(ValueError,"train-study-desk-cabin"):
            self.validate(batch=True,family="iPhone")

    def test_full_desk_cabin_image_requires_separated_scene_table_and_controls(self):
        from verify_simulator_shots import desk_cabin_regions,verify_desk_cabin_capture
        name="FocusHaven-iPhone-train-study-desk-cabin.png"
        self.fixture(name,patterned=True)
        with Image.open(self.directory/name) as f: image=f.convert("RGB")
        verify_desk_cabin_capture(image)
        scene,left,right,desk,controls=desk_cabin_regions(image)
        for region,color,message in ((scene,(41,44,47),"green rain window"),
                                      (left,(45,90,55),"exterior extends"),
                                      (desk,(40,45,48),"warm tabletop"),
                                      (controls,(40,45,48),"lower controls")):
            invalid=image.copy()
            ImageDraw.Draw(invalid).rectangle(region,fill=color)
            with self.assertRaisesRegex(ValueError,message):
                verify_desk_cabin_capture(invalid)
        with self.assertRaisesRegex(ValueError,"tall portrait"):
            verify_desk_cabin_capture(Image.new("RGB",(800,600)))

    def test_missing_pause_cabin_restore_is_required(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-focus-pause-cabin-resumed.png").unlink()
        with self.assertRaisesRegex(ValueError,"focus-pause-cabin-resumed"):
            self.validate(batch=True,family="iPhone")

    def test_pause_cabin_requires_warm_local_cue_and_real_restore(self):
        images=[]
        for suffix in ("running","paused","resumed"):
            name=f"FocusHaven-iPhone-focus-pause-cabin-{suffix}.png"
            self.fixture(name,patterned=True)
            with Image.open(self.directory/name) as source:
                images.append(source.convert("RGB"))
        running,paused,resumed=images
        verify_pause_cabin(running,paused,resumed)
        with self.assertRaisesRegex(ValueError,"warm stationary reflection"):
            verify_pause_cabin(running,running,resumed)
        # A nonrestored material remains unaccepted even when the real
        # Pause produced the required warm local reflection.
        incorrectly_restored=resumed.copy()
        targets,controls,_=pause_cabin_regions(resumed)
        ImageDraw.Draw(incorrectly_restored).rectangle(targets[0],fill=(66,51,47))
        with self.assertRaisesRegex(ValueError,"original trim did not restore"):
            verify_pause_cabin(running,paused,incorrectly_restored)
        contaminated=paused.copy()
        ImageDraw.Draw(contaminated).rectangle(controls[0],fill=(90,80,60))
        with self.assertRaisesRegex(ValueError,"unrelated interior changed"):
            verify_pause_cabin(running,contaminated,resumed)

    def test_missing_snow_sill_pair_is_required(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-sleep-bedroom-sill-dim.png").unlink()
        with self.assertRaisesRegex(ValueError,"sleep-bedroom-sill-dim"):
            self.validate(batch=True,family="iPhone")

    def test_snow_sill_requires_local_change_not_just_global_dim(self):
        self.fixture("FocusHaven-iPhone-sleep-bedroom-sill-clear.png",patterned=True)
        self.fixture("FocusHaven-iPhone-sleep-bedroom-sill-dim.png",patterned=True)
        with Image.open(self.directory/"FocusHaven-iPhone-sleep-bedroom-sill-clear.png") as source:
            clear=source.convert("RGB")
        with Image.open(self.directory/"FocusHaven-iPhone-sleep-bedroom-sill-dim.png") as source:
            dimmed=source.convert("RGB")
        verify_snow_sill_pair(clear,dimmed)
        target,controls=snow_sill_regions(dimmed)
        global_only=dimmed.copy()
        ImageDraw.Draw(global_only).rectangle(target,fill=(54,44,37))
        with self.assertRaisesRegex(ValueError,"additional local attenuation"):
            verify_snow_sill_pair(clear,global_only)
        inconsistent=dimmed.copy()
        ImageDraw.Draw(inconsistent).rectangle(controls[0],fill=(80,65,55))
        with self.assertRaisesRegex(ValueError,"surrounding global dim"):
            verify_snow_sill_pair(clear,inconsistent)
        overdark=dimmed.copy()
        ImageDraw.Draw(overdark).rectangle(target,fill=(4,4,4))
        with self.assertRaisesRegex(ValueError,"excessive local blackout"):
            verify_snow_sill_pair(clear,overdark)

    def test_direct_closed_start_capture_is_required_and_portrait(self):
        from verify_simulator_shots import verify_capture
        self.batch("iPhone")
        path=self.directory/"FocusHaven-iPhone-sleep-direct-closed-start.png"
        path.unlink()
        with self.assertRaisesRegex(ValueError,"sleep-direct-closed-start"):
            self.validate(batch=True,family="iPhone")
        image=Image.new("RGB",(800,600),(30,40,50))
        ImageDraw.Draw(image).rectangle((50,50,400,440),fill=(160,160,160))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"actual portrait"):
            verify_capture(path)

    def test_missing_quiet_stop_receipt_is_required(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-sleep-stop-receipt.png").unlink()
        with self.assertRaisesRegex(ValueError,"sleep-stop-receipt"):
            self.validate(batch=True,family="iPhone")

    def test_quiet_stop_receipt_blank_or_bright_is_rejected(self):
        from verify_simulator_shots import verify_capture
        path=self.directory/"FocusHaven-iPhone-sleep-stop-receipt.png"
        Image.new("RGB",(600,800),(0,0,0)).save(path)
        with self.assertRaisesRegex(ValueError,"missing visible stop-receipt"):
            verify_capture(path)
        Image.new("RGB",(600,800),(70,70,70)).save(path)
        with self.assertRaisesRegex(ValueError,"low-light stop receipt"):
            verify_capture(path)
        self.fixture(path.name,patterned=True)
        with Image.open(path) as source:
            image=source.convert("RGB")
        ImageDraw.Draw(image).rectangle((15,150,55,600),fill=(75,75,75))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"black stop-receipt margin"):
            verify_capture(path)

    def test_batch_contract(self):
        self.batch()
        self.validate(batch=True)

    def test_iphone_matrix_contract(self):
        self.batch("iPhone")
        self.validate(batch=True, family="iPhone")

    def test_ipad_matrix_contract(self):
        self.batch("iPad")
        self.validate(batch=True, family="iPad")

    def test_wrong_family_rejected(self):
        self.batch("iPhone")
        with self.assertRaisesRegex(ValueError, "Unexpected device"):
            self.validate(batch=True,family="iPad")

    def test_missing_train_still_second_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-train-still-second.png").unlink()
        with self.assertRaisesRegex(ValueError,"train-still-second"):
            self.validate(batch=True,family="iPhone")

    def test_train_still_moving_background_rejected(self):
        self.batch("iPhone")
        path=self.directory / "FocusHaven-iPhone-train-still-second.png"
        with Image.open(path) as source:
            image=source.convert("RGB")
        ImageDraw.Draw(image).rectangle((130,165,160,188),fill=(210,190,170))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"unexpected moving background"):
            self.validate(batch=True,family="iPhone")

    def test_train_still_actual_lower_right_region_rejects_motion(self):
        self.batch("iPhone")
        path=self.directory / "FocusHaven-iPhone-train-still-second.png"
        with Image.open(path) as source:
            image=source.convert("RGB")
        # Shared new lower-right background ROI is inside this area.
        ImageDraw.Draw(image).rectangle((445,275,485,300),fill=(220,200,180))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"unexpected moving background"):
            self.validate(batch=True,family="iPhone")

    def test_train_still_old_ticking_digit_area_not_background(self):
        self.batch("iPhone")
        path=self.directory / "FocusHaven-iPhone-train-still-second.png"
        with Image.open(path) as source:
            image=source.convert("RGB")
        # The former lower-right extent included real digits, not leaves.
        ImageDraw.Draw(image).rectangle((440,315,485,340),fill=(240,240,240))
        image.save(path)
        self.validate(batch=True,family="iPhone")

    def test_targeted_rain_pair_rejects_wrong_native_shape(self):
        a=Image.new("RGB",(600,800),(30,40,50))
        b=Image.new("RGB",(800,600),(40,45,55))
        with self.assertRaisesRegex(ValueError,"native portrait pair"):
            verify_rain_portrait_pair(a,b)

    def test_targeted_rain_pair_rejects_center_only_change(self):
        a=Image.new("RGB",(600,800),(30,40,50))
        b=a.copy()
        ImageDraw.Draw(b).rectangle((250,320,350,480),fill=(220,220,220))
        with self.assertRaisesRegex(ValueError,"both unobstructed background sides"):
            verify_rain_portrait_pair(a,b)

    def test_blank_train_still_rejected(self):
        self.batch("iPhone")
        self.fixture("FocusHaven-iPhone-train-still.png")
        with self.assertRaisesRegex(ValueError,"blank"):
            self.validate(batch=True,family="iPhone")

    def test_missing_shortened_route_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-multi-route-shortened.png").unlink()
        with self.assertRaisesRegex(ValueError,"multi-route-shortened"):
            self.validate(batch=True,family="iPhone")

    def test_blank_shortened_route_rejected(self):
        self.batch("iPhone")
        self.fixture("FocusHaven-iPhone-multi-route-shortened.png")
        with self.assertRaisesRegex(ValueError,"blank"):
            self.validate(batch=True,family="iPhone")

    def test_missing_remaining_route_ticket_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-multi-route-remaining.png").unlink()
        with self.assertRaisesRegex(ValueError,"multi-route-remaining"):
            self.validate(batch=True,family="iPhone")

    def test_blank_remaining_route_ticket_rejected(self):
        self.batch("iPhone")
        self.fixture("FocusHaven-iPhone-multi-route-remaining.png")
        with self.assertRaisesRegex(ValueError,"blank"):
            self.validate(batch=True,family="iPhone")

    def test_wrong_remaining_route_ticket_orientation_rejected(self):
        self.batch("iPhone")
        image=Image.new("RGB",(800,600),(0,0,0))
        ImageDraw.Draw(image).rectangle((50,50,750,550),fill=(180,180,180))
        image.save(self.directory / "FocusHaven-iPhone-multi-route-remaining.png")
        with self.assertRaisesRegex(ValueError,"portrait"):
            self.validate(batch=True,family="iPhone")

    def test_missing_rain_glass_capture_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-focus-window-glance-glass-clear.png").unlink()
        with self.assertRaisesRegex(ValueError,"glass-clear"):
            self.validate(batch=True,family="iPhone")

    def rain_glass_pair(self):
        self.fixture("FocusHaven-iPhone-focus-window-glance-glass-clear.png",patterned=True)
        self.fixture("FocusHaven-iPhone-focus-window-glance-glass.png",patterned=True)
        with Image.open(self.directory / "FocusHaven-iPhone-focus-window-glance-glass-clear.png") as a:
            clear=a.convert("RGB")
        with Image.open(self.directory / "FocusHaven-iPhone-focus-window-glance-glass.png") as b:
            marked=b.convert("RGB")
        return clear,marked

    def test_rain_glass_sparse_pair_passes(self):
        clear,marked=self.rain_glass_pair()
        verify_rain_glass_capture(clear,marked)

    def test_rain_glass_clock_only_or_identical_rejected(self):
        clear,_=self.rain_glass_pair()
        other=clear.copy()
        ImageDraw.Draw(other).rectangle((260,630,330,690),fill=(220,220,220))
        for changed in (clear,other):
            with self.assertRaisesRegex(ValueError,"all four side bands"):
                verify_rain_glass_capture(clear,changed)

    def test_rain_glass_one_side_rejected(self):
        clear,marked=self.rain_glass_pair()
        bands,_=rain_glass_regions(clear)
        for box in bands[2:]:marked.paste(clear.crop(box),box)
        with self.assertRaisesRegex(ValueError,"all four side bands"):
            verify_rain_glass_capture(clear,marked)

    def test_rain_glass_global_tint_or_clear_centre_rejected(self):
        clear,marked=self.rain_glass_pair()
        _,unchanged=rain_glass_regions(clear)
        ImageDraw.Draw(marked).rectangle(unchanged[0],fill=(180,180,180))
        with self.assertRaisesRegex(ValueError,"clear centre"):
            verify_rain_glass_capture(clear,marked)
        bands,_=rain_glass_regions(clear)
        large=clear.copy()
        for box in bands:ImageDraw.Draw(large).rectangle(box,fill=(200,200,200))
        with self.assertRaisesRegex(ValueError,"sparse local marks"):
            verify_rain_glass_capture(clear,large)

    def test_rain_glass_wrong_orientation_rejected(self):
        clear,marked=self.rain_glass_pair()
        with self.assertRaisesRegex(ValueError,"portrait viewport"):
            verify_rain_glass_capture(clear.transpose(Image.Transpose.ROTATE_90),
                                      marked.transpose(Image.Transpose.ROTATE_90))

    def test_missing_reading_lamp_rejected(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-focus-window-glance-landscape-lamp.png").unlink()
        with self.assertRaisesRegex(ValueError,"landscape-lamp"):
            self.validate(batch=True,family="iPhone")

    def test_reading_lamp_wrong_orientation_rejected(self):
        self.batch("iPhone")
        path=self.directory/"FocusHaven-iPhone-focus-window-glance-landscape-lamp.png"
        image=Image.new("RGB",(600,800),(20,20,20))
        ImageDraw.Draw(image).rectangle((10,10,300,650),fill=(180,130,80))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"landscape"):
            self.validate(batch=True,family="iPhone")

    def test_reading_lamp_timer_change_alone_rejected(self):
        self.batch("iPhone")
        stem="FocusHaven-iPhone-focus-window-glance"
        with Image.open(self.directory/f"{stem}.png") as source:
            image=source.convert("RGB")
        ImageDraw.Draw(image).rectangle((250,350,340,420),fill=(200,200,200))
        image.save(self.directory/f"{stem}-lamp.png")
        with self.assertRaisesRegex(ValueError,"actual local warm reading light"):
            self.validate(batch=True,family="iPhone")

    def test_reading_lamp_full_cabin_tint_rejected(self):
        self.batch("iPhone")
        path=self.directory/"FocusHaven-iPhone-focus-window-glance-lamp.png"
        with Image.open(path) as source:
            image=source.convert("RGB")
        w,h=image.size
        ImageDraw.Draw(image).rectangle((int(w*.01),int(h*.67),int(w*.025),int(h*.77)),fill=(91,81,66))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"opposite untouched cabin wall"):
            self.validate(batch=True,family="iPhone")

    def test_reading_lamp_cold_brightness_rejected(self):
        self.batch("iPhone")
        path=self.directory/"FocusHaven-iPhone-focus-window-glance-lamp.png"
        with Image.open(path) as source:
            image=source.convert("RGB")
        w,h=image.size
        ImageDraw.Draw(image).rectangle((int(w*.975),int(h*.67),int(w*.99),int(h*.77)),fill=(75,85,97))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"actual local warm reading light"):
            self.validate(batch=True,family="iPhone")

    def test_missing_ordinary_untimed_readout_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-sleep-ordinary-untimed.png").unlink()
        with self.assertRaisesRegex(ValueError,"sleep-ordinary-untimed"):
            self.validate(batch=True,family="iPhone")

    def test_blank_ordinary_untimed_readout_rejected(self):
        self.batch("iPhone")
        self.fixture("FocusHaven-iPhone-sleep-ordinary-untimed.png")
        with self.assertRaisesRegex(ValueError,"blank"):
            self.validate(batch=True,family="iPhone")

    def test_wrong_ordinary_untimed_orientation_rejected(self):
        self.batch("iPhone")
        path=self.directory/"FocusHaven-iPhone-sleep-ordinary-untimed.png"
        with Image.open(path) as source:
            rotated=source.transpose(Image.Transpose.ROTATE_90)
        rotated.save(path)
        with self.assertRaisesRegex(ValueError,"expected actual portrait screenshot"):
            self.validate(batch=True,family="iPhone")

    def test_missing_untimed_rest_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-sleep-untimed.png").unlink()
        with self.assertRaisesRegex(ValueError,"sleep-untimed"):
            self.validate(batch=True,family="iPhone")

    def test_blank_untimed_rest_rejected(self):
        self.batch("iPhone")
        self.fixture("FocusHaven-iPhone-sleep-untimed.png")
        with self.assertRaisesRegex(ValueError,"blank"):
            self.validate(batch=True,family="iPhone")

    def test_missing_breathing_cue_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-sleep-breathing.png").unlink()
        with self.assertRaisesRegex(ValueError,"sleep-breathing"):
            self.validate(batch=True,family="iPhone")

    def test_breathing_cue_wrong_orientation_rejected(self):
        self.fixture("FocusHaven-iPhone-sleep-breathing.png",patterned=True)
        path=self.directory / "FocusHaven-iPhone-sleep-breathing.png"
        with Image.open(path) as source:
            rotated=source.transpose(Image.Transpose.ROTATE_90)
        rotated.save(path)
        with self.assertRaisesRegex(ValueError,"portrait screenshot"):
            self.validate()

    def test_breathing_cue_blank_frame_rejected(self):
        self.fixture("FocusHaven-iPhone-sleep-breathing.png")
        with self.assertRaisesRegex(ValueError,"blank"):
            self.validate()

    def test_wrong_untimed_rest_orientation_rejected(self):
        self.batch("iPhone")
        image=Image.new("RGB",(800,600),(0,0,0))
        ImageDraw.Draw(image).rectangle((50,50,750,550),fill=(180,180,180))
        image.save(self.directory / "FocusHaven-iPhone-sleep-untimed.png")
        with self.assertRaisesRegex(ValueError,"portrait"):
            self.validate(batch=True,family="iPhone")

    def test_missing_local_pair_portrait_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-local-movie-pair-portrait.png").unlink()
        with self.assertRaisesRegex(ValueError,"local-movie-pair-portrait"):
            self.validate(batch=True,family="iPhone")

    def test_missing_local_pair_landscape_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-local-movie-pair-landscape.png").unlink()
        with self.assertRaisesRegex(ValueError,"local-movie-pair-landscape"):
            self.validate(batch=True,family="iPhone")

    def test_blank_local_pair_portrait_rejected(self):
        self.batch("iPhone")
        self.fixture("FocusHaven-iPhone-local-movie-pair-portrait.png")
        with self.assertRaisesRegex(ValueError,"blank"):
            self.validate(batch=True,family="iPhone")

    def test_blank_local_pair_landscape_rejected(self):
        self.batch("iPhone")
        self.fixture("FocusHaven-iPhone-local-movie-pair-landscape.png")
        with self.assertRaisesRegex(ValueError,"blank"):
            self.validate(batch=True,family="iPhone")

    def test_wrong_local_pair_portrait_orientation_rejected(self):
        self.batch("iPhone")
        image=Image.new("RGB",(800,600),(0,0,0))
        ImageDraw.Draw(image).rectangle((50,50,750,550),fill=(180,180,180))
        image.save(self.directory / "FocusHaven-iPhone-local-movie-pair-portrait.png")
        with self.assertRaisesRegex(ValueError,"portrait"):
            self.validate(batch=True,family="iPhone")

    def test_wrong_local_pair_landscape_orientation_rejected(self):
        self.batch("iPhone")
        image=Image.new("RGB",(600,800),(0,0,0))
        ImageDraw.Draw(image).rectangle((50,50,550,750),fill=(180,180,180))
        image.save(self.directory / "FocusHaven-iPhone-local-movie-pair-landscape.png")
        with self.assertRaisesRegex(ValueError,"landscape"):
            self.validate(batch=True,family="iPhone")

    def test_missing_stereo_balance_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-mixer-stereo-balance.png").unlink()
        with self.assertRaisesRegex(ValueError,"mixer-stereo-balance"):
            self.validate(batch=True,family="iPhone")

    def test_blank_stereo_balance_rejected(self):
        self.fixture("FocusHaven-iPhone-mixer-stereo-balance.png")
        with self.assertRaisesRegex(ValueError,"blank"):
            self.validate()

    def test_wrong_stereo_balance_orientation_rejected(self):
        self.fixture("FocusHaven-iPhone-mixer-stereo-balance.png",patterned=True)
        path=self.directory / "FocusHaven-iPhone-mixer-stereo-balance.png"
        with Image.open(path) as source:
            image=source.transpose(Image.Transpose.ROTATE_90)
        image.save(path)
        with self.assertRaisesRegex(ValueError,"portrait screenshot"):
            self.validate()

    def test_missing_mixer_audition_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-mixer-audition.png").unlink()
        with self.assertRaisesRegex(ValueError,"mixer-audition"):
            self.validate(batch=True,family="iPhone")

    def test_blank_mixer_audition_rejected(self):
        self.batch("iPhone")
        self.fixture("FocusHaven-iPhone-mixer-audition.png")
        with self.assertRaisesRegex(ValueError,"blank"):
            self.validate(batch=True,family="iPhone")

    def test_wrong_mixer_audition_orientation_rejected(self):
        self.batch("iPhone")
        image=Image.new("RGB",(800,600),(0,0,0))
        ImageDraw.Draw(image).rectangle((50,50,750,550),fill=(180,180,180))
        image.save(self.directory / "FocusHaven-iPhone-mixer-audition.png")
        with self.assertRaisesRegex(ValueError,"portrait"):
            self.validate(batch=True,family="iPhone")

    def test_missing_completed_route_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-completed-route.png").unlink()
        with self.assertRaisesRegex(ValueError,"completed-route"):
            self.validate(batch=True,family="iPhone")

    def test_blank_completed_route_rejected(self):
        self.batch("iPhone")
        self.fixture("FocusHaven-iPhone-completed-route.png")
        with self.assertRaisesRegex(ValueError,"blank"):
            self.validate(batch=True,family="iPhone")

    def test_wrong_completed_route_orientation_rejected(self):
        self.batch("iPhone")
        image=Image.new("RGB",(800,600),(0,0,0))
        ImageDraw.Draw(image).rectangle((50,50,750,550),fill=(180,180,180))
        image.save(self.directory / "FocusHaven-iPhone-completed-route.png")
        with self.assertRaisesRegex(ValueError,"portrait"):
            self.validate(batch=True,family="iPhone")

    def test_missing_day_trace_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-day-trace.png").unlink()
        with self.assertRaisesRegex(ValueError,"day-trace"):
            self.validate(batch=True,family="iPhone")

    def test_blank_day_trace_rejected(self):
        self.batch("iPhone")
        self.fixture("FocusHaven-iPhone-day-trace.png")
        with self.assertRaisesRegex(ValueError,"blank"):
            self.validate(batch=True,family="iPhone")

    def test_wrong_day_trace_orientation_rejected(self):
        self.batch("iPhone")
        image=Image.new("RGB",(800,600),(0,0,0))
        ImageDraw.Draw(image).rectangle((50,50,750,550),fill=(180,180,180))
        image.save(self.directory / "FocusHaven-iPhone-day-trace.png")
        with self.assertRaisesRegex(ValueError,"portrait"):
            self.validate(batch=True,family="iPhone")

    def test_missing_untimed_black_is_required(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-sleep-untimed-black.png").unlink()
        with self.assertRaisesRegex(ValueError,"sleep-untimed-black"):
            self.validate(batch=True,family="iPhone")

    def test_untimed_black_requires_visible_controls_and_black_center(self):
        from verify_simulator_shots import verify_capture
        path=self.directory/"FocusHaven-iPhone-sleep-untimed-black.png"
        self.fixture(path.name)
        with self.assertRaisesRegex(ValueError,"missing lights-out visible controls"):
            verify_capture(path)
        self.fixture(path.name,patterned=True)
        verify_capture(path)
        with Image.open(path) as source:
            image=source.convert("RGB")
        ImageDraw.Draw(image).rectangle((100,230,500,500),fill=(100,105,110))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"black lights-out"):
            verify_capture(path)

    def test_missing_lights_out_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-sleep-lights-out.png").unlink()
        with self.assertRaisesRegex(ValueError,"sleep-lights-out"):
            self.validate(batch=True,family="iPhone")

    def test_lights_out_blank_controls_rejected(self):
        self.batch("iPhone")
        self.fixture("FocusHaven-iPhone-sleep-lights-out.png")
        with self.assertRaisesRegex(ValueError,"missing lights-out visible controls"):
            self.validate(batch=True,family="iPhone")

    def test_intermediate_route_glance_wait_pair_missing_or_wrong_orientation_rejected(self):
        self.batch("iPhone")
        path=self.directory / "FocusHaven-iPhone-focus-window-glance-stopover-wait.png"
        original=path.read_bytes()
        path.unlink()
        with self.assertRaisesRegex(ValueError,"focus-window-glance-stopover-wait"):
            self.validate(batch=True,family="iPhone")
        path.write_bytes(original)
        image=Image.new("RGB",(800,600),(0,0,0))
        ImageDraw.Draw(image).rectangle((50,50,750,550),fill=(180,180,180))
        image.save(self.directory / "FocusHaven-iPhone-focus-window-glance-study-wait.png")
        with self.assertRaisesRegex(ValueError,"portrait"):
            self.validate(batch=True,family="iPhone")

    def test_completed_route_plan_required_and_native_portrait(self):
        self.batch("iPhone")
        path=self.directory / "FocusHaven-iPhone-completed-route-plan.png"
        original=path.read_bytes()
        path.unlink()
        with self.assertRaisesRegex(ValueError,"completed-route-plan"):
            self.validate(batch=True,family="iPhone")
        path.write_bytes(original)
        image=Image.new("RGB",(800,600),(0,0,0))
        ImageDraw.Draw(image).rectangle((50,50,750,550),fill=(180,180,180))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"portrait"):
            self.validate(batch=True,family="iPhone")

    def test_paused_study_rest_required_and_native_portrait(self):
        self.batch("iPhone")
        path=self.directory / "FocusHaven-iPhone-paused-study-rest.png"
        original=path.read_bytes()
        path.unlink()
        with self.assertRaisesRegex(ValueError,"paused-study-rest"):
            self.validate(batch=True,family="iPhone")
        path.write_bytes(original)
        image=Image.new("RGB",(800,600),(0,0,0))
        ImageDraw.Draw(image).rectangle((50,50,750,550),fill=(180,180,180))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"portrait"):
            self.validate(batch=True,family="iPhone")

    def test_final_arrival_window_required_and_native_portrait(self):
        self.batch("iPhone")
        path=self.directory / "FocusHaven-iPhone-focus-arrival-window.png"
        original=path.read_bytes()
        path.unlink()
        with self.assertRaisesRegex(ValueError,"focus-arrival-window"):
            self.validate(batch=True,family="iPhone")
        path.write_bytes(original)
        image=Image.new("RGB",(800,600),(0,0,0))
        ImageDraw.Draw(image).rectangle((50,50,750,550),fill=(180,180,180))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"portrait"):
            self.validate(batch=True,family="iPhone")

    def test_sleep_active_gallery_missing_or_wrong_orientation_rejected(self):
        self.batch("iPhone")
        path=self.directory/"FocusHaven-iPhone-sleep-active-gallery-artwork.png"
        original=path.read_bytes()
        path.unlink()
        with self.assertRaisesRegex(ValueError,"sleep-active-gallery-artwork"):
            self.validate(batch=True,family="iPhone")
        path.write_bytes(original)
        image=Image.new("RGB",(800,600),(0,0,0))
        ImageDraw.Draw(image).rectangle((50,50,750,550),fill=(180,180,180))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"portrait"):
            self.validate(batch=True,family="iPhone")

    def test_timed_sitting_confirmation_missing_or_wrong_orientation_rejected(self):
        self.batch("iPhone")
        path=self.directory/"FocusHaven-iPhone-sleep-timed-sitting-confirmation.png"
        original=path.read_bytes()
        path.unlink()
        with self.assertRaisesRegex(ValueError,"sleep-timed-sitting-confirmation"):
            self.validate(batch=True,family="iPhone")
        path.write_bytes(original)
        image=Image.new("RGB",(800,600),(0,0,0))
        ImageDraw.Draw(image).rectangle((50,50,750,550),fill=(180,180,180))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"portrait"):
            self.validate(batch=True,family="iPhone")

    def test_sleep_idle_gallery_missing_or_wrong_orientation_rejected(self):
        self.batch("iPhone")
        path=self.directory / "FocusHaven-iPhone-sleep-gallery-artwork.png"
        original=path.read_bytes()
        path.unlink()
        with self.assertRaisesRegex(ValueError,"sleep-gallery-artwork"):
            self.validate(batch=True,family="iPhone")
        path.write_bytes(original)
        image=Image.new("RGB",(800,600),(0,0,0))
        ImageDraw.Draw(image).rectangle((50,50,750,550),fill=(180,180,180))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"portrait"):
            self.validate(batch=True,family="iPhone")

    def test_timed_blackout_appointment_missing_or_lit_center_rejected(self):
        self.batch("iPhone")
        path=self.directory / "FocusHaven-iPhone-sleep-lights-out-appointment.png"
        path.unlink()
        with self.assertRaisesRegex(ValueError,"sleep-lights-out-appointment"):
            self.validate(batch=True,family="iPhone")
        self.fixture(path.name,patterned=True)
        with Image.open(path) as source:
            image=source.convert("RGB")
        ImageDraw.Draw(image).rectangle((180,220,420,500),fill=(100,105,110))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"black lights-out"):
            self.validate(batch=True,family="iPhone")

    def test_lights_out_visible_center_rejected(self):
        self.batch("iPhone")
        path=self.directory / "FocusHaven-iPhone-sleep-lights-out.png"
        with Image.open(path) as source:
            image=source.convert("RGB")
        ImageDraw.Draw(image).rectangle((180,220,420,500),fill=(100,105,110))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"black lights-out"):
            self.validate(batch=True,family="iPhone")

    def test_missing_arrival_rest_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-arrival-rest.png").unlink()
        with self.assertRaisesRegex(ValueError,"arrival-rest"):
            self.validate(batch=True,family="iPhone")

    def test_blank_arrival_rest_rejected(self):
        self.batch("iPhone")
        self.fixture("FocusHaven-iPhone-arrival-rest.png")
        with self.assertRaisesRegex(ValueError,"blank"):
            self.validate(batch=True,family="iPhone")

    def test_wrong_arrival_rest_orientation_rejected(self):
        self.batch("iPhone")
        image=Image.new("RGB",(800,600),(0,0,0))
        ImageDraw.Draw(image).rectangle((50,50,750,550),fill=(180,180,180))
        image.save(self.directory / "FocusHaven-iPhone-arrival-rest.png")
        with self.assertRaisesRegex(ValueError,"portrait"):
            self.validate(batch=True,family="iPhone")

    def test_missing_reset_protection_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-reset-protection.png").unlink()
        with self.assertRaisesRegex(ValueError, "reset-protection"):
            self.validate(batch=True,family="iPhone")

    def test_blank_reset_protection_rejected(self):
        self.batch("iPhone")
        self.fixture("FocusHaven-iPhone-reset-protection.png")
        with self.assertRaisesRegex(ValueError,"blank"):
            self.validate(batch=True,family="iPhone")

    def test_missing_night_timeline_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-night-timeline.png").unlink()
        with self.assertRaisesRegex(ValueError, "night-timeline"):
            self.validate(batch=True, family="iPhone")

    def test_blank_night_timeline_rejected(self):
        self.batch("iPhone")
        self.fixture("FocusHaven-iPhone-night-timeline.png")
        with self.assertRaisesRegex(ValueError, "blank"):
            self.validate(batch=True, family="iPhone")

    def test_missing_night_window_rejected(self):
        self.batch("iPad")
        (self.directory / "FocusHaven-iPad-night-window-immersive.png").unlink()
        with self.assertRaisesRegex(ValueError,"night-window"):
            self.validate(batch=True,family="iPad")

    def test_missing_night_restore_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-night-window-restored.png").unlink()
        with self.assertRaisesRegex(ValueError,"night-window-restored"):
            self.validate(batch=True,family="iPhone")

    def test_missing_clean_stage_rejected(self):
        self.batch("iPad")
        (self.directory / "FocusHaven-iPad-immersive-clean.png").unlink()
        with self.assertRaisesRegex(ValueError,"immersive-clean"):
            self.validate(batch=True,family="iPad")

    def test_missing_pure_focus_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-focus-pure.png").unlink()
        with self.assertRaisesRegex(ValueError,"focus-pure"):
            self.validate(batch=True,family="iPhone")

    def test_missing_pure_sleep_rejected(self):
        self.batch("iPad")
        (self.directory / "FocusHaven-iPad-sleep-pure.png").unlink()
        with self.assertRaisesRegex(ValueError,"sleep-pure"):
            self.validate(batch=True,family="iPad")

    def test_blank_pure_focus_rejected(self):
        self.batch("iPad")
        self.fixture("FocusHaven-iPad-focus-pure.png")
        with self.assertRaisesRegex(ValueError,"blank"):
            self.validate(batch=True,family="iPad")

    def test_wrong_pure_sleep_orientation_rejected(self):
        self.batch("iPhone")
        image=Image.new("RGB",(800,600),(0,0,0))
        ImageDraw.Draw(image).rectangle((50,80,500,500),fill=(180,180,180))
        image.save(self.directory / "FocusHaven-iPhone-sleep-pure.png")
        with self.assertRaisesRegex(ValueError,"portrait"):
            self.validate(batch=True,family="iPhone")

    def test_missing_ax5_toolbar_focus_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-focus-pure-large.png").unlink()
        with self.assertRaisesRegex(ValueError,"focus-pure-large"):
            self.validate(batch=True,family="iPhone")

    def test_blank_ax5_toolbar_sleep_rejected(self):
        self.batch("iPhone")
        self.fixture("FocusHaven-iPhone-sleep-pure-large.png")
        with self.assertRaisesRegex(ValueError,"blank"):
            self.validate(batch=True,family="iPhone")

    def test_missing_continuation_editor_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-multi-route-editor-landscape.png").unlink()
        with self.assertRaisesRegex(ValueError,"multi-route-editor-landscape"):
            self.validate(batch=True,family="iPhone")

    def test_wrong_continuation_editor_orientation_rejected(self):
        self.batch("iPhone")
        image=Image.new("RGB",(600,800),(0,0,0))
        ImageDraw.Draw(image).rectangle((50,80,500,700),fill=(180,180,180))
        image.save(self.directory / "FocusHaven-iPhone-multi-route-editor-landscape.png")
        with self.assertRaisesRegex(ValueError,"landscape"):
            self.validate(batch=True,family="iPhone")

    def test_missing_window_glance_portrait_rejected_for_each_device(self):
        for family in ("iPhone","iPad"):
            self.batch(family)
            (self.directory/f"FocusHaven-{family}-focus-window-glance.png").unlink()
            with self.assertRaisesRegex(ValueError,"focus-window-glance"):
                self.validate(batch=True,family=family)
            for path in self.directory.glob("*.png"):
                path.unlink()

    def test_missing_window_glance_landscape_rejected(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-focus-window-glance-landscape.png").unlink()
        with self.assertRaisesRegex(ValueError,"focus-window-glance-landscape"):
            self.validate(batch=True,family="iPhone")

    def test_window_glance_wrong_orientation_rejected(self):
        self.batch("iPhone")
        for suffix,message in (("focus-window-glance","expected actual portrait"),
                               ("focus-window-glance-landscape","expected actual landscape")):
            path=self.directory/f"FocusHaven-iPhone-{suffix}.png"
            with Image.open(path) as source:
                rotated=source.rotate(90,expand=True)
            rotated.save(path)
            with self.assertRaisesRegex(ValueError,message):
                self.validate(batch=True,family="iPhone")
            self.fixture(path.name,patterned=True)

    def test_missing_destination_only_portrait_rejected(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-focus-destination-only.png").unlink()
        with self.assertRaisesRegex(ValueError,"focus-destination-only"):
            self.validate(batch=True,family="iPhone")

    def test_missing_destination_only_landscape_rejected(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-focus-destination-only-landscape.png").unlink()
        with self.assertRaisesRegex(ValueError,"focus-destination-only-landscape"):
            self.validate(batch=True,family="iPhone")

    def test_destination_only_wrong_orientation_rejected(self):
        self.batch("iPhone")
        for suffix,message in (("focus-destination-only","expected actual portrait"),
                               ("focus-destination-only-landscape","expected actual landscape")):
            path=self.directory/f"FocusHaven-iPhone-{suffix}.png"
            with Image.open(path) as source:
                rotated=source.rotate(90,expand=True)
            rotated.save(path)
            with self.assertRaisesRegex(ValueError,message):
                self.validate(batch=True,family="iPhone")
            self.fixture(path.name,patterned=True)

    def test_missing_half_curtain_each_required(self):
        self.batch("iPhone")
        for suffix in ("sleep-bedroom-curtain","sleep-bedroom-curtain-landscape-clear","sleep-bedroom-curtain-landscape"):
            path=self.directory/f"FocusHaven-iPhone-{suffix}.png"
            path.unlink()
            with self.assertRaisesRegex(ValueError,suffix):
                self.validate(batch=True,family="iPhone")
            self.fixture(path.name,patterned=True)

    def test_half_curtain_wrong_orientation_rejected(self):
        self.batch("iPhone")
        for suffix,message in (("sleep-bedroom-curtain","expected actual portrait"),
                               ("sleep-bedroom-curtain-landscape","expected actual landscape")):
            path=self.directory/f"FocusHaven-iPhone-{suffix}.png"
            with Image.open(path) as original:
                rotated=original.rotate(90,expand=True)
            rotated.save(path)
            with self.assertRaisesRegex(ValueError,message):
                self.validate(batch=True,family="iPhone")
            self.fixture(path.name,patterned=True)

    def test_half_curtain_missing_either_side_rejected(self):
        self.fixture("FocusHaven-iPhone-sleep-bedroom-still-second.png",patterned=True)
        self.fixture("FocusHaven-iPhone-sleep-bedroom-curtain.png",patterned=True)
        with Image.open(self.directory/"FocusHaven-iPhone-sleep-bedroom-still-second.png") as a:
            clear=a.convert("RGB")
        with Image.open(self.directory/"FocusHaven-iPhone-sleep-bedroom-curtain.png") as b:
            closed=b.convert("RGB")
        sides,_=half_curtain_regions(clear)
        for box in sides:
            altered=closed.copy()
            altered.paste(clear.crop(box),box)
            with self.assertRaisesRegex(ValueError,"warm cloth"):
                verify_half_curtain_capture(clear,altered)

    def test_half_curtain_centre_or_wall_changed_rejected(self):
        self.fixture("FocusHaven-iPhone-sleep-bedroom-curtain-landscape-clear.png",patterned=True)
        self.fixture("FocusHaven-iPhone-sleep-bedroom-curtain-landscape.png",patterned=True)
        with Image.open(self.directory/"FocusHaven-iPhone-sleep-bedroom-curtain-landscape-clear.png") as a:
            clear=a.convert("RGB")
        with Image.open(self.directory/"FocusHaven-iPhone-sleep-bedroom-curtain-landscape.png") as b:
            closed=b.convert("RGB")
        _,untouched=half_curtain_regions(clear)
        for box in untouched:
            altered=closed.copy()
            ImageDraw.Draw(altered).rectangle(box,fill=(0,0,0))
            with self.assertRaisesRegex(ValueError,"clear centre or untouched room"):
                verify_half_curtain_capture(clear,altered)

    def test_missing_seat_away_rejected(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-focus-seat-away.png").unlink()
        with self.assertRaisesRegex(ValueError,"focus-seat-away"):
            self.validate(batch=True,family="iPhone")

    def test_seat_away_wrong_orientation_rejected(self):
        path=self.directory/"FocusHaven-iPhone-focus-seat-away.png"
        self.fixture(path.name,patterned=True)
        with Image.open(path) as source:
            image=source.rotate(90,expand=True)
        image.save(path)
        with self.assertRaisesRegex(ValueError,"expected actual portrait"):
            from verify_simulator_shots import verify_capture
            verify_capture(path)

    def test_seat_away_moving_background_or_bright_margin_rejected(self):
        from verify_simulator_shots import verify_capture
        path=self.directory/"FocusHaven-iPhone-focus-seat-away.png"
        self.fixture(path.name,patterned=True)
        with Image.open(path) as source:
            image=source.convert("RGB")
        ImageDraw.Draw(image).rectangle((13,175,58,630),fill=(90,90,90))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"black leave-seat margin"):
            verify_capture(path)

    def test_seat_away_missing_center_or_safe_controls_rejected(self):
        from verify_simulator_shots import verify_capture
        path=self.directory/"FocusHaven-iPhone-focus-seat-away.png"
        self.fixture(path.name,patterned=True)
        with Image.open(path) as source:
            original=source.convert("RGB")
        for box in ((0,270,599,530),(0,0,599,159),(0,640,599,799)):
            image=original.copy()
            ImageDraw.Draw(image).rectangle(box,fill=(0,0,0))
            image.save(path)
            with self.assertRaisesRegex(ValueError,"missing visible leave-seat"):
                verify_capture(path)

    def test_missing_local_movie_inspection_rejected(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-local-movie-inspection.png").unlink()
        with self.assertRaisesRegex(ValueError,"local-movie-inspection"):
            self.validate(batch=True,family="iPhone")

    def test_movie_inspection_wrong_orientation_rejected(self):
        from verify_simulator_shots import verify_capture
        path=self.directory/"FocusHaven-iPhone-local-movie-inspection.png"
        self.fixture(path.name,patterned=True)
        with Image.open(path) as source:
            changed=source.rotate(90,expand=True)
        changed.save(path)
        with self.assertRaisesRegex(ValueError,"expected actual portrait"):
            verify_capture(path)

    def test_movie_inspection_missing_diagram_rejected(self):
        from verify_simulator_shots import verify_capture
        path=self.directory/"FocusHaven-iPhone-local-movie-inspection.png"
        self.fixture(path.name,patterned=True)
        with Image.open(path) as source:
            original=source.convert("RGB")
        for box in ((0,180,299,500),(300,180,599,500)):
            image=original.copy()
            ImageDraw.Draw(image).rectangle(box,fill=(16,20,24))
            image.save(path)
            with self.assertRaisesRegex(ValueError,"missing real fit or fill"):
                verify_capture(path)

    def test_movie_inspection_distorted_fit_rejected(self):
        from verify_simulator_shots import verify_capture
        path=self.directory/"FocusHaven-iPhone-local-movie-inspection.png"
        self.fixture(path.name,patterned=True)
        with Image.open(path) as source:
            image=source.convert("RGB")
        draw=ImageDraw.Draw(image)
        draw.rectangle((90,300,249,383),fill=(16,20,24))
        draw.rectangle((90,250,249,409),fill=(46,184,168))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"fit/fill picture geometry"):
            verify_capture(path)

    def test_missing_closed_eyes_rejected_for_each_device(self):
        for family in ("iPhone","iPad"):
            self.batch(family)
            (self.directory/f"FocusHaven-{family}-sleep-closed-eyes.png").unlink()
            with self.assertRaisesRegex(ValueError,"sleep-closed-eyes"):
                self.validate(batch=True,family=family)
            # The next iteration gets only its own real contract fixture.
            for path in self.directory.glob("*.png"):
                path.unlink()

    def test_closed_eyes_wrong_orientation_rejected(self):
        self.batch("iPhone")
        target=self.directory/"FocusHaven-iPhone-sleep-closed-eyes.png"
        with Image.open(target) as source:
            wrong=source.rotate(90,expand=True)
        wrong.save(target)
        with self.assertRaisesRegex(ValueError,"expected actual portrait"):
            self.validate(batch=True,family="iPhone")

    def test_missing_cabin_perspective_rejected(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-train-portrait-seat-left.png").unlink()
        with self.assertRaisesRegex(ValueError,"train-portrait-seat-left"):
            self.validate(batch=True,family="iPhone")

    def test_cabin_perspective_center_only_rejected(self):
        self.batch("iPhone")
        stem="FocusHaven-iPhone-train-portrait"
        with Image.open(self.directory/f"{stem}.png") as source:
            altered=source.convert("RGB")
        ImageDraw.Draw(altered).rectangle((220,350,310,420),fill=(245,245,245))
        altered.save(self.directory/f"{stem}-seat-left.png")
        with self.assertRaisesRegex(ValueError,"alternate foreground"):
            self.validate(batch=True,family="iPhone")

    def test_cabin_perspective_one_side_only_rejected(self):
        self.batch("iPhone")
        stem="FocusHaven-iPhone-train-landscape"
        with Image.open(self.directory/f"{stem}.png") as source:
            altered=source.convert("RGB")
        w,h=altered.size
        ImageDraw.Draw(altered).rectangle((int(w*.01),int(h*.56),int(w*.025),int(h*.74)),fill=(45,64,81))
        altered.save(self.directory/f"{stem}-seat-left.png")
        with self.assertRaisesRegex(ValueError,"alternate foreground"):
            self.validate(batch=True,family="iPhone")

    def test_missing_cabin_night_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-train-portrait-night.png").unlink()
        with self.assertRaisesRegex(ValueError,"train-portrait-night"):
            self.validate(batch=True,family="iPhone")

    def test_center_only_cabin_night_rejected(self):
        self.batch("iPhone")
        original=self.directory / "FocusHaven-iPhone-train-portrait.png"
        with Image.open(original) as source:
            image=source.convert("RGB")
        ImageDraw.Draw(image).rectangle((200,320,400,440),fill=(20,30,40))
        image.save(self.directory / "FocusHaven-iPhone-train-portrait-night.png")
        with self.assertRaisesRegex(ValueError,"actual dimmer cabin material"):
            self.validate(batch=True,family="iPhone")

    def test_one_side_only_cabin_night_rejected(self):
        self.batch("iPhone")
        root="FocusHaven-iPhone-train-landscape"
        with Image.open(self.directory / f"{root}.png") as source, Image.open(self.directory / f"{root}-night.png") as altered:
            original=source.convert("RGB")
            image=altered.convert("RGB")
        w,h=original.size
        # Restore the left wall only; the true right wall remains dimmer.
        rect=(int(w*.01),int(h*.27),int(w*.025),int(h*.40))
        image.paste(original.crop(rect),rect[:2])
        image.save(self.directory / f"{root}-night.png")
        with self.assertRaisesRegex(ValueError,"actual dimmer cabin material"):
            self.validate(batch=True,family="iPhone")

    def test_wrong_cabin_night_orientation_rejected(self):
        self.batch("iPhone")
        image=Image.new("RGB",(600,800),(0,0,0))
        ImageDraw.Draw(image).rectangle((50,80,500,750),fill=(170,170,170))
        image.save(self.directory / "FocusHaven-iPhone-train-landscape-night.png")
        with self.assertRaisesRegex(ValueError,"landscape"):
            self.validate(batch=True,family="iPhone")

    def test_missing_bedroom_details_original_rejected(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-sleep-bedroom-details.png").unlink()
        with self.assertRaisesRegex(ValueError,"sleep-bedroom-details"):
            self.validate(batch=True,family="iPhone")

    def test_bedroom_details_preserves_exterior_and_requires_distinct_lower_interface(self):
        from verify_simulator_shots import verify_snow_bedroom_details
        for suffix in ("sleep-bedroom","sleep-bedroom-details"):
            self.fixture("FocusHaven-iPhone-"+suffix+".png",patterned=True)
        with Image.open(self.directory/"FocusHaven-iPhone-sleep-bedroom.png") as source:
            original=source.convert("RGB")
        with Image.open(self.directory/"FocusHaven-iPhone-sleep-bedroom-details.png") as source:
            expanded=source.convert("RGB")
        verify_snow_bedroom_details(original,expanded)
        with self.assertRaisesRegex(ValueError,"distinct actual lower"):
            verify_snow_bedroom_details(original,original)
        w,h=original.size
        width=min(w*.84,h*.33*1.28)
        height=width/1.28
        x=(w-width)/2
        y=h*.14
        blank=expanded.copy()
        ImageDraw.Draw(blank).rectangle((int(x+width*.10),int(y+height*.10),
                                        int(x+width*.90),int(y+height*.90)),fill=(0,0,0))
        with self.assertRaisesRegex(ValueError,"exterior cannot become blank"):
            verify_snow_bedroom_details(original,blank)
        contaminated=expanded.copy()
        ImageDraw.Draw(contaminated).rectangle((int(w*.018),int(h*.30),
                                                 int(w*.045),int(h*.38)),fill=(85,57,43))
        with self.assertRaisesRegex(ValueError,"unchanged room material"):
            verify_snow_bedroom_details(original,contaminated)
        with self.assertRaisesRegex(ValueError,"same native portrait"):
            verify_snow_bedroom_details(original,expanded.transpose(Image.Transpose.ROTATE_90))

    def test_missing_bedroom_static_pair_rejected(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-sleep-bedroom-still-second.png").unlink()
        with self.assertRaisesRegex(ValueError,"sleep-bedroom-still-second"):
            self.validate(batch=True,family="iPhone")

    def test_bedroom_original_full_scene_rejected_as_window(self):
        self.batch("iPhone")
        original=self.directory/"FocusHaven-iPhone-sleep-sanctuary.png"
        with Image.open(original) as source:
            source.save(self.directory/"FocusHaven-iPhone-sleep-bedroom.png")
        with self.assertRaisesRegex(ValueError,"actual room on both sides"):
            self.validate(batch=True,family="iPhone")

    def test_bedroom_wrong_material_rejected(self):
        self.batch("iPhone")
        root=self.directory/"FocusHaven-iPhone-sleep-bedroom-still.png"
        with Image.open(root) as source:
            image=source.convert("RGB")
        ImageDraw.Draw(image).rectangle((573,240,590,304),fill=(20,40,90))
        image.save(root)
        with self.assertRaisesRegex(ValueError,"warm interior curtain"):
            self.validate(batch=True,family="iPhone")

    def test_bedroom_static_background_motion_rejected(self):
        self.batch("iPhone")
        root=self.directory/"FocusHaven-iPhone-sleep-bedroom-still-second.png"
        with Image.open(root) as source:
            image=source.convert("RGB")
        w,h=image.size
        width=min(w*.84,h*.33*1.28);height=width/1.28
        x=(w-width)/2;y=h*.14
        # Cover an actual unobstructed upper-right window ROI, not a clock.
        ImageDraw.Draw(image).rectangle((int(x+width*.77),int(y+height*.12),
                                        int(x+width*.90),int(y+height*.25)),fill=(190,180,160))
        image.save(root)
        with self.assertRaisesRegex(ValueError,"unexpected moving background"):
            self.validate(batch=True,family="iPhone")

    def test_bedroom_wrong_viewport_rejected(self):
        self.batch("iPhone")
        root=self.directory/"FocusHaven-iPhone-sleep-bedroom-still-second.png"
        image=Image.new("RGB",(800,600),(0,0,0))
        ImageDraw.Draw(image).rectangle((180,150,650,480),fill=(180,180,180))
        image.save(root)
        with self.assertRaisesRegex(ValueError,"portrait"):
            self.validate(batch=True,family="iPhone")

    def test_missing_immersive_plan_landscape_rejected(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-immersive-plan-landscape.png").unlink()
        with self.assertRaisesRegex(ValueError,"immersive-plan-landscape"):
            self.validate(batch=True,family="iPhone")

    def test_immersive_plan_landscape_wrong_direction_rejected(self):
        self.batch("iPhone")
        image=Image.new("RGB",(600,800),(80,100,120))
        ImageDraw.Draw(image).rectangle((50,50,350,300),fill=(180,150,90))
        image.save(self.directory/"FocusHaven-iPhone-immersive-plan-landscape.png")
        with self.assertRaisesRegex(ValueError,"actual landscape"):
            self.validate(batch=True,family="iPhone")

    def test_missing_bedroom_landscape_rejected(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-sleep-bedroom-landscape.png").unlink()
        with self.assertRaisesRegex(ValueError,"sleep-bedroom-landscape"):
            self.validate(batch=True,family="iPhone")

    def test_bedroom_landscape_wrong_direction_rejected(self):
        self.batch("iPhone")
        root=self.directory/"FocusHaven-iPhone-sleep-bedroom-landscape.png"
        self.fixture(root.name.replace("-landscape",""),patterned=True)
        with Image.open(self.directory/root.name.replace("-landscape","")) as source:
            source.save(root)
        with self.assertRaisesRegex(ValueError,"expected actual landscape"):
            self.validate(batch=True,family="iPhone")

    def test_bedroom_landscape_wrong_material_rejected(self):
        self.batch("iPhone")
        root=self.directory/"FocusHaven-iPhone-sleep-bedroom-landscape.png"
        with Image.open(root) as source:
            image=source.convert("RGB")
        w,h=image.size
        ImageDraw.Draw(image).rectangle((int(w*.955),int(h*.30),int(w*.982),int(h*.38)),fill=(20,40,90))
        image.save(root)
        with self.assertRaisesRegex(ValueError,"expected warm room"):
            self.validate(batch=True,family="iPhone")

    def test_missing_effective_dim_variant_rejected(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-night-timeline-steady.png").unlink()
        with self.assertRaisesRegex(ValueError,"night-timeline-steady"):
            self.validate(batch=True,family="iPhone")

    def test_missing_utility_panel_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-utility-plan.png").unlink()
        with self.assertRaisesRegex(ValueError,"utility-plan"):
            self.validate(batch=True,family="iPhone")

    def test_missing_quick_mute_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-mixer-quick-mute.png").unlink()
        with self.assertRaisesRegex(ValueError,"mixer-quick-mute"):
            self.validate(batch=True,family="iPhone")

    def test_blank_quick_mute_rejected(self):
        self.fixture("FocusHaven-iPhone-mixer-quick-mute.png")
        with self.assertRaisesRegex(ValueError,"blank"):
            self.validate()

    def test_missing_final_dim_preview_rejected(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-sleep-final-dim-preview.png").unlink()
        with self.assertRaisesRegex(ValueError,"sleep-final-dim-preview"):
            self.validate(batch=True,family="iPhone")

    def test_final_dim_preview_rejects_bright_field_and_blank_controls(self):
        path=self.directory/"FocusHaven-iPhone-sleep-final-dim-preview.png"
        self.fixture(path.name,patterned=True)
        self.validate()
        with Image.open(path) as source:
            bright=source.copy()
        ImageDraw.Draw(bright).rectangle((48,182,552,442),fill=(235,235,235))
        bright.save(path)
        with self.assertRaisesRegex(ValueError,"low-light field"):
            self.validate()
        self.fixture(path.name,patterned=True)
        with Image.open(path) as source:
            blank=source.copy()
        ImageDraw.Draw(blank).rectangle((48,624,552,1222),fill=(30,30,30))
        blank.save(path)
        with self.assertRaisesRegex(ValueError,"visible controls"):
            self.validate()

    def test_missing_departure_window_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-departure-window.png").unlink()
        with self.assertRaisesRegex(ValueError,"departure-window"):
            self.validate(batch=True,family="iPhone")

    def test_departure_window_requires_actual_portrait_content(self):
        path=self.directory/"FocusHaven-iPhone-departure-window.png"
        Image.new("RGB",(1300,600),(0,0,0)).save(path)
        with self.assertRaisesRegex(ValueError,"departure-window"):
            self.validate()

    def test_missing_saved_route_ticket_preview_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-focus-route-ticket.png").unlink()
        with self.assertRaisesRegex(ValueError,"focus-route-ticket"):
            self.validate(batch=True,family="iPhone")

    def test_blank_saved_route_ticket_preview_rejected(self):
        self.fixture("FocusHaven-iPhone-focus-route-ticket.png")
        with self.assertRaisesRegex(ValueError,"blank"):
            self.validate()

    def test_missing_arrival_ticket_rejected(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-arrival-ticket.png").unlink()
        with self.assertRaisesRegex(ValueError,"arrival-ticket"):
            self.validate(batch=True,family="iPhone")

    def test_arrival_ticket_requires_paper_and_window(self):
        name="FocusHaven-iPhone-arrival-ticket.png"
        self.fixture(name,patterned=True)
        self.validate()
        for missing in ("paper","window"):
            with self.subTest(missing=missing):
                self.fixture(name,patterned=True)
                with Image.open(self.directory/name) as source:
                    image=source.copy()
                draw=ImageDraw.Draw(image)
                if missing=="paper":
                    draw.rectangle((65,125,535,490),fill=(9,23,25))
                    draw.rectangle((88,143,512,270),fill=(33,91,82))
                else:
                    draw.rectangle((88,143,512,270),fill=(245,242,227))
                image.save(self.directory/name)
                with self.assertRaisesRegex(ValueError,"arrival-ticket"):
                    self.validate()

    def test_missing_homeward_rejected_even_with_other_iphone_images(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-homeward.png").unlink()
        with self.assertRaisesRegex(ValueError, "homeward"):
            self.validate(batch=True, family="iPhone")

    def test_blank_homeward_rejected(self):
        self.batch("iPhone")
        self.fixture("FocusHaven-iPhone-homeward.png")
        with self.assertRaisesRegex(ValueError, "blank"):
            self.validate(batch=True, family="iPhone")

    def test_missing_route_rejected(self):
        self.batch("iPad")
        (self.directory / "FocusHaven-iPad-multi-route.png").unlink()
        with self.assertRaisesRegex(ValueError, "multi-route"):
            self.validate(batch=True,family="iPad")

    def test_missing_ipad_fails(self):
        self.batch()
        (self.directory / "FocusHaven-iPad.png").unlink()
        with self.assertRaisesRegex(ValueError, "Missing required"):
            self.validate(batch=True)

    def test_missing_dismissed_fails(self):
        self.batch()
        (self.directory / "FocusHaven-iPhone-wind-down-dismissed.png").unlink()
        with self.assertRaisesRegex(ValueError, "wind-down-dismissed"):
            self.validate(batch=True)

    def test_missing_quiet_modes_fails(self):
        self.batch()
        (self.directory / "FocusHaven-iPhone-quiet-sleep.png").unlink()
        with self.assertRaisesRegex(ValueError, "quiet-sleep"):
            self.validate(batch=True)

    def test_quiet_mode_legitimate_action_dock_does_not_fail(self):
        self.batch("iPhone")
        image=Image.new("RGB",(600,800),(0,0,0))
        draw=ImageDraw.Draw(image)
        draw.rectangle((150,280,450,410),fill=(200,200,200))
        draw.rectangle((12,450,588,548),fill=(125,190,160))
        image.save(self.directory / "FocusHaven-iPhone-quiet-focus.png")
        self.validate(batch=True,family="iPhone")

    def test_quiet_mode_single_contaminated_margin_band_fails(self):
        self.batch("iPhone")
        for top,bottom in ((120,415),(600,679)):
            with self.subTest(top=top):
                image=Image.new("RGB",(600,800),(0,0,0))
                draw=ImageDraw.Draw(image)
                draw.rectangle((150,280,450,410),fill=(160,160,160))
                draw.rectangle((12,top,77,bottom),fill=(0,80,0))
                image.save(self.directory / "FocusHaven-iPhone-quiet-focus.png")
                with self.assertRaisesRegex(ValueError,"black quiet-mode"):
                    self.validate(batch=True,family="iPhone")

    def test_quiet_mode_with_scene_fails(self):
        self.batch()
        self.fixture("FocusHaven-iPhone-quiet-focus.png", color=(55, 70, 55), patterned=True)
        with self.assertRaisesRegex(ValueError, "black quiet-mode"):
            self.validate(batch=True)

    def test_identical_hd_frames_fail(self):
        self.batch()
        first = self.directory / "FocusHaven-iPhone-HD-window.png"
        (self.directory / "FocusHaven-iPhone-HD-window-second.png").write_bytes(first.read_bytes())
        with self.assertRaisesRegex(ValueError, "two distinct"):
            self.validate(batch=True)

    def test_missing_local_movie_fit_fails(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-local-movie-fit.png").unlink()
        with self.assertRaisesRegex(ValueError,"local-movie-fit"):
            self.validate(batch=True,family="iPhone")

    def test_missing_local_movie_cabin_fails(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-local-movie-train.png").unlink()
        with self.assertRaisesRegex(ValueError,"local-movie-train"):
            self.validate(batch=True,family="iPhone")

    def test_wrong_local_movie_orientation_fails(self):
        self.batch("iPhone")
        self.fixture("FocusHaven-iPhone-local-movie-fit.png",patterned=True)
        image=Image.new("RGB",(800,600),(100,100,100))
        ImageDraw.Draw(image).rectangle((0,0,300,800),fill=(160,160,160))
        image.save(self.directory/"FocusHaven-iPhone-local-movie-fit.png")
        with self.assertRaisesRegex(ValueError,"actual portrait"):
            self.validate(batch=True,family="iPhone")

    def test_missing_local_movie_still_second_fails(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-local-movie-still-second.png").unlink()
        with self.assertRaisesRegex(ValueError,"local-movie-still-second"):
            self.validate(batch=True,family="iPhone")

    def test_local_movie_still_moving_window_rejected(self):
        self.batch("iPhone")
        path=self.directory/"FocusHaven-iPhone-local-movie-still-second.png"
        with Image.open(path) as source:
            image=source.convert("RGB")
        _,bands=next(train_window_regions(image))
        ImageDraw.Draw(image).rectangle(bands[0][-1],fill=(200,160,150))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"unexpected moving background"):
            self.validate(batch=True,family="iPhone")

    def test_local_movie_still_black_window_not_just_controls(self):
        a=Image.new("RGB",(600,800),(0,0,0))
        b=a.copy()
        ImageDraw.Draw(b).rectangle((260,380,340,465),fill=(255,255,255))
        with self.assertRaisesRegex(ValueError,"missing visible image texture"):
            verify_local_movie_still_pair(a,b)

    def test_local_movie_still_duplicate_whole_screenshot_rejected(self):
        a=Image.new("RGB",(600,800),(30,40,50))
        with self.assertRaisesRegex(ValueError,"two actual distinct frames"):
            verify_local_movie_still_pair(a,a.copy())

    def test_local_movie_still_wrong_native_shape_rejected(self):
        a=Image.new("RGB",(800,600),(30,40,50))
        b=Image.new("RGB",(800,600),(40,50,60))
        with self.assertRaisesRegex(ValueError,"native portrait pair"):
            verify_local_movie_still_pair(a,b)

    def test_missing_scene_first_gallery_is_required(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-focus-gallery-first-look.png").unlink()
        with self.assertRaisesRegex(ValueError,"focus-gallery-first-look"):
            self.validate(batch=True,family="iPhone")

    def test_scene_first_gallery_wrong_orientation_is_rejected(self):
        from verify_simulator_shots import verify_capture
        path=self.directory/"FocusHaven-iPhone-focus-gallery-first-look.png"
        image=Image.new("RGB",(800,600),(30,30,30))
        ImageDraw.Draw(image).rectangle((50,50,400,440),fill=(160,160,160))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"actual portrait"):
            verify_capture(path)

    def test_gallery_artwork_requires_both_actual_frames(self):
        for suffix in ("upright","wide"):
            with self.subTest(suffix=suffix):
                self.batch("iPhone")
                (self.directory/f"FocusHaven-iPhone-focus-gallery-artwork-{suffix}.png").unlink()
                with self.assertRaisesRegex(ValueError,f"focus-gallery-artwork-{suffix}"):
                    self.validate(batch=True,family="iPhone")

    def test_gallery_artwork_rejects_duplicate_or_wrong_device_shape(self):
        from verify_simulator_shots import verify_gallery_artwork_pair
        upright=Image.new("RGB",(600,800),(30,40,50))
        wide=upright.copy()
        ImageDraw.Draw(wide).rectangle((100,200,500,500),fill=(100,120,140))
        verify_gallery_artwork_pair(upright,wide)
        with self.assertRaisesRegex(ValueError,"distinct actual frames"):
            verify_gallery_artwork_pair(upright,upright.copy())
        with self.assertRaisesRegex(ValueError,"native portrait screenshots"):
            verify_gallery_artwork_pair(upright,Image.new("RGB",(800,600),(40,50,60)))

    def test_missing_elapsed_perspective_is_required(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-focus-elapsed.png").unlink()
        with self.assertRaisesRegex(ValueError,"focus-elapsed"):
            self.validate(batch=True,family="iPhone")

    def test_elapsed_perspective_wrong_orientation_is_rejected(self):
        from verify_simulator_shots import verify_capture
        path=self.directory/"FocusHaven-iPhone-focus-elapsed.png"
        image=Image.new("RGB",(800,600),(30,30,30))
        ImageDraw.Draw(image).rectangle((50,50,400,440),fill=(160,160,160))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"actual portrait"):
            verify_capture(path)

    def test_missing_extension_confirmation_or_active_capture_is_required(self):
        for suffix in ("focus-extension","focus-extension-active"):
            with self.subTest(suffix=suffix):
                self.batch("iPhone")
                path=self.directory/("FocusHaven-iPhone-"+suffix+".png")
                path.unlink()
                with self.assertRaisesRegex(ValueError,suffix):
                    self.validate(batch=True,family="iPhone")

    def test_extension_wrong_orientation_is_rejected(self):
        from verify_simulator_shots import verify_capture
        path=self.directory/"FocusHaven-iPhone-focus-extension.png"
        image=Image.new("RGB",(800,600),(30,30,30))
        ImageDraw.Draw(image).rectangle((50,50,400,440),fill=(160,160,160))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"actual portrait"):
            verify_capture(path)

    def test_missing_coastal_glance_is_required(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-coast-glance-portrait.png").unlink()
        with self.assertRaisesRegex(ValueError,"coast-glance-portrait"):
            self.validate(batch=True,family="iPhone")

    def test_coastal_glance_wrong_orientation_is_rejected(self):
        from verify_simulator_shots import verify_capture
        path=self.directory/"FocusHaven-iPhone-coast-glance-portrait.png"
        image=Image.new("RGB",(800,600),(30,30,30))
        ImageDraw.Draw(image).rectangle((50,50,400,440),fill=(160,160,160))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"actual portrait"):
            verify_capture(path)

    def test_arrival_task_is_required_and_portrait(self):
        from verify_simulator_shots import verify_capture
        self.batch("iPhone")
        path=self.directory/"FocusHaven-iPhone-arrival-task.png"
        path.unlink()
        with self.assertRaisesRegex(ValueError,"arrival-task"):
            self.validate(batch=True,family="iPhone")
        image=Image.new("RGB",(800,600),(30,30,30))
        ImageDraw.Draw(image).rectangle((50,50,400,440),fill=(160,160,160))
        image.save(path)
        with self.assertRaisesRegex(ValueError,"actual portrait"):
            verify_capture(path)

    def test_missing_snow_train_each_is_required(self):
        for orientation in ("portrait","landscape"):
            with self.subTest(orientation=orientation):
                self.batch("iPhone")
                (self.directory/f"FocusHaven-iPhone-snow-train-{orientation}.png").unlink()
                with self.assertRaisesRegex(ValueError,f"snow-train-{orientation}"):
                    self.validate(batch=True,family="iPhone")

    def test_snow_train_rejects_blank_texture_or_material(self):
        from verify_simulator_shots import verify_snow_train_window,snow_train_window_regions
        for orientation in ("portrait","landscape"):
            name=f"FocusHaven-iPhone-snow-train-{orientation}.png"
            self.fixture(name,patterned=True)
            with Image.open(self.directory/name) as source:
                actual=source.convert("RGB")
            verify_snow_train_window(actual)
            scenic,outside=snow_train_window_regions(actual)
            missing=actual.copy()
            for box in scenic:
                ImageDraw.Draw(missing).rectangle(box,fill=(24,24,24))
            with self.assertRaisesRegex(ValueError,"textured snow"):
                verify_snow_train_window(missing)
            missing=actual.copy()
            for box in outside:
                ImageDraw.Draw(missing).rectangle(box,fill=(0,0,0))
            with self.assertRaisesRegex(ValueError,"surrounding cabin"):
                verify_snow_train_window(missing)

    def test_missing_rain_pane_is_required(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-rain-pane-portrait.png").unlink()
        with self.assertRaisesRegex(ValueError,"rain-pane-portrait"):
            self.validate(batch=True,family="iPhone")

    def test_rain_pane_rejects_flat_source_texture(self):
        from verify_simulator_shots import verify_coastal_window
        name="FocusHaven-iPhone-rain-pane-portrait.png"
        self.fixture(name,patterned=True)
        with Image.open(self.directory/name) as source:
            original=source.convert("RGB")
        verify_coastal_window(original,subject="rain-pane")
        w,h=original.size
        aw=min(w*.86,h*.40*16/9)
        ah=aw*9/16
        x,y=(w-aw)/2,(h-ah)*.30
        ImageDraw.Draw(original).rectangle((int(x),int(y),int(x+aw),int(y+ah)),fill=(30,30,30))
        with self.assertRaisesRegex(ValueError,"rain-pane: expected actual textured"):
            verify_coastal_window(original,subject="rain-pane")

    def test_missing_coastal_window_is_required(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-coast-portrait.png").unlink()
        with self.assertRaisesRegex(ValueError,"coast-portrait"):
            self.validate(batch=True,family="iPhone")

    def test_coastal_blank_scene_or_wrong_orientation_is_rejected(self):
        from verify_simulator_shots import verify_capture
        portrait=self.directory/"FocusHaven-iPhone-coast-portrait.png"
        Image.new("RGB",(600,800),(30,30,30)).save(portrait)
        with self.assertRaisesRegex(ValueError,"blank or low-information"):
            verify_capture(portrait)
        # Real global content may be nonblank despite an empty window.
        # Put conspicuous synthetic control texture BELOW the aperture,
        # so only the dedicated coastal scenic ROI must reject this case.
        invalid=Image.new("RGB",(600,800),(30,30,30))
        ImageDraw.Draw(invalid).rectangle((140,520,460,650),fill=(200,200,200))
        invalid.save(portrait)
        with self.assertRaisesRegex(ValueError,"coast-window"):
            verify_capture(portrait)
        landscape=self.directory/"FocusHaven-iPhone-coast-landscape.png"
        Image.new("RGB",(600,800),(60,60,60)).save(landscape)
        with self.assertRaisesRegex(ValueError,"actual landscape"):
            verify_capture(landscape)

    def test_missing_train_landscape_fails(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-train-landscape.png").unlink()
        with self.assertRaisesRegex(ValueError,"train-landscape"):
            self.validate(batch=True,family="iPhone")

    def test_wrong_train_orientation_fails(self):
        self.batch("iPhone")
        image=Image.new("RGB",(600,800),(0,0,0))
        ImageDraw.Draw(image).rectangle((0,0,300,800),fill=(160,160,160))
        image.save(self.directory/"FocusHaven-iPhone-train-landscape.png")
        with self.assertRaisesRegex(ValueError,"actual landscape"):
            self.validate(batch=True,family="iPhone")

    def test_missing_train_second_fails(self):
        self.batch("iPhone")
        (self.directory/"FocusHaven-iPhone-train-portrait-second.png").unlink()
        with self.assertRaisesRegex(ValueError,"train-portrait-second"):
            self.validate(batch=True,family="iPhone")

    def test_train_central_only_motion_fails(self):
        self.batch("iPhone")
        first=self.directory/"FocusHaven-iPhone-train-portrait.png"
        with Image.open(first) as original:
            image=original.copy()
        ImageDraw.Draw(image).rectangle((280,250,320,420),fill=(230,240,245))
        image.save(self.directory/"FocusHaven-iPhone-train-portrait-second.png")
        with self.assertRaisesRegex(ValueError,"inside both window-side regions"):
            self.validate(batch=True,family="iPhone")

    def test_wrong_rain_landscape_orientation_fails(self):
        self.batch("iPhone")
        image = Image.new("RGB", (600, 800), (0, 0, 0))
        ImageDraw.Draw(image).rectangle((0, 0, 300, 800), fill=(160, 160, 160))
        image.save(self.directory / "FocusHaven-iPhone-rain-landscape.png")
        with self.assertRaisesRegex(ValueError, "actual landscape"):
            self.validate(batch=True, family="iPhone")

    def test_wrong_rain_portrait_orientation_fails(self):
        self.batch("iPhone")
        image = Image.new("RGB", (800, 600), (0, 0, 0))
        ImageDraw.Draw(image).rectangle((0, 0, 400, 600), fill=(160, 160, 160))
        image.save(self.directory / "FocusHaven-iPhone-rain-portrait.png")
        with self.assertRaisesRegex(ValueError, "actual portrait"):
            self.validate(batch=True, family="iPhone")

    def test_missing_rain_portrait_second_fails(self):
        self.batch("iPhone")
        (self.directory / "FocusHaven-iPhone-rain-portrait-second.png").unlink()
        with self.assertRaisesRegex(ValueError, "rain-portrait-second"):
            self.validate(batch=True, family="iPhone")

    def test_identical_rain_portrait_frames_fail(self):
        self.batch("iPhone")
        first = self.directory / "FocusHaven-iPhone-rain-portrait.png"
        (self.directory / "FocusHaven-iPhone-rain-portrait-second.png").write_bytes(first.read_bytes())
        with self.assertRaisesRegex(ValueError, "two distinct"):
            self.validate(batch=True, family="iPhone")

    def test_rain_portrait_central_only_change_fails(self):
        self.batch("iPhone")
        first=self.directory / "FocusHaven-iPhone-rain-portrait.png"
        with Image.open(first) as source:
            image=source.convert("RGB")
        ImageDraw.Draw(image).rectangle((220,280,380,430),fill=(220,220,220))
        image.save(self.directory / "FocusHaven-iPhone-rain-portrait-second.png")
        with self.assertRaisesRegex(ValueError,"both unobstructed background sides"):
            self.validate(batch=True,family="iPhone")

    def test_rain_portrait_one_sided_change_fails(self):
        self.batch("iPhone")
        first=self.directory / "FocusHaven-iPhone-rain-portrait.png"
        with Image.open(first) as source:
            image=source.convert("RGB")
        ImageDraw.Draw(image).rectangle((20,170,45,200),fill=(190,185,180))
        image.save(self.directory / "FocusHaven-iPhone-rain-portrait-second.png")
        with self.assertRaisesRegex(ValueError,"both unobstructed background sides"):
            self.validate(batch=True,family="iPhone")

    def test_blank_non_curtain_fails(self):
        self.fixture("FocusHaven-iPhone.png")
        with self.assertRaisesRegex(ValueError, "blank"):
            self.validate()

    def test_status_bar_only_is_not_app_content(self):
        image = Image.new("RGB", (600, 800), (255, 255, 255))
        ImageDraw.Draw(image).rectangle((30, 15, 170, 32), fill=(0, 0, 0))
        image.save(self.directory / "FocusHaven-iPhone.png")
        with self.assertRaisesRegex(ValueError, "blank"):
            self.validate()

    def test_curtain_not_dark_fails(self):
        self.batch()
        self.fixture("FocusHaven-iPhone-wind-down-curtain.png", color=(40, 40, 40))
        with self.assertRaisesRegex(ValueError, "dark completion curtain"):
            self.validate()

    def test_no_captures_fails(self):
        with self.assertRaisesRegex(ValueError, "No simulator screenshots"):
            self.validate()


if __name__ == "__main__":
    unittest.main()
