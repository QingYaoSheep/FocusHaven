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
widget_only = sorted(p.relative_to(root).as_posix() for p in (root/'Widgets').rglob('*.swift'))
widget_sources = widget_only + ['App/Core/FocusActivityAttributes.swift']
resources = ['App/Resources/Assets.xcassets', 'App/Resources/AUDIO_CREDITS.txt', 'App/Resources/PHOTO_CREDITS.txt', 'App/Resources/VIDEO_CREDITS.txt', 'App/Resources/rain-live-loop.mp4'] + [f'App/Resources/{name}-live-loop.mp4' for name in ('window','snow','fireplace','creek','ocean')] + [f'App/Resources/{name}.m4a' for name in ('rainforest','snowwind','oceanwaves','windowrain','forestcreek','fireplace')] + [f'App/Resources/photo-{scene}-{kind}.jpg' for scene in ('rain','window','snow','ocean','creek','fireplace') for kind in ('portrait','landscape')] + [f'App/Resources/preview-{scene}.jpg' for scene in ('rain','window','snow','ocean','creek','fireplace')]
resources += [f'App/Resources/{scene}-hd-loop.mp4' for scene in ('window','creek')] + [f'App/Resources/photo-hd-{scene}-{kind}.jpg' for scene in ('rain','window','creek') for kind in ('portrait','landscape')] + [f'App/Resources/preview-hd-{scene}.jpg' for scene in ('rain','window','creek')]
project, target, main, products, app = [uid(s) for s in ('project','target','main','products','app')]
srcphase, resphase, framework = [uid(s) for s in ('sources','resources','frameworks')]
widget_target, widget_app, widget_sources_phase, widget_frameworks, widget_resources_phase, embed_phase, dependency, proxy = [uid(s) for s in ('widget-target','widget-app','widget-sources','widget-frameworks','widget-resources','embed-widgets','widget-dependency','widget-proxy')]
refs, source_builds, resource_builds, widget_builds = [], [], [], []
for path in sources + resources + ['App/Info.plist'] + widget_only + ['Widgets/Info.plist']:
    ref = uid('ref:'+path)
    refs.append(ref)
    ext = Path(path).suffix
    typ = {'.swift':'sourcecode.swift','.xcassets':'folder.assetcatalog','.m4a':'audio.m4a','.txt':'text','.jpg':'image.jpeg','.mp4':'video.mp4','.plist':'text.plist.xml'}[ext]
    obj(ref, f'isa = PBXFileReference; lastKnownFileType = {typ}; name = {q(Path(path).name)}; path = {q(path)}; sourceTree = "<group>";')
    if path in sources or path in resources:
        build = uid('build:'+path)
        obj(build, f'isa = PBXBuildFile; fileRef = {ref};')
        (source_builds if path in sources else resource_builds).append(build)
    if path in widget_sources:
        build = uid('widget-build:'+path)
        obj(build, f'isa = PBXBuildFile; fileRef = {ref};')
        widget_builds.append(build)
