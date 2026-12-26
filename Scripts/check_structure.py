#!/usr/bin/env python3
"""Portable sanity checks. Not a replacement for Xcode compilation."""
from pathlib import Path
import json, re, plistlib, subprocess, sys, xml.etree.ElementTree as ET
from PIL import Image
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
for asset in ('Widgets/Info.plist','App/Resources/Assets.xcassets','App/Resources/AUDIO_CREDITS.txt','App/Resources/PHOTO_CREDITS.txt','App/Resources/VIDEO_CREDITS.txt','App/Resources/rain-live-loop.mp4','App/Resources/window-live-loop.mp4','App/Resources/snow-live-loop.mp4','App/Resources/fireplace-live-loop.mp4','App/Resources/creek-live-loop.mp4','App/Resources/ocean-live-loop.mp4','App/Info.plist')+tuple('App/Resources/'+name+'.m4a' for name in ('rainforest','snowwind','oceanwaves','windowrain','forestcreek','fireplace'))+tuple(f'App/Resources/photo-{scene}-{kind}.jpg' for scene in ('rain','window','snow','ocean','creek','fireplace') for kind in ('portrait','landscape'))+tuple(f'App/Resources/preview-{scene}.jpg' for scene in ('rain','window','snow','ocean','creek','fireplace')):
    assert (root/asset).exists() and f'path = "{asset}";' in project
hd=json.loads((root/"Scripts"/"hd_asset_manifest.json").read_text())
for asset in [r["file"] for r in hd["videos"]]+["App/Resources/"+name for name in hd["images"]]:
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
subprocess.run([sys.executable,str(root/'Scripts/generate_audio_assets.py'),'--verify'],check=True)
subprocess.run([sys.executable,str(root/'Scripts/assemble_rain_video.py'),'--verify'],check=True)
subprocess.run([sys.executable,str(root/'Scripts/generate_photo_assets.py'),'--verify'],check=True)
subprocess.run([sys.executable,str(root/'Scripts/generate_scene_thumbnails.py')],check=True)
assert 'SWIFT_ACTIVE_COMPILATION_CONDITIONS = "DEBUG"' in project
workflow=yaml.load((root/'.github/workflows/ios.yml').read_text(),Loader=yaml.BaseLoader)
assert workflow['jobs']['build']['runs-on']=='xcode-27'
assert 'workflow_dispatch' in workflow['on']
subprocess.run(['bash','-n',str(root/'Scripts/build-ios.sh')],check=True)
subprocess.run(['bash','-n',str(root/'Scripts/check-core.sh')],check=True)
subprocess.run(['bash','-n',str(root/'Scripts/simulator-smoke.sh')],check=True)
print(f'PASS: {len(ids)} project objects, source & asset references, plist, scheme, icon, all audio files, CI workflow and shell syntax.')
