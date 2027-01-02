import SwiftUI
#if DEBUG
import OSLog
#endif
import UIKit
import ImageIO
#if DEBUG && targetEnvironment(simulator)
import Vision

/// Only the existing ordinary portrait fixture mounts this probe. A fresh
/// screenshot pair must belong to the same visible Text, absolute deadline
/// and real seconds; background/weather receipts remain independent.
@MainActor final class FocusClockFrameSmoke {
    static let shared=FocusClockFrameSmoke()
    static var requested:Bool {
        ProcessInfo.processInfo.arguments.contains("--standalone-rain-portrait-token")
    }
    private struct Mount {
        let id:UUID
        let owner:ObjectIdentifier
        let session:FocusSession
        let rect:CGRect
        let pixels:CGSize
        var samples:[Int]
    }
    private var mount:Mount?
    private var locked=false
    private var invalid=false
    private(set) var recognizedPair:String?

    private func close(_ a:CGRect,_ b:CGRect)->Bool {
        abs(a.minX-b.minX)<0.004 && abs(a.minY-b.minY)<0.004 &&
            abs(a.width-b.width)<0.004 && abs(a.height-b.height)<0.004
    }
    func observe(id:UUID,view:UIView?,session:FocusSession,seconds:Int,label:String) {
        guard let view,let window=view.window,window.isKeyWindow,!window.isHidden,
              window.windowScene?.activationState == .foregroundActive,
              window.rootViewController?.presentedViewController==nil,
              session.isRunning,session.isStudyPhase,session.mode != .stopwatch,
              let deadline=session.deadline,deadline>Date.now,
              seconds>0,seconds<3600,label==JourneyClockLabel.format(seconds:seconds),
              abs(session.displaySeconds(at:.now)-seconds)<=1,
              window.bounds.width>0,window.bounds.height>window.bounds.width else {
            if mount?.id==id {if locked {invalid=true};mount=nil}
            return
        }
        let actual=view.convert(view.bounds,to:window)
        guard window.bounds.contains(actual),actual.width>20,actual.height>20 else {
            if mount?.id==id {if locked {invalid=true};mount=nil}
            return
        }
        let rect=CGRect(x:(actual.minX-window.bounds.minX)/window.bounds.width,
                        y:(actual.minY-window.bounds.minY)/window.bounds.height,
                        width:actual.width/window.bounds.width,height:actual.height/window.bounds.height)
        let scale=window.traitCollection.displayScale
        guard scale.isFinite,scale>0 else {
            if mount?.id==id {if locked {invalid=true};mount=nil}
            return
        }
        let pixels=CGSize(width:window.bounds.width*scale,height:window.bounds.height*scale)
        let owner=ObjectIdentifier(window)
        if var previous=mount,previous.id==id,previous.owner==owner,previous.session==session,
           previous.pixels==pixels,close(previous.rect,rect) {
            if previous.samples.last==seconds {return}
            guard let last=previous.samples.last,last>seconds,previous.samples.count<260 else {
                if locked {invalid=true};mount=nil;return
            }
            previous.samples.append(seconds);mount=previous
        } else {
            if locked {invalid=true;return}
            mount=Mount(id:id,owner:owner,session:session,rect:rect,pixels:pixels,samples:[seconds])
        }
    }
    func ready()->Bool {
        guard !invalid,let mount,JourneyClockLabel.hasAdjacentCountdownSamples(mount.samples) else {return false}
        locked=true
        return true
    }
    var retained:Bool {locked && !invalid && mount != nil}
    var diagnostic:String {
        guard let mount else {return "locked=\(locked) invalid=\(invalid) mount=none recognized=\(recognizedPair ?? "unavailable")"}
        return "locked=\(locked) invalid=\(invalid) samples=\(mount.samples.count) first=\(mount.samples.first ?? 0) last=\(mount.samples.last ?? 0) rect=\(mount.rect) pixels=\(mount.pixels) recognized=\(recognizedPair ?? "unavailable")"
    }

