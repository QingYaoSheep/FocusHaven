#!/usr/bin/env python3
"""Reassemble and verify the edited, muted natural rain clip without external network."""
import argparse, hashlib, json, subprocess
from pathlib import Path
import numpy as np
ROOT=Path(__file__).resolve().parent.parent
MANIFEST=json.loads((ROOT/"Scripts"/"video_asset_manifest.json").read_text())
TARGET=ROOT/MANIFEST["file"]
def digest(p):
    with p.open("rb") as f:return hashlib.file_digest(f,"sha256").hexdigest()
def check_file():
    assert TARGET.stat().st_size==MANIFEST["bytes"] and digest(TARGET)==MANIFEST["sha256"],"Rain-loop original checksum mismatch"
def assemble():
    if TARGET.exists():
        try:check_file();return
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
def verify():
    check_file()
    streams=json.loads(subprocess.check_output(["ffprobe","-v","error","-show_entries","stream=codec_type,codec_name,width,height,r_frame_rate,nb_frames,duration","-of","json",str(TARGET)]))["streams"]
    assert len(streams)==1 and streams[0]["codec_type"]=="video","must be entirely silent"
    s=streams[0]
    assert s["codec_name"]=="h264" and s["width"]==MANIFEST["width"] and s["height"]==MANIFEST["height"]
    assert s["r_frame_rate"]=="24/1" and int(s["nb_frames"])==MANIFEST["frames"]
    assert abs(float(s["duration"])-MANIFEST["duration"])<0.05
    raw=subprocess.check_output(["ffmpeg","-nostdin","-v","error","-i",str(TARGET),"-vf","scale=192:102,format=gray","-f","rawvideo","pipe:1"])
    a=np.frombuffer(raw,dtype=np.uint8).reshape(-1,102,192).astype(np.int16)
    assert len(a)==MANIFEST["frames"]
    movement=np.mean(np.abs(np.diff(a,axis=0)),axis=(1,2));seam=float(np.mean(np.abs(a[-1]-a[0])))
    assert movement.mean()>.4 and seam<max(float(np.quantile(movement,.95)*2.2),9.0),(movement.mean(),seam)
    print(f"Silent actual video: {s['width']}x{s['height']}, 24 fps, {len(a)} distinct timeline frames, {s['duration']}s. Motion {movement.mean():.2f}; wrap delta {seam:.2f}. SHA256 verified.")
if __name__=="__main__":
    parser=argparse.ArgumentParser();parser.add_argument("--verify",action="store_true");args=parser.parse_args()
    if not args.verify:assemble()
    verify()