def arr(items): return '(' + ', '.join(items) + (',' if items else '') + ')'
obj(app, 'isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = FocusHaven.app; sourceTree = BUILT_PRODUCTS_DIR;')
obj(widget_app, 'isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; includeInIndex = 0; path = FocusHavenWidgets.appex; sourceTree = BUILT_PRODUCTS_DIR;')
obj(products, f'isa = PBXGroup; children = {arr([app,widget_app])}; name = Products; sourceTree = "<group>";')
obj(main, f'isa = PBXGroup; children = {arr(refs+[products])}; sourceTree = "<group>";')
obj(srcphase, f'isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = {arr(source_builds)}; runOnlyForDeploymentPostprocessing = 0;')
obj(resphase, f'isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = {arr(resource_builds)}; runOnlyForDeploymentPostprocessing = 0;')
obj(framework, 'isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0;')
obj(widget_sources_phase, f'isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = {arr(widget_builds)}; runOnlyForDeploymentPostprocessing = 0;')
obj(widget_frameworks, 'isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0;')
obj(widget_resources_phase, 'isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0;')
embed_file = uid('embed-widget-file')
obj(embed_file, f'isa = PBXBuildFile; fileRef = {widget_app}; settings = {{ ATTRIBUTES = (RemoveHeadersOnCopy, CodeSignOnCopy,); }};')
obj(embed_phase, f'isa = PBXCopyFilesBuildPhase; buildActionMask = 2147483647; dstPath = ""; dstSubfolderSpec = 13; files = {arr([embed_file])}; name = "Embed App Extensions"; runOnlyForDeploymentPostprocessing = 0;')
obj(proxy, f'isa = PBXContainerItemProxy; containerPortal = {project}; proxyType = 1; remoteGlobalIDString = {widget_target}; remoteInfo = FocusHavenWidgets;')
obj(dependency, f'isa = PBXTargetDependency; target = {widget_target}; targetProxy = {proxy};')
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
widget_cfgs=[]
for name in ('Debug','Release'):
    proj_cfgs.append(config(name,'project',common | {'SWIFT_OPTIMIZATION_LEVEL':q('-Onone' if name=='Debug' else '-O'), 'DEBUG_INFORMATION_FORMAT':q('dwarf' if name=='Debug' else 'dwarf-with-dsym')}))
    target_cfgs.append(config(name,'target',{
        'PRODUCT_NAME':'"$(TARGET_NAME)"',
        'PRODUCT_BUNDLE_IDENTIFIER':'com.focushaven.study',
        'MARKETING_VERSION':'2.69.0','CURRENT_PROJECT_VERSION':'114',
        'TARGETED_DEVICE_FAMILY':q('1,2'),'SUPPORTED_PLATFORMS':q('iphoneos iphonesimulator'),
        'INFOPLIST_FILE':'App/Info.plist','GENERATE_INFOPLIST_FILE':'NO',
        'ASSETCATALOG_COMPILER_APPICON_NAME':'AppIcon','CODE_SIGN_STYLE':'Automatic',
        'SWIFT_ACTIVE_COMPILATION_CONDITIONS':q('DEBUG' if name=='Debug' else ''),'SWIFT_EMIT_LOC_STRINGS':'YES','SUPPORTS_MACCATALYST':'NO','ENABLE_PREVIEWS':'YES',
        'LD_RUNPATH_SEARCH_PATHS':'"$(inherited) @executable_path/Frameworks"',
    }))
    widget_cfgs.append(config(name,'widget',{
        'PRODUCT_NAME':'"$(TARGET_NAME)"',
        'PRODUCT_BUNDLE_IDENTIFIER':'com.focushaven.study.widgets',
        'MARKETING_VERSION':'2.69.0','CURRENT_PROJECT_VERSION':'114',
        'TARGETED_DEVICE_FAMILY':q('1,2'),'SUPPORTED_PLATFORMS':q('iphoneos iphonesimulator'),
        'INFOPLIST_FILE':'Widgets/Info.plist','GENERATE_INFOPLIST_FILE':'NO',
        'CODE_SIGN_STYLE':'Automatic','SKIP_INSTALL':'YES','APPLICATION_EXTENSION_API_ONLY':'YES',
        'SWIFT_ACTIVE_COMPILATION_CONDITIONS':q('DEBUG' if name=='Debug' else ''),'SWIFT_EMIT_LOC_STRINGS':'YES','SUPPORTS_MACCATALYST':'NO',
        'LD_RUNPATH_SEARCH_PATHS':'"$(inherited) @executable_path/Frameworks @executable_path/../../Frameworks"',
    }))
pc,tc,wc = config_list('project',proj_cfgs), config_list('target',target_cfgs), config_list('widget',widget_cfgs)
obj(target, f'isa = PBXNativeTarget; buildConfigurationList = {tc}; buildPhases = {arr([srcphase,framework,resphase,embed_phase])}; buildRules = (); dependencies = {arr([dependency])}; name = FocusHaven; productName = FocusHaven; productReference = {app}; productType = "com.apple.product-type.application";')
obj(widget_target, f'isa = PBXNativeTarget; buildConfigurationList = {wc}; buildPhases = {arr([widget_sources_phase,widget_frameworks,widget_resources_phase])}; buildRules = (); dependencies = (); name = FocusHavenWidgets; productName = FocusHavenWidgets; productReference = {widget_app}; productType = "com.apple.product-type.app-extension";')
obj(project, f'isa = PBXProject; attributes = {{ LastUpgradeCheck = 2700; }}; buildConfigurationList = {pc}; compatibilityVersion = "Xcode 14.0"; developmentRegion = "zh-Hans"; hasScannedForEncodings = 0; knownRegions = ("zh-Hans", en, Base); mainGroup = {main}; productRefGroup = {products}; projectDirPath = ""; projectRoot = ""; targets = {arr([target,widget_target])};')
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
print(f'Generated project: {len(sources)} app Swift files, {len(widget_sources)} widget source references, {len(resources)} resources')
