import SwiftUI
#if DEBUG
import OSLog
import AVFoundation
import UIKit
private struct TrainApertureEvidenceKey:EnvironmentKey {
    static let defaultValue:CGSize?=nil
}
private struct TrainGlanceExteriorKey:EnvironmentKey {
    static let defaultValue=false
}
private struct TrainCabinPhotoOwnerKey:EnvironmentKey {
    static let defaultValue:UUID?=nil
}
extension EnvironmentValues {
    var trainApertureEvidence:CGSize? {
        get {self[TrainApertureEvidenceKey.self]}
        set {self[TrainApertureEvidenceKey.self]=newValue}
    }
    var trainCabinPhotoOwner:UUID? {
        get {self[TrainCabinPhotoOwnerKey.self]}
        set {self[TrainCabinPhotoOwnerKey.self]=newValue}
    }
    var trainGlanceExterior:Bool {
        get {self[TrainGlanceExteriorKey.self]}
        set {self[TrainGlanceExteriorKey.self]=newValue}
    }
}

/// The actual mounted cabin, decoded photo/weather branch and visible native
/// landscape AV layer report evidence. Weak baseline identities never create
/// or retain another decoder. This runs only for the real DEBUG test token.
@MainActor final class CabinToneSmoke {
    static let shared=CabinToneSmoke()
    struct Mounted:Equatable {
        let tone:TrainCabinTone
        let aperture:TrainJourneyPolicy.Aperture
        let perspective:TrainSeatPerspective
        var readingLamp=false
        var rainGlass=false
        var pauseReflection=false
        var studyDesk:TrainStudyDeskPolicy.Region?=nil
    }
    private var cabinID:UUID?
    private(set) var mounted:Mounted?
    struct PhotoMount:Equatable {
        let cabin:UUID
        let name:String
        let light:String
        let size:CGSize
        var staticOnly=false
        var requiresOpticalPortrait=false
        var image:ObjectIdentifier?
    }
    enum OpticalPart:Hashable {case outer,image,weather}
    private struct OpticalMount {
        let part:OpticalPart
        let cabin:UUID
        let photo:UUID
        let image:ObjectIdentifier
        let sourceAspect:Double
        weak var view:UIView?
    }
    private var opticalMounts:[UUID:OpticalMount]=[:]
    private var emittedOpticalMarkers=Set<UUID>()
    // Dashboard and immersive may both be mounted during a full-screen
    // transition. Keep each actual decoded photo with its own live cabin;
    // removing the cover must not erase the still-mounted Dashboard photo.
    private var photos:[UUID:PhotoMount]=[:]
    private var photoID:UUID? {
        guard let cabinID else {return nil}
        let matches=photos.filter {$0.value.cabin==cabinID}
        return matches.count==1 ? matches.first?.key:nil
    }
    private var baselinePhotoID:UUID?
    private var photoMount:PhotoMount? {
        guard let photoID else {return nil}
        return photos[photoID]
    }
    private weak var currentView:UIView?
    private weak var currentLayer:AVPlayerLayer?
    private weak var currentPlayer:AVQueuePlayer?
    private weak var baselineView:UIView?
    private weak var baselineLayer:AVPlayerLayer?
    private weak var baselinePlayer:AVQueuePlayer?
    private var videoLight:String?