    /// The files are byte-for-byte copies of the real host screenshots.
    /// Vision looks only inside the actual native text bounds. A cropped,
    /// missing, overlapping or unrecognizable value fails closed.
    nonisolated fileprivate static func recognize(_ file:URL,rect:CGRect,pixels:CGSize,verticalPadding:CGFloat=0.008)->String? {
        guard let source=CGImageSourceCreateWithURL(file as CFURL,nil),
              let image=CGImageSourceCreateImageAtIndex(source,0,nil),
              abs(CGFloat(image.width)-pixels.width)<=1,
              abs(CGFloat(image.height)-pixels.height)<=1 else {return nil}
        let region=rect.insetBy(dx:-0.008,dy:-verticalPadding)
            .intersection(CGRect(x:0,y:0,width:1,height:1))
        guard !region.isNull,!region.isEmpty else {return nil}
        let request=VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection=false
        request.recognitionLanguages=["en-US"]
        request.regionOfInterest=CGRect(x:region.minX,y:1-region.maxY,width:region.width,height:region.height)
        do {try VNImageRequestHandler(cgImage:image,options:[:]).perform([request])}
        catch {return nil}
        guard let recognized=request.results,recognized.count==1,
              let candidate=recognized.first?.topCandidates(1).first else {return nil}
        return candidate.string.trimmingCharacters(in:.whitespacesAndNewlines)
    }
    /// Elapsed uses the very same native normalized Text region and
    /// byte-for-byte original PNG. Crop its exact pixels in memory before
    /// Vision, rather than asking full-screen OCR to infer context beyond
    /// that region. No rescale, enhancement or text correction; the
    /// separate countdown pair is unchanged. Exactly two raw fragments
    /// are allowed only by the strict same-line, observed-label contract.
    nonisolated fileprivate static func recognizeElapsedCrop(_ file:URL,rect:CGRect,pixels:CGSize,observed:Set<String>)->(label:String?,detail:String) {
        guard let source=CGImageSourceCreateWithURL(file as CFURL,nil),
              let image=CGImageSourceCreateImageAtIndex(source,0,nil),
              abs(CGFloat(image.width)-pixels.width)<=1,
              abs(CGFloat(image.height)-pixels.height)<=1 else {return (nil,"original-dimensions-unavailable")}
        let region=rect.insetBy(dx:-0.008,dy:0).intersection(CGRect(x:0,y:0,width:1,height:1))
        guard !region.isNull,!region.isEmpty else {return (nil,"native-region-unavailable")}
        let width=CGFloat(image.width),height=CGFloat(image.height)
        let pixelRegion=CGRect(x:region.minX*width,y:region.minY*height,
                               width:region.width*width,height:region.height*height).integral
            .intersection(CGRect(x:0,y:0,width:width,height:height))
        guard !pixelRegion.isNull,!pixelRegion.isEmpty,
              let crop=image.cropping(to:pixelRegion) else {return (nil,"native-pixel-crop-unavailable")}
        // The real elapsed screenshot crop is a single short numeric clock,
        // not prose. Use Vision's character-detection recognition path for
        // this one fixed request; never choose a best-of recognition result.
        // The original full countdown pair still uses its accurate path.
        let request=VNRecognizeTextRequest()
        request.recognitionLevel = .fast
        request.usesLanguageCorrection=false
        request.recognitionLanguages=["en-US"]
        let cropDetail="native-crop=\(pixelRegion) pixels=\(crop.width)x\(crop.height) recognition=fast"
        do {try VNImageRequestHandler(cgImage:crop,options:[:]).perform([request])}
        catch {return (nil,cropDetail+" native-crop-vision-error")}
        let count=request.results?.count ?? 0
        guard let recognized=request.results else {return (nil,cropDetail+" native-crop-observations=0")}
        if count==1,let candidate=recognized.first?.topCandidates(1).first {
            return (candidate.string.trimmingCharacters(in:.whitespacesAndNewlines),cropDetail+" native-crop-observations=1")
        }
        guard count==2 else {return (nil,cropDetail+" native-crop-observations=\(count)")}
        let w=Double(crop.width),h=Double(crop.height)
        let fragments=recognized.compactMap {item -> (text:String,rect:ElapsedOCRPixelRect)? in
            guard let candidate=item.topCandidates(1).first else {return nil}
            let box=item.boundingBox
            return (candidate.string,ElapsedOCRPixelRect(x:Double(box.minX)*w,y:Double(box.minY)*h,
                                                         width:Double(box.width)*w,height:Double(box.height)*h))
        }
        let geometry=fragments.map {fragment in
            let safe=fragment.text.utf8.count<6 && fragment.text.utf8.allSatisfy({(48...57).contains($0) || $0==58})
                ? fragment.text:"non-clock"
            return "\(safe)@\(fragment.rect)"
        }.joined(separator:", ")
        let joined=JourneyClockLabel.matchesElapsedFragments(fragments,canvas:ElapsedOCRPixelRect(x:0,y:0,width:w,height:h),observed:observed)
        return (joined,cropDetail+" native-crop-observations=2 fragments=[\(geometry)] joined=\(joined != nil)")
    }
    func verify(first:URL,second:URL) async ->Bool {
        guard retained,let original=mount else {return false}
        let rect=original.rect,pixels=original.pixels
        let recognized=await Task.detached(priority:.utility) {
            (Self.recognize(first,rect:rect,pixels:pixels),
             Self.recognize(second,rect:rect,pixels:pixels))
        }.value
        recognizedPair="\(recognized.0 ?? "none") → \(recognized.1 ?? "none")"
        guard !Task.isCancelled,retained,let current=mount,
              current.id==original.id,current.owner==original.owner,
              current.session==original.session,close(current.rect,original.rect),
              let firstLabel=recognized.0,let secondLabel=recognized.1,
              JourneyClockLabel.matchesCapturedCountdown(first:firstLabel,second:secondLabel,samples:original.samples) else {
            Logger(subsystem:"com.focushaven.study",category:"RainOrientationSmoke")
                .error("actual atomic clock frame rejected: first=\(recognized.0 ?? "none",privacy:.public) second=\(recognized.1 ?? "none",privacy:.public)")
            return false
        }
        Logger(subsystem:"com.focushaven.study",category:"RainOrientationSmoke")
            .notice("actual mounted complete clock pair \(firstLabel,privacy:.public) → \(secondLabel,privacy:.public), same deadline and native text")
        return true
    }
}

