#!/usr/bin/env python3
"""Reassemble and verify muted cinematic natural loops without external network."""
import argparse, hashlib, json, subprocess
from pathlib import Path
import numpy as np
from PIL import Image
ROOT=Path(__file__).resolve().parent.parent
MANIFESTS=[json.loads((ROOT/"Scripts"/"video_asset_manifest.json").read_text())]+json.loads((ROOT/"Scripts"/"scene_video_asset_manifest.json").read_text())
HD_MANIFEST=json.loads((ROOT/"Scripts"/"hd_asset_manifest.json").read_text())
MANIFESTS+=HD_MANIFEST["videos"]
def digest(p):
    with p.open("rb") as f:return hashlib.file_digest(f,"sha256").hexdigest()
def check_file(MANIFEST,TARGET):
    assert TARGET.stat().st_size==MANIFEST["bytes"] and digest(TARGET)==MANIFEST["sha256"],f"{TARGET.name}: original checksum mismatch"
def assemble(MANIFEST,TARGET):
    if TARGET.exists():
        try:check_file(MANIFEST,TARGET);return
        except AssertionError:pass
    tmp=TARGET.with_suffix(".part")
    try:
        with tmp.open("wb") as out:
            for row in MANIFEST["parts"]:
                src=ROOT/row["path"]
                assert src.stat().st_size==row["bytes"] and digest(src)==row["sha256"],row["path"]
                out.write(src.read_bytes())
        assert tmp.stat().st_size==MANIFEST["bytes"] and digest(tmp)==MANIFEST["sha256"]
        tmp.replace(TARGET)
    finally:tmp.unlink(missing_ok=True)
def verify(MANIFEST,TARGET):
    check_file(MANIFEST,TARGET)
    streams=json.loads(subprocess.check_output(["ffprobe","-v","error","-show_entries","stream=codec_type,codec_name,codec_tag_string,width,height,r_frame_rate,nb_frames,duration","-of","json",str(TARGET)]))["streams"]
    assert len(streams)==1 and streams[0]["codec_type"]=="video","must be entirely silent"
    s=streams[0]
    codec=MANIFEST["codec"]
    assert codec in ("h264","hevc") and s["codec_name"]==codec
    if codec=="hevc": assert s["codec_tag_string"]=="hvc1","Apple-compatible sample entry required"
    assert s["width"]==MANIFEST["width"] and s["height"]==MANIFEST["height"]
    assert s["r_frame_rate"]=="24/1" and int(s["nb_frames"])==MANIFEST["frames"]
    assert abs(float(s["duration"])-MANIFEST["duration"])<0.05
    w,h = (102,192) if s["height"]>s["width"] else (192,102)
    raw=subprocess.check_output(["ffmpeg","-nostdin","-v","error","-i",str(TARGET),"-vf",f"scale={w}:{h},format=gray","-f","rawvideo","pipe:1"])
    a=np.frombuffer(raw,dtype=np.uint8).reshape(-1,h,w).astype(np.int16)
    assert len(a)==MANIFEST["frames"]
    # Ocean has a deliberately stable dark sky; measure the lower water region.
    # Other videos still require movement throughout the full sampled frame.
    region=MANIFEST.get("motion_region",{})
    if region:
        assert MANIFEST.get("scene")=="ocean" and region["top_fraction"]==.66
        a=a[:,int(h*region["top_fraction"]):,:]
    movement=np.mean(np.abs(np.diff(a,axis=0)),axis=(1,2));seam=float(np.mean(np.abs(a[-1]-a[0])))
    assert movement.mean()>.4 and seam<max(float(np.quantile(movement,.95)*2.2),9.0),(movement.mean(),seam)
    print(f"{TARGET.name}: Silent {codec} actual video: {s['width']}x{s['height']}, 24 fps, {len(a)} distinct timeline frames, {s['duration']}s. Motion {movement.mean():.2f}; wrap delta {seam:.2f}. SHA256 verified.")
if __name__=="__main__":
    parser=argparse.ArgumentParser();parser.add_argument("--verify",action="store_true");args=parser.parse_args()
    for manifest in MANIFESTS:
        target=ROOT/manifest["file"]
        if not args.verify:assemble(manifest,target)
        verify(manifest,target)
    for name,row in HD_MANIFEST["images"].items():
        target=ROOT/"App"/"Resources"/name
        check_file(row,target)
        with Image.open(target) as im:
            assert im.size==(row["width"],row["height"]) and im.mode=="RGB",name
        print(f"{name}: {row['width']}x{row['height']} native source crop verified")