    func observeCabin(id:UUID,value:Mounted?) {
        cabinID=id;mounted=value
        if let photoID {emitOpticalMarker(photo:photoID)}
    }
    func updateCabin(id:UUID,value:Mounted) {if cabinID==id {mounted=value}}
    func removeCabin(id:UUID) {if cabinID==id {mounted=nil;cabinID=nil}}
    func observePhoto(id:UUID,value:PhotoMount?) {
        photos[id]=value
        if value==nil {emittedOpticalMarkers.remove(id)}
        else {emitOpticalMarker(photo:id)}
    }
    func optical(_ part:OpticalPart,id:UUID,cabin:UUID,photo:UUID,image:ObjectIdentifier,
                 sourceAspect:Double,view:UIView?) {
        if let view {
            opticalMounts[id]=OpticalMount(part:part,cabin:cabin,photo:photo,image:image,sourceAspect:sourceAspect,view:view)
            emitOpticalMarker(photo:photo)
        } else {opticalMounts[id]=nil}
    }
    /// The actual inner image and its existing weather Canvas have the same
    /// native centered rect, contained within the unchanged actual outer
    /// viewport. The decoded image identity and aspect are not inferred
    /// from the planned frame or an old Dashboard/photo registration.
    private func opticalReady(photo:UUID,mount:PhotoMount)->Bool {
        guard mount.requiresOpticalPortrait,let image=mount.image else {return !mount.requiresOpticalPortrait}
        let actual=opticalMounts.values.filter{$0.cabin==mount.cabin && $0.photo==photo}
        let images=actual.filter{$0.part == .image}
        let outers=actual.filter{$0.part == .outer}
        let weathers=actual.filter{$0.part == .weather}
        guard images.count==1,outers.count==1,weathers.count==(mount.staticOnly ? 0:1),
              let photoRecord=images.first,let outer=outers.first,
              photoRecord.image==image,outer.image==image,outer.sourceAspect==photoRecord.sourceAspect,
              let photoView=photoRecord.view,let outerView=outer.view,let window=outerView.window,
              window.isKeyWindow,!window.isHidden,window.windowScene?.activationState == .foregroundActive,
              photoView.window===window,
              let expected=RainViewportMediaPolicy.completePortraitPhoto(width:Double(mount.size.width),
                  height:Double(mount.size.height),sourceAspect:photoRecord.sourceAspect) else {return false}
        func attachedVisible(_ view:UIView)->Bool {
            guard view.window===window else {return false}
            var ancestor:UIView?=view
            while let current=ancestor {
                guard !current.isHidden,current.alpha>0.01 else {return false}
                ancestor=current.superview
            }
            return true
        }
        guard attachedVisible(outerView),attachedVisible(photoView) else {return false}
        let actualOuter=outerView.convert(outerView.bounds,to:window)
        let actualImage=photoView.convert(photoView.bounds,to:window)
        guard abs(Double(actualOuter.width)-Double(mount.size.width))<1.5,
              abs(Double(actualOuter.height)-Double(mount.size.height))<1.5,
              abs(Double(actualImage.width)-expected.width)<1.5,
              abs(Double(actualImage.height)-expected.height)<1.5,
              abs(actualImage.midX-actualOuter.midX)<1.5,abs(actualImage.midY-actualOuter.midY)<1.5,
              actualOuter.insetBy(dx:-1,dy:-1).contains(actualImage),
              window.bounds.insetBy(dx:-1,dy:-1).contains(actualOuter) else {return false}
        if mount.staticOnly {return true}
        guard let weather=weathers.first,weather.image==image,weather.sourceAspect==photoRecord.sourceAspect,
              let weatherView=weather.view,attachedVisible(weatherView) else {return false}
        let actualWeather=weatherView.convert(weatherView.bounds,to:window)
        return abs(actualWeather.minX-actualImage.minX)<1.5 && abs(actualWeather.minY-actualImage.minY)<1.5 &&
            abs(actualWeather.width-actualImage.width)<1.5 && abs(actualWeather.height-actualImage.height)<1.5
    }
    private func emitOpticalMarker(photo:UUID) {
        let args=ProcessInfo.processInfo.arguments
        guard args.contains("--preview-train-window"),args.contains("--preview-rain-portrait"),
              !emittedOpticalMarkers.contains(photo),let mount=photos[photo],!mount.staticOnly,
              mount.cabin==cabinID,mount.requiresOpticalPortrait,opticalReady(photo:photo,mount:mount) else {return}
        emittedOpticalMarkers.insert(photo)
        Logger(subsystem:"com.focushaven.study",category:"RainOrientationSmoke")
            .notice("rain portrait native photo and weather branch mounted; complete decoded optical aperture verified")
    }
    func observeVideo(view:UIView,layer:AVPlayerLayer,player:AVQueuePlayer) {
        currentView=view;currentLayer=layer;currentPlayer=player
    }
    func removeVideo(layer:AVPlayerLayer) {
        if currentLayer === layer {currentView=nil;currentLayer=nil;currentPlayer=nil;videoLight=nil}
    }
    func observeVideoLight(_ key:String?) {videoLight=key}
    private func videoReady(aperture:TrainJourneyPolicy.Aperture,light:String)->Bool {
        guard let view=currentView,let layer=currentLayer,let player=currentPlayer,
              view.window != nil,layer.player === player,layer.isReadyForDisplay,
              layer.opacity == 1,player.isMuted,player.volume == 0,player.rate>0,
              videoLight==light else {return false}
        let box=layer.bounds.size
        return abs(Double(box.width)-aperture.width)<2.5 && abs(Double(box.height)-aperture.height)<2.5
    }
    private func photoReady(aperture:TrainJourneyPolicy.Aperture,light:String)->Bool {
        guard let photoMount,!photoMount.staticOnly,photoMount.name=="photo-hd-rain-portrait",photoMount.light==light,
              let photoID,opticalReady(photo:photoID,mount:photoMount) else {return false}
        return abs(Double(photoMount.size.width)-aperture.width)<1.5 && abs(Double(photoMount.size.height)-aperture.height)<1.5
    }
    /// After explicit quiet teardown a new original photo is expected.
    /// Keep the internal raw readiness predicate private, and require the
    /// same real cabin material, aperture and no old pause reflection.
    func pauseCabinReturnedPortraitReady(_ expected:Mounted)->Bool {
        guard mounted==expected,!expected.pauseReflection,expected.aperture.portrait else {return false}
        return photoReady(aperture:expected.aperture,light:expected.tone.mood.rawValue)
    }
    /// Actual diagnostic state; unlike captureBaseline this never changes
    /// the original decoded source baseline or accepts a frame.
    var returnedPortraitDiagnostic:String {
        let ready=mounted.map {photoReady(aperture:$0.aperture,light:$0.tone.mood.rawValue)} ?? false
        return "photoReady=\(ready) mountedPhoto=\(String(describing:photoMount)) opticalMounts=\(opticalMounts.count) livePhotos=\(photos.count) matchingCabinPhotos=\(photos.values.filter{$0.cabin==cabinID}.count) photoAttached=\(photoID != nil) samePhotoBaseline=\(baselinePhotoID != nil && baselinePhotoID==photoID) videoView=\(currentView != nil) videoLayer=\(currentLayer != nil) videoPlayer=\(currentPlayer != nil)"
    }
    func captureBaseline(tone:TrainCabinTone,landscape:Bool,perspective:TrainSeatPerspective = .rightSeat)->Bool {
        guard let mounted,mounted.tone==tone,mounted.perspective==perspective,!mounted.readingLamp,!mounted.rainGlass,
              !mounted.pauseReflection,mounted.aperture.portrait != landscape else {return false}
        if landscape {
            guard videoReady(aperture:mounted.aperture,light:tone.mood.rawValue),
                  let view=currentView,let player=currentPlayer,let layer=currentLayer else {return false}
            baselineView=view;baselinePlayer=player;baselineLayer=layer
            return true
        }
        guard photoReady(aperture:mounted.aperture,light:tone.mood.rawValue) else {return false}
        baselinePhotoID=photoID
        return true
    }
    func matches(tone:TrainCabinTone,aperture:TrainJourneyPolicy.Aperture,landscape:Bool,
                 perspective:TrainSeatPerspective = .rightSeat,readingLamp:Bool=false,rainGlass:Bool=false,
                 pauseReflection:Bool=false)->Bool {
        guard mounted==Mounted(tone:tone,aperture:aperture,perspective:perspective,readingLamp:readingLamp,rainGlass:rainGlass,
                               pauseReflection:pauseReflection) else {return false}
        if landscape {
            guard let baselineView,let baselinePlayer,let baselineLayer,
                  baselineView === currentView,baselinePlayer === currentPlayer,baselineLayer === currentLayer else {return false}
            return videoReady(aperture:aperture,light:tone.mood.rawValue)
        }
        return baselinePhotoID != nil && baselinePhotoID==photoID && photoReady(aperture:aperture,light:tone.mood.rawValue)
    }
    /// Exact geometry from the real static interior Canvas plus the
    /// original already decoded portrait photo/weather identity.
    func matchesStudyDesk(tone:TrainCabinTone,aperture:TrainJourneyPolicy.Aperture,
                          region:TrainStudyDeskPolicy.Region)->Bool {
        guard mounted==Mounted(tone:tone,aperture:aperture,perspective:.studyDesk,studyDesk:region),
              baselinePhotoID != nil,baselinePhotoID==photoID,currentView==nil,currentLayer==nil,currentPlayer==nil else {return false}
        return photoReady(aperture:aperture,light:tone.mood.rawValue)
    }
    private func staticPhotoReady(_ expected:Mounted)->Bool {
        guard let photoMount,photoMount.staticOnly,photoMount.name=="photo-hd-rain-portrait",
              photoMount.light==expected.tone.mood.rawValue,let photoID,expected.aperture.portrait,
              opticalReady(photo:photoID,mount:photoMount),
              currentView==nil,currentLayer==nil,currentPlayer==nil else {return false}
        return abs(Double(photoMount.size.width)-expected.aperture.width)<1.5 &&
            abs(Double(photoMount.size.height)-expected.aperture.height)<1.5
    }
    func captureStaticBaseline(_ expected:Mounted)->Bool {
        guard mounted==expected,!expected.rainGlass,!expected.readingLamp,staticPhotoReady(expected) else {return false}
        baselinePhotoID=photoID;return true
    }
    var measuredExteriorReleased:Bool {
        mounted==nil && cabinID==nil && photos.isEmpty && opticalMounts.isEmpty && photoMount==nil && photoID==nil &&
            currentView==nil && currentLayer==nil && currentPlayer==nil &&
            baselineView==nil && baselineLayer==nil && baselinePlayer==nil
    }
    func matchesStatic(_ expected:Mounted,rainGlass:Bool)->Bool {
        var candidate=expected;candidate.rainGlass=rainGlass
        return mounted==candidate && baselinePhotoID != nil && baselinePhotoID==photoID && staticPhotoReady(candidate)
    }
}
#endif
private extension View {
    @ViewBuilder func expectedTrainAperture(_ size:CGSize?,glanceScope:Bool,cabinPhotoOwner:UUID?)->some View {
        #if DEBUG
        self.environment(\.trainApertureEvidence,size)
            .environment(\.trainGlanceExterior,glanceScope && size != nil)
            .environment(\.trainCabinPhotoOwner,size == nil ? nil:cabinPhotoOwner)
        #else
        self
        #endif
    }
}

/// Only the focus space frames the existing offline rain, or an explicitly
/// selected valid user-imported silent movie, inside this original cabin.
/// Online controls, other scenes and quiet mode retain their original paths.
struct FocusJourneyBackdrop:View {
    let scene:AmbientScene
    let quiet:Bool
    var immersiveSurface=false
    var still=false
    var readingLamp=false
    var rainGlass=false
    var coastalWindow=false
    var rainPane=false
    var snowWindow=false
    var pauseReflection=false
    var studyDeskCabin:TrainStudyDeskPolicy.CabinLayout?=nil
    @AppStorage("appearance.trainJourney") private var trainJourney=true
    @AppStorage("appearance.photoScenes") private var photoScenes=true
    @AppStorage("appearance.liveSceneVideos") private var liveSceneVideos=true
    @AppStorage("appearance.trainSeatPerspective") private var seatPerspectiveKey=TrainSeatPerspective.rightSeat.rawValue
    @AppStorage("rain.useVideo") private var useLocal=false
    @AppStorage("rain.useBilibili") private var useOnline=false
    @AppStorage("rain.videoFilename") private var localFilename=""
    @AppStorage("rain.localMoviePresentation") private var localMoviePresentationKey=LocalMoviePresentation.complete.rawValue
    // The same original scene controls already drive the built-in exterior.
    // Use them for static material response, not another media renderer.
    @AppStorage("appearance.rainLighting") private var rainLightKey=PhotographicRainLight.overcast.rawValue
    @AppStorage("appearance.sceneDim") private var sceneDim=0.05

