import SwiftUI
import UIKit
#if DEBUG
import OSLog
#endif

#if DEBUG && targetEnvironment(simulator)
/// Current native branch lifetime, not an earlier receipt or a timer guess.
@MainActor final class NightWindowNativeSmoke {
    static let shared=NightWindowNativeSmoke()
    private var black=Set<UUID>()
    private var live=Set<UUID>()
    func observe(id:UUID,black isBlack:Bool,mounted:Bool) {
        if isBlack {if mounted {black.insert(id)} else {black.remove(id)}}
        else {if mounted {live.insert(id)} else {live.remove(id)}}
    }
    func ready(black isBlack:Bool)->Bool {
        isBlack ? black.count==1 && live.isEmpty:live.count==1 && black.isEmpty
    }
    var diagnostics:String {"blackNative=\(black.count) liveNative=\(live.count)"}
}

/// Evidence only from the actual outgoing cached photo and transition
/// subtree. A completed phase needs a mounted photo, constant actual
/// scale of one, and real disappearance. No animation simulator.
@MainActor final class SleepSceneTransitionSmoke {
    static let shared=SleepSceneTransitionSmoke()
    private var expectedFrom:AmbientScene?
    private var expectedTo:AmbientScene?
    private var rootIDs=Set<UUID>()
    private var photoIDs=Set<UUID>()
    private var sawRoot=false
    private var sawPhoto=false
    private var invalidScale=false
    private var eligibility="not-observed"
    private struct Surface {let owner:UUID;let scene:AmbientScene}
    private var surfaces:[UUID:Surface]=[:]
    // The native probe itself is in the conditional exterior's background.
    // A representable can be re-created by a new video/photo branch even
    // while the outer SceneBackdrop state and outgoing fade are retained.
    func surface(id:UUID,owner:UUID,scene:AmbientScene,mounted:Bool) {
        if mounted {surfaces[id]=Surface(owner:owner,scene:scene)} else {surfaces[id]=nil}
    }
    func owner(for scene:AmbientScene)->UUID? {
        guard surfaces.count==1,let value=surfaces.values.first,value.scene==scene else {return nil}
        return value.owner
    }
    func expect(from:AmbientScene,to:AmbientScene) {
        expectedFrom=from;expectedTo=to;rootIDs.removeAll();photoIDs.removeAll()
        sawRoot=false;sawPhoto=false;invalidScale=false;eligibility="not-observed"
    }
    func policy(from:AmbientScene,to:AmbientScene,details:String) {
        if from==expectedFrom,to==expectedTo {eligibility=details}
    }
    func native(id:UUID,from:AmbientScene,to:AmbientScene,photo:Bool,mounted:Bool,scale:Double) {
        guard from==expectedFrom,to==expectedTo else {return}
        if mounted {invalidScale = invalidScale || scale != 1}
        if photo {
            if mounted {sawPhoto=true;photoIDs.insert(id)} else {photoIDs.remove(id)}
        } else {
            if mounted {sawRoot=true;rootIDs.insert(id)} else {rootIDs.remove(id)}
        }
    }
    var complete:Bool {sawRoot && sawPhoto && rootIDs.isEmpty && photoIDs.isEmpty && !invalidScale}
    var diagnostics:String {
        "sawRoot=\(sawRoot) sawPhoto=\(sawPhoto) rootCount=\(rootIDs.count) photoCount=\(photoIDs.count) invalidScale=\(invalidScale) actualSceneOwners=\(surfaces.values.map{$0.scene.rawValue}) nativeMounts=\(surfaces.count) logicalOwners=\(Set(surfaces.values.map{$0.owner}).count) policy=\(eligibility)"
    }
}
#endif

