#!/usr/bin/env python3
"""Generate the checked-in, dependency-free Xcode project and shared scheme."""
from pathlib import Path
import hashlib
root = Path(__file__).resolve().parent.parent
def uid(s): return hashlib.sha1(s.encode()).hexdigest()[:24].upper()
def q(s): return '"' + s.replace('"', '\\"') + '"'
objects = []
def obj(id, body): objects.append(f'\t\t{id} = {{ {body} }};')
sources = sorted(p.relative_to(root).as_posix() for p in (root/'App').rglob('*.swift'))
resources = ['App/Resources/Assets.xcassets', 'App/Resources/rainforest.wav', 'App/Resources/snowwind.wav', 'App/Resources/oceanwaves.wav']
project, target, main, products, app = [uid(s) for s in ('project','target','main','products','app')]
srcphase, resphase, framework = [uid(s) for s in ('sources','resources','frameworks')]
refs, source_builds, resource_builds = [], [], []
for path in sources + resources + ['App/Info.plist']:
    ref = uid('ref:'+path)
    refs.append(ref)
    ext = Path(path).suffix
    typ = {'.swift':'sourcecode.swift','.xcassets':'folder.assetcatalog','.wav':'audio.wav','.plist':'text.plist.xml'}[ext]
    obj(ref, f'isa = PBXFileReference; lastKnownFileType = {typ}; name = {q(Path(path).name)}; path = {q(path)}; sourceTree = "<group>";')
    if path in sources or path in resources:
        build = uid('build:'+path)
        obj(build, f'isa = PBXBuildFile; fileRef = {ref};')
        (source_builds if path in sources else resource_builds).append(build)
def arr(items): return '(' + ', '.join(items) + (',' if items else '') + ')'
obj(app, 'isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = FocusHaven.app; sourceTree = BUILT_PRODUCTS_DIR;')
obj(products, f'isa = PBXGroup; children = {arr([app])}; name = Products; sourceTree = "<group>";')
obj(main, f'isa = PBXGroup; children = {arr(refs+[products])}; sourceTree = "<group>";')
obj(srcphase, f'isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = {arr(source_builds)}; runOnlyForDeploymentPostprocessing = 0;')
obj(resphase, f'isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = {arr(resource_builds)}; runOnlyForDeploymentPostprocessing = 0;')
obj(framework, 'isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0;')
def config(name, scope, settings):
    cid = uid(scope+name)
    obj(cid, 'isa = XCBuildConfiguration; buildSettings = {'+' '.join(f'{k} = {v};' for k,v in settings.items())+'}; name = '+name+';')
    return cid
def config_list(scope, configs):
    cid=uid(scope+'configlist')
    obj(cid, f'isa = XCConfigurationList; buildConfigurations = {arr(configs)}; defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;')
    return cid
common = {'IPHONEOS_DEPLOYMENT_TARGET':'27.0','SDKROOT':'iphoneos','CLANG_ENABLE_MODULES':'YES','SWIFT_VERSION':'5.0'}
proj_cfgs=[]
target_cfgs=[]
for name in ('Debug','Release'):
    proj_cfgs.append(config(name,'project',common | {'SWIFT_OPTIMIZATION_LEVEL':q('-Onone' if name=='Debug' else '-O'), 'DEBUG_INFORMATION_FORMAT':q('dwarf' if name=='Debug' else 'dwarf-with-dsym')}))
    target_cfgs.append(config(name,'target',{
        'PRODUCT_NAME':'"$(TARGET_NAME)"',
        'PRODUCT_BUNDLE_IDENTIFIER':'com.focushaven.study',
        'MARKETING_VERSION':'0.4.0','CURRENT_PROJECT_VERSION':'4',
        'TARGETED_DEVICE_FAMILY':q('1,2'),'SUPPORTED_PLATFORMS':q('iphoneos iphonesimulator'),
        'INFOPLIST_FILE':'App/Info.plist','GENERATE_INFOPLIST_FILE':'NO',
        'ASSETCATALOG_COMPILER_APPICON_NAME':'AppIcon','CODE_SIGN_STYLE':'Automatic',
        'SWIFT_EMIT_LOC_STRINGS':'YES','SUPPORTS_MACCATALYST':'NO','ENABLE_PREVIEWS':'YES',
        'LD_RUNPATH_SEARCH_PATHS':'"$(inherited) @executable_path/Frameworks"',
    }))
pc,tc = config_list('project',proj_cfgs), config_list('target',target_cfgs)
obj(target, f'isa = PBXNativeTarget; buildConfigurationList = {tc}; buildPhases = {arr([srcphase,framework,resphase])}; buildRules = (); dependencies = (); name = FocusHaven; productName = FocusHaven; productReference = {app}; productType = "com.apple.product-type.application";')
obj(project, f'isa = PBXProject; attributes = {{ LastUpgradeCheck = 2700; }}; buildConfigurationList = {pc}; compatibilityVersion = "Xcode 14.0"; developmentRegion = "zh-Hans"; hasScannedForEncodings = 0; knownRegions = ("zh-Hans", en, Base); mainGroup = {main}; productRefGroup = {products}; projectDirPath = ""; projectRoot = ""; targets = {arr([target])};')
folder=root/'FocusHaven.xcodeproj'
(folder/'xcshareddata'/'xcschemes').mkdir(parents=True,exist_ok=True)
(folder/'project.pbxproj').write_text('// !$*UTF8*$!\n{\n\tarchiveVersion = 1;\n\tclasses = {};\n\tobjectVersion = 56;\n\tobjects = {\n'+'\n'.join(objects)+'\n\t};\n\trootObject = '+project+';\n}\n')
reference=f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{target}" BuildableName="FocusHaven.app" BlueprintName="FocusHaven" ReferencedContainer="container:FocusHaven.xcodeproj"/>'
(folder/'xcshareddata'/'xcschemes'/'FocusHaven.xcscheme').write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2700" version="1.7">
  <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES">
    <BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{reference}</BuildActionEntry></BuildActionEntries>
  </BuildAction>
  <TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES"/>
  <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" debugServiceExtension="internal" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0">{reference}</BuildableProductRunnable></LaunchAction>
  <ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES"><BuildableProductRunnable runnableDebuggingMode="0">{reference}</BuildableProductRunnable></ProfileAction>
  <AnalyzeAction buildConfiguration="Debug"/>
  <ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
''')
print(f'Generated project: {len(sources)} Swift files, {len(resources)} resources')