    var body:some View {
        let localMovie=LocalMoviePresentation(stored:localMoviePresentationKey)
        // Retain only the existing structural local host while black;
        // short-circuit BEFORE resolving its authorized file at all.
        // The cabin is disabled and SceneBackdrop's first branch is black.
        let localAvailable=useLocal && !useOnline && scene == .rain &&
            (quiet || RainVideoStorage.url(for:localFilename) != nil)
        let localCabin=TrainJourneyPolicy.framesLocalRain(enabled:trainJourney,quiet:quiet,sceneKey:scene.rawValue,
                localVideo:useLocal,localFileExists:localAvailable,onlineVideo:useOnline,presentation:localMovie)
        let tone=TrainCabinTone(rainLightKey:rainLightKey,sceneDim:sceneDim,imported:localAvailable)
        let offlineRain=TrainJourneyPolicy.framesOfflineRain(enabled:trainJourney,quiet:quiet,sceneKey:scene.rawValue,
                                                              localVideo:useLocal,onlineVideo:useOnline)
        let perspective=TrainSeatPerspective(stored:seatPerspectiveKey).forOfflineRain(offlineRain)
        return Group {
            if localAvailable {
                // Keep the SAME local host and exterior view in either framing.
                // A user switching from whole screen to the window updates
                // only its actual native aperture, not its player identity.
                TrainCabinBackdrop(immersiveSurface:immersiveSurface,enabled:localCabin,tone:tone,perspective:perspective) {
                    SceneBackdrop(scene:scene,quiet:quiet,still:still)
                }
            } else if scene == .ocean && immersiveSurface {
                // Keep the existing SAME ocean source identity on framing,
                // even when unframed. The inner SceneBackdrop's original
                // quiet branch alone owns decoder release.
                let coast=coastalWindow && TrainJourneyPolicy.allowsCoastalWindow(enabled:trainJourney,quiet:quiet,still:still,
                    sceneKey:scene.rawValue,localVideo:useLocal,onlineVideo:useOnline)
                TrainCabinBackdrop(immersiveSurface:true,enabled:coast,
                    tone:TrainCabinTone(rainLightKey:"night",sceneDim:sceneDim),perspective:perspective,panoramic:true) {
                    SceneBackdrop(scene:scene,quiet:quiet,still:still)
                }
            } else if scene == .window && immersiveSurface {
                // Both original selected standard/HD sources share the same
                // panorama; preserve the one original scene/player structure.
                let framed=rainPane && TrainJourneyPolicy.allowsRainPane(enabled:trainJourney,quiet:quiet,still:still,
                    sceneKey:scene.rawValue,photos:photoScenes,videos:liveSceneVideos,localVideo:useLocal,onlineVideo:useOnline)
                TrainCabinBackdrop(immersiveSurface:true,enabled:framed,
                    tone:TrainCabinTone(rainLightKey:"night",sceneDim:sceneDim),perspective:perspective,panoramic:true) {
                    SceneBackdrop(scene:scene,quiet:quiet,still:still,fitBundledRainPane:framed)
                }
            } else if scene == .snow && immersiveSurface {
                // One stable existing snow exterior in the full view or its
                // source-shaped side pane. No second AV layer or landscape
                // crop of the portrait clip; quiet remains the real black tree.
                let framed=snowWindow && TrainJourneyPolicy.allowsSnowWindow(enabled:trainJourney,quiet:quiet,still:still,
                    sceneKey:scene.rawValue,localVideo:useLocal,onlineVideo:useOnline)
                TrainCabinBackdrop(immersiveSurface:true,enabled:framed,
                    tone:TrainCabinTone(rainLightKey:"night",sceneDim:sceneDim),perspective:perspective,snowPane:true) {
                    SceneBackdrop(scene:scene,quiet:quiet,still:still,fitBundledSnowCabin:framed)
                }
            } else if TrainJourneyPolicy.framesOfflineRain(enabled:trainJourney,quiet:quiet,sceneKey:scene.rawValue,
                                                    localVideo:useLocal,onlineVideo:useOnline) {
                TrainCabinBackdrop(immersiveSurface:immersiveSurface,tone:tone,perspective:perspective,
                    readingLamp:immersiveSurface && readingLamp,rainGlass:immersiveSurface && rainGlass,
                    pauseReflection:immersiveSurface && pauseReflection && !readingLamp,
                    studyDeskCabin:immersiveSurface && perspective == .studyDesk ? studyDeskCabin:nil,
                    refinedOfflineCabin:true) {
                    SceneBackdrop(scene:scene,quiet:false,still:still,
                                  completeFramedRainPortrait:studyDeskCabin==nil)
                }
            } else {SceneBackdrop(scene:scene,quiet:quiet,still:still)}
        }.ignoresSafeArea().accessibilityHidden(true).allowsHitTesting(false)
    }
}

/// One window aperture, one real scene subtree. All cabin surfaces and glass
/// reflections are static, inexpensive vector layers, not a second video or a
/// display-rate procedural train simulation.
private struct TrainCabinBackdrop<Exterior:View>:View {
    let immersiveSurface:Bool
    let enabled:Bool
    let tone:TrainCabinTone
    let perspective:TrainSeatPerspective
    let readingLamp:Bool
    let rainGlass:Bool
    let panoramic:Bool
    let snowPane:Bool
    let pauseReflection:Bool
    let studyDeskCabin:TrainStudyDeskPolicy.CabinLayout?
    let refinedOfflineCabin:Bool
    let exterior:Exterior
    #if DEBUG
    @State private var debugCabinID=UUID()
    private var tracksActualCabin:Bool {
        let args=ProcessInfo.processInfo.arguments
        return args.contains("--cabin-tone-token") || args.contains("--preview-train-window") ||
            (immersiveSurface && (args.contains("--preview-pause-cabin") || args.contains("--preview-window-glance") || args.contains("--preview-route-ticket") ||
                                  args.contains("--preview-coastal-window") || args.contains("--preview-snow-train-window") ||
                                  args.contains("--preview-rain-pane") ||
                                  args.contains("--completion-task-token"))) ||
            (!immersiveSurface && (args.contains("--day-trace-token") || args.contains("--mixer-audition-token")))
    }
    #endif
    private var cabinPhotoOwner:UUID? {
        #if DEBUG
        return debugCabinID
        #else
        return nil
        #endif
    }
    private var traceExteriorEvidence:Bool {
        #if DEBUG && targetEnvironment(simulator)
        !immersiveSurface && (ProcessInfo.processInfo.arguments.contains("--day-trace-token") ||
            ProcessInfo.processInfo.arguments.contains("--mixer-audition-token"))
        #else
        false
        #endif
    }
    init(immersiveSurface:Bool,enabled:Bool=true,tone:TrainCabinTone,perspective:TrainSeatPerspective,
         readingLamp:Bool=false,rainGlass:Bool=false,panoramic:Bool=false,snowPane:Bool=false,pauseReflection:Bool=false,
         studyDeskCabin:TrainStudyDeskPolicy.CabinLayout?=nil,refinedOfflineCabin:Bool=false,
         @ViewBuilder exterior:()->Exterior) {
        self.immersiveSurface=immersiveSurface;self.enabled=enabled;self.tone=tone;self.perspective=perspective
        self.readingLamp=readingLamp;self.rainGlass=rainGlass;self.panoramic=panoramic
        self.snowPane=snowPane;self.pauseReflection=pauseReflection
        self.studyDeskCabin=studyDeskCabin;self.refinedOfflineCabin=refinedOfflineCabin;self.exterior=exterior()
    }

    private func aperture(_ size:CGSize)->TrainJourneyPolicy.Aperture? {
        guard enabled else {return nil}
        let width=Double(size.width),height=Double(size.height)
        if snowPane {return TrainJourneyPolicy.snowWindowAperture(width:width,height:height)}
        if panoramic {return TrainJourneyPolicy.coastalAperture(width:width,height:height)}
        if let studyDeskCabin {return studyDeskCabin.aperture}
        return TrainJourneyPolicy.aperture(width:width,height:height)
    }