/// Separate from the original descending-clock pair, archived before the
/// host requests this optional perspective. Native controls/actions and
/// text bounds come from the actual displayed SwiftUI clock.
@MainActor final class FocusElapsedPerspectiveNativeSmoke {
    static let shared=FocusElapsedPerspectiveNativeSmoke()
    static var requested:Bool {FocusClockFrameSmoke.requested}
    private struct Control {
        let displayed:FocusElapsedPerspective
        let elapsed:Bool
        weak var view:UIView?
        let action:@MainActor ()->Bool
    }
    private struct Readout {
        let session:FocusSession
        let owner:ObjectIdentifier
        let rect:CGRect
        let pixels:CGSize
        weak var view:UIView?
        var labels:Set<String>
    }
    private var controls:[UUID:Control]=[:]
    private var readouts:[UUID:Readout]=[:]
    func control(id:UUID,view:UIView?,displayed:FocusElapsedPerspective,elapsed:Bool,
                 action:@escaping @MainActor ()->Bool) {
        controls[id]=view.map{Control(displayed:displayed,elapsed:elapsed,view:$0,action:action)}
    }
    func action(session:FocusSession,elapsed:Bool)->(@MainActor ()->Bool)? {
        guard controls.count==1,let mounted=controls.values.first,
              mounted.displayed.session==session,mounted.elapsed==elapsed,
              let view=mounted.view,let window=view.window,
              window.rootViewController?.presentedViewController==nil,
              NativeSmokeScrollVisibility.visible(view) else {return nil}
        return mounted.action
    }
    func readout(id:UUID,view:UIView?,session:FocusSession,seconds:Int,text:String) {
        guard let view,let window=view.window,window.isKeyWindow,!window.isHidden,
              window.windowScene?.activationState == .foregroundActive,
              window.rootViewController?.presentedViewController==nil,
              let projected=FocusElapsedPerspective(session:session,at:.now)?.seconds(current:session,at:.now),
              abs(projected-seconds)<=1,text==JourneyClockLabel.format(seconds:seconds),
              window.bounds.width>0,window.bounds.height>window.bounds.width else {
            readouts[id]=nil;return
        }
        let geometry=view.convert(view.bounds,to:window)
        let scale=window.traitCollection.displayScale
        guard scale.isFinite,scale>0,window.bounds.contains(geometry),
              geometry.width>20,geometry.height>20 else {readouts[id]=nil;return}
        let rect=CGRect(x:(geometry.minX-window.bounds.minX)/window.bounds.width,
                        y:(geometry.minY-window.bounds.minY)/window.bounds.height,
                        width:geometry.width/window.bounds.width,height:geometry.height/window.bounds.height)
        let pixels=CGSize(width:window.bounds.width*scale,height:window.bounds.height*scale)
        let owner=ObjectIdentifier(window)
        if var original=readouts[id],original.owner==owner,original.session==session,
           original.rect==rect,original.pixels==pixels {
            original.labels.insert(text);readouts[id]=original
        } else {
            readouts[id]=Readout(session:session,owner:owner,rect:rect,pixels:pixels,view:view,labels:[text])
        }
    }
    func ready(session:FocusSession)->Bool {
        guard action(session:session,elapsed:true) != nil,readouts.count==1,
              let actual=readouts.values.first,actual.session==session,actual.labels.count>=2,
              let view=actual.view,NativeSmokeScrollVisibility.visible(view) else {return false}
        return true
    }
    func restored(session:FocusSession)->Bool {
        action(session:session,elapsed:false) != nil && readouts.isEmpty
    }
    private(set) var verificationDetail="not-attempted"
    var diagnostic:String {
        let actual=readouts.values.first
        return "controls=\(controls.count) readouts=\(readouts.count) actualLabels=\(actual?.labels.sorted() ?? []) bounds=\(String(describing:actual?.rect)) pixels=\(String(describing:actual?.pixels)) verification=\(verificationDetail)"
    }
    func verify(file:URL,session:FocusSession) async->Bool {
        guard ready(session:session),let entry=readouts.first else {
            verificationDetail="actual-visible-readout-missing";return false
        }
        let id=entry.key,original=entry.value,rect=original.rect,pixels=original.pixels
        let observed=original.labels
        // Read only the actual Text's vertical bounds from the original
        // pixel crop. The existing countdown pair is unchanged.
        let recognition=await Task.detached(priority:.utility) {
            FocusClockFrameSmoke.recognizeElapsedCrop(file,rect:rect,pixels:pixels,observed:observed)
        }.value
        let label=recognition.label
        let current=readouts[id]
        let sameOwner=current?.owner==original.owner
        let sameRect=current?.rect==rect
        let samePixels=current?.pixels==pixels
        let matching=label.map{original.labels.contains($0)} ?? false
        // Do not log anything Vision misrecognizes as unrelated text.
        let numeric=label.map{value in
            !value.isEmpty && value.allSatisfy{$0.isNumber || $0==":"} ? value:"non-numeric"
        } ?? "none-or-multiple"
        verificationDetail="\(recognition.detail) recognized=\(numeric) observed=\(original.labels.sorted()) ownerSame=\(sameOwner) rectSame=\(sameRect) pixelsSame=\(samePixels) matching=\(matching)"
        guard !Task.isCancelled,ready(session:session),sameOwner,sameRect,samePixels,matching else {return false}
        return true
    }
}
#endif

#if DEBUG
/// One existing real train-portrait process verifies photo-only mount and
/// restoration of the actual animated weather tree, without a second launch.
@MainActor final class StillScenePreviewEvidence {
    static let shared=StillScenePreviewEvidence()
    private var phase=0
    func begin() {phase = -1}
    func observeQuiet() {
        guard phase == -1 else {return}
        phase=0
        Logger(subsystem:"com.focushaven.study",category:"RainOrientationSmoke")
            .notice("train window three-way chooser mounted actual quiet black scene")
    }
    func expectStill() {if phase == 0 {phase=1}}
    func expectDynamic() {if phase == 2 {phase=3}}
    func observe(staticOnly:Bool,weatherPlaying:Bool) {
        let log=Logger(subsystem:"com.focushaven.study",category:"RainOrientationSmoke")
        if phase == 1,staticOnly,!weatherPlaying {
            phase=2
            log.notice("train still actual native photo aperture mounted without weather timeline")
        } else if phase == 3,!staticOnly,weatherPlaying {
            phase=4
            log.notice("train still restored actual dynamic photo weather branch")
        }
    }
    func wait(for expected:Int) async -> Bool {
        for _ in 0..<100 {
            if phase == expected {return true}
            do {try await Task.sleep(for:.milliseconds(200))} catch {return false}
        }
        return false
    }
}
#endif

