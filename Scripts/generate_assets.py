#!/usr/bin/env python3
"""Generate verified environmental audio loops and original AppIcon."""
from pathlib import Path
import subprocess, sys
import numpy as np
from PIL import Image, ImageDraw
ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / 'App' / 'Resources'
subprocess.run([sys.executable, str(ROOT / 'Scripts' / 'generate_audio_assets.py')],check=True)
subprocess.run([sys.executable, str(ROOT / 'Scripts' / 'assemble_rain_video.py')],check=True)
subprocess.run([sys.executable, str(ROOT / 'Scripts' / 'generate_photo_assets.py')],check=True)
subprocess.run([sys.executable, str(ROOT / 'Scripts' / 'generate_scene_thumbnails.py')],check=True)
# Minimal icon: circular clock orbit and an illustrated water droplet.
size = 2048
im = Image.new('RGB',(size,size))
a = np.zeros((size,size,3),dtype=np.uint8)
yy,xx=np.ogrid[:size,:size]
p=np.clip(1-((xx-size*.26)**2+(yy-size*.18)**2)**.5/(size*1.04),0,1)
for j,(dark,light) in enumerate(zip((11,30,37),(45,103,92))):
    a[:,:,j]=(dark+(light-dark)*p).astype('uint8')
im=Image.fromarray(a)
d=ImageDraw.Draw(im)
d.arc((440,440,1608,1608),start=2,end=324,fill=(180,238,217),width=79)
d.ellipse((1544,630,1624,710), fill=(180,238,217))
# Droplet polygon plus central clock hand, all antialiased on downsample.
d.polygon([(1024,666),(804,980),(783,1097),(819,1221),(910,1306),(1024,1328),(1138,1306),(1229,1221),(1265,1097),(1244,980)],fill=(174,234,212))
d.line((1024,1052,1024,879),fill=(22,67,65),width=49)
d.line((1024,1052,1138,1129),fill=(22,67,65),width=49)
d.ellipse((997,1025,1051,1079),fill=(22,67,65))
icon=RES/'Assets.xcassets'/'AppIcon.appiconset'
icon.mkdir(parents=True,exist_ok=True)
im.resize((1024,1024),Image.Resampling.LANCZOS).save(icon/'AppIcon.png')
