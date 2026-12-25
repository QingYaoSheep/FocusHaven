#!/usr/bin/env python3
"""Create or verify lightweight previews from the existing licensed scene posters."""
import argparse, hashlib, json
from pathlib import Path
from PIL import Image, ImageOps
ROOT=Path(__file__).resolve().parent.parent
RES=ROOT/"App"/"Resources"
MANIFEST=ROOT/"Scripts"/"scene_thumbnail_manifest.json"
SCENES=("rain","window","snow","ocean","creek","fireplace")
SIZE=(480,288)
def digest(p):
    with p.open("rb") as f:return hashlib.file_digest(f,"sha256").hexdigest()
def generate():
    rows={}
    for scene in SCENES:
        src=RES/f"photo-{scene}-landscape.jpg"
        target=RES/f"preview-{scene}.jpg"
        with Image.open(src) as image:
            thumb=ImageOps.fit(image.convert("RGB"),SIZE,Image.Resampling.LANCZOS)
            thumb.save(target,format="JPEG",quality=88,optimize=True,subsampling=0)
        rows[target.name]={"sha256":digest(target),"bytes":target.stat().st_size,"source_sha256":digest(src)}
    MANIFEST.write_text(json.dumps(rows,indent=2)+"\n")
def verify():
    rows=json.loads(MANIFEST.read_text())
    assert set(rows)=={f"preview-{s}.jpg" for s in SCENES}
    for scene in SCENES:
        name=f"preview-{scene}.jpg";p=RES/name
        with Image.open(p) as image: assert image.size==SIZE and image.mode=="RGB"
        assert p.stat().st_size==rows[name]["bytes"] and digest(p)==rows[name]["sha256"]
        assert digest(RES/f"photo-{scene}-landscape.jpg")==rows[name]["source_sha256"]
        print(name,p.stat().st_size)
if __name__=="__main__":
    parser=argparse.ArgumentParser();parser.add_argument("--regenerate",action="store_true");args=parser.parse_args()
    if args.regenerate:generate()
    verify()