enum PhotographicRainLight: String,CaseIterable,Identifiable {
    case overcast,daylight,night
    var id:Self {self}
    var title:String {switch self {case .overcast:"阴雨";case .daylight:"原片";case .night:"夜色"}}
    var tint:Color {switch self {case .overcast:Color(red:0.91,green:1,blue:0.98);case .daylight:.white;case .night:Color(red:0.67,green:0.80,blue:1)}}
    var fallbackBrightness:Double {self == .night ? -0.12 : (self == .overcast ? -0.02:0)}
    @ViewBuilder var videoOverlay:some View {
        switch self {
        case .daylight: Color.clear
        case .overcast: Color(red:0.03,green:0.11,blue:0.12).opacity(0.055)
        case .night:
            ZStack {
                Color(red:0.03,green:0.08,blue:0.24).opacity(0.21).blendMode(.multiply)
                Color.black.opacity(0.27)
            }
        }
    }
}

/// Cinematic photography with original real-time optical weather layers.
/// Only lightweight optical Canvas paths animate over the real image; baked
/// photographs preserve detail, and Reduce Motion/low-power are respected.
struct PhotographicSceneRenderer: View {
    let scene: AmbientScene
    var animate = true
    var highDefinition = false
    var forcedEfficient = false
    var directionAwareRain = false
    var staticOnly = false
    var fitSource = false
    var completeFramedRainPortrait=false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    @Environment(\.displayScale) private var displayScale
    #if DEBUG
    @Environment(\.trainApertureEvidence) private var trainApertureEvidence
    @Environment(\.trainGlanceExterior) private var trainGlanceExterior
    @Environment(\.trainCabinPhotoOwner) private var trainCabinPhotoOwner
    @State private var debugCabinPhotoID=UUID()
    private var tracksCabinPhoto:Bool {
        let args=ProcessInfo.processInfo.arguments
        return args.contains("--cabin-tone-token") || args.contains("--preview-train-window") ||
            (trainGlanceExterior && (args.contains("--preview-pause-cabin") || args.contains("--preview-window-glance") || args.contains("--preview-route-ticket") || args.contains("--day-trace-token") || args.contains("--mixer-audition-token") || args.contains("--completion-task-token")))
    }
    @Environment(\.snowBedroomAperture) private var snowBedroomAperture
    #if targetEnvironment(simulator)
    @Environment(\.nightSleeperAperture) private var nightSleeperAperture
    #endif
    @State private var debugSnowPhotoID=UUID()
    private func bedroomPhotoMount(name:String,size:CGSize,decoded:Bool)->SnowBedroomSmoke.Photo? {
        guard scene == .snow,staticOnly,decoded,name=="photo-snow-landscape",let expected=snowBedroomAperture,
              abs(size.width-expected.width)<1.5,abs(size.height-expected.height)<1.5 else {return nil}
        return SnowBedroomSmoke.Photo(name:name,size:size)
    }
    private func requiresOpticalPortrait(size:CGSize)->Bool {
        completeFramedRainPortrait &&
            RainViewportMediaPolicy.completePortraitPhoto(width:Double(size.width),height:Double(size.height),
                sourceAspect:9.0/16.0) != nil
    }
    private func cabinPhotoMount(ready:Bool,name:String,size:CGSize,image:UIImage?)->CabinToneSmoke.PhotoMount? {
        guard ready,let owner=trainCabinPhotoOwner,let expected=trainApertureEvidence,
              abs(size.width-expected.width)<1.5,abs(size.height-expected.height)<1.5 else {return nil}
        return CabinToneSmoke.PhotoMount(cabin:owner,name:name,light:light.rawValue,size:size,staticOnly:staticOnly,
            requiresOpticalPortrait:requiresOpticalPortrait(size:size),image:image.map{ObjectIdentifier($0)})
    }
    @ViewBuilder private func opticalProbe(_ part:CabinToneSmoke.OpticalPart,active:Bool,image:UIImage?)->some View {
        if active,tracksCabinPhoto,let cabin=trainCabinPhotoOwner,let image {
            let aspect=Double(image.size.width/image.size.height)
            NativeControlMountProbe(minimum:1) {id,view in
                CabinToneSmoke.shared.optical(part,id:id,cabin:cabin,photo:debugCabinPhotoID,
                    image:ObjectIdentifier(image),sourceAspect:aspect,view:view)
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
    }
    #endif
    @AppStorage("appearance.economyRendering") private var economy = false
    @AppStorage("rain.intensity") private var intensity = 1
    @AppStorage("appearance.rainLighting") private var lightKey=PhotographicRainLight.overcast.rawValue
    private var light:PhotographicRainLight {PhotographicRainLight(rawValue:lightKey) ?? .overcast}
    @State private var lowPower=ProcessInfo.processInfo.isLowPowerModeEnabled

    private func opticalPortrait(size:CGSize,name:String,preferred:UIImage?)->RainViewportMediaPolicy.OpticalPortrait? {
        guard completeFramedRainPortrait,scene == .rain,highDefinition,
              name=="photo-hd-rain-portrait",let picture=preferred,picture.size.height>0 else {return nil}
        return RainViewportMediaPolicy.completePortraitPhoto(width:Double(size.width),height:Double(size.height),
            sourceAspect:Double(picture.size.width/picture.size.height))
    }

    var body: some View {
        GeometryReader { geometry in
            let size=geometry.size
            let portrait=RainViewportMediaPolicy.isPortrait(width:Double(size.width),height:Double(size.height))
            let playing = !staticOnly && animate && !reduceMotion && phase == .active
            let efficient=lowPower || economy || forcedEfficient
            let maxPixel=PhotoDecodePolicy.cacheMaxPixel(width:Double(size.width),height:Double(size.height),scale:Double(displayScale),efficient:efficient)
            let kind=portrait ? "portrait":"landscape"
            let ordinaryName="photo-\(scene.rawValue)-\(kind)"
            let name=highDefinition ? "photo-hd-\(scene.rawValue)-\(kind)":ordinaryName
            let preferred=PhotoBackplateCache.image(named:name,maxPixel:maxPixel)
            let decoded=preferred ?? PhotoBackplateCache.image(named:ordinaryName,maxPixel:maxPixel)
            // Actual decoded original proportions, not the device aspect or
            // a guessed source. The old full outer cabin frame stays put.
            let optical=opticalPortrait(size:size,name:name,preferred:preferred)
            let pictureSize=optical.map{CGSize(width:CGFloat($0.width),height:CGFloat($0.height))} ?? size
            #if DEBUG
            // The same native branch powers the original log marker and the
            // independent real capture receipt. No fixture renderer or mock.
            let portraitWeatherReady=directionAwareRain && scene == .rain && highDefinition && portrait && playing &&
                name=="photo-hd-rain-portrait" && preferred != nil && size.width>0 && size.height>size.width
            #endif
            ZStack {
                if optical != nil {
                    // The two narrow portions of the old physical frame
                    // become a quiet recessed inner gasket, not duplicated,
                    // stretched or invented rain pixels.
                    LinearGradient(colors:[Color(red:0.12,green:0.14,blue:0.14),
                                           Color(red:0.055,green:0.07,blue:0.075),
                                           Color(red:0.095,green:0.11,blue:0.115)],
                                   startPoint:.leading,endPoint:.trailing)
                }
                if let picture=decoded {
                    // Use proportional fit with a subdued forest-colored surround
                    // if filling an unusually narrow or square viewport would
                    // discard over 30% of the native photograph.
                    let fill = optical == nil && !fitSource && (!directionAwareRain || RainViewportMediaPolicy.fillsWithoutHeavyCrop(
                        width:Double(size.width),height:Double(size.height),sourceAspect:Double(picture.size.width/picture.size.height)))
                    Image(uiImage:picture).resizable().aspectRatio(contentMode:fill ? .fill:.fit)
                        .colorMultiply(scene == .rain ? light.tint:.white)
                        .brightness(scene == .rain ? light.fallbackBrightness:0)
                        .frame(width:pictureSize.width,height:pictureSize.height)
                        .background(Color(red:0.035,green:0.085,blue:0.065)).clipped()
                        #if DEBUG
                        .background {opticalProbe(.image,active:optical != nil,image:preferred)}
                        #endif
                        #if DEBUG && targetEnvironment(simulator)
                        .background {
                            if SleepNightSleeperSmoke.requested,nightSleeperAperture != nil,portraitWeatherReady {
                                NativeControlMountProbe(minimum:1) {id,view in
                                    SleepNightSleeperSmoke.shared.photo(id:id,view:view,name:preferred != nil ? name:ordinaryName,
                                        image:ObjectIdentifier(picture),aspect:Double(picture.size.width/picture.size.height))
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                            if SleepFinalDimPreviewSmoke.requested {
                                NativeControlMountProbe(minimum:1) {id,view in
                                    SleepFinalDimPreviewSmoke.shared.photo(id:id,view:view,scene:scene,
                                        source:preferred != nil ? name:ordinaryName,image:ObjectIdentifier(picture))
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                            if SleepDirectClosedStartSmoke.requested,staticOnly {
                                NativeControlMountProbe(minimum:1) {id,view in
                                    SleepDirectClosedStartSmoke.shared.photo(id:id,view:view,
                                        source:preferred != nil ? name:ordinaryName,image:ObjectIdentifier(picture))
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        .background {
                            if ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom"),
                               economy,scene == .snow,snowBedroomAperture==nil,!staticOnly {
                                NativeControlMountProbe(minimum:1) {id,view in
                                    SnowBedroomSmoke.shared.observeEconomyPhoto(id:id,view:view,
                                        name:preferred != nil ? name:ordinaryName)
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        #endif
                } else {
                    // Keep the app usable even if an installation has a missing resource.
                    fallback
                }
                if !staticOnly {
                TimelineView(.animation(minimumInterval:efficient ? 1.0/15:1.0/30,paused:!playing)) { timeline in
                    let t=playing ? timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy:3600):0
                    Canvas { ctx, canvas in
                        guard canvas.width>0,canvas.height>0 else { return }
                        switch scene {
                        case .rain: rain(ctx,canvas,t,efficient)
                        case .window: waterOnGlass(ctx,canvas,t,efficient)
                        case .snow: snowfall(ctx,canvas,t,efficient)
                        case .ocean: shimmer(ctx,canvas,t,creek:false,efficient)
                        case .creek: shimmer(ctx,canvas,t,creek:true,efficient)
                        case .fireplace: firelight(ctx,canvas,t,efficient)
                        }
                    }.frame(width:pictureSize.width,height:pictureSize.height).clipped()
                    #if DEBUG
                    .background {opticalProbe(.weather,active:optical != nil,image:preferred)}
                    #endif
                }
                }
                // Layered ambient lighting and readable text without flattening the whole image.
                LinearGradient(colors:[.black.opacity(0.20),.clear,.black.opacity(0.41)],startPoint:.top,endPoint:.bottom)
                RadialGradient(colors:[.clear,.black.opacity(0.22)],center:.center,startRadius:min(size.width,size.height)*0.22,endRadius:max(size.width,size.height)*0.70)
            }.frame(width:size.width,height:size.height).clipped()
            #if DEBUG
            .background {opticalProbe(.outer,active:optical != nil,image:preferred)}
            .onChange(of:bedroomPhotoMount(name:name,size:size,decoded:decoded != nil),initial:true) {_,value in
                if ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") {
                    SnowBedroomSmoke.shared.observePhoto(id:debugSnowPhotoID,value:value)
                }
            }
            .onDisappear {
                if ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") {
                    SnowBedroomSmoke.shared.observePhoto(id:debugSnowPhotoID,value:nil)
                }
            }
            .onChange(of:cabinPhotoMount(ready:portraitWeatherReady || (staticOnly && scene == .rain && portrait && name=="photo-hd-rain-portrait" && preferred != nil),name:name,size:size,image:preferred),initial:true) {_,value in
                if tracksCabinPhoto {
                    CabinToneSmoke.shared.observePhoto(id:debugCabinPhotoID,value:value)
                }
            }
            .onDisappear {
                if tracksCabinPhoto {
                    CabinToneSmoke.shared.observePhoto(id:debugCabinPhotoID,value:nil)
                }
            }
            .onChange(of:staticOnly ? 1:(playing ? 2:0),initial:true) { _, _ in
                guard ProcessInfo.processInfo.arguments.contains("--still-scene-token"),
                      scene == .rain,portrait,decoded != nil,
                      let expected=trainApertureEvidence,
                      abs(size.width-expected.width)<1.5,abs(size.height-expected.height)<1.5 else {return}
                StillScenePreviewEvidence.shared.observe(staticOnly:staticOnly,weatherPlaying:playing)
            }
            .onChange(of:portraitWeatherReady,initial:true) { _, ready in
                if ready && ProcessInfo.processInfo.arguments.contains("--preview-rain-portrait") &&
                    !(ProcessInfo.processInfo.arguments.contains("--preview-train-window") && requiresOpticalPortrait(size:size)) {
                    Logger(subsystem:"com.focushaven.study",category:"RainOrientationSmoke")
                        .notice("rain portrait native photo and weather branch mounted")
                }
            }
            #if targetEnvironment(simulator)
            .task(id:portraitWeatherReady ? size:.zero) {
                guard portraitWeatherReady,trainApertureEvidence==nil,
                      ProcessInfo.processInfo.arguments.contains("--standalone-rain-portrait-token") else {return}
                await acknowledgeStandalonePortrait()
            }
            #endif
            #endif
        }
        .onAppear {
            #if DEBUG
            if scene == .rain && highDefinition && Bundle.main.url(forResource:"photo-hd-rain-portrait",withExtension:"jpg") != nil {
                Logger(subsystem:"com.focushaven.study",category:"HDSceneSmoke").notice("HD fog photo rendered")
            }
            #endif
        }
        .onReceive(NotificationCenter.default.publisher(for:.NSProcessInfoPowerStateDidChange)) { _ in
            lowPower=ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .accessibilityHidden(true).allowsHitTesting(false)
    }

    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func standaloneNativePortrait()->Bool {
        let defaults=UserDefaults.standard
        guard defaults.string(forKey:"workspace.mode")=="focus",
              defaults.string(forKey:"scene.v1")=="rain",
              !defaults.bool(forKey:"focus.quietWindow"),!defaults.bool(forKey:"focus.stillScene"),
              !defaults.bool(forKey:"appearance.trainJourney"),
              !defaults.bool(forKey:"rain.useVideo"),!defaults.bool(forKey:"rain.useBilibili"),
              defaults.bool(forKey:"rain.bundledVideo"),defaults.bool(forKey:"appearance.photoScenes"),
              let scene=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                .first(where:{$0.activationState == .foregroundActive}),
              scene.effectiveGeometry.interfaceOrientation.isPortrait,
              let window=scene.windows.first(where:{$0.isKeyWindow && $0.rootViewController?.presentedViewController==nil}) else {return false}
        return window.bounds.height>window.bounds.width
    }
    @MainActor private func acknowledgeStandalonePortrait() async {
        guard let bridge=PureControlsCaptureBridge(argument:"--standalone-rain-portrait-token",
                                                    directoryPrefix:"rain-portrait-") else {return}
        let category="RainOrientationSmoke"
        // The task belongs to the actual decoded, animated native geometry;
        // loss of the branch/size cancels it. Never accept a new mount using
        // a previous mount's screenshots, even within the same process.
        let clock=FocusClockFrameSmoke.shared
        guard await bridge.wait(seconds:25,condition:{self.standaloneNativePortrait() && clock.ready()}),
              !bridge.received("portrait-ready"),bridge.publish("clock-ready"),bridge.publish("portrait-ready"),
              await bridge.wait(seconds:210,condition:{
                  if bridge.received("failure") {return false}
                  if bridge.received("portrait-retry-request"),!bridge.received("portrait-retry-ready") {
                      guard !Task.isCancelled,standaloneNativePortrait(),clock.retained,
                            bridge.publish("portrait-retry-ready") else {
                          bridge.fail("standalone portrait retry lost actual original mount",category:category);return false
                      }
                  }
                  return bridge.received("portrait-pair-captured")
              }),
              !Task.isCancelled,standaloneNativePortrait(),clock.retained else {
            let detail="cancelled=\(Task.isCancelled) native=\(standaloneNativePortrait()) ready=\(bridge.received("portrait-ready")) pair=\(bridge.received("portrait-pair-captured")) clock=\(clock.diagnostic)"
            bridge.fail("standalone native portrait mount or captured pair changed: "+detail,category:category);return
        }
        let captures=bridge.standaloneClockCaptureURLs
        defer {
            try? FileManager.default.removeItem(at:captures.0)
            try? FileManager.default.removeItem(at:captures.1)
        }
        guard await clock.verify(first:captures.0,second:captures.1),
              !Task.isCancelled,standaloneNativePortrait(),clock.retained,
              let recognizedPair=clock.recognizedPair,
              bridge.publish("clock-pair-verified") else {
            bridge.fail("actual complete clock readout not proved on both native frames: "+clock.diagnostic,category:category)
            return
        }
        bridge.diagnostic("clock-pair-verified","recognized=\(recognizedPair) "+clock.diagnostic)
        Logger(subsystem:"com.focushaven.study",category:category)
            .notice("standalone native portrait photo weather acknowledged both same-PID actual frames")
        _=bridge.publish("complete")
    }
    #endif

    @ViewBuilder private var fallback: some View {
        if scene == .rain && !staticOnly { RainforestRenderer(animate:animate) }
        else { LinearGradient(colors:[scene.accent.opacity(0.25),.black],startPoint:.top,endPoint:.bottom) }
    }
    private func rand(_ i:Int)->CGFloat {
        let n=sin(Double(i)*12.9898+78.233)*43758.5453
        return CGFloat(n-floor(n))
    }
    private func wrap(_ n:Double)->CGFloat { CGFloat(n-floor(n)) }
    private func glow(_ ctx:GraphicsContext,center:CGPoint,radius:CGFloat,color:Color) {
        let bounds=CGRect(x:center.x-radius,y:center.y-radius,width:radius*2,height:radius*2)
        ctx.fill(Path(ellipseIn:bounds),with:.radialGradient(Gradient(colors:[color,.clear]),
            center:center,startRadius:0,endRadius:radius))
    }
    private func rain(_ ctx:GraphicsContext,_ size:CGSize,_ t:Double,_ efficient:Bool) {
        let w=size.width,h=size.height
        // Two slowly changing diffuse atmospheric light sheets, not opaque gray fog bars.
        for i in 0..<2 {
            let x=w*(0.36+CGFloat(i)*0.25+CGFloat(sin(t*0.045+Double(i)))*0.09)
            let y=h*(0.32+CGFloat(i)*0.19)
            glow(ctx,center:CGPoint(x:x,y:y),radius:max(w,h)*0.60,color:Color(red:0.62,green:0.80,blue:0.73).opacity(light == .overcast ? 0.075:0.042))
        }
        let target=[115,220,330][min(max(0,intensity),2)]
        let count=efficient ? target/2:target
        var tails=Array(repeating:Path(),count:4)
        var tips=Array(repeating:Path(),count:4)
        for i in 0..<count {
            let depth=rand(i*11+27)
            let x=wrap(Double(rand(i*21))-t*(0.018+Double(depth)*0.051))*w
            let y=wrap(Double(rand(i*47))+t*(0.32+Double(depth)*1.05))*h
            let length=4+depth*28
            let slant=length*(0.17+rand(i*7)*0.11)
            let a=CGPoint(x:x,y:y),b=CGPoint(x:x-slant*0.56,y:y+length*0.56),c=CGPoint(x:x-slant,y:y+length)
            let bucket=min(3,Int(depth*4))
            tails[bucket].move(to:a);tails[bucket].addLine(to:b)
            tips[bucket].move(to:b);tips[bucket].addLine(to:c)
        }
        let tint=Color(red:0.77,green:0.91,blue:0.87)
        for i in 0..<4 {
            let d=(Double(i)+0.5)/4
            ctx.stroke(tails[i],with:.color(tint.opacity(0.025+d*0.10)),style:StrokeStyle(lineWidth:0.30+d*0.52,lineCap:.round))
            ctx.stroke(tips[i],with:.color(tint.opacity(0.055+d*0.24)),style:StrokeStyle(lineWidth:0.36+d*0.53,lineCap:.round))
        }
        // Low, scattered specular rain highlights; keep the true trail texture visible.
        for i in 0..<(efficient ? 7:13) {
            let p=wrap(Double(rand(i*19))+t*(0.14+Double(rand(i*17))*0.16))
            let y=h*(0.69+rand(i*43)*0.27), x=w*(0.36+rand(i*37)*0.31)
            let d=3+p*14
            let rim=Path(ellipseIn:CGRect(x:x-d/2,y:y,width:d,height:d*0.19))
            ctx.stroke(rim,with:.color(tint.opacity(Double(1-p)*0.075)),lineWidth:0.6)
        }
    }
    private func waterOnGlass(_ ctx:GraphicsContext,_ size:CGSize,_ t:Double,_ efficient:Bool) {
        let w=size.width,h=size.height
        glow(ctx,center:CGPoint(x:w*0.62,y:h*0.69),radius:max(w,h)*0.55,
             color:.orange.opacity(0.025+0.012*(0.5+0.5*sin(t*0.15))))
        for i in 0..<(efficient ? 12:25) {
            let y=wrap(Double(rand(i*47))+t*(0.022+Double(rand(i*7))*0.085))*h
            let x=rand(i*17+3)*w, len=8+rand(i*37)*35
            var trail=Path()
            trail.move(to:CGPoint(x:x,y:y))
            trail.addQuadCurve(to:CGPoint(x:x+1.5,y:y+len),control:CGPoint(x:x-2,y:y+len*0.54))
            ctx.stroke(trail,with:.color(.white.opacity(0.04+Double(rand(i))*0.09)),style:StrokeStyle(lineWidth:0.7,lineCap:.round))
            let drop=CGRect(x:x,y:y+len,width:2+rand(i*3),height:3+rand(i*3)*2)
            ctx.fill(Path(ellipseIn:drop),with:.color(.white.opacity(0.12)))
        }
    }
    private func snowfall(_ ctx:GraphicsContext,_ size:CGSize,_ t:Double,_ efficient:Bool) {
        let w=size.width,h=size.height
        // Warm window sill gradient frames the genuine snowy, lantern-lit evening.
        let sill=CGRect(x:0,y:h*0.94,width:w,height:h*0.06)
        ctx.fill(Path(sill),with:.linearGradient(Gradient(colors:[Color(red:0.18,green:0.10,blue:0.065).opacity(0.58),.black.opacity(0.82)]),startPoint:CGPoint(x:0,y:sill.minY),endPoint:CGPoint(x:0,y:sill.maxY)))
        for i in 0..<(efficient ? 66:120) {
            let depth=rand(i*13+8)
            let y=wrap(Double(rand(i*43))+t*(0.022+Double(depth)*0.14))*h
            let x=wrap(Double(rand(i*23))+sin(t*0.36+Double(i))*0.021+t*0.012)*w
            let r=0.7+depth*3.8
            let rect=CGRect(x:x-r/2,y:y-r/2,width:r,height:r)
            ctx.fill(Path(ellipseIn:rect),with:.color(.white.opacity(0.10+Double(depth)*0.36)))
        }
    }
    private func shimmer(_ ctx:GraphicsContext,_ size:CGSize,_ t:Double,creek:Bool,_ efficient:Bool) {
        let w=size.width,h=size.height
        let count=efficient ? 14:30
        var glints=Array(repeating:Path(),count:3)
        for i in 0..<count {
            let p=wrap(Double(rand(i*11))+t*(creek ? 0.085:0.033))
            let y=h*((creek ? 0.47:0.57)+p*(creek ? 0.52:0.36))
            let span=(creek ? 0.18+0.32*p:0.78)
            let x=w*(0.5+(rand(i*17)-0.5)*span)
            let length=w*(0.012+rand(i*23)*0.055)*(0.3+0.7*p)
            let bucket=min(2,Int(rand(i*7)*3))
            glints[bucket].move(to:CGPoint(x:x-length/2,y:y))
            glints[bucket].addQuadCurve(to:CGPoint(x:x+length/2,y:y+0.8),control:CGPoint(x:x,y:y-1.2))
        }
        for i in 0..<3 {
            ctx.stroke(glints[i],with:.color(scene.accent.opacity(0.028+Double(i)*0.025)),style:StrokeStyle(lineWidth:0.5+Double(i)*0.22,lineCap:.round))
        }
        if creek {
            glow(ctx,center:CGPoint(x:w*0.47,y:h*0.35),radius:w*0.65,color:scene.accent.opacity(0.035))
        }
    }
    private func firelight(_ ctx:GraphicsContext,_ size:CGSize,_ t:Double,_ efficient:Bool) {
        let w=size.width,h=size.height
        let flutter=0.055+0.025*sin(t*2.1)+0.015*sin(t*4.3+1)
        glow(ctx,center:CGPoint(x:w*0.52,y:h*0.64),radius:max(w,h)*0.60,color:.orange.opacity(max(0.02,flutter)))
        for i in 0..<(efficient ? 12:25) {
            let v=wrap(Double(rand(i*31))+t*(0.04+Double(rand(i*7))*0.15))
            let x=w*(0.42+rand(i*17)*0.22)+CGFloat(sin(t+Double(i)))*v*12
            let y=h*(0.84-v*0.59)
            let r=0.6+rand(i*3)*1.8
            let alpha=(1-v)*0.46
            glow(ctx,center:CGPoint(x:x,y:y),radius:r*4,color:.orange.opacity(Double(alpha)*0.30))
            ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:r,height:r)),with:.color(Color(red:1,green:0.73,blue:0.38).opacity(Double(alpha))))
        }
    }
}


@MainActor enum PhotoBackplateCache {
    private static let cache: NSCache<NSString,UIImage> = {
        let c=NSCache<NSString,UIImage>(); c.countLimit=3; c.totalCostLimit=56*1024*1024
        return c
    }()
    /// Release inactive decoded backplates on memory warnings; the visible
    /// SwiftUI image continues to own its current bitmap.
    static func purge() {cache.removeAllObjects()}
    static func image(named name:String,maxPixel:Int)->UIImage? {
        let key="\(name)-\(maxPixel)" as NSString
        if let existing=cache.object(forKey:key) {return existing}
        guard let url=Bundle.main.url(forResource:name,withExtension:"jpg"),
              let source=CGImageSourceCreateWithURL(url as CFURL,nil) else {return nil}
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways:true,
            kCGImageSourceCreateThumbnailWithTransform:true,
            kCGImageSourceThumbnailMaxPixelSize:maxPixel,
            kCGImageSourceShouldCacheImmediately:true
        ]
        guard let decoded=CGImageSourceCreateThumbnailAtIndex(source,0,options as CFDictionary) else {return nil}
        let image=UIImage(cgImage:decoded)
        cache.setObject(image,forKey:key,cost:decoded.bytesPerRow*decoded.height)
        return image
    }
}
