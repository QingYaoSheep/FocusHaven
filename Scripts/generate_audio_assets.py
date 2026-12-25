#!/usr/bin/env python3
"""Create offline, lossless environmental loops from verified non-musical field recordings.

Sources and licenses are documented in App/Resources/AUDIO_CREDITS.txt.
Every original is pinned by SHA256. No runtime download, no synthetic substitute
is silently presented as a recording. Only the snow/wind texture uses a generated layer.
"""
from pathlib import Path
import argparse, hashlib, os, subprocess, urllib.request, time
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "App" / "Resources"
CACHE = Path(os.getenv("FOCUSHAVEN_AUDIO_SOURCES", ROOT / ".audio-cache"))
RATE = 48000
SOURCES = {
    "forest_rain.wav": ("b/b6/Light_Rain_Distant_Thunder_July_5th_2016.wav", "aa85a4aa26b261b8d8d9da52df3cb1c7f09aa86f5253e835ff5e15513e2451cb"),
    "window.ogg": ("4/41/Rain_against_the_window.ogg", "85be295e9936fbf003ae5dbc0e106b77e60854ea4b19bfb7b232420f291a737e"),
    "creek.ogg": ("9/9e/Forest_lawn_creek.ogg", "11d0a515c2eb636a6492cf5571a7f6898f892feb11752e82a384a6f75c492f70"),
    "ocean.ogg": ("f/f1/Oceanwavescrushing.ogg", "2a56648817264b6caa30426baa2245a03041b1febe9faa7b9235d7cc539aa9ca"),
    "fire.wav": ("3/32/Fire_Crackle.wav", "1249cb19c1cf693eccbb5e05671f15c7df5c62cbcf04162696d75183e57b0b37"),
    "wind.ogg": ("2/2d/Howling_wind.ogg", "cc585200603027ca808ab68ab4b381d1a828c55d58f010222f5ff687929d084d"),
    "campfire.ogg": ("b/b1/Campfire_sound_ambience.ogg", "2237dd545ca990b6b07c05f1b3ae9f52f5fe2d1d4bd930d234de8eab209dc554"),
}
LENGTHS = {"rainforest": 96, "snowwind": 84, "oceanwaves": 104, "windowrain": 64, "forestcreek": 110, "fireplace": 50}

