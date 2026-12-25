#!/usr/bin/env python3
"""Portable sanity checks. Not a replacement for Xcode compilation."""
from pathlib import Path
import json, re, plistlib, wave, subprocess, xml.etree.ElementTree as ET
from PIL import Image
import numpy as np
import yaml
root=Path(__file__).resolve().parent.parent
pbx=root/'FocusHaven.xcodeproj/project.pbxproj'
project=pbx.read_text()
ids=set(re.findall(r'^\s*([0-9A-F]{24}) = \{',project,re.M))
all_ids=set(re.findall(r'\b[0-9A-F]{24}\b',project))
assert all_ids == ids, f'Unresolved project refs {all_ids-ids}'
for source in (root/'App').rglob('*.swift'):
    assert f'path = "{source.relative_to(root).as_posix()}";' in project, f'missing {source}'
for source in (root/'Widgets').rglob('*.swift'):
    assert f'path = "{source.relative_to(root).as_posix()}";' in project
assert 'Embed App Extensions' in project and 'FocusHavenWidgets.appex' in project
for asset in ('Widgets/Info.plist','App/Resources/Assets.xcassets','App/Resources/rainforest.wav','App/Resources/snowwind.wav','App/Resources/oceanwaves.wav','App/Info.plist'):
    assert (root/asset).exists() and f'path = "{asset}";' in project
scheme=ET.parse(root/'FocusHaven.xcodeproj/xcshareddata/xcschemes/FocusHaven.xcscheme')
for ref in scheme.getroot().iter('BuildableReference'):
    assert ref.attrib['BlueprintIdentifier'] in ids
info=plistlib.loads((root/'App/Info.plist').read_bytes())
assert 'NSAppleMusicUsageDescription' in info and 'audio' in info['UIBackgroundModes']
assert info['NSSupportsLiveActivities'] is True
widget=plistlib.loads((root/'Widgets/Info.plist').read_bytes())
assert widget['NSExtension']['NSExtensionPointIdentifier']=='com.apple.widgetkit-extension'
assert 'IPHONEOS_DEPLOYMENT_TARGET = 27.0' in project
for p in (root/'App/Resources/Assets.xcassets').rglob('Contents.json'):
    json.loads(p.read_text())
im=Image.open(root/'App/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png')
assert im.size == (1024,1024) and im.mode == 'RGB'
for p in sorted((root/'App/Resources').glob('*.wav')):
    with wave.open(str(p)) as f:
        assert f.getnchannels()==2 and f.getframerate()==24000
        assert f.getnframes()==24*24000 and f.getsampwidth()==2
        x=np.frombuffer(f.readframes(f.getnframes()),dtype='<i2').reshape(-1,2)/32768
        rms=float(np.sqrt(np.mean(x*x))); peak=float(np.max(np.abs(x)))
        assert .01 < rms < .25 and peak < .95, (p,rms,peak)
        assert np.max(np.abs(x[0]-x[-1])) < 0.3, 'abnormal loop seam'
        print(f'{p.name}: stereo PCM, 24s, RMS {rms:.3f}, peak {peak:.3f}')
workflow=yaml.load((root/'.github/workflows/ios.yml').read_text(),Loader=yaml.BaseLoader)
assert workflow['jobs']['build']['runs-on']=='xcode-27'
assert 'workflow_dispatch' in workflow['on']
subprocess.run(['bash','-n',str(root/'Scripts/build-ios.sh')],check=True)
subprocess.run(['bash','-n',str(root/'Scripts/simulator-smoke.sh')],check=True)
print(f'PASS: {len(ids)} project objects, source & asset references, plist, scheme, icon, all audio files, CI workflow and shell syntax.')
