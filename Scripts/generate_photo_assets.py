#!/usr/bin/env python3
"""Prepare credited, local photographic backplates and a real CC0 HDR panorama.

The rain environment is decoded from an actual 360-degree HDR photograph,
tone-mapped, color-graded, and also projected to device-oriented fallback plates.
The application performs camera and weather animation on-device. No runtime fetch.
"""
from pathlib import Path
import argparse, hashlib, json, os, subprocess, urllib.request, time
import numpy as np
from PIL import Image, ImageOps, ImageEnhance

ROOT=Path(__file__).resolve().parent.parent
RES=ROOT/"App"/"Resources"
CACHE=Path(os.getenv("FOCUSHAVEN_PHOTO_SOURCES",ROOT/".photo-cache"))
SOURCES={
    "rainforest_trail_4k.hdr":("https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/4k/rainforest_trail_4k.hdr","a11f555159873d65c6f0796f1b39d16f2d28132d48745516e7c9e60fc81b2e88"),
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
OUTPUTS={"photo-rain-pano.jpg":(4096,2048)}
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

def rain_panorama():
    w,h=4096,2048
    data=subprocess.check_output(["ffmpeg","-nostdin","-v","error","-i",str(source("rainforest_trail_4k.hdr")),"-frames:v","1","-pix_fmt","gbrpf32le","-f","rawvideo","pipe:1"])
    planes=np.frombuffer(data,dtype="<f4").reshape(3,h,w)
    rgb=np.moveaxis(planes[[2,0,1]],0,2).copy()
    # Real HDR scene exposure: compress sunlit canopy to an overcast, cool rain palette.
    reduced=rgb[::8,::8]
    lum=reduced[:,:,0]*.2126+reduced[:,:,1]*.7152+reduced[:,:,2]*.0722
    gain=.069/max(float(np.median(lum)),1e-6)
    rgb*=gain
    rgb=(rgb*(2.51*rgb+.03))/(rgb*(2.43*rgb+.59)+.14)
    rgb=np.clip(rgb,0,1)**(1/2.2)
    tone=grade(Image.fromarray(np.rint(rgb*255).astype(np.uint8)),.90,.76,(.76,1.03,1.08))
    return tone

def project(pano,size,yaw=-110,pitch=-6,fov=72):
    # Rectilinear perspective fallback, using the same projection and orientation
    # as the real-time Metal sampler in the application.
    pixels=np.asarray(pano).astype(np.float32)
    h,w,_=pixels.shape
    ow,oh=size
    yaw,pitch=np.deg2rad(yaw),np.deg2rad(pitch)
    scale=np.tan(np.deg2rad(fov/2))
    q=(np.arange(ow,dtype=np.float32)/(ow-1)-.5)*2*(ow/oh)*scale
    out=np.empty((oh,ow,3),dtype=np.uint8)
    for start in range(0,oh,192):
        end=min(oh,start+192)
        r=(.5-np.arange(start,end,dtype=np.float32)/(oh-1))*2*scale
        r=r[:,None];q2=q[None,:]
        dy=r*np.cos(pitch)+np.sin(pitch);dz=np.cos(pitch)-r*np.sin(pitch)
        dx=q2*np.cos(yaw)+dz*np.sin(yaw);dz2=dz*np.cos(yaw)-q2*np.sin(yaw)
        u=(np.arctan2(dx,dz2)/(2*np.pi)+.5)%1*w
        v=np.clip(.5-np.arcsin(np.clip(dy/np.sqrt(dx*dx+dy*dy+dz2*dz2),-1,1))/np.pi,0,.99999)*(h-1)
        x0=np.floor(u).astype(int)%w;x1=(x0+1)%w
        y0=np.floor(v).astype(int);y1=np.minimum(y0+1,h-1)
        ax=(u-np.floor(u))[:,:,None];ay=(v-np.floor(v))[:,:,None]
        color=(pixels[y0,x0]*(1-ax)+pixels[y0,x1]*ax)*(1-ay)+(pixels[y1,x0]*(1-ax)+pixels[y1,x1]*ax)*ay
        out[start:end]=np.clip(color,0,255).astype(np.uint8)
    return Image.fromarray(out)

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
    pano=rain_panorama()
    write("photo-rain-pano.jpg",pano)
    write("photo-rain-portrait.jpg",project(pano,PORTRAIT,fov=76))
    write("photo-rain-landscape.jpg",project(pano,LANDSCAPE,fov=58))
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