    var body:some View {
        GeometryReader {geometry in
            let size=geometry.size
            let layout:TrainJourneyPolicy.Aperture? = aperture(size)

            let window=layout.map {CGRect(x:CGFloat($0.x),y:CGFloat($0.y),width:CGFloat($0.width),height:CGFloat($0.height))}
                ?? CGRect(origin:.zero,size:size)
            let radius=CGFloat(layout?.cornerRadius ?? 0)
            let actualPerspective=TrainStudyDeskPolicy.effective(perspective,width:Double(size.width),height:Double(size.height))
            let desk=actualPerspective == .studyDesk ?
                (studyDeskCabin?.desk ?? TrainStudyDeskPolicy.region(width:Double(size.width),height:Double(size.height))):nil
            ZStack {
                if layout != nil {
                    LinearGradient(colors:[pigment(0.38,0.37,0.35),
                                           pigment(0.27,0.30,0.32),
                                           pigment(0.20,0.24,0.28),
                                           pigment(0.075,0.09,0.12)],
                                   startPoint:.topLeading,endPoint:.bottomTrailing)
                }
                // Structural identity stays stable in both placements. The
                // media gets the real window size rather than a raster crop
                // of a second full-screen rendering.
                exterior.expectedTrainAperture(layout == nil ? nil:window.size,
                    glanceScope:immersiveSurface || traceExteriorEvidence,cabinPhotoOwner:cabinPhotoOwner)
                    .frame(width:window.width,height:window.height)
                    .clipShape(RoundedRectangle(cornerRadius:radius,style:.continuous))
                    .position(x:window.midX,y:window.midY)
                if let layout {
                    Canvas {ctx,canvas in
                        cabin(ctx,size:canvas,window:window,radius:radius,portrait:layout.portrait,desk:desk)
                    }
                    // Reflect only the static interior: same centered aperture,
                    // original rain/photo pixels and the same native media view.
                    .scaleEffect(x:CGFloat(actualPerspective.foregroundScale),y:1,anchor:.center)
                    .transaction {$0.animation=nil}
                    #if DEBUG
                    .onAppear {
                        if tracksActualCabin {
                            CabinToneSmoke.shared.observeCabin(id:debugCabinID,
                                value:CabinToneSmoke.Mounted(tone:tone,aperture:layout,perspective:actualPerspective,readingLamp:readingLamp,rainGlass:rainGlass,pauseReflection:pauseReflection,studyDesk:desk))
                        }
                    }
                    .onChange(of:CabinToneSmoke.Mounted(tone:tone,aperture:layout,perspective:actualPerspective,readingLamp:readingLamp,rainGlass:rainGlass,pauseReflection:pauseReflection,studyDesk:desk)) {_,value in
                        if tracksActualCabin {
                            CabinToneSmoke.shared.updateCabin(id:debugCabinID,value:value)
                        }
                    }
                    .onDisappear {
                        if tracksActualCabin {CabinToneSmoke.shared.removeCabin(id:debugCabinID)}
                    }
                    #endif
                }
            }.frame(width:size.width,height:size.height).clipped()
            #if DEBUG
            .onChange(of:layout,initial:true) { _, value in
                guard let value else {return}
                let args=ProcessInfo.processInfo.arguments
                if args.contains("--preview-train-window") {
                    let log=Logger(subsystem:"com.focushaven.study",category:"RainOrientationSmoke")
                    if value.portrait {log.notice("train portrait aperture mounted with native window geometry")}
                    else {
                        log.notice("train landscape aperture mounted with native window geometry")
                        RainLandscapeReceipt.publish("landscape-train-aperture")
                    }
                }
                if immersiveSurface,args.contains("--preview-clean-stage") {
                    Logger(subsystem:"com.focushaven.study",category:"FocusStageSmoke")
                        .notice("clean immersive train cabin mounted")
                        #if targetEnvironment(simulator)
                        Task { @MainActor in
                            if let bridge=PureControlsCaptureBridge() {_=bridge.publish("focus-clean-cabin")}
                        }
                        #endif
                }
            }
            #endif
        }.ignoresSafeArea().accessibilityHidden(true).allowsHitTesting(false)
    }

    private func rounded(_ rect:CGRect,_ radius:CGFloat)->Path {
        Path(roundedRect:rect,cornerRadius:max(1,radius),style:.continuous)
    }
    private func line(_ a:CGPoint,_ b:CGPoint)->Path {
        Path {p in p.move(to:a);p.addLine(to:b)}
    }

    private func pigment(_ r:Double,_ g:Double,_ b:Double)->Color {
        let rgb=tone.color(red:r,green:g,blue:b)
        return Color(red:rgb.red,green:rgb.green,blue:rgb.blue)
    }
    private func textile(_ r:Double,_ g:Double,_ b:Double)->Color {
        let rgb=tone.color(red:r,green:g,blue:b,material:.textile)
        return Color(red:rgb.red,green:rgb.green,blue:rgb.blue)
    }

    /// All trim rings have the original clear aperture cut out. Different
    /// return depths suggest a recessed molded railway window, not a
    /// uniform phone bezel. No painted trim covers the source rectangle.
    private func trim(_ outer:CGRect,_ outerRadius:CGFloat,around inner:CGRect,_ innerRadius:CGFloat)->Path {
        var ring=rounded(outer,outerRadius)
        ring.addPath(rounded(inner,innerRadius))
        return ring
    }

