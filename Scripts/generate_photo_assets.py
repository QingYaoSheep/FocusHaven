#!/usr/bin/env python3
"""Prepare credited, local photographic backplates and a real CC0 HDR panorama.

The rain environment uses a frame from the approved, edited local rainy video.
Other scenes use credited photographic backplates and on-device optical weather.
No runtime fetch.
"""
from pathlib import Path
import argparse, hashlib, json, os, subprocess, urllib.request, time
from io import BytesIO
import numpy as np
from PIL import Image, ImageOps, ImageEnhance

ROOT=Path(__file__).resolve().parent.parent
RES=ROOT/"App"/"Resources"
CACHE=Path(os.getenv("FOCUSHAVEN_PHOTO_SOURCES",ROOT/".photo-cache"))
SOURCES={
    "window2.jpg":("https://upload.wikimedia.org/wikipedia/commons/2/23/Clear_glass_with_water_dews.jpg","4abf28ae3e536e161841235024c6f495f68acd9c8fb5fa57e32d7ca8147b42e8"),
    "snow2.jpg":("https://upload.wikimedia.org/wikipedia/commons/3/3e/Snowy_forest_in_Vuosaari.jpg","51d1670874a169a57172e4a8dede583d0075619c0e62012c35d462353443ca00"),
    "ocean3.jpg":("https://upload.wikimedia.org/wikipedia/commons/b/b8/The_moonlight_sea.jpg","fb0bdd59b8938c914b089b4bc043698594d2beaff8d306505a1e4a7889b1160b"),
    "creek2.jpg":("https://upload.wikimedia.org/wikipedia/commons/3/37/Forest_stream_water_%28Unsplash%29.jpg","6efcd3b283406a4e5a6f6a42ee8d1d259e3a8a3ebcfb99859591088bf20694bf"),
    "fire.jpg":("https://upload.wikimedia.org/wikipedia/commons/1/17/Campfire_Flames.jpg","fce47a430403d6d516a86d835db25840174e44681a1bae2a8bdc211b42bd1fce"),
}
SCENES={
   # name: source, portrait crop anchor, landscape crop anchor, exposure,
   # color saturation, warm/cool shadows. Preserve photographic highlight detail.
   "window":("window2.jpg",(.50,.58),(.50,.58),.88,.82,(.91,.99,1.08)),
   "snow":("snow2.jpg",(.55,.55),(.5,.50),.82,.72,(.87,.99,1.15)),
   "ocean":("ocean3.jpg",(.10,.46),(.5,.50),.92,.95,(.82,1.02,1.12)),
   "creek":("creek2.jpg",(.5,.58),(.5,.58),.82,.82,(.84,1.04,1.02)),
   "fireplace":("fire.jpg",(.53,.58),(.5,.61),.72,.92,(1.02,.95,.86)),
}
PORTRAIT=(1440,2700)
LANDSCAPE=(2500,1600)
OUTPUTS={}
for name in ("rain",*SCENES):
    OUTPUTS[f"photo-{name}-portrait.jpg"]=PORTRAIT
    OUTPUTS[f"photo-{name}-landscape.jpg"]=LANDSCAPE

def digest(path):
    with path.open("rb") as f: return hashlib.file_digest(f,"sha256").hexdigest()

def source(name):
    CACHE.mkdir(parents=True,exist_ok=True)
    p=CACHE/name;url,sha=SOURCES[name]
    if p.exists() and digest(p)==sha:return p
    temp=p.with_suffix(p.suffix+".part")
    for attempt in range(3):
        try:
            req=urllib.request.Request(url,headers={"User-Agent":"FocusHaven/0.16 (personal educational app; licensed photographic source)"})
            with urllib.request.urlopen(req,timeout=65) as res,temp.open("wb") as out:
                while chunk:=res.read(1024*1024):out.write(chunk)
            if digest(temp)!=sha:raise ValueError("Image source checksum changed: "+name)
            temp.replace(p);return p
        except Exception as e:
            temp.unlink(missing_ok=True)
            if attempt==2:raise RuntimeError("Unable to verify photo "+name) from e
            time.sleep(2**attempt)
    raise AssertionError("unreachable")