/// Offline cinematic scenes, original dynamic-weather fallback and user-authorized video.
/// Respect system Reduce Motion, app visibility and energy-saving preferences.
struct SceneBackdrop: View {
    var scene: AmbientScene
    var animate = true
    var quiet = false
    var still = false
    // Focus-only source-shaped snow pane. Never overrides the user's
    // existing source choice, rendering budget or sleep bedroom policy.
    var fitBundledSnowCabin=false
    var fitBundledRainPane=false
    var sleepTrainWindowExterior=false
    private var fitBundledCabin:Bool {fitBundledSnowCabin || fitBundledRainPane || sleepTrainWindowExterior}
    // The ordinary offline rain cabin may show its genuine bundled portrait
    // without an aspect-fill crop. Do not change the outer frame or AV path.
    var completeFramedRainPortrait=false
    // Explicit bedroom framing selects only the original offline snow film
    // or a matching still, not a new snow simulation or shared preference.
    var snowWindowExterior = false
    // Sleep's actual exterior fades the old image in place, rather than
    // advancing the window visually. Focus keeps its original motion.
    var sleepingTransition=false
    @AppStorage("rain.useVideo") private var useRainVideo = false
    @AppStorage("rain.bundledVideo") private var bundledVideo = true
    @AppStorage("appearance.liveSceneVideos") private var liveSceneVideos = true
    @AppStorage("appearance.hdScenes") private var hdScenes = true
    @AppStorage("rain.useBilibili") private var useBilibili = false
    @AppStorage("appearance.rainLighting") private var rainLightKey=PhotographicRainLight.overcast.rawValue
    private var rainLight:PhotographicRainLight {PhotographicRainLight(rawValue:rainLightKey) ?? .overcast}
    @AppStorage("rain.videoFilename") private var rainVideoFilename = ""
    @AppStorage(LocalMoviePairSelection.defaultsKey) private var moviePairRaw=""
    @AppStorage("rain.localMoviePresentation") private var localMoviePresentationKey=LocalMoviePresentation.complete.rawValue
    @AppStorage("appearance.sceneDim") private var sceneDim = 0.05
    @AppStorage("appearance.photoScenes") private var photoScenes = true
    @AppStorage("appearance.economyRendering") private var economy = false
    @AppStorage("appearance.cinematicMotion") private var cinematicMotion = true
    #if DEBUG
    @State private var debugNightWasBlack = false
    @State private var debugSleepSceneOwner=UUID()
    @Environment(\.trainApertureEvidence) private var trainApertureEvidence
    #endif
    @State private var previousScene: AmbientScene?
    @State private var transitionOpacity = 0.0
    @State private var transitionScale = 1.0
    @State private var transitionTask: Task<Void,Never>?
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var thermalState = ProcessInfo.processInfo.thermalState
    private var thermalPressure:Bool {thermalState == .serious || thermalState == .critical}
    private var stillPhoto:some View {
        PhotographicSceneRenderer(scene:scene,animate:false,
            highDefinition:scene == .rain || HDScenePolicy.photo(sceneKey:scene.rawValue,enabled:hdScenes,rainVideo:bundledVideo),
            forcedEfficient:thermalPressure,directionAwareRain:scene == .rain,staticOnly:true,
            completeFramedRainPortrait:completeFramedRainPortrait)
    }
    private var weatherAnimated:Bool {
        BackgroundRenderBudget.weatherAnimated(active:animate && scenePhase == .active,
                                               reduceMotion:reduceMotion,criticalThermal:thermalState == .critical)
    }
    private var nativeWeatherAnimated:Bool {
        BackgroundRenderBudget.nativeWeatherAnimated(active:animate && scenePhase == .active,
                                                     reduceMotion:reduceMotion,thermalPressure:thermalPressure)
    }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Group {
            if BackgroundRenderBudget.sceneMode(quiet:quiet,still:still) == .hidden {
                Color.black.ignoresSafeArea().onAppear {
                    #if DEBUG
                    let log=Logger(subsystem:"com.focushaven.study",category:"QuietWindowSmoke")
                    if ProcessInfo.processInfo.arguments.contains("--still-scene-token") {
                        StillScenePreviewEvidence.shared.observeQuiet()
                    }
                    if ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom"),scene == .snow {
                        SnowBedroomSmoke.shared.observeQuiet()
                    }
                    if ProcessInfo.processInfo.arguments.contains("--preview-quiet-focus") {
                        log.notice("focus scene render tree replaced by black window")
                    } else if ProcessInfo.processInfo.arguments.contains("--preview-quiet-sleep") {
                        log.notice("sleep scene render tree replaced by black window")
                        #if targetEnvironment(simulator)
                        _=PureControlsCaptureBridge(argument:"--quiet-sleep-token",directoryPrefix:"quiet-sleep-")?.publish("quiet-black-mounted")
                        #endif
                    } else if ProcessInfo.processInfo.arguments.contains("--preview-night-window") {
                        debugNightWasBlack = true
                        Logger(subsystem:"com.focushaven.study",category:"NightWindowSmoke")
                            .notice("night window scene render tree removed")
                        #if targetEnvironment(simulator)
                        let home=ProcessInfo.processInfo.arguments.contains("--night-window-home-token")
                        if animate,let bridge=PureControlsCaptureBridge(argument:home ? "--night-window-home-token":"--night-window-token",directoryPrefix:"night-window-") {
                            _=bridge.publish("night-black-mounted")
                        }
                        #endif
                    }
                    #endif
                }
                #if DEBUG
                .background {
                    if ProcessInfo.processInfo.arguments.contains("--preview-local-movie-fit") ||
                       ProcessInfo.processInfo.arguments.contains("--movie-pair-token") {
                        LocalMovieRenderMount {id,mounted in
                            LocalMovieStillSmoke.shared.observeQuiet(owner:id,mounted:mounted)
                        }
                    }
                    #if targetEnvironment(simulator)
                    if (ProcessInfo.processInfo.arguments.contains("--preview-coastal-window") && scene == .ocean) ||
                       (ProcessInfo.processInfo.arguments.contains("--preview-snow-train-window") && scene == .snow) {
                        LocalMovieRenderMount {id,mounted in CoastalWindowNativeSmoke.shared.black(id:id,mounted:mounted)}
                    }
                    if animate,ProcessInfo.processInfo.arguments.contains("--preview-night-window") {
                        LocalMovieRenderMount {id,mounted in
                            NightWindowNativeSmoke.shared.observe(id:id,black:true,mounted:mounted)
                        }
                    }
                    #endif
                }
                #endif
            } else if BackgroundRenderBudget.sceneMode(quiet:quiet,still:still) == .still {
                // Explicitly selected local footage keeps its own real still
                // image, never an AVPlayer, Web player or weather timeline.
                // Hidden/thermal fallback preserves all original preferences.
                if scene == .rain,useRainVideo,!useBilibili,scenePhase == .active,!thermalPressure {
                    GeometryReader {geometry in
                        if let url=RainVideoStorage.selectedURL(primary:rainVideoFilename,pairRaw:moviePairRaw,size:geometry.size),
                           let identity=LocalMovieStillIdentity.capture(selectedFilename:url.lastPathComponent) {
                            LocalMovieStillBackdrop(identity:identity,url:url,
                                presentation:LocalMoviePresentation(stored:localMoviePresentationKey),
                                efficient:economy || lowPower) {stillPhoto}
                        } else {stillPhoto}
                    }
                } else {stillPhoto}
            } else {
                Group {
                if scene == .rain {
                if useRainVideo,!useBilibili,RainVideoStorage.url(for:rainVideoFilename) != nil {
                    // The ACTUAL window/aperture decides which single local
                    // source owns this stable native host. No full-screen
                    // orientation guess, duplicate decoder or second layer.
                    GeometryReader {geometry in
                        if let url=RainVideoStorage.selectedURL(primary:rainVideoFilename,pairRaw:moviePairRaw,size:geometry.size) {
                            cinematicBackdrop(url:url,imported:true)
                        } else {stillPhoto}
                    }
                } else if photoScenes && bundledVideo && !useBilibili {
                    GeometryReader { geometry in
                        bundledRainBackdrop(size:geometry.size)
                    }
                } else if photoScenes {
                    PhotographicSceneRenderer(scene:scene,animate:weatherAnimated,
                                              highDefinition:HDScenePolicy.photo(sceneKey:scene.rawValue,enabled:hdScenes,rainVideo:bundledVideo),forcedEfficient:thermalPressure)
                } else {
                    RainforestRenderer(animate:nativeWeatherAnimated)
                }
            } else if (photoScenes && liveSceneVideos || (snowWindowExterior && scene == .snow)),
                      let url = sceneVideoURL {
                cinematicBackdrop(url:url,highDefinition:HDScenePolicy.video(sceneKey:scene.rawValue,enabled:hdScenes) && url.lastPathComponent.contains("-hd-loop"),
                                  staticPoster:snowWindowExterior && scene == .snow)
            } else if photoScenes || (snowWindowExterior && scene == .snow) {
                PhotographicSceneRenderer(scene:scene,animate:weatherAnimated && !snowWindowExterior,
                                          highDefinition:HDScenePolicy.photo(sceneKey:scene.rawValue,enabled:hdScenes,rainVideo:bundledVideo),forcedEfficient:thermalPressure,
                                          staticOnly:snowWindowExterior && scene == .snow,fitSource:fitBundledCabin)
            } else if scene == .window || scene == .creek || scene == .fireplace {
                ExtendedSceneRenderer(scene:scene,animate:nativeWeatherAnimated)
                } else {
                    simpleBackdrop
                }
                }.onAppear {
                    #if DEBUG
                    if debugNightWasBlack && ProcessInfo.processInfo.arguments.contains("--preview-night-window-restore") {
                        Logger(subsystem:"com.focushaven.study",category:"NightWindowSmoke")
                            .notice("night window live scene branch mounted after restore")
                        #if targetEnvironment(simulator)
                        if animate,let bridge=PureControlsCaptureBridge(argument:"--night-window-token",directoryPrefix:"night-window-") {
                            _=bridge.publish("night-live-mounted")
                        }
                        #endif
                    }
                    #endif
                }
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if animate,ProcessInfo.processInfo.arguments.contains("--preview-night-window") {
                        LocalMovieRenderMount {id,mounted in
                            NightWindowNativeSmoke.shared.observe(id:id,black:false,mounted:mounted)
                        }
                    }
                }
                #endif
            }
        }
        // A single AV decoder remains active. The brief outgoing layer is a
        // cached matching photographic frame, not a second video player.
        .transaction { $0.animation = nil }
        .overlay { if !quiet && !still { sceneTransitionLayer } }
        .overlay { Color.black.opacity(min(max(sceneDim,0),0.4)).ignoresSafeArea().allowsHitTesting(false) }
        #if DEBUG && targetEnvironment(simulator)
        .background {
            if sleepingTransition,ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") {
                LocalMovieRenderMount {id,mounted in
                    SleepSceneTransitionSmoke.shared.surface(id:id,owner:debugSleepSceneOwner,scene:scene,mounted:mounted)
                }
            }
        }
        #endif
        .onChange(of: scene) { oldScene, _ in beginTransition(from: oldScene) }
        .onChange(of: quiet,initial:true) { _, enabled in
            if enabled { clearTransition(); PhotoBackplateCache.purge(); SceneThumbnailCache.purge() }
        }
        .onChange(of: still) { _, _ in clearTransition() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { clearTransition() } }
        .onChange(of: reduceMotion) { _, reduced in if reduced { clearTransition() } }
        .onChange(of: economy) { _, enabled in
            if enabled { clearTransition();PhotoBackplateCache.purge() }
        }
        .onChange(of: cinematicMotion) { _, enabled in if !enabled { clearTransition() } }
        .onDisappear { clearTransition() }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
            if lowPower { clearTransition();PhotoBackplateCache.purge() }
        }
        .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in
            thermalState=ProcessInfo.processInfo.thermalState
            if thermalPressure {
                clearTransition()
                PhotoBackplateCache.purge()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
            clearTransition()
            PhotoBackplateCache.purge()
        }
        // The bedroom already owns an exact native aperture. Expanding this
        // child into the enclosing window's safe area changes its AV bounds
        // at the landscape edge even though the outer clip stays fixed.
        .ignoresSafeArea(.all,edges:(snowWindowExterior || fitBundledCabin) ? []:.all)
        .accessibilityHidden(true).allowsHitTesting(false)
        #if DEBUG && targetEnvironment(simulator)
        .modifier(WindDownVisualMount(part:.scene))
        #endif
    }
    private var sceneVideoURL:URL? {
        if HDScenePolicy.video(sceneKey:scene.rawValue,enabled:hdScenes),
           let hd=Bundle.main.url(forResource:"\(scene.rawValue)-hd-loop",withExtension:"mp4") {return hd}
        return Bundle.main.url(forResource:"\(scene.rawValue)-live-loop",withExtension:"mp4")
    }
    @ViewBuilder private func bundledRainBackdrop(size:CGSize)->some View {
        // The portrait video slot remains empty until suitable rights-cleared
        // native footage is available. The existing photo is truly portrait.
        let portraitURL=Bundle.main.url(forResource:"rain-portrait-live-loop",withExtension:"mp4")
        let landscapeURL=Bundle.main.url(forResource:"rain-landscape-live-loop",withExtension:"mp4")
            ?? Bundle.main.url(forResource:"rain-live-loop",withExtension:"mp4")
        let selection=RainViewportMediaPolicy.select(width:Double(size.width),height:Double(size.height),
            portraitVideoAvailable:portraitURL != nil,landscapeVideoAvailable:landscapeURL != nil)
        let selectedURL=selection == .portraitVideo ? portraitURL:(selection == .landscapeVideo ? landscapeURL:nil)
        Group {
            if let selectedURL {
                cinematicBackdrop(url:selectedURL,highDefinition:selection == .portraitVideo,directionAwareRain:true)
            } else {
                PhotographicSceneRenderer(scene:.rain,animate:weatherAnimated,highDefinition:true,
                                          forcedEfficient:thermalPressure,directionAwareRain:true,fitSource:sleepTrainWindowExterior,
                                          completeFramedRainPortrait:completeFramedRainPortrait)
            }
        }
        #if DEBUG
        .onChange(of:rainApertureMatch(size),initial:true) { _, orientation in
            if !orientation.isEmpty,ProcessInfo.processInfo.arguments.contains("--preview-train-window") {
                Logger(subsystem:"com.focushaven.study",category:"RainOrientationSmoke")
                    .notice("train \(orientation,privacy:.public) exterior receives actual aperture size")
                if orientation=="landscape" {RainLandscapeReceipt.publish("landscape-train-exterior")}
            }
        }
        #endif
    }
    #if DEBUG
    private func rainApertureMatch(_ size:CGSize)->String {
        guard let expected=trainApertureEvidence,expected.width>0,expected.height>0,
              abs(expected.width-size.width)<1.5,abs(expected.height-size.height)<1.5 else {return ""}
        return size.width<=size.height ? "portrait":"landscape"
    }
    #endif
    @ViewBuilder private var sceneTransitionLayer: some View {
        if let old = previousScene {
            GeometryReader { geometry in
                let size = geometry.size
                let portrait = RainViewportMediaPolicy.isPortrait(width:Double(size.width),height:Double(size.height))
                let maxPixel=PhotoDecodePolicy.cacheMaxPixel(width:Double(size.width),height:Double(size.height),scale:Double(displayScale),efficient:economy || lowPower || thermalPressure)
                let isCustomRain = old == .rain && (useRainVideo || useBilibili)
                let hd=(old == .rain && portrait && bundledVideo && !isCustomRain) ||
                    HDScenePolicy.photo(sceneKey:old.rawValue,enabled:hdScenes,rainVideo:bundledVideo)
                let prefix=hd ? "photo-hd":"photo"
                let name = "\(prefix)-\(old.rawValue)-\(portrait ? "portrait":"landscape")"
                ZStack {
                    if photoScenes && !isCustomRain, let image = PhotoBackplateCache.image(named: name,maxPixel:maxPixel) {
                        let fill=old != .rain || RainViewportMediaPolicy.fillsWithoutHeavyCrop(
                            width:Double(size.width),height:Double(size.height),sourceAspect:Double(image.size.width/image.size.height))
                        Image(uiImage: image).resizable().aspectRatio(contentMode:fill ? .fill:.fit)
                            .frame(width: size.width, height: size.height).background(Color(red:0.035,green:0.085,blue:0.065)).clipped()
                            .overlay {
                                LinearGradient(colors:[.black.opacity(0.12), .clear, .black.opacity(0.26)],
                                               startPoint:.top,endPoint:.bottom)
                            }
                            #if DEBUG && targetEnvironment(simulator)
                            .background {
                                if sleepingTransition,ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") {
                                    LocalMovieRenderMount {id,mounted in
                                        SleepSceneTransitionSmoke.shared.native(id:id,from:old,to:scene,photo:true,mounted:mounted,scale:transitionScale)
                                    }
                                }
                            }
                            #endif
                    } else {
                        Color.black.opacity(0.22)
                    }
                    RadialGradient(colors: [old.accent.opacity(0.16), .clear], center: .center,
                                   startRadius: 0, endRadius: max(size.width,size.height) * 0.7)
                }.frame(width:size.width,height:size.height).clipped()
                    .scaleEffect(transitionScale)
                    .opacity(transitionOpacity)
            }.ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if sleepingTransition,ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") {
                    LocalMovieRenderMount {id,mounted in
                        SleepSceneTransitionSmoke.shared.native(id:id,from:old,to:scene,photo:false,mounted:mounted,scale:transitionScale)
                    }
                }
            }
            #endif
        }
    }
    private func beginTransition(from old: AmbientScene) {
        transitionTask?.cancel()
        #if DEBUG && targetEnvironment(simulator)
        if sleepingTransition,ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") {
            let details="quiet=\(quiet) still=\(still) animate=\(animate) active=\(scenePhase == .active) thermal=\(thermalPressure) lowPower=\(lowPower) economy=\(economy) cinematic=\(cinematicMotion) reduceMotion=\(reduceMotion) photoScenes=\(photoScenes) prior=\(previousScene != nil)"
            SleepSceneTransitionSmoke.shared.policy(from:old,to:scene,details:details)
        }
        #endif
        guard !quiet,!still,animate, scenePhase == .active,!thermalPressure,
              MotionPolicy.allowsElaborate(enabled:cinematicMotion,reduceMotion:reduceMotion,economy:economy,lowPower:lowPower) else {
            clearTransition(); return
        }
        if previousScene != nil {
            // A second tap must not queue a new long transition or jump to a
            // different outgoing poster mid-fade. Reveal the latest choice.
            transitionTask = Task { @MainActor in
                withAnimation(.easeOut(duration:0.18)) { transitionOpacity=0 }
                try? await Task.sleep(for:.milliseconds(200))
                guard !Task.isCancelled else { return }
                previousScene=nil
            }
            return
        }
        var immediate = Transaction(animation: nil)
        immediate.disablesAnimations = true
        withTransaction(immediate) {
            previousScene = old
            transitionOpacity = 1
            transitionScale = 1
        }
        transitionTask = Task { @MainActor in
            // Give the new AVPlayer and poster a render pass first.
            try? await Task.sleep(for: .milliseconds(32))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration:0.52)) {
                transitionOpacity = 0
                transitionScale = MotionPolicy.sceneTransitionTargetScale(sleeping:sleepingTransition)
            }
            try? await Task.sleep(for:.milliseconds(560))
            guard !Task.isCancelled else { return }
            previousScene = nil
        }
    }
    private func clearTransition() {
        transitionTask?.cancel()
        transitionTask = nil
        previousScene = nil
        transitionOpacity = 0
        transitionScale = 1
    }
    private func cinematicBackdrop(url: URL,highDefinition:Bool = false,imported:Bool = false,directionAwareRain:Bool = false,
                                    staticPoster:Bool = false) -> some View {
        let useVideo = BackgroundRenderBudget.videoAllowed(active:animate && scenePhase == .active,
            reduceMotion:reduceMotion,economy:economy,lowPower:lowPower,thermalPressure:thermalPressure)
        let poster=PhotographicSceneRenderer(scene:scene,animate:weatherAnimated && !useVideo && !staticPoster,
            highDefinition:highDefinition,forcedEfficient:thermalPressure,directionAwareRain:directionAwareRain,
            staticOnly:staticPoster,fitSource:fitBundledCabin)
        return Group {
            if useVideo {
                // The local PRIMARY owns one stable surface across its
                // optional companion switch. The representable retires the
                // old decoder before creating the new URL. Bundled behavior
                // retains its original per-URL identity.
                CinematicVideoSurface(url:url,scene:scene,imported:imported,
                    presentation:imported ? LocalMoviePresentation(stored:localMoviePresentationKey):(fitBundledCabin ? .complete:.fill),
                    rainLight:rainLight,poster:poster)
                    .id(imported ? "local:"+rainVideoFilename:url.absoluteString)
            } else {
                poster
            }
        }
    }
    private var simpleBackdrop: some View {
        ZStack {
            LinearGradient(colors: palette, startPoint: .topLeading, endPoint: .bottomTrailing)
            Canvas { context, size in
                let w = size.width, h = size.height
                let glow = CGRect(x: w * 0.04, y: -h * 0.16, width: w * 0.82, height: h * 0.72)
                context.fill(Path(ellipseIn: glow), with: .radialGradient(Gradient(colors: [scene.accent.opacity(0.28), .clear]), center: CGPoint(x: glow.midX, y: glow.midY), startRadius: 0, endRadius: max(w, h) * 0.45))
                if scene == .ocean {
                    oceanHorizon(context, size: size)
                } else {
                for layer in 0..<3 {
                    let base = h * (0.69 + Double(layer) * 0.13)
                    let spacing = w / CGFloat(15 - layer * 3)
                    for index in -1..<17 {
                        let seed = index + 37 * (layer + 1)
                        let x = CGFloat(index) * spacing + unit(seed * 11) * spacing
                        let height = h * (0.16 + unit(seed * 23) * 0.24 + Double(layer) * 0.065)
                        if scene == .rain {
                            rainforest(context, x: x, base: base, height: height, seed: seed, layer: layer)
                        } else {
                            fir(context, x: x, base: base, height: height, layer: layer)
                        }
                    }
                }
                }
                if scene == .snow {
                    // A warm cabin window silhouette frames the cold outdoors.
                    let frame = Color(red: 0.12, green: 0.10, blue: 0.12)
                    context.fill(Path(CGRect(x: 0, y: 0, width: w, height: 10)), with: .color(frame))
                    context.fill(Path(CGRect(x: w * 0.48, y: 0, width: 9, height: h)), with: .color(frame.opacity(0.42)))
                    context.fill(Path(CGRect(x: 0, y: h * 0.81, width: w, height: 13)), with: .color(frame.opacity(0.62)))
                }
            }
            if nativeWeatherAnimated {
                TimelineView(.animation(minimumInterval:(lowPower || economy) ? 1.0/15.0:1.0/30.0)) {timeline in
                    simpleWeather(time:timeline.date.timeIntervalSinceReferenceDate)
                }
            } else {
                simpleWeather(time:0)
            }
            LinearGradient(colors: [.black.opacity(0.12), .black.opacity(0.25), .black.opacity(0.67)], startPoint: .top, endPoint: .bottom)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
    private func simpleWeather(time:TimeInterval)->some View {
        Canvas {ctx,size in
            let w = size.width, h = size.height
            if scene == .ocean {
                oceanRipples(ctx, size: size, time: time)
                return
            }
            let count = (lowPower || economy) ? 56 : (scene == .rain ? 123 : 94)
            for i in 0..<count {
                let speed = scene == .rain ? 0.45 + unit(i * 7 + 5) * 0.63 : 0.04 + unit(i * 7 + 5) * 0.14
                let v = (unit(i * 19 + 7) + time * speed).truncatingRemainder(dividingBy: 1)
                let phase = (unit(i * 31 + 1) + time * (scene == .rain ? 0.07 : 0.016)).truncatingRemainder(dividingBy: 1)
                let x = phase * w, y = v * h
                let alpha = 0.10 + unit(i * 37 + 9) * 0.29
                if scene == .rain {
                    var line = Path()
                    line.move(to: CGPoint(x: x, y: y))
                    line.addLine(to: CGPoint(x: x - 4, y: y + 11 + unit(i * 5) * 21))
                    ctx.stroke(line, with: .color(.white.opacity(alpha)), style: StrokeStyle(lineWidth: 0.7, lineCap: .round))
                } else {
                    let r = 1 + unit(i * 17) * 2.8
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)), with: .color(.white.opacity(alpha + 0.14)))
                }
            }
        }
    }
    private var palette: [Color] {
        switch scene {
        case .rain: [Color(red: 0.13, green: 0.30, blue: 0.30), Color(red: 0.08, green: 0.20, blue: 0.19), Color(red: 0.015, green: 0.06, blue: 0.08)]
        case .snow: [Color(red: 0.25, green: 0.31, blue: 0.44), Color(red: 0.13, green: 0.20, blue: 0.36), Color(red: 0.065, green: 0.08, blue: 0.17)]
        case .ocean: [Color(red: 0.09, green: 0.15, blue: 0.27), Color(red: 0.14, green: 0.25, blue: 0.39), Color(red: 0.025, green: 0.09, blue: 0.17)]
        case .window: [Color.blue.opacity(0.35), .black]
        case .creek: [Color.green.opacity(0.35), .black]
        case .fireplace: [Color.orange.opacity(0.35), .black]
        }
    }
    private func oceanHorizon(_ ctx: GraphicsContext, size: CGSize) {
        let w = size.width, h = size.height
        let center = CGPoint(x: w * 0.57, y: h * 0.23)
        let radius = min(w, h) * 0.070
        let moonRect = CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius)
        let halo = moonRect.insetBy(dx: -radius * 3, dy: -radius * 3)
        ctx.fill(Path(ellipseIn: halo), with: .radialGradient(Gradient(colors: [Color.blue.opacity(0.19), .clear]), center: center, startRadius: radius, endRadius: radius * 4))
        ctx.fill(Path(ellipseIn: moonRect), with: .color(Color(red: 0.79, green: 0.88, blue: 0.96)))
        for i in 0..<50 {
            let x = unit(i * 43 + 7) * w, y = unit(i * 71 + 19) * h * 0.43
            if hypot(x - center.x, y - center.y) > radius * 1.28 {
                let r = 0.6 + unit(i * 17) * 1.3
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)), with: .color(.white.opacity(0.10 + unit(i * 11) * 0.35)))
            }
        }
        let sea = CGRect(x: 0, y: h * 0.48, width: w, height: h * 0.52)
        ctx.fill(Path(sea), with: .linearGradient(Gradient(colors: [Color(red: 0.14, green: 0.27, blue: 0.38), Color(red: 0.025, green: 0.10, blue: 0.19)]), startPoint: CGPoint(x: 0, y: sea.minY), endPoint: CGPoint(x: 0, y: h)))
        var ridge = Path()
        ridge.move(to: CGPoint(x: 0, y: h * 0.48))
        ridge.addLine(to: CGPoint(x: w, y: h * 0.48))
        ctx.stroke(ridge, with: .color(.white.opacity(0.09)), lineWidth: 1)
    }
    private func oceanRipples(_ ctx: GraphicsContext, size: CGSize, time: TimeInterval) {
        let w = size.width, h = size.height
        for i in 0..<22 {
            let depth = CGFloat(i) / 21
            let lineY = h * (0.49 + 0.49 * depth * depth)
            let amp = 0.7 + depth * 6
            let phase = time * (0.45 + depth * 0.7) + Double(i) * 0.83
            let alpha = 0.035 + Double(depth) * 0.10
            var path = Path()
            for j in 0...44 {
                let x = w * CGFloat(j) / 44
                let y = lineY + sin(Double(j) * 0.27 + phase) * amp + sin(Double(j) * 0.61 - phase * 0.55) * amp * 0.35
                if j == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
            }
            ctx.stroke(path, with: .color(scene.accent.opacity(alpha)), lineWidth: 0.5 + depth)
            // Small broken reflections under the moon, widened toward foreground.
            let shift = (unit(i * 23 + 3) - 0.5) * w * 0.14
            let x = w * 0.57 + shift + sin(phase) * w * 0.018
            let width = w * (0.008 + depth * 0.055)
            var reflection = Path()
            reflection.move(to: CGPoint(x: x - width / 2, y: lineY))
            reflection.addLine(to: CGPoint(x: x + width / 2, y: lineY + sin(phase) * 1.5))
            ctx.stroke(reflection, with: .color(.white.opacity(0.12 + (1 - depth) * 0.12)), style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
        }
    }
    private func unit(_ value: Int) -> Double {
        let x = sin(Double(value) * 12.9898 + 78.233) * 43758.5453
        return x - floor(x)
    }
    private func rainforest(_ ctx: GraphicsContext, x: CGFloat, base: CGFloat, height: CGFloat, seed: Int, layer: Int) {
        let trunk = 3 + CGFloat(layer) * 3
        let color = Color(red: 0.05 - Double(layer) * 0.012, green: 0.22 - Double(layer) * 0.048, blue: 0.18 - Double(layer) * 0.035)
        ctx.fill(Path(CGRect(x: x - trunk / 2, y: base - height * 0.79, width: trunk, height: height)), with: .color(color))
        for branch in 0..<5 {
            let width = height * (0.40 + unit(seed + branch * 25) * 0.31)
            let dy = height * (0.18 + Double(branch) * 0.12)
            let rect = CGRect(x: x - width / 2 + (unit(seed + branch) - 0.5) * width * 0.45, y: base - height + dy, width: width, height: height * 0.20)
            ctx.fill(Path(ellipseIn: rect), with: .color(color))
        }
    }
    private func fir(_ ctx: GraphicsContext, x: CGFloat, base: CGFloat, height: CGFloat, layer: Int) {
        let color = Color(red: 0.10 - Double(layer) * 0.025, green: 0.19 - Double(layer) * 0.037, blue: 0.27 - Double(layer) * 0.043)
        for branch in 0..<4 {
            let y = base - height + CGFloat(branch) * height * 0.18
            let width = height * (0.20 + CGFloat(branch) * 0.10)
            var p = Path()
            p.move(to: CGPoint(x: x, y: y))
            p.addLine(to: CGPoint(x: x - width / 2, y: y + height * 0.40))
            p.addLine(to: CGPoint(x: x + width / 2, y: y + height * 0.40))
            p.closeSubpath()
            ctx.fill(p, with: .color(color))
            var snow = Path()
            snow.move(to: CGPoint(x: x - width * 0.47, y: y + height * 0.39))
            snow.addLine(to: CGPoint(x: x, y: y + height * 0.36))
            snow.addLine(to: CGPoint(x: x + width * 0.47, y: y + height * 0.39))
            ctx.stroke(snow, with: .color(.white.opacity(0.18)), lineWidth: 1.2)
        }
    }
}