    private func cabin(_ ctx:GraphicsContext,size:CGSize,window:CGRect,radius:CGFloat,portrait:Bool,
                       desk:TrainStudyDeskPolicy.Region?) {
        let w=size.width,h=size.height
        guard w>0,h>0 else {return}
        let rim=max(5,min(22,min(w,h)*0.033))
        let wallBottom=min(h,window.maxY+rim*1.45)
        if studyDeskCabin != nil || refinedOfflineCabin {
            // One believable molded shell around the entire original pane.
            // The ordinary offline rain cabin shares the full desk's recessed
            // wall, not a second scene or a new visual preference.
            deskCabinWall(ctx,size:size,window:window,rim:rim,wallBottom:wallBottom)
        }
        if refinedOfflineCabin && studyDeskCabin==nil {
            cabinHeadlining(ctx,size:size,window:window,rim:rim)
        }
        let lower=CGRect(x:0,y:wallBottom,width:w,height:max(0,h-wallBottom))
        ctx.fill(Path(lower),with:.linearGradient(Gradient(colors:[
            pigment(0.32,0.31,0.29),pigment(0.21,0.24,0.26),pigment(0.075,0.095,0.13)]),
            startPoint:CGPoint(x:0,y:wallBottom),endPoint:CGPoint(x:w*0.22,y:h)))
        if refinedOfflineCabin && studyDeskCabin==nil {
            cabinLowerPanel(ctx,size:size,rim:rim,wallBottom:wallBottom)
        }

        // Stepped molding with a shallow, perspective-angled window shelf.
        // The upper lip and lower face are separate surfaces, with a warm
        // reflected edge rather than an ornamental luminous bar.
        let sillTop=window.maxY+rim*0.13
        let sillLip=min(h,window.maxY+rim*1.12)
        let sillBottom=min(h,window.maxY+rim*1.65)
        let lx=window.minX-rim*1.05,rx=window.maxX+rim*1.20
        let sill=Path {p in
            p.move(to:CGPoint(x:window.minX+radius*0.38,y:sillTop))
            p.addQuadCurve(to:CGPoint(x:lx,y:sillLip),control:CGPoint(x:lx+rim*0.12,y:sillTop+rim*0.34))
            p.addQuadCurve(to:CGPoint(x:rx,y:sillLip-rim*0.06),control:CGPoint(x:window.midX,y:sillLip+rim*0.20))
            p.addQuadCurve(to:CGPoint(x:window.maxX-radius*0.40,y:sillTop),control:CGPoint(x:rx-rim*0.10,y:sillTop+rim*0.30))
            p.closeSubpath()
        }
        let sillFace=Path {p in
            p.move(to:CGPoint(x:lx,y:sillLip))
            p.addQuadCurve(to:CGPoint(x:rx,y:sillLip-rim*0.06),control:CGPoint(x:window.midX,y:sillLip+rim*0.20))
            p.addLine(to:CGPoint(x:rx-rim*0.16,y:sillBottom))
            p.addQuadCurve(to:CGPoint(x:lx+rim*0.16,y:sillBottom),control:CGPoint(x:window.midX,y:sillBottom+rim*0.14))
            p.closeSubpath()
        }
        let seamsY=min(h-1,wallBottom+max(5,rim*0.96))
        let lowerJoin=Path {p in
            p.move(to:CGPoint(x:0,y:seamsY))
            p.addQuadCurve(to:CGPoint(x:w,y:seamsY+rim*0.18),control:CGPoint(x:w*0.62,y:seamsY+rim*0.30))
        }
        ctx.stroke(lowerJoin,with:.color(.black.opacity(0.45)),lineWidth:1.6)
        ctx.stroke(lowerJoin.applying(CGAffineTransform(translationX:0,y:-1.4)),with:.color(.white.opacity(0.15)),lineWidth:0.7)
        let upperY=max(1,window.minY-rim*1.57)
        let upperJoin=Path {p in
            p.move(to:CGPoint(x:0,y:upperY+rim*0.17))
            p.addQuadCurve(to:CGPoint(x:w,y:upperY+rim*0.08),control:CGPoint(x:w*0.53,y:upperY-rim*0.25))
        }
        ctx.stroke(upperJoin,with:.color(.black.opacity(0.30)),lineWidth:1.1)

        // The shell is shallow on the top, deeper at the right/bottom.
        // The original glass aperture and mask are never enlarged or moved.
        let outer=CGRect(x:window.minX-rim*1.10,y:window.minY-rim*0.76,
                         width:window.width+rim*2.35,height:window.height+rim*2.02)
        let reveal=CGRect(x:window.minX-rim*0.66,y:window.minY-rim*0.37,
                          width:window.width+rim*1.46,height:window.height+rim*1.20)
        let seal=window.insetBy(dx:-rim*0.13,dy:-rim*0.13)
        let even=FillStyle(eoFill:true)
        ctx.fill(trim(outer,radius+rim*0.83,around:reveal,radius+rim*0.48),with:.linearGradient(Gradient(colors:[
            pigment(0.58,0.56,0.52),pigment(0.40,0.41,0.40),
            pigment(0.24,0.28,0.31),pigment(0.40,0.39,0.36)]),
            startPoint:CGPoint(x:outer.minX,y:outer.minY),endPoint:CGPoint(x:outer.maxX,y:outer.maxY)),style:even)
        ctx.stroke(rounded(outer,radius+rim*0.83),with:.color(.black.opacity(0.30)),lineWidth:0.9)
        ctx.fill(trim(reveal,radius+rim*0.48,around:seal,radius+rim*0.13),with:.linearGradient(Gradient(colors:[
            pigment(0.29,0.31,0.32),pigment(0.19,0.24,0.26),
            pigment(0.10,0.14,0.16),pigment(0.40,0.37,0.33)]),
            startPoint:CGPoint(x:reveal.minX,y:reveal.minY),endPoint:CGPoint(x:reveal.maxX,y:reveal.maxY)),style:even)
        ctx.stroke(rounded(reveal,radius+rim*0.48),with:.linearGradient(Gradient(colors:[
            .white.opacity(0.27),.clear,.black.opacity(0.42)]),
            startPoint:CGPoint(x:reveal.minX,y:reveal.minY),endPoint:CGPoint(x:reveal.maxX,y:reveal.maxY)),lineWidth:0.8)
        ctx.fill(trim(seal,radius+rim*0.13,around:window,radius),with:.color(pigment(0.045,0.065,0.075)),style:even)
        ctx.stroke(rounded(window,radius),with:.linearGradient(Gradient(colors:[
            .white.opacity(0.24),Color(red:0.44,green:0.60,blue:0.62).opacity(0.04),.black.opacity(0.48)]),
            startPoint:CGPoint(x:window.minX,y:window.minY),endPoint:CGPoint(x:window.maxX,y:window.maxY)),lineWidth:0.9)

        ctx.fill(sillFace,with:.linearGradient(Gradient(colors:[pigment(0.30,0.28,0.25),pigment(0.13,0.15,0.18)]),
            startPoint:CGPoint(x:0,y:sillLip),endPoint:CGPoint(x:0,y:sillBottom)))
        ctx.fill(sill,with:.linearGradient(Gradient(colors:[
            pigment(0.23,0.27,0.29),pigment(0.43,0.42,0.38),pigment(0.52,0.47,0.39),pigment(0.31,0.31,0.30)]),
            startPoint:CGPoint(x:window.minX,y:sillTop),endPoint:CGPoint(x:window.maxX,y:sillLip)))
        let sillEdge=Path {p in
            p.move(to:CGPoint(x:lx,y:sillLip))
            p.addQuadCurve(to:CGPoint(x:rx,y:sillLip-rim*0.06),control:CGPoint(x:window.midX,y:sillLip+rim*0.20))
        }
        ctx.stroke(sillEdge,with:.linearGradient(Gradient(colors:[.clear,pigment(0.77,0.66,0.48).opacity(0.44),.clear]),
            startPoint:CGPoint(x:lx,y:sillLip),endPoint:CGPoint(x:rx,y:sillLip)),lineWidth:1.0)

        // Faint curved glass reflections have no independent motion source.
        // Exteriors remain from the actual single movie or photograph/weather.
        var glass=ctx
        glass.clip(to:rounded(window,radius))
        let reflected=Path {p in
            p.move(to:CGPoint(x:window.minX+window.width*0.06,y:window.minY))
            p.addLine(to:CGPoint(x:window.minX+window.width*0.15,y:window.minY))
            p.addQuadCurve(to:CGPoint(x:window.minX+window.width*0.56,y:window.maxY),
                control:CGPoint(x:window.minX+window.width*0.28,y:window.midY))
            p.addLine(to:CGPoint(x:window.minX+window.width*0.49,y:window.maxY))
            p.addQuadCurve(to:CGPoint(x:window.minX+window.width*0.06,y:window.minY),
                control:CGPoint(x:window.minX+window.width*0.22,y:window.midY))
            p.closeSubpath()
        }
        // Do not color-grade the existing window reflection or actual rain
        // aperture a second time. Only opaque cabin material pigments change.
        glass.fill(reflected,with:.linearGradient(Gradient(colors:[Color(red:0.82,green:0.86,blue:0.84).opacity(0.075),.clear]),
            startPoint:CGPoint(x:window.minX,y:window.minY),endPoint:CGPoint(x:window.midX,y:window.maxY)))
        let edgeReflection=CGRect(x:window.minX+rim*0.37,y:window.minY+radius,
                                  width:max(0.5,rim*0.08),height:max(0,window.height-radius*2))
        glass.fill(rounded(edgeReflection,rim*0.06),with:.linearGradient(Gradient(colors:[.clear,.white.opacity(0.10),.clear]),
            startPoint:CGPoint(x:edgeReflection.midX,y:edgeReflection.minY),endPoint:CGPoint(x:edgeReflection.midX,y:edgeReflection.maxY)))
        if rainGlass {drawRainGlass(glass,window:window)}
        if perspective.showsSeat {seat(ctx,size:size,window:window,portrait:portrait)}
        if let desk {studyDesk(ctx,region:desk,window:window,size:size)}
        if readingLamp {readingLight(ctx,size:size,window:window,rim:rim)}
        if pauseReflection && !readingLamp {
            // A calm pair of reflected warm edges on the existing trim.
            // Static current pause only, not a simulated moving train.
            let warm=pigment(0.73,0.49,0.28).opacity(0.48)
            for region in TrainPauseReflectionPolicy.regions(width:Double(w),height:Double(h)) {
                let rect=CGRect(x:CGFloat(region.x),y:CGFloat(region.y),width:CGFloat(region.width),height:CGFloat(region.height))
                ctx.fill(Path(roundedRect:rect,cornerRadius:rect.width*0.45),
                    with:.linearGradient(Gradient(colors:[.clear,warm,warm,.clear]),
                        startPoint:CGPoint(x:rect.midX,y:rect.minY),endPoint:CGPoint(x:rect.midX,y:rect.maxY)))
            }
        }
    }

    /// A shallow ceiling cove and a softer lower return are deliberately
    /// outside the authentic pane. No bright bulbs, labels or invented
    /// outside motion; both surfaces use the existing selected cabin light.
    private func cabinHeadlining(_ ctx:GraphicsContext,size:CGSize,window:CGRect,rim:CGFloat) {
        let bottom=max(0,window.minY-rim*1.57)
        guard bottom>rim else {return}
        let ceiling=Path {p in
            p.move(to:.zero)
            p.addLine(to:CGPoint(x:size.width,y:0))
            p.addLine(to:CGPoint(x:size.width,y:bottom-rim*0.33))
            p.addQuadCurve(to:CGPoint(x:0,y:bottom-rim*0.33),
                control:CGPoint(x:size.width*0.5,y:bottom+rim*0.16))
            p.closeSubpath()
        }
        ctx.fill(ceiling,with:.linearGradient(Gradient(colors:[
            pigment(0.27,0.30,0.31),pigment(0.39,0.41,0.40),pigment(0.30,0.32,0.32)]),
            startPoint:.zero,endPoint:CGPoint(x:size.width*0.13,y:bottom)))
        let edge=Path {p in
            p.move(to:CGPoint(x:0,y:bottom-rim*0.33))
            p.addQuadCurve(to:CGPoint(x:size.width,y:bottom-rim*0.33),
                control:CGPoint(x:size.width*0.5,y:bottom+rim*0.16))
        }
        ctx.stroke(edge,with:.color(pigment(0.15,0.18,0.19).opacity(0.42)),lineWidth:1.2)
    }

    private func cabinLowerPanel(_ ctx:GraphicsContext,size:CGSize,rim:CGFloat,wallBottom:CGFloat) {
        let y=wallBottom+rim*1.70
        let inset=rim*1.55
        let box=CGRect(x:inset,y:y,width:size.width-inset*2,height:size.height-y+rim)
        guard box.width>rim*4,box.height>rim*3 else {return}
        let panel=rounded(box,rim*0.95)
        // Dark inset, a broad restrained reflected surface, and softly
        // rounded material returns; the original controls remain above.
        ctx.fill(panel,with:.linearGradient(Gradient(colors:[
            pigment(0.26,0.29,0.29),pigment(0.20,0.24,0.26),pigment(0.085,0.105,0.135)]),
            startPoint:CGPoint(x:box.midX,y:box.minY),endPoint:CGPoint(x:box.midX,y:box.maxY)))
        ctx.stroke(panel,with:.linearGradient(Gradient(colors:[
            pigment(0.52,0.49,0.42).opacity(0.30),pigment(0.12,0.15,0.17).opacity(0.25),.clear]),
            startPoint:CGPoint(x:box.midX,y:box.minY),endPoint:CGPoint(x:box.midX,y:box.maxY)),lineWidth:0.8)
    }