def write(name,img):
    p=RES/name
    img.convert("RGB").save(p,format="JPEG",quality=88,optimize=True,subsampling=0)
    print(name,p.stat().st_size)

def grade(img,exposure,saturation,shadow):
    img=ImageEnhance.Color(img).enhance(saturation)
    a=np.asarray(img,dtype=np.float32)/255
    luma=(a[:,:,0]*.2126+a[:,:,1]*.7152+a[:,:,2]*.0722)[:,:,None]
    # Slightly cool shadows, preserve warm practical light, gentle highlight rolloff.
    a=a*(1+(np.asarray(shadow,dtype=np.float32)-1)*(1-luma)**1.6)
    a=np.maximum(0,a*exposure)
    a=a*(.98+.04*np.minimum(luma,1.0))
    return Image.fromarray(np.rint(np.clip(a,0,1)*255).astype(np.uint8))

def rain_frame():
    p=RES/"rain-live-loop.mp4"
    if not p.exists():raise FileNotFoundError("Assemble verified rain video before generating posters")
    frame=subprocess.check_output(["ffmpeg","-v","error","-ss","7","-i",str(p),"-frames:v","1","-f","image2pipe","-vcodec","png","pipe:1"])
    return Image.open(BytesIO(frame)).convert("RGB")

def verify():
    manifest_path=ROOT/"Scripts"/"photo_asset_manifest.json"
    manifest=json.loads(manifest_path.read_text()) if manifest_path.exists() else None
    for name,size in OUTPUTS.items():
        p=RES/name
        with Image.open(p) as img:
            assert img.size==size and img.mode=="RGB",(name,img.size,img.mode)
            color=np.array(img.resize((96,96)),dtype=np.float32)
            assert np.std(color)>8 and np.max(color)-np.min(color)>70, name
        assert p.stat().st_size>=30000,(name,p.stat().st_size)
        if manifest is not None:
            assert manifest[name]["sha256"]==digest(p) and manifest[name]["bytes"]==p.stat().st_size, f"Photo checksum mismatch: {name}"
        print(f"{name}: {size[0]}x{size[1]} ({p.stat().st_size} bytes)")

def generate():
    RES.mkdir(parents=True,exist_ok=True)
    frame=rain_frame()
    for kind,size in (("portrait",PORTRAIT),("landscape",LANDSCAPE)):
        write(f"photo-rain-{kind}.jpg",ImageOps.fit(frame,size,Image.Resampling.LANCZOS,centering=(.5,.5)))
    for name,(filename,portrait_anchor,landscape_anchor,exposure,saturation,shadow) in SCENES.items():
        with Image.open(source(filename)) as img:
            img=ImageOps.exif_transpose(img).convert("RGB")
            for kind,size,anchor in (("portrait",PORTRAIT,portrait_anchor),("landscape",LANDSCAPE,landscape_anchor)):
                cropped=ImageOps.fit(img,size,Image.Resampling.LANCZOS,centering=anchor)
                write(f"photo-{name}-{kind}.jpg",grade(cropped,exposure,saturation,shadow))
    manifest={name:{"sha256":digest(RES/name),"bytes":(RES/name).stat().st_size} for name in OUTPUTS}
    (ROOT/"Scripts"/"photo_asset_manifest.json").write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+"\n")
    verify()

if __name__=="__main__":
    parser=argparse.ArgumentParser();parser.add_argument("--verify",action="store_true");parser.add_argument("--regenerate",action="store_true");args=parser.parse_args()
    if args.regenerate: generate()
    elif args.verify or all((RES/name).exists() for name in OUTPUTS):verify()
    else:generate()
