#!/usr/bin/env python3
"""Verify source plates or regenerate video-derived posters; authored weather remains a separate layer."""
from pathlib import Path
import argparse,hashlib,json,subprocess
from io import BytesIO
import numpy as np
from PIL import Image, ImageOps
ROOT=Path(__file__).resolve().parent.parent
RES=ROOT/"App"/"Resources"
MANIFEST=ROOT/"Scripts"/"photo_asset_manifest.json"
SCENES=("rain","window","snow","fireplace","ocean","creek")
SIZES={"portrait":(1440,2700),"landscape":(2500,1600)}
OUTPUTS={f"photo-{scene}-{kind}.jpg":size for scene in SCENES for kind,size in SIZES.items()}
def digest(p):
    with p.open("rb") as f:return hashlib.file_digest(f,"sha256").hexdigest()
def verify():
    m=json.loads(MANIFEST.read_text())
    assert set(m)==set(OUTPUTS)
    for name,size in OUTPUTS.items():
        p=RES/name
        with Image.open(p) as img:
            assert img.size==size and img.mode=="RGB",(name,img.size,img.mode)
            color=np.asarray(img.resize((96,96)),dtype=np.float32)
            assert color.std()>8 and color.max()-color.min()>70,name
        assert p.stat().st_size>=30000,(name,p.stat().st_size)
        assert m[name]["sha256"]==digest(p) and m[name]["bytes"]==p.stat().st_size,f"Photo checksum mismatch: {name}"
        print(f"{name}: {size[0]}x{size[1]} ({p.stat().st_size} bytes)")
def generate():
    source_plates={"rain","snow","ocean"}
    existing=json.loads(MANIFEST.read_text())
    for scene in SCENES:
        if scene in source_plates:
            # Preserve independently composed, credited source photography.
            continue
        movie=RES/f"{scene}-{'hd' if scene == 'window' else 'live'}-loop.mp4"
        raw=subprocess.check_output(["ffmpeg","-nostdin","-v","error","-ss","7" if scene=="rain" else "4","-i",str(movie),"-an","-frames:v","1","-f","image2pipe","-vcodec","png","pipe:1"])
        img=Image.open(BytesIO(raw)).convert("RGB")
        for kind,size in SIZES.items():
            target=RES/f"photo-{scene}-{kind}.jpg"
            ImageOps.fit(img,size,Image.Resampling.LANCZOS,centering=(.5,.5)).save(target,format="JPEG",quality=88,optimize=True,subsampling=0)
    MANIFEST.write_text(json.dumps({n:existing[n] if n.split("-")[1] in source_plates else {"sha256":digest(RES/n),"bytes":(RES/n).stat().st_size} for n in OUTPUTS},indent=2)+"\n")
    verify()
if __name__=="__main__":
    parser=argparse.ArgumentParser();parser.add_argument("--verify",action="store_true");parser.add_argument("--regenerate",action="store_true");args=parser.parse_args()
    if args.regenerate:generate()
    else:verify()