    /// Indirect ceiling illumination on molded wall panels, with quiet
    /// warm/cool depth on either side of the real, unaltered glass aperture.
    /// All paint is outside the actual source rectangle, not a second scene.
    private func deskCabinWall(_ context:GraphicsContext,size:CGSize,window:CGRect,rim:CGFloat,wallBottom:CGFloat) {
        let wall=CGRect(x:0,y:max(0,window.minY-rim*1.57),width:size.width,
                        height:max(0,wallBottom-max(0,window.minY-rim*1.57)))
        guard wall.width>0,wall.height>0 else {return}
        var ring=Path(wall);ring.addRect(window)
        var ctx=context
        ctx.clip(to:ring,style:FillStyle(eoFill:true))
        ctx.fill(Path(wall),with:.linearGradient(Gradient(colors:[
            pigment(0.42,0.40,0.36),pigment(0.31,0.32,0.30),
            pigment(0.22,0.26,0.28),pigment(0.17,0.20,0.22)]),
            startPoint:CGPoint(x:wall.minX,y:wall.minY),endPoint:CGPoint(x:wall.maxX,y:wall.maxY)))
        let left=CGRect(x:0,y:wall.minY,width:max(0,window.minX),height:wall.height)
        let right=CGRect(x:window.maxX,y:wall.minY,width:max(0,size.width-window.maxX),height:wall.height)
        // Diffuse light from above the seat, not an emissive stripe or a
        // claim about real exterior weather. Respect the selected cabin tone.
        for panel in [left,right] where panel.width>0 {
            ctx.fill(Path(panel),with:.radialGradient(Gradient(colors:[
                pigment(0.69,0.58,0.44).opacity(0.32),
                pigment(0.51,0.46,0.39).opacity(0.13),.clear]),
                center:CGPoint(x:panel.midX,y:wall.minY+wall.height*0.22),
                startRadius:0,endRadius:max(panel.width*1.25,wall.height*0.56)))
        }
        // Two gently shaped return faces make the opening read as a
        // recessed shell rather than a photograph on a flat gray wall.
        let leftReturn=Path {p in
            p.move(to:CGPoint(x:window.minX-rim*2.15,y:wall.minY))
            p.addQuadCurve(to:CGPoint(x:window.minX-rim*1.38,y:wall.maxY),
                control:CGPoint(x:window.minX-rim*2.60,y:wall.midY))
            p.addLine(to:CGPoint(x:window.minX,y:wall.maxY))
            p.addLine(to:CGPoint(x:window.minX,y:wall.minY));p.closeSubpath()
        }
        let rightReturn=Path {p in
            p.move(to:CGPoint(x:window.maxX,y:wall.minY))
            p.addLine(to:CGPoint(x:window.maxX+rim*1.82,y:wall.minY))
            p.addQuadCurve(to:CGPoint(x:window.maxX+rim*1.16,y:wall.maxY),
                control:CGPoint(x:window.maxX+rim*2.25,y:wall.midY))
            p.addLine(to:CGPoint(x:window.maxX,y:wall.maxY));p.closeSubpath()
        }
        ctx.fill(leftReturn,with:.linearGradient(Gradient(colors:[
            .clear,pigment(0.12,0.17,0.18).opacity(0.70)]),
            startPoint:CGPoint(x:window.minX-rim*2.2,y:wall.midY),
            endPoint:CGPoint(x:window.minX,y:wall.midY)))
        ctx.fill(rightReturn,with:.linearGradient(Gradient(colors:[
            pigment(0.12,0.16,0.18).opacity(0.75),.clear]),
            startPoint:CGPoint(x:window.maxX,y:wall.midY),
            endPoint:CGPoint(x:window.maxX+rim*1.9,y:wall.midY)))
    }

    /// Quiet original table and a closed, unlettered notebook, painted in
    /// the existing static interior Canvas. All paths are outside the
    /// original aperture and below its sill; never another image layer.
    private func studyDesk(_ context:GraphicsContext,region:TrainStudyDeskPolicy.Region,window:CGRect,size:CGSize) {
        let box=CGRect(x:CGFloat(region.x),y:CGFloat(region.y),width:CGFloat(region.width),height:CGFloat(region.height))
        var outside=Path(CGRect(origin:.zero,size:size));outside.addRect(window)
        var ctx=context
        ctx.clip(to:outside,style:FillStyle(eoFill:true))
        ctx.clip(to:Path(box))
        func p(_ x:CGFloat,_ y:CGFloat)->CGPoint {
            CGPoint(x:box.minX+x*box.width,y:box.minY+y*box.height)
        }
        if studyDeskCabin != nil {
            completeDesk(ctx,box:box)
            return
        }
        // A shallow trapezoid recedes toward the train wall. A darker lip
        // and short side shadow give it the depth of a real fold-down table.
        let surface=Path {path in
            path.move(to:p(0.25,0.10));path.addQuadCurve(to:p(0.90,0.08),control:p(0.62,0.06))
            path.addQuadCurve(to:p(0.98,0.19),control:p(0.97,0.08))
            path.addLine(to:p(0.98,0.72));path.addQuadCurve(to:p(0.87,0.83),control:p(0.98,0.82))
            path.addLine(to:p(0.12,0.87));path.addQuadCurve(to:p(0.04,0.76),control:p(0.03,0.86))
            path.addLine(to:p(0.25,0.10));path.closeSubpath()
        }
        ctx.fill(surface.applying(CGAffineTransform(translationX:0,y:box.height*0.09)),
                 with:.color(.black.opacity(0.45)))
        ctx.fill(surface,with:.linearGradient(Gradient(colors:[
            pigment(0.47,0.42,0.36),pigment(0.35,0.32,0.29),pigment(0.23,0.24,0.24)]),
            startPoint:p(0.38,0.10),endPoint:p(0.58,0.87)))
        ctx.stroke(surface,with:.color(pigment(0.12,0.13,0.14).opacity(0.9)),lineWidth:1)
        let lip=Path {path in
            path.move(to:p(0.08,0.80));path.addQuadCurve(to:p(0.92,0.80),control:p(0.50,0.86))
        }
        ctx.stroke(lip,with:.linearGradient(Gradient(colors:[.clear,pigment(0.71,0.62,0.49).opacity(0.36),.clear]),
            startPoint:p(0.08,0.80),endPoint:p(0.92,0.80)),lineWidth:1.1)
        var grain=Path()
        for row in 0..<4 {
            let y=CGFloat(row)*0.11+0.29
            grain.move(to:p(0.25-y*0.12,y))
            grain.addQuadCurve(to:p(0.94,y-0.015),control:p(0.62,y+0.02))
        }
        ctx.stroke(grain,with:.color(pigment(0.77,0.66,0.53).opacity(0.08)),lineWidth:0.7)
        // No simulated handwriting, homework text or bright stationery.
        let book=Path {path in
            path.move(to:p(0.45,0.25));path.addLine(to:p(0.80,0.24));path.addLine(to:p(0.85,0.57))
            path.addLine(to:p(0.39,0.60));path.closeSubpath()
        }
        ctx.fill(book.applying(CGAffineTransform(translationX:1,y:2)),with:.color(.black.opacity(0.32)))
        ctx.fill(book,with:.linearGradient(Gradient(colors:[pigment(0.67,0.64,0.56),pigment(0.50,0.48,0.43)]),
            startPoint:p(0.50,0.24),endPoint:p(0.57,0.60)))
        ctx.stroke(book,with:.color(pigment(0.29,0.27,0.24).opacity(0.75)),lineWidth:0.7)
        ctx.stroke(line(p(0.45,0.25),p(0.39,0.60)),with:.color(pigment(0.24,0.29,0.29)),lineWidth:1.6)
    }

