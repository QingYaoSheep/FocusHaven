#!/usr/bin/env python3
"""Generate original, non-musical looping rain/wind assets and an app icon."""
from pathlib import Path
import wave, math
import numpy as np
from PIL import Image, ImageDraw
ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / 'App' / 'Resources'
RATE, SECONDS = 24000, 24
N = RATE * SECONDS
freq = np.fft.rfftfreq(N, 1/RATE)
t = np.arange(N)/RATE
rng = np.random.default_rng(271223)
def band(lo, hi, slope=0):
    x = rng.standard_normal(N)
    w = (1 - np.exp(-(freq/max(lo,1))**2)) / np.sqrt(1+(freq/hi)**4)
    w *= (1+freq/100)**slope
    y = np.fft.irfft(np.fft.rfft(x)*w, n=N)
    return y / max(y.std(), 1e-8)
def wav(name, channels):
    a = np.stack(channels, axis=-1)
    a = np.tanh(a * 0.9)
    samples = (np.clip(a,-1,1)*32767).astype('<i2')
    with wave.open(str(RES / (name+'.wav')), 'wb') as file:
        file.setnchannels(2); file.setsampwidth(2); file.setframerate(RATE)
        file.writeframes(samples.tobytes())
rain_shared = 0.075*band(160,3800,-0.25)+0.035*band(900,9500)
rain = []
for ch in range(2):
    y = rain_shared.copy()+0.045*band(240,6400,-0.1)
    y *= 1+0.12*np.sin(2*np.pi*t/SECONDS*3 + ch*0.5)
    # Individual rain drops, wrapped at the loop boundary.
    for _ in range(380):
        pos = rng.integers(N)
        length = int(rng.uniform(0.009,0.034)*RATE)
        n = np.arange(length)
        drop = rng.normal(0,1,length)*np.exp(-n/(length*.21))
        drop = np.diff(drop, prepend=0)
        y[(pos+n)%N] += rng.uniform(.009,.035)*drop
    rain.append(y)
wav('rainforest',rain)
base = .09*band(45,450,-.2) + .021*band(350,2300,-.45)
snow = []
for ch in range(2):
    envelope = .66 + .20*np.sin(2*np.pi*t/SECONDS*2 + ch*.35) + .12*np.sin(2*np.pi*t/SECONDS*5+.6)
    snow.append(base*envelope + .018*band(70,1100,-.35))
wav('snowwind',snow)
# Slow surf swells, original stereo noise shaped over continuous circular cycles.
surf_base = .064*band(35,1400,-.35)
surf_air = .025*band(300,4600,-.15)
ocean = []
for ch in range(2):
    swell = .23 + .77*(.5+.5*np.sin(2*np.pi*t/SECONDS*3 + ch*.12))**2
    foam = (.5 + .5*np.sin(2*np.pi*t/SECONDS*3 - .9))**3
    ocean.append(surf_base * swell + (surf_air + .035*band(450,3600)) * foam + .012*band(40,230))
wav('oceanwaves',ocean)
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