def sha(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()

def get(name):
    CACHE.mkdir(parents=True, exist_ok=True)
    path = CACHE / name
    remote, digest = SOURCES[name]
    if path.is_file() and sha(path) == digest:
        return path
    temp = path.with_suffix(path.suffix + ".part")
    for attempt in range(3):
        try:
            req = urllib.request.Request("https://upload.wikimedia.org/wikipedia/commons/" + remote,
                headers={"User-Agent": "FocusHaven/0.14 (free educational app; licensed nature sound source)"})
            with urllib.request.urlopen(req, timeout=60) as response, temp.open("wb") as out:
                while chunk := response.read(1024 * 1024):
                    out.write(chunk)
            if sha(temp) != digest:
                raise ValueError("Source digest changed: " + name)
            temp.replace(path)
            return path
        except Exception as error:
            temp.unlink(missing_ok=True)
            if attempt == 2:
                raise RuntimeError("Unable to verify recording: " + name) from error
            time.sleep(2 ** attempt)
    raise AssertionError("unreachable")

def read(name, start, duration, hp, lp=None):
    filters = [f"highpass=f={hp}:poles=2"]
    if lp: filters.append(f"lowpass=f={lp}:poles=2")
    data = subprocess.check_output(["ffmpeg", "-nostdin", "-v", "error", "-ss", str(start), "-i", str(get(name)),
        "-t", str(duration + 0.1), "-vn", "-af", ",".join(filters), "-ar", str(RATE), "-ac", "2", "-f", "f32le", "pipe:1"])
    samples = np.frombuffer(data, dtype="<f4").reshape(-1, 2).copy()
    need = int(duration * RATE)
    if len(samples) < need: raise ValueError(f"Recording too short: {name}")
    return samples[:need]

def rms(x): return float(np.sqrt(np.mean(x.astype(np.float64)**2)))

def tame(x, target=.07, ceiling=.46):
    """Level match and gently bound exceptional gusts/drops without clipping."""
    x = x - np.mean(x, axis=0, keepdims=True)
    # Median short-time power avoids a thunder or impact dominating global gain.
    frames = x[:len(x)//RATE*RATE].reshape(-1, RATE, 2)
    median = float(np.median(np.sqrt(np.mean(frames**2, axis=(1,2)))))
    x = x * (target / max(median, .00001))
    # Soft knee is exactly linear below threshold and smoothly saturates above.
    knee = ceiling * .52
    mag = np.abs(x)
    limited = np.where(mag <= knee, mag, knee + (ceiling-knee)*np.tanh((mag-knee)/(ceiling-knee)))
    return (np.sign(x)*limited).astype(np.float32)

def seamless(x, duration, fade=4):
    n, f = duration*RATE, fade*RATE
    assert len(x) >= n+f and n>f
    y = x[f:n+f].copy()
    a = np.linspace(0, np.pi/2, f, dtype=np.float32)[:,None]
    y[-f:] = x[n:n+f]*np.cos(a) + x[:f]*np.sin(a)
    # Preserve a normal sample-to-sample transition across the wrap. Peak guard only.
    return (y * min(1., .52 / max(float(np.abs(y).max()), .00001))).astype(np.float32)

def field(name, start, duration, hp, lp=None, target=.07, fade=4):
    return seamless(tame(read(name,start,duration+fade,hp,lp),target), duration, fade)

def repeat(x, n):
    return np.tile(x, (int(np.ceil(n/len(x))),1))[:n]

def windbed(duration):
    # Generated, nonmusical diffuse soft wind; mixed below the real wind recording.
    n=duration*RATE; rng=np.random.default_rng(2714)
    freqs=np.fft.rfftfreq(n,1/RATE)
    shape=(1-np.exp(-(freqs/45)**2))/np.sqrt(1+(freqs/650)**4)
    t=np.arange(n)/RATE
    channels=[]
    for i in range(2):
        noise=np.fft.irfft(np.fft.rfft(rng.standard_normal(n))*shape,n=n)
        envelope=.72+.16*np.sin(2*np.pi*t/duration*3+i*.4)+.12*np.sin(2*np.pi*t/duration*5)
        channels.append(noise/max(noise.std(),1e-8)*envelope*.022)
    return np.stack(channels,axis=1).astype(np.float32)

def write(name, data):
    path = RES / (name + ".m4a")
    # 48 kHz / 16-bit stereo PCM -> Apple Lossless; never lossy re-encode the recordings.
    data=np.clip(data,-.95,.95)
    pcm=np.rint(data*32767).astype("<i2")
    temp=path.with_name(path.stem+".part.m4a")
    subprocess.run(["ffmpeg","-nostdin","-v","error","-y","-f","s16le","-ar",str(RATE),"-ac","2","-i","pipe:0",
        "-c:a","alac","-movflags","+faststart",str(temp)],input=pcm.tobytes(),check=True)
    temp.replace(path)

def decode_asset(name):
    path=RES/(name+".m4a")
    codec=subprocess.check_output(["ffprobe","-v","error","-select_streams","a:0","-show_entries","stream=codec_name,sample_rate,channels","-of","csv=p=0",str(path)],text=True).strip()
    assert codec == "alac,48000,2", (name,codec)
    raw=subprocess.check_output(["ffmpeg","-nostdin","-v","error","-i",str(path),"-f","s16le","pipe:1"])
    return np.frombuffer(raw,dtype="<i2").reshape(-1,2).astype(np.float32)/32768

def verify():
    for name, length in LENGTHS.items():
        x=decode_asset(name)
        assert len(x)==length*RATE,(name,len(x))
        volume=rms(x); peak=float(np.abs(x).max())
        seam=float(np.abs(x[0]-x[-1]).max())
        usual=float(np.quantile(np.abs(np.diff(x[::1],axis=0)),.999))
        assert .018<volume<.22 and peak<.65, (name,volume,peak)
        assert seam<max(.025,usual*2), (name,seam,usual)
        assert np.isfinite(x).all()
        print(f"{name}: {length}s ALAC stereo 48 kHz, RMS {volume:.3f}, peak {peak:.3f}, loop delta {seam:.5f}")

def generate():
    RES.mkdir(parents=True,exist_ok=True)
    # Rain: genuine 48 kHz stereo field recording with peaks/rumble controlled.
    rain=field("forest_rain.wav", 5, 96, 70, 17500,.076,5)
    write("rainforest", rain)
    # Window adds quiet distant actual forest rain. Join both layers before wrapping.
    window=tame(read("window.ogg",5,68,90,13500), .065)
    window+=rain[:len(window)]*.23
    write("windowrain",seamless(window,64,4))
    write("oceanwaves",field("ocean.ogg",4,104,45,14500,.072,5))
    write("forestcreek",field("creek.ogg",65,110,65,16500,.065,5))
    # Preserve the identity of the authentic winter-wind recording; generated diffuse stereo only below it.
    snow=field("wind.ogg",23,84,85,2600,.046,5)+windbed(84)
    write("snowwind",snow)
    # A longer real campfire bed plus a quiet CC0 crackle layer, both nonmusical.
    fire=tame(read("campfire.ogg",3,54,95,12000), .045)
    sparks=field("fire.wav",2,24,180,14000,.035,3)
    fire+=repeat(sparks,len(fire))*.44
    write("fireplace",seamless(fire,50,4))
    verify()

if __name__ == "__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--verify",action="store_true")
    args=parser.parse_args()
    if args.verify: verify()
    elif all((RES/(name+".m4a")).is_file() for name in LENGTHS):
        try: verify()
        except (AssertionError,subprocess.CalledProcessError): generate()
    else: generate()