    /// A softly rounded fold-down desk with real visual thickness and a
    /// small closed cloth notebook. The ordinary compact desk is unchanged.
    /// Its context has already clipped out the complete source aperture.
    private func completeDesk(_ ctx:GraphicsContext,box:CGRect) {
        func p(_ x:CGFloat,_ y:CGFloat)->CGPoint {
            CGPoint(x:box.minX+x*box.width,y:box.minY+y*box.height)
        }
        let top=Path {path in
            path.move(to:p(0.22,0.08));path.addQuadCurve(to:p(0.78,0.08),control:p(0.50,0.04))
            path.addQuadCurve(to:p(0.86,0.17),control:p(0.83,0.08))
            path.addLine(to:p(0.96,0.64));path.addQuadCurve(to:p(0.89,0.77),control:p(0.98,0.76))
            path.addQuadCurve(to:p(0.11,0.77),control:p(0.50,0.82))
            path.addQuadCurve(to:p(0.04,0.64),control:p(0.02,0.76))
            path.addLine(to:p(0.14,0.17));path.addQuadCurve(to:p(0.22,0.08),control:p(0.17,0.08))
            path.closeSubpath()
        }
        let front=Path {path in
            path.move(to:p(0.04,0.64));path.addQuadCurve(to:p(0.11,0.77),control:p(0.02,0.76))
            path.addQuadCurve(to:p(0.89,0.77),control:p(0.50,0.82))
            path.addQuadCurve(to:p(0.96,0.64),control:p(0.98,0.76))
            path.addLine(to:p(0.95,0.80));path.addQuadCurve(to:p(0.87,0.90),control:p(0.97,0.88))
            path.addQuadCurve(to:p(0.13,0.90),control:p(0.50,0.95))
            path.addQuadCurve(to:p(0.05,0.80),control:p(0.03,0.88));path.closeSubpath()
        }
        ctx.fill(top.applying(CGAffineTransform(translationX:0,y:box.height*0.16)),
                 with:.color(.black.opacity(0.38)))
        ctx.fill(front,with:.linearGradient(Gradient(colors:[
            pigment(0.27,0.23,0.20),pigment(0.13,0.15,0.16)]),
            startPoint:p(0.50,0.68),endPoint:p(0.50,0.92)))
        ctx.fill(top,with:.linearGradient(Gradient(colors:[
            pigment(0.50,0.43,0.34),pigment(0.40,0.35,0.29),pigment(0.30,0.28,0.25)]),
            startPoint:p(0.22,0.08),endPoint:p(0.84,0.82)))
        ctx.stroke(top,with:.linearGradient(Gradient(colors:[
            pigment(0.74,0.64,0.49).opacity(0.43),pigment(0.17,0.18,0.18).opacity(0.85)]),
            startPoint:p(0.14,0.10),endPoint:p(0.96,0.78)),lineWidth:1.1)
        let edge=Path {path in
            path.move(to:p(0.11,0.77));path.addQuadCurve(to:p(0.89,0.77),control:p(0.50,0.82))
        }
        ctx.stroke(edge,with:.linearGradient(Gradient(colors:[
            .clear,pigment(0.68,0.56,0.42).opacity(0.50),.clear]),
            startPoint:p(0.11,0.77),endPoint:p(0.89,0.77)),lineWidth:1.4)

        // Deliberate negative space on the left; no writing or task data.
        let notebook=Path {path in
            path.move(to:p(0.61,0.24));path.addQuadCurve(to:p(0.78,0.24),control:p(0.70,0.22))
            path.addQuadCurve(to:p(0.80,0.28),control:p(0.795,0.24))
            path.addLine(to:p(0.84,0.53));path.addQuadCurve(to:p(0.81,0.57),control:p(0.85,0.57))
            path.addLine(to:p(0.60,0.58));path.addQuadCurve(to:p(0.58,0.54),control:p(0.58,0.58))
            path.addLine(to:p(0.60,0.28));path.addQuadCurve(to:p(0.61,0.24),control:p(0.60,0.24))
            path.closeSubpath()
        }
        ctx.fill(notebook.applying(CGAffineTransform(translationX:1,y:3)),with:.color(.black.opacity(0.38)))
        ctx.fill(notebook.applying(CGAffineTransform(translationX:0,y:1.5)),
                 with:.color(pigment(0.56,0.51,0.41)))
        ctx.fill(notebook,with:.linearGradient(Gradient(colors:[
            textile(0.34,0.40,0.38),textile(0.20,0.27,0.27)]),
            startPoint:p(0.60,0.24),endPoint:p(0.84,0.58)))
        ctx.stroke(notebook,with:.color(pigment(0.13,0.16,0.16).opacity(0.8)),lineWidth:0.7)
        ctx.stroke(line(p(0.625,0.25),p(0.605,0.56)),
                   with:.color(pigment(0.53,0.55,0.48).opacity(0.36)),lineWidth:1.0)
    }

    /// Faint near-glass water beads and short gravity streaks. The
    /// existing Canvas is already clipped to the true rounded aperture;
    /// neither its central image nor its actual exterior media is changed.
    private func drawRainGlass(_ glass:GraphicsContext,window:CGRect) {
        let mirrored=perspective.foregroundScale<0
        let scale=min(1,max(0.55,min(window.width,window.height)/260))
        let strength=1-tone.dim*0.55
        for mark in TrainRainGlassPolicy.marks {
            let x=window.minX+window.width*CGFloat(mark.drawingX(mirrored:mirrored))
            let y=window.minY+window.height*CGFloat(mark.y)
            let r=CGFloat(mark.radius)*scale
            let length=CGFloat(mark.length)*scale
            let drift=CGFloat(mark.drawingDrift(mirrored:mirrored))*scale
            let side:CGFloat=mirrored ? -1:1
            let trail=Path {p in
                p.move(to:CGPoint(x:x,y:y))
                p.addQuadCurve(to:CGPoint(x:x+drift,y:y+length),
                               control:CGPoint(x:x+drift*0.35,y:y+length*0.55))
            }
            glass.stroke(trail,with:.color(.black.opacity(0.24*strength)),lineWidth:1.65*scale)
            glass.stroke(trail.applying(CGAffineTransform(translationX:-side*0.55*scale,y:0)),
                         with:.linearGradient(Gradient(colors:[.white.opacity(0.32*strength),.clear]),
                            startPoint:CGPoint(x:x,y:y),endPoint:CGPoint(x:x,y:y+length)),lineWidth:0.9*scale)
            let bead=CGRect(x:x-r,y:y-r*0.8,width:r*2,height:r*1.65)
            glass.fill(Path(ellipseIn:bead),with:.color(.black.opacity(0.16*strength)))
            glass.stroke(Path(ellipseIn:bead),with:.linearGradient(Gradient(colors:[
                Color(red:0.83,green:0.92,blue:0.94).opacity(0.46*strength),.clear,.black.opacity(0.29*strength)]),
                startPoint:CGPoint(x:x-r*side,y:y-r),endPoint:CGPoint(x:x+r*side,y:y+r)),lineWidth:0.82*scale)
        }
    }

    /// One quiet reflected pool from an implied overhead reading light.
    /// Its entire drawing is clipped OUTSIDE the original rectangular
    /// media aperture, including when the interior is mirrored. No new
    /// renderer, shader, view animation or changing exterior pixels.
    private func readingLight(_ ctx:GraphicsContext,size:CGSize,window:CGRect,rim:CGFloat) {
        let full=CGRect(origin:.zero,size:size)
        var outside=Path(full)
        outside.addRect(window)
        var interior=ctx
        interior.clip(to:outside,style:FillStyle(eoFill:true))
        let center=CGPoint(x:size.width*0.965,y:min(size.height*0.90,max(size.height*0.69,window.maxY+rim*0.25)))
        let radius=max(1,min(size.width,size.height)*0.72)
        let strength=TrainReadingLampPolicy.strength(dim:tone.dim)
        let warm=Color(red:0.91,green:0.73,blue:0.48)
        // The existing seat cloth, trim and sill remain visible. The pool
        // affects only their reflected color, not the rest of the carriage.
        interior.fill(Path(full),with:.radialGradient(Gradient(stops:[
            .init(color:warm.opacity(strength),location:0),
            .init(color:warm.opacity(strength*0.66),location:0.52),
            .init(color:warm.opacity(0),location:1)
        ]),center:center,startRadius:0,endRadius:radius))
    }