/// The visible poster is temporary for a bundled opaque film, rather than a
/// second permanently mounted background. The decoded cache stays bounded and
/// purgeable; removing the view releases its own reference to the bitmap.
private struct CinematicVideoSurface<Poster:View>:View {
    let url:URL
    let scene:AmbientScene
    let imported:Bool
    let presentation:LocalMoviePresentation
    let rainLight:PhotographicRainLight
    let poster:Poster
    #if DEBUG
    @Environment(\.trainGlanceExterior) private var trainGlanceExterior
    #endif
    @State private var presentedURL:URL?
    private var frameFullyPresented:Bool {presentedURL==url}
    private var completeLocalFrame:Bool {imported && presentation.fitsOriginal}

    var body:some View {
        ZStack {
            // Legacy fill keeps the old photographic underlay for imported
            // transparent movies. Complete mode explicitly uses a dark matte
            // for the bars and alpha once the actual first frame is displayed.
            if BackgroundRenderBudget.videoPosterRequired(bundledOpaque:!imported || completeLocalFrame,frameFullyPresented:frameFullyPresented) {
                poster
                    .onDisappear {
                        #if DEBUG
                        if frameFullyPresented,!imported,scene == .rain,
                           ProcessInfo.processInfo.arguments.contains("--preview-rain-landscape") {
                            Logger(subsystem:"com.focushaven.study",category:"RainOrientationSmoke")
                                .notice("rain landscape covered poster render tree removed")
                            RainLandscapeReceipt.publish("landscape-poster-removed")
                        }
                        #endif
                    }
            }
            if presentation.fitsOriginal && frameFullyPresented {
                Color(red:0.025,green:0.035,blue:0.045)
            }
            RainVideoBackdrop(url:url,playing:true,presentation:presentation,onFramePresentationChanged:{ presented in
                if presented {presentedURL=url}
                else if presentedURL==url {presentedURL=nil}
            })
            .overlay {
                if scene == .rain && !imported {rainLight.videoOverlay.allowsHitTesting(false)}
            }
            .overlay {
                LinearGradient(colors:imported ? [.black.opacity(0.20),.black.opacity(0.24),.black.opacity(0.65)] : [.black.opacity(0.13),.clear,.black.opacity(0.30)],
                               startPoint:.top,endPoint:.bottom).allowsHitTesting(false)
            }
        }
        .onChange(of:url) {_,newURL in
            if presentedURL != newURL {presentedURL=nil}
        }
        #if DEBUG
        .onChange(of:frameFullyPresented && !imported && scene == .rain ? rainLight.rawValue:"",initial:true) {_,light in
            let args=ProcessInfo.processInfo.arguments
            if (args.contains("--cabin-tone-token") && args.contains("--preview-rain-landscape")) ||
                (trainGlanceExterior && (args.contains("--preview-window-glance") || args.contains("--preview-pause-cabin"))) {
                CabinToneSmoke.shared.observeVideoLight(light.isEmpty ? nil:light)
            }
        }
        #endif
    }
}