    /// A seat photographed from beside its left rear quarter: separate
    /// molded shell, rounded cushion and side wing, woven fabric, soft cloth
    /// headrest, piping and armrest. Static paths, no extra media or particles.
    private func seat(_ ctx:GraphicsContext,size:CGSize,window:CGRect,portrait:Bool) {
        let w=size.width,h=size.height
        let sw=w*(portrait ? 0.31:0.25),sh=h*(portrait ? 0.39:0.52)
        let x=w-sw*0.75
        // Portrait weather proof samples stay above 0.431h, so the seat must
        // never enter them. Landscape stays to the right of the main clock.
        let y=max(h*0.46,window.maxY-sh*(portrait ? 0.40:0.44))
        func pt(_ u:CGFloat,_ v:CGFloat)->CGPoint {CGPoint(x:x+sw*u,y:y+sh*v)}

        let shell=Path {p in
            p.move(to:pt(0.01,0.27))
            p.addCurve(to:pt(0.20,0.025),control1:pt(-0.035,0.11),control2:pt(0.055,0.035))
            p.addQuadCurve(to:pt(0.78,0.015),control:pt(0.48,-0.02))
            p.addQuadCurve(to:pt(1.035,0.25),control:pt(1.005,0.035))
            p.addLine(to:pt(1.13,1.20))
            p.addLine(to:pt(-0.10,1.20))
            p.addCurve(to:pt(0.01,0.27),control1:pt(-0.09,0.74),control2:pt(0.055,0.52))
            p.closeSubpath()
        }
        ctx.fill(shell.applying(CGAffineTransform(translationX:-max(2,sw*0.037),y:sh*0.028)),
            with:.linearGradient(Gradient(colors:[.black.opacity(0.27),.black.opacity(0.63)]),
                startPoint:pt(0,0),endPoint:pt(0,1)))
        ctx.fill(shell,with:.linearGradient(Gradient(colors:[
            pigment(0.35,0.38,0.41),pigment(0.18,0.23,0.30),
            pigment(0.11,0.15,0.21),pigment(0.045,0.065,0.095)]),
            startPoint:pt(0,0),endPoint:pt(0.68,0.90)))
        ctx.stroke(shell,with:.color(.black.opacity(0.36)),lineWidth:1.3)

        let cushion=Path {p in
            p.move(to:pt(0.12,0.27))
            p.addCurve(to:pt(0.25,0.045),control1:pt(0.10,0.12),control2:pt(0.13,0.06))
            p.addQuadCurve(to:pt(0.78,0.048),control:pt(0.50,0.025))
            p.addQuadCurve(to:pt(0.94,0.27),control:pt(0.94,0.09))
            p.addLine(to:pt(1.04,1.14))
            p.addLine(to:pt(0.025,1.14))
            p.addQuadCurve(to:pt(0.12,0.27),control:pt(0.13,0.64))
            p.closeSubpath()
        }
        ctx.fill(cushion,with:.linearGradient(Gradient(colors:[
            textile(0.38,0.45,0.52),textile(0.23,0.32,0.43),
            textile(0.13,0.22,0.34),textile(0.075,0.13,0.22)]),
            startPoint:pt(0.20,0.10),endPoint:pt(0.80,0.91)))
        var fabric=ctx
        fabric.clip(to:cushion)
        // Short staggered threads, two batched paths instead of hundreds of
        // render passes or the previous long pinstripes. Stable at every size.
        var lightThreads=Path(),darkThreads=Path()
        for row in 0..<28 {
            let v=0.19+CGFloat(row)*0.036
            for column in 0..<15 {
                let u=0.065+CGFloat(column)*0.066+(row%2 == 0 ? 0:0.029)
                lightThreads.move(to:pt(u,v))
                lightThreads.addLine(to:pt(u+0.018,v+0.004))
                darkThreads.move(to:pt(u+0.025,v+0.011))
                darkThreads.addLine(to:pt(u+0.030,v+0.022))
            }
        }
        fabric.stroke(lightThreads,with:.color(textile(0.72,0.79,0.84).opacity(0.14)),style:StrokeStyle(lineWidth:0.58,lineCap:.round))
        fabric.stroke(darkThreads,with:.color(.black.opacity(0.20)),style:StrokeStyle(lineWidth:0.62,lineCap:.round))

        let sideWing=Path {p in
            p.move(to:pt(0.12,0.29))
            p.addQuadCurve(to:pt(0.23,0.23),control:pt(0.17,0.19))
            p.addCurve(to:pt(0.32,1.15),control1:pt(0.18,0.44),control2:pt(0.24,0.78))
            p.addLine(to:pt(0.025,1.15))
            p.addQuadCurve(to:pt(0.12,0.29),control:pt(0.13,0.64))
            p.closeSubpath()
        }
        fabric.fill(sideWing,with:.linearGradient(Gradient(colors:[
            textile(0.43,0.48,0.53),textile(0.25,0.33,0.43),textile(0.10,0.16,0.25)]),
            startPoint:pt(0.10,0.44),endPoint:pt(0.34,0.48)))
        let seam=Path {p in
            p.move(to:pt(0.23,0.25))
            p.addCurve(to:pt(0.32,1.14),control1:pt(0.18,0.47),control2:pt(0.25,0.73))
        }
        fabric.stroke(seam,with:.color(.black.opacity(0.42)),style:StrokeStyle(lineWidth:1.8,lineCap:.round))
        fabric.stroke(seam.applying(CGAffineTransform(translationX:-1.6,y:0)),
            with:.color(textile(0.72,0.78,0.82).opacity(0.40)),style:StrokeStyle(lineWidth:0.7,lineCap:.round,dash:[2.0,2.8]))
        let farWing=Path {p in
            p.move(to:pt(0.84,0.25))
            p.addQuadCurve(to:pt(0.78,0.50),control:pt(0.76,0.35))
            p.addLine(to:pt(0.91,1.14))
            p.addLine(to:pt(1.04,1.14))
            p.addQuadCurve(to:pt(0.84,0.25),control:pt(0.97,0.47))
            p.closeSubpath()
        }
        fabric.fill(farWing,with:.linearGradient(Gradient(colors:[textile(0.12,0.18,0.27),textile(0.27,0.34,0.43)]),
            startPoint:pt(0.81,0.50),endPoint:pt(1.06,0.50)))
        ctx.stroke(cushion,with:.linearGradient(Gradient(colors:[.white.opacity(0.24),.clear,.black.opacity(0.34)]),
            startPoint:pt(0.15,0.05),endPoint:pt(0.80,0.95)),lineWidth:0.85)

        // A separate padded headrest with its own contact shadow, curved cloth
        // hem and faint folding highlights; the cushion beneath stays visible.
        let headrest=Path {p in
            p.move(to:pt(0.24,0.052))
            p.addQuadCurve(to:pt(0.73,0.058),control:pt(0.51,0.026))
            p.addQuadCurve(to:pt(0.84,0.19),control:pt(0.83,0.083))
            p.addQuadCurve(to:pt(0.77,0.32),control:pt(0.85,0.28))
            p.addQuadCurve(to:pt(0.24,0.31),control:pt(0.49,0.35))
            p.addQuadCurve(to:pt(0.18,0.19),control:pt(0.17,0.28))
            p.addQuadCurve(to:pt(0.24,0.052),control:pt(0.17,0.092))
            p.closeSubpath()
        }
        ctx.fill(headrest.applying(CGAffineTransform(translationX:sw*0.012,y:sh*0.018)),
            with:.color(.black.opacity(0.38)))
        ctx.fill(headrest,with:.linearGradient(Gradient(colors:[
            textile(0.78,0.76,0.70),textile(0.59,0.63,0.64),
            textile(0.38,0.45,0.51),textile(0.23,0.31,0.39)]),
            startPoint:pt(0.30,0.055),endPoint:pt(0.80,0.32)))
        ctx.stroke(headrest,with:.linearGradient(Gradient(colors:[.white.opacity(0.32),.clear,.black.opacity(0.31)]),
            startPoint:pt(0.24,0.05),endPoint:pt(0.75,0.31)),lineWidth:0.9)
        let clothHem=Path {p in
            p.move(to:pt(0.21,0.255))
            p.addQuadCurve(to:pt(0.79,0.262),control:pt(0.49,0.306))
        }
        ctx.stroke(clothHem,with:.color(.black.opacity(0.17)),lineWidth:1.2)
        ctx.stroke(clothHem.applying(CGAffineTransform(translationX:0,y:-1.4)),
            with:.color(.white.opacity(0.23)),lineWidth:0.55)
        let fold=Path {p in
            p.move(to:pt(0.265,0.075))
            p.addQuadCurve(to:pt(0.235,0.24),control:pt(0.21,0.15))
        }
        ctx.stroke(fold,with:.color(.white.opacity(0.15)),lineWidth:0.9)

        // A curved armrest projects toward the viewer, with a rounded top
        // and a darker underside instead of a flat horizontal capsule.
        let arm=Path {p in
            p.move(to:pt(-0.20,0.73))
            p.addQuadCurve(to:pt(-0.10,0.69),control:pt(-0.21,0.69))
            p.addLine(to:pt(0.36,0.66))
            p.addQuadCurve(to:pt(0.48,0.72),control:pt(0.48,0.66))
            p.addQuadCurve(to:pt(0.33,0.81),control:pt(0.47,0.79))
            p.addLine(to:pt(-0.13,0.84))
            p.addQuadCurve(to:pt(-0.20,0.73),control:pt(-0.235,0.82))
            p.closeSubpath()
        }
        ctx.fill(arm.applying(CGAffineTransform(translationX:0,y:sh*0.018)),with:.color(.black.opacity(0.54)))
        ctx.fill(arm,with:.linearGradient(Gradient(colors:[
            pigment(0.45,0.43,0.40),pigment(0.28,0.31,0.34),
            pigment(0.13,0.17,0.22),pigment(0.075,0.09,0.12)]),
            startPoint:pt(-0.05,0.69),endPoint:pt(0.12,0.84)))
        ctx.stroke(arm,with:.color(.black.opacity(0.28)),lineWidth:0.8)
    }
}
