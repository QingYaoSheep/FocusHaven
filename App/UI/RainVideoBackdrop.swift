import SwiftUI
import Observation
#if DEBUG
import OSLog
#endif
import AVFoundation
import UIKit
import QuartzCore
import UniformTypeIdentifiers

/// User-authorized local movie import. Never downloads or plays a video's soundtrack.
enum RainVideoStorage {
    enum ImportError: LocalizedError {
        case invalidVideo, tooLarge, noFolder
        var errorDescription: String? {
            switch self {
            case .invalidVideo: "选择可播放的 MP4 或 MOV 视频。"
            case .tooLarge: "视频不能超过 300 MB，请选择较短的雨林视频。"
            case .noFolder: "暂时无法访问应用的本地存储。"
            }
        }
    }
    static func fileStore() throws -> LocalMovieFileTransaction {
        guard let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            throw ImportError.noFolder
        }
        return LocalMovieFileTransaction(directory: root.appendingPathComponent("BackgroundMovies", isDirectory: true))
    }
    static func url(for filename: String) -> URL? {
        (try? fileStore())?.existingURL(for: filename)
    }

    /// Security scope is open through the complete copy, with no previous
    /// filename involved. Verify the actual app copy before returning it.
    static func prepareMovie(from source: URL) async throws -> String {
        let accessible = source.startAccessingSecurityScopedResource()
        defer { if accessible { source.stopAccessingSecurityScopedResource() } }
        let fileSize = try source.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard fileSize > 0 else { throw ImportError.invalidVideo }
        guard fileSize <= LocalMovieFileTransaction.maximumBytes else { throw ImportError.tooLarge }
        let ext = source.pathExtension.lowercased()
        guard ["mp4", "mov", "m4v"].contains(ext) else { throw ImportError.invalidVideo }
        let files = try fileStore()
        let operation = Task.detached(priority: .userInitiated) {
            try files.prepareCopy(from: source, expectedBytes: fileSize, fileExtension: ext,
                                  checkCancellation: { try Task.checkCancellation() })
        }
        let filename = try await withTaskCancellationHandler(operation: {
            try await operation.value
        }, onCancel: {
            operation.cancel()
        })
        var verified = false
        defer { if !verified { try? files.removeOwnedCopy(filename) } }
        try Task.checkCancellation()
        guard let candidate = files.existingURL(for: filename) else { throw ImportError.invalidVideo }
        let asset = AVURLAsset(url: candidate)
        let playable = try await asset.load(.isPlayable)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        try Task.checkCancellation()
        guard playable, !tracks.isEmpty else { throw ImportError.invalidVideo }
        verified = true
        return filename
    }
}

/// Shared only for this short-lived file transaction; user preferences still
/// live in the original AppStorage keys. No clock or sound action is here.
@MainActor @Observable final class RainVideoFileCoordinator {
    static let shared = RainVideoFileCoordinator()
    private var lease = LocalMovieTransactionLease()
    // A newer explicit editor in any window supersedes the old editor even
    // before the actual file copy starts. This is not a persisted preference.
    private(set) var currentImportIntentID:UUID?
    func claimImportIntent(_ id:UUID) {currentImportIntentID=id}
    func releaseImportIntent(_ id:UUID) {
        if currentImportIntentID==id {currentImportIntentID=nil}
    }
    func revokeImportIntent() {currentImportIntentID=nil}
    var isBusy: Bool { lease.isBusy }
    static var currentFilename: String {
        UserDefaults.standard.string(forKey: "rain.videoFilename") ?? ""
    }

    /// Returns a warning only if the new, verified selection was committed but
    /// an explicitly authorized old-copy removal failed. Do not roll back the
    /// selected usable new file or silently delete unrelated copies.
    func replace(from source: URL, expected: String, removeConfirmed: Bool,
                 authorized: (String?) -> Bool, commit: (String) -> Void) async throws -> String? {
        // nil is the preflight; a nonnil value is this verified, uncommitted
        // copy. Neither check changes shared selection or retires any old copy.
        guard authorized(nil) else {throw CancellationError()}
        guard let token = lease.begin(expected: expected, actual: Self.currentFilename) else {
            throw LocalMovieFileTransaction.Failure.changedSelection
        }
        defer { lease.finish(token) }
        let files = try RainVideoStorage.fileStore()
        let oldExists = files.existingURL(for: expected) != nil
        guard !oldExists || removeConfirmed else { throw LocalMovieFileTransaction.Failure.confirmationRequired }
        let candidate = try await RainVideoStorage.prepareMovie(from: source)
        var committed = false
        defer {
            if !committed, Self.currentFilename != candidate {
                try? files.removeOwnedCopy(candidate)
            }
        }
        try Task.checkCancellation()
        // No suspension occurs from this final authorization and original
        // pointer/lease check through selecting the candidate and retiring an
        // explicitly authorized prior app copy.
        guard authorized(candidate) else {throw CancellationError()}
        guard lease.permitsCommit(token, actual: Self.currentFilename) else {
            throw LocalMovieFileTransaction.Failure.changedSelection
        }
        commit(candidate)
        guard Self.currentFilename == candidate else { throw LocalMovieFileTransaction.Failure.changedSelection }
        committed = true
        if oldExists, removeConfirmed {
            do { try files.removeOwnedCopy(expected) }
            catch { return "新视频已导入；旧应用副本未能移除，原文件不受影响。" }
        }
        return nil
    }

    func remove(expected: String, commit: () -> Void) throws {
        guard let token = lease.begin(expected: expected, actual: Self.currentFilename) else {
            throw LocalMovieFileTransaction.Failure.changedSelection
        }
        defer { lease.finish(token) }
        let files = try RainVideoStorage.fileStore()
        try files.removeOwnedCopy(expected)
        commit()
    }
}

#if DEBUG
/// One same-process proof for the actual imported movie's native AVPlayerLayer.
/// Only the test driver requests transitions; the real mounted layer reports
/// geometry after its real first-frame handoff. No video identities are logged.
@MainActor final class LocalMovieGeometrySmoke {
    static let shared=LocalMovieGeometrySmoke()
    private var filename:String?
    private var phase=0
    private let sequence:[LocalMoviePresentation]=[.complete,.fill,.complete,.cabinComplete,.cabinFill,.cabinComplete]
    private weak var firstPlayer:AVQueuePlayer?
    private weak var firstLayer:AVPlayerLayer?
    private var firstViewport:CGSize?

    func begin(filename:String) {
        self.filename=filename
        phase=0;firstPlayer=nil;firstLayer=nil;firstViewport=nil
    }
    func needsObservation(filename:String,presentation:LocalMoviePresentation)->Bool {
        guard filename == self.filename,sequence.indices.contains(phase) else {return false}
        return presentation == sequence[phase]
    }
    func wait(for expected:Int) async ->Bool {
        for _ in 0..<120 {
            if phase>=expected {return true}
            do {try await Task.sleep(for:.milliseconds(200))} catch {return false}
        }
        return false
    }
    func observe(filename:String,presentation:LocalMoviePresentation,player:AVQueuePlayer,layer:AVPlayerLayer,
                 expectedAperture:CGSize?)->Bool {
        guard needsObservation(filename:filename,presentation:presentation),
              layer.player === player,layer.isReadyForDisplay,player.isMuted,player.volume == 0,
              let media=player.currentItem?.presentationSize,media.width>media.height else {return false}
        let box=layer.bounds,actual=layer.videoRect
        guard box.height>box.width,box.width>100,actual.width>0,actual.height>0,
              actual.width.isFinite,actual.height.isFinite,
              let expected=presentation.frame(width:Double(box.width),height:Double(box.height),
                                                  sourceWidth:Double(media.width),sourceHeight:Double(media.height)) else {return false}
        let tolerance:CGFloat=2.5
        let expectedWidth: CGFloat = CGFloat(expected.width)
        let expectedHeight: CGFloat = CGFloat(expected.height)
        let log=Logger(subsystem:"com.focushaven.study",category:"LocalMovieSmoke")
        if presentation.wantsCabin {
            guard let expectedAperture,let firstViewport,
                  abs(box.width-expectedAperture.width)<=tolerance,abs(box.height-expectedAperture.height)<=tolerance,
                  box.width<firstViewport.width-tolerance,box.height<firstViewport.height-tolerance,
                  firstPlayer === player,firstLayer === layer else {return false}
        } else if expectedAperture != nil {return false}
        if presentation.fitsOriginal {
            guard layer.videoGravity == .resizeAspect,
                  abs(actual.width-expectedWidth)<=tolerance,abs(actual.height-expectedHeight)<=tolerance,
                  abs(actual.midX-box.midX)<=tolerance,abs(actual.midY-box.midY)<=tolerance,
                  box.insetBy(dx:-tolerance,dy:-tolerance).contains(actual),
                  box.height-actual.height>30 else {return false}
            if phase == 0 {
                firstPlayer=player;firstLayer=layer;firstViewport=box.size
                log.notice("imported movie actual portrait layer displays complete original landscape frame")
            } else {
                guard firstPlayer === player,firstLayer === layer else {return false}
                if presentation.wantsCabin {
                    if phase == 3 {
                        log.notice("local movie actual cabin complete frame matches native aperture on original player and layer")
                    } else {
                        log.notice("local movie cabin complete frame restored on original player and layer")
                    }
                } else {
                    log.notice("imported movie complete frame restored on the same actual player and layer")
                }
            }
        } else {
            // Some AVPlayerLayer implementations expose the clipped filled
            // rect while others report the overflowing image rect. Both must
            // cover the real viewport and use actual aspect-fill gravity.
            guard layer.videoGravity == .resizeAspectFill,firstPlayer === player,firstLayer === layer,
                  expectedWidth>box.width+30,
                  actual.width>=box.width-tolerance,actual.height>=box.height-tolerance,
                  abs(actual.midX-box.midX)<=tolerance,abs(actual.midY-box.midY)<=tolerance else {return false}
            if presentation.wantsCabin {
                log.notice("local movie cabin explicit fill covers actual aperture on original player and layer")
            } else {
                log.notice("imported movie explicit fill covers actual viewport on the same player and layer")
            }
        }
        log.notice("actual imported layer box \(Int(box.width))x\(Int(box.height)) video rect \(Int(actual.width))x\(Int(actual.height))")
        phase+=1
        return true
    }
}

/// Same-process evidence for the actual mounted, fully presented standard
/// video. No mock decoder, replacement asset or retained media instance.
@MainActor final class StandardVideoCaptureSmoke {
    static let shared=StandardVideoCaptureSmoke()
    struct Identity:Equatable {
        let view:ObjectIdentifier
        let layer:ObjectIdentifier
        let player:ObjectIdentifier
    }
    private var filename:String?
    private weak var view:UIView?
    private weak var layer:AVPlayerLayer?
    private weak var player:AVQueuePlayer?
    func observe(filename:String,view:UIView,layer:AVPlayerLayer,player:AVQueuePlayer) {
        self.filename=filename;self.view=view;self.layer=layer;self.player=player
    }
    func remove(layer:AVPlayerLayer) {
        if self.layer===layer {filename=nil;view=nil;self.layer=nil;player=nil}
    }
    func ready(filename expected:String)->Identity? {
        guard filename==expected,let view,let layer,let player,view.window != nil,
              layer.player===player,layer.isReadyForDisplay,layer.opacity==1,player.rate>0,
              player.isMuted,player.volume==0,layer.bounds.width>0,layer.bounds.height>0,
              layer.videoRect.width>0,layer.videoRect.height>0,
              let asset=player.currentItem?.asset as? AVURLAsset,asset.url.isFileURL,
              asset.url.lastPathComponent==expected else {return nil}
        return Identity(view:ObjectIdentifier(view),layer:ObjectIdentifier(layer),player:ObjectIdentifier(player))
    }
    func landscapeReady(filename expected:String)->Identity? {
        guard let view,let layer,view.window?.windowScene?.effectiveGeometry.interfaceOrientation.isLandscape==true,
              layer.bounds.width>layer.bounds.height else {return nil}
        return ready(filename:expected)
    }
}

// Same-PID files are emitted at the original true renderer/geometry
// marker origins, not manufactured from a host log or timer snapshot.
@MainActor enum RainLandscapeReceipt {
    static func publish(_ phase:String) {
        #if targetEnvironment(simulator)
        _=PureControlsCaptureBridge(argument:"--rain-landscape-token",directoryPrefix:"rain-landscape-")?.publish(phase)
        #endif
    }
}

/// Native evidence for the real imported static image and actual prior /
/// restored player. A weak baseline never retains a decoder or a file.
/// Actual UIKit child lifetime, rather than a logical SwiftUI appearance
/// callback which can be missed when the containing cabin is replaced.
@MainActor struct LocalMovieRenderMount:UIViewRepresentable {
    let report:(UUID,Bool)->Void
    final class Probe:UIView {
        let identity=UUID()
        var report:((UUID,Bool)->Void)?
        func observe() {report?(identity,window != nil && bounds.width>0 && bounds.height>0)}
        override func didMoveToWindow() {super.didMoveToWindow();observe()}
        override func layoutSubviews() {super.layoutSubviews();observe()}
    }
    func makeUIView(context:Context)->Probe {
        let view=Probe();view.isUserInteractionEnabled=false;view.backgroundColor = .clear
        view.report=report;return view
    }
    func updateUIView(_ uiView:Probe,context:Context) {uiView.report=report;uiView.observe()}
    static func dismantleUIView(_ uiView:Probe,coordinator:()) {
        uiView.report?(uiView.identity,false);uiView.report=nil
    }
}

/// Actual UIView bounds, not a prior SwiftUI GeometryReader proposal.
/// The report updates both on real layout and when the captured action changes.
@MainActor struct NativeControlMountProbe:UIViewRepresentable {
    var minimum:CGFloat=44
    let report:(UUID,UIView?)->Void
    final class Probe:UIView {
        let identity=UUID()
        var minimum:CGFloat=44
        var report:((UUID,UIView?)->Void)?
        func observe() {
            guard let window,bounds.width>=minimum,bounds.height>=minimum,
                  bounds.width>0,bounds.height>0 else {report?(identity,nil);return}
            let frame=convert(bounds,to:window)
            report?(identity,window.bounds.insetBy(dx:-1,dy:-1).contains(frame) ? self:nil)
        }
        override func didMoveToWindow() {super.didMoveToWindow();observe()}
        override func layoutSubviews() {super.layoutSubviews();observe()}
    }
    func makeUIView(context:Context)->Probe {
        let view=Probe();view.minimum=minimum;view.report=report
        view.isUserInteractionEnabled=false;view.backgroundColor = .clear
        return view
    }
    func updateUIView(_ uiView:Probe,context:Context) {
        uiView.minimum=minimum;uiView.report=report;uiView.observe()
    }
    static func dismantleUIView(_ uiView:Probe,coordinator:()) {
        uiView.report?(uiView.identity,nil);uiView.report=nil
    }
}

@MainActor final class LocalMovieStillSmoke {
    static let shared=LocalMovieStillSmoke()
    struct Mount:Equatable {
        let id:UUID
        let filename:String
        let owner:FocusWorkspaceMode
        let presentation:LocalMoviePresentation
        let pixels:CGSize
        let nativeSize:CGSize
        let limit:Int
        let actualTime:Double
        let viewport:CGRect
        let imageRect:CGRect
        let aperture:CGSize?
    }

    private var filename:String?
    private var mounts:[UUID:Mount]=[:]
    private var mount:Mount? {mounts.count==1 ? mounts.values.first:nil}
    private var videoPresentation:LocalMoviePresentation?
    private var videoAperture:CGSize?
    private weak var videoView:UIView?
    private weak var videoLayer:AVPlayerLayer?
    private weak var videoPlayer:AVQueuePlayer?
    private weak var originalLayer:AVPlayerLayer?
    private weak var originalPlayer:AVQueuePlayer?
    private var originalStillID:UUID?
    private var quietMounts=Set<UUID>()

    func begin(filename:String) {
        self.filename=filename;mounts.removeAll();originalStillID=nil;quietMounts.removeAll()
        videoPresentation=nil;videoAperture=nil;videoView=nil;videoLayer=nil;videoPlayer=nil
        originalLayer=nil;originalPlayer=nil
    }

    func observeVideo(filename:String,presentation:LocalMoviePresentation,view:UIView,
                      layer:AVPlayerLayer,player:AVQueuePlayer,aperture:CGSize?) {
        guard filename==self.filename else {return}
        videoPresentation=presentation;videoAperture=aperture
        videoView=view;videoLayer=layer;videoPlayer=player
    }
    func removeVideo(layer:AVPlayerLayer) {
        if videoLayer===layer {videoView=nil;videoLayer=nil;videoPlayer=nil;videoPresentation=nil;videoAperture=nil}
    }
    // Independent view lifetimes: a delayed outgoing geometry update must
    // not overwrite the actual mounted black surface's evidence.
    func mountStill(owner:UUID,value:Mount) {
        guard value.filename==filename else {return}
        mounts[owner]=value
    }
    func updateStill(owner:UUID,value:Mount) {
        guard mounts[owner] != nil,value.filename==filename else {return}
        mounts[owner]=value
    }
    func removeStill(owner:UUID) {mounts[owner]=nil}
    func observeQuiet(owner:UUID,mounted:Bool) {
        if mounted {quietMounts.insert(owner)} else {quietMounts.remove(owner)}
    }

    private func matches(_ lhs:CGSize,_ rhs:CGSize)->Bool {
        abs(lhs.width-rhs.width)<=2.5 && abs(lhs.height-rhs.height)<=2.5
    }

    var dynamicReady:Bool {
        guard let view=videoView,let layer=videoLayer,let player=videoPlayer,view.window != nil,
              layer.player===player,layer.isReadyForDisplay,layer.opacity==1,player.rate>0,
              player.isMuted,player.volume==0,videoPresentation == .cabinComplete,
              let aperture=videoAperture,matches(layer.bounds.size,aperture),
              let size=player.currentItem?.presentationSize,
              let expected=LocalMoviePresentation.cabinComplete.frame(width:Double(aperture.width),height:Double(aperture.height),
                  sourceWidth:Double(size.width),sourceHeight:Double(size.height)) else {return false}
        let actual=layer.videoRect
        return layer.videoGravity == .resizeAspect && abs(actual.width-CGFloat(expected.width))<=2.5 &&
            abs(actual.height-CGFloat(expected.height))<=2.5 &&
            abs(actual.midX-layer.bounds.midX)<=2.5 && abs(actual.midY-layer.bounds.midY)<=2.5 &&
            layer.bounds.insetBy(dx:-2.5,dy:-2.5).contains(actual)
    }
    func rememberDynamic()->Bool {
        guard dynamicReady,let layer=videoLayer,let player=videoPlayer else {return false}
        originalLayer=layer;originalPlayer=player
        return true
    }
    private var originalReleased:Bool {
        (originalLayer==nil || originalLayer?.player==nil) &&
            (originalPlayer==nil || originalPlayer?.rate==0)
    }
    func stillReady(_ presentation:LocalMoviePresentation,sameFrame:Bool=false)->Bool {
        guard quietMounts.isEmpty,let m=mount,m.filename==filename,m.owner == .focus,m.presentation==presentation,
              videoView==nil,videoLayer==nil,videoPlayer==nil,originalReleased,
              let aperture=m.aperture,matches(m.viewport.size,aperture),
              m.pixels.width>0,m.pixels.height>0,m.nativeSize.width>0,m.nativeSize.height>0,
              m.actualTime.isFinite,m.actualTime>=0,m.limit>0,
              max(m.pixels.width,m.pixels.height)<=CGFloat(m.limit),
              max(m.pixels.width,m.pixels.height)<=max(m.nativeSize.width,m.nativeSize.height),
              abs(m.pixels.width/m.pixels.height-m.nativeSize.width/m.nativeSize.height)<0.04,
              !sameFrame || m.id==originalStillID,
              let expected=presentation.frame(width:Double(m.viewport.width),height:Double(m.viewport.height),
                  sourceWidth:Double(m.pixels.width),sourceHeight:Double(m.pixels.height)) else {return false}
        let actual=m.imageRect
        let target=CGRect(x:m.viewport.minX+CGFloat(expected.x),y:m.viewport.minY+CGFloat(expected.y),
                          width:CGFloat(expected.width),height:CGFloat(expected.height))
        guard matches(actual.size,target.size),abs(actual.minX-target.minX)<=2.5,abs(actual.minY-target.minY)<=2.5 else {return false}
        return presentation.fitsOriginal
            ? m.viewport.insetBy(dx:-2.5,dy:-2.5).contains(actual)
            : actual.insetBy(dx:-2.5,dy:-2.5).contains(m.viewport)
    }
    func rememberStill()->Bool {
        guard stillReady(.cabinComplete),let mount else {return false}
        originalStillID=mount.id;return true
    }
    var blackReady:Bool {
        !quietMounts.isEmpty && mounts.isEmpty && videoView==nil && videoLayer==nil && videoPlayer==nil && originalReleased
    }
    var restoredDynamicReady:Bool {
        dynamicReady && mounts.isEmpty && quietMounts.isEmpty && originalReleased
    }
    var diagnostics:String {
        "blackMounts=\(quietMounts.count) stillMounts=\(mounts.count) viewRemoved=\(videoView==nil) layerRemoved=\(videoLayer==nil) playerRemoved=\(videoPlayer==nil) originalReleased=\(originalReleased)"
    }
}
#endif

private struct LocalMovieStillKey:Hashable {
    let identity:LocalMovieStillIdentity
    let pixelBand:Int
}

/// No player, audio session or file mutation. At most one actual decoded
/// frame, with a view-owned cancellable local-only generator.
@MainActor @Observable private final class LocalMovieStillLoader {
    struct Frame {
        let id:UUID
        let key:LocalMovieStillKey
        let image:UIImage
        let sourceSize:CGSize
        let pixels:CGSize
        let actualTime:Double
        let limit:Int
    }
    private(set) var frame:Frame?
    @ObservationIgnored private var activeID:UUID?
    @ObservationIgnored private var generator:AVAssetImageGenerator?
    @ObservationIgnored private var asset:AVURLAsset?
    @ObservationIgnored private var timeout:Task<Void,Never>?

    func clear() {
        activeID=nil
        timeout?.cancel();timeout=nil
        generator?.cancelAllCGImageGeneration();generator=nil
        asset?.cancelLoading();asset=nil
        frame=nil
    }

    func load(key:LocalMovieStillKey,url:URL,authorized:@escaping @MainActor ()->Bool) async {
        guard !Task.isCancelled,authorized(),url.isFileURL else {return}
        if frame?.key==key {return}
        clear()
        let id=UUID();activeID=id
        // A local QuickTime file can reference other media. The iOS SDK
        // supports the reference-restrictions key, not the macOS alias
        // option. Apple documents that restrictions also apply to any
        // resolved alias reference. forbidAll permits only media in this
        // container; never fall back to a less restrictive asset.
        let source=AVURLAsset(url:url,options:[
            AVURLAssetReferenceRestrictionsKey:NSNumber(value:AVAssetReferenceRestrictions.forbidAll.rawValue)
        ])
        guard source.referenceRestrictions == .forbidAll else {clear();return}
        asset=source
        timeout=Task { @MainActor [weak self] in
            do {try await Task.sleep(for:.seconds(12))} catch {return}
            guard let self,self.activeID==id else {return}
            self.clear()
        }
        defer {
            if activeID==id {
                activeID=nil;timeout?.cancel();timeout=nil
                generator=nil;asset=nil
            }
        }
        @MainActor func current()->Bool {
            activeID==id && !Task.isCancelled && authorized()
        }
        do {
            let protected=try await source.load(.hasProtectedContent)
            guard !protected,current(),
                  let track=try await source.loadTracks(withMediaType:.video).first else {return}
            let native=try await track.load(.naturalSize)
            let transform=try await track.load(.preferredTransform)
            let duration=try await source.load(.duration)
            guard current(),duration.seconds.isFinite,duration.seconds>0 else {return}
            let oriented=CGRect(origin:.zero,size:native).applying(transform).standardized.size
            guard let limit=LocalMovieStillBudget.sourceLimit(pixelBand:key.pixelBand,
                    nativeWidth:Double(oriented.width),nativeHeight:Double(oriented.height)) else {return}
            let decoder=AVAssetImageGenerator(asset:source)
            decoder.appliesPreferredTrackTransform=true
            decoder.maximumSize=CGSize(width:CGFloat(limit),height:CGFloat(limit))
            decoder.requestedTimeToleranceBefore = .zero
            decoder.requestedTimeToleranceAfter=CMTime(seconds:0.5,preferredTimescale:600)
            generator=decoder
            // An early representative frame, not a claim that the moving
            // player was paused at this exact timestamp.
            let seconds=min(0.5,duration.seconds*0.1)
            let result:(image:CGImage,actualTime:CMTime)
            do {
                result=try await decoder.image(at:CMTime(seconds:seconds,preferredTimescale:600))
            } catch {
                guard current() else {return}
                result=try await decoder.image(at:.zero)
            }
            guard current(),result.actualTime.seconds.isFinite,result.actualTime.seconds>=0,
                  result.image.width>0,result.image.height>0,
                  max(result.image.width,result.image.height)<=limit else {return}
            let pixels=CGSize(width:CGFloat(result.image.width),height:CGFloat(result.image.height))
            frame=Frame(id:id,key:key,image:UIImage(cgImage:result.image),sourceSize:oriented,
                        pixels:pixels,actualTime:result.actualTime.seconds,limit:limit)
        } catch {
            // Honest existing static fallback; no error-driven new request,
            // network, permission, playback or change to the selected file.
        }
    }
}

@MainActor struct LocalMovieStillBackdrop<Fallback:View>:View {
    let identity:LocalMovieStillIdentity
    let url:URL
    let presentation:LocalMoviePresentation
    let efficient:Bool
    let fallback:Fallback
    @State private var loader=LocalMovieStillLoader()
    @Environment(\.displayScale) private var displayScale
    @Environment(\.scenePhase) private var phase
    #if DEBUG
    @Environment(\.trainApertureEvidence) private var trainApertureEvidence
    #endif

    init(identity:LocalMovieStillIdentity,url:URL,presentation:LocalMoviePresentation,
         efficient:Bool,@ViewBuilder fallback:()->Fallback) {
        self.identity=identity;self.url=url;self.presentation=presentation
        self.efficient=efficient;self.fallback=fallback()
    }

    @MainActor private func authorized()->Bool {
        phase == .active && UIApplication.shared.applicationState == .active &&
            ProcessInfo.processInfo.thermalState != .serious && ProcessInfo.processInfo.thermalState != .critical &&
            LocalMovieStillIdentity.capture()==identity &&
            RainVideoStorage.url(for:identity.filename)==url
    }

    var body:some View {
        GeometryReader {geometry in
            let size=geometry.size
            let key=LocalMovieStillBudget.pixelBand(width:Double(size.width),height:Double(size.height),
                scale:Double(displayScale),efficient:efficient).map {LocalMovieStillKey(identity:identity,pixelBand:$0)}
            ZStack {
                if authorized(),let key,let frame=loader.frame,frame.key==key,
                   let placement=presentation.frame(width:Double(size.width),height:Double(size.height),
                       sourceWidth:Double(frame.pixels.width),sourceHeight:Double(frame.pixels.height)) {
                    ZStack(alignment:.topLeading) {
                        Color.black
                        Image(uiImage:frame.image).resizable()
                            .frame(width:CGFloat(placement.width),height:CGFloat(placement.height))
                            #if DEBUG
                            .background {
                                GeometryReader {actual in
                                    let proof=LocalMovieStillSmoke.Mount(id:frame.id,filename:identity.filename,
                                        owner:identity.workspace,presentation:presentation,pixels:frame.pixels,
                                        nativeSize:frame.sourceSize,limit:frame.limit,actualTime:frame.actualTime,
                                        viewport:geometry.frame(in:.global),imageRect:actual.frame(in:.global),
                                        aperture:trainApertureEvidence)
                                    if ProcessInfo.processInfo.arguments.contains("--preview-local-movie-fit") {
                                        LocalMovieRenderMount {id,mounted in
                                            if mounted,authorized() {
                                                LocalMovieStillSmoke.shared.mountStill(owner:id,value:proof)
                                            } else {LocalMovieStillSmoke.shared.removeStill(owner:id)}
                                        }
                                    } else {Color.clear}
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                            #endif
                            .position(x:CGFloat(placement.midX),
                                      y:CGFloat(placement.y+placement.height/2))
                    }.frame(width:size.width,height:size.height).clipped()
                } else {fallback}
            }.task(id:key) {
                guard let key else {loader.clear();return}
                await loader.load(key:key,url:url,authorized:authorized)
            }
        }
        .onDisappear {loader.clear()}
        .onChange(of:phase) {_,value in if value != .active {loader.clear()}}
        .onReceive(NotificationCenter.default.publisher(for:UIApplication.didReceiveMemoryWarningNotification)) {_ in loader.clear()}
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct RainVideoBackdrop: UIViewRepresentable {
    let url: URL
    var playing: Bool
    // Bundled clips retain their original direction-sensitive fill policy.
    // Only the selected local movie can choose the complete source frame.
    var presentation:LocalMoviePresentation = .fill
    var onFramePresentationChanged: ((Bool)->Void)? = nil
    private var videoGravity:AVLayerVideoGravity {presentation.fitsOriginal ? .resizeAspect:.resizeAspectFill}
    #if DEBUG
    @Environment(\.trainApertureEvidence) private var trainApertureEvidence
    @Environment(\.trainGlanceExterior) private var trainGlanceExterior
    @Environment(\.snowBedroomAperture) private var snowBedroomAperture
    #endif

    final class PlayerContainer: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
    final class Coordinator {
        var url: URL?
        var player: AVQueuePlayer?
        var looper: AVPlayerLooper?
        var readyObserver: NSKeyValueObservation?
        var playbackIntent = PlaybackIntent()
        var frameGeneration:UInt64=0
        var onFramePresentationChanged:((Bool)->Void)?
        #if DEBUG
        var geometrySmokeTask:Task<Void,Never>?
        var geometryFramePresented=false
        #endif
        func reset() {
            #if DEBUG
            geometrySmokeTask?.cancel();geometrySmokeTask=nil;geometryFramePresented=false
            #endif
            frameGeneration &+= 1
            onFramePresentationChanged=nil
            readyObserver?.invalidate();readyObserver=nil
            looper?.disableLooping()
            looper = nil
            player?.pause()
            player?.removeAllItems()
            player = nil
            url = nil
            playbackIntent.reset()
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> PlayerContainer {
        let view = PlayerContainer()
        view.backgroundColor = .clear
        view.playerLayer.opacity=0
        view.playerLayer.videoGravity = videoGravity
        return view
    }
    func updateUIView(_ view: PlayerContainer, context: Context) {
        // Do not rebuild a same-URL queue/looper, reset playback, touch the
        // audio session or use a new SwiftUI identity for a framing change.
        if view.playerLayer.videoGravity != videoGravity {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            view.playerLayer.videoGravity=videoGravity
            CATransaction.commit()
        }
        if context.coordinator.url != url {
            context.coordinator.reset()
            let audioSession = AVAudioSession.sharedInstance()
            // Avoid reconfiguring the shared session every time a silent scene changes.
            // Preserve mixing with separately playing Apple Music and nature audio.
            if audioSession.category != .playback || audioSession.mode != .default ||
                !audioSession.categoryOptions.contains(.mixWithOthers) {
                try? audioSession.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            }
            let player = AVQueuePlayer()
            player.isMuted = true // ambient sound remains separate, never include movie music.
            player.volume = 0
            let item = AVPlayerItem(asset: AVURLAsset(url: url))
            context.coordinator.looper = AVPlayerLooper(player: player, templateItem: item)
            context.coordinator.player = player
            context.coordinator.url = url
            let layer=view.playerLayer
            let coordinator=context.coordinator
            layer.opacity=0
            layer.player = player
            context.coordinator.readyObserver=layer.observe(\.isReadyForDisplay,options:[.initial,.new]) { [weak layer,weak player,weak coordinator] _,_ in
                DispatchQueue.main.async {
                    guard let layer,let player,let coordinator,layer.player === player,coordinator.player === player else {return}
                    coordinator.frameGeneration &+= 1
                    let generation=coordinator.frameGeneration
                    let ready=layer.isReadyForDisplay
                    // Reinsert the poster before fading a lost frame out.
                    if !ready {coordinator.onFramePresentationChanged?(false)}
                    #if DEBUG
                    if !ready {coordinator.geometryFramePresented=false}
                    if layer.isReadyForDisplay, ProcessInfo.processInfo.arguments.contains("--preview-rain-landscape"),
                       ["rain-live-loop.mp4","rain-landscape-live-loop.mp4"].contains(url.lastPathComponent) {
                        Logger(subsystem:"com.focushaven.study",category:"RainOrientationSmoke")
                            .notice("rain landscape video first frame ready")
                        RainLandscapeReceipt.publish("landscape-first-frame")
                    }
                    if layer.isReadyForDisplay, url.lastPathComponent.hasSuffix("-hd-loop.mp4") {
                        Logger(subsystem:"com.focushaven.study",category:"HDSceneSmoke").notice("HD ready: \(url.lastPathComponent,privacy:.public)")
                    } else if layer.isReadyForDisplay, url.lastPathComponent.hasSuffix("-live-loop.mp4") {
                        Logger(subsystem:"com.focushaven.study",category:"StandardVideoSmoke").notice("Standard video ready: \(url.lastPathComponent,privacy:.public)")
                    }
                    #endif
                    CATransaction.begin()
                    CATransaction.setAnimationDuration(0.24)
                    if ready {
                        // Only remove the poster after the actual opaque layer
                        // reaches full presentation. Reject stale callbacks when
                        // the URL, layer/player, or readiness changes mid-fade.
                        CATransaction.setCompletionBlock { [weak layer,weak player,weak coordinator] in
                            DispatchQueue.main.async {
                                guard let layer,let player,let coordinator,
                                      layer.player === player,coordinator.player === player,
                                      coordinator.frameGeneration == generation,layer.isReadyForDisplay,layer.opacity == 1 else {return}
                                #if DEBUG
                                coordinator.geometryFramePresented=true
                                #endif
                                coordinator.onFramePresentationChanged?(true)
                            }
                        }
                    }
                    layer.opacity=ready ? 1:0
                    CATransaction.commit()
                }
            }
        }
        context.coordinator.onFramePresentationChanged=onFramePresentationChanged
        // SwiftUI updates can occur on every timer redraw. Do not repeatedly
        // call play/pause on an already requested state or disrupt buffering.
        if context.coordinator.playbackIntent.update(playing) {
            if playing { context.coordinator.player?.play() }
            else { context.coordinator.player?.pause() }
        }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom"),url.lastPathComponent=="snow-live-loop.mp4",
           let player=context.coordinator.player {
            SnowBedroomSmoke.shared.observeVideo(view:view,layer:view.playerLayer,player:player,aperture:snowBedroomAperture)
        }
        let cabinArgs=ProcessInfo.processInfo.arguments
        if ((cabinArgs.contains("--cabin-tone-token") && cabinArgs.contains("--preview-rain-landscape")) ||
            (trainGlanceExterior && cabinArgs.contains("--preview-window-glance"))),
           trainApertureEvidence != nil,
           ["rain-landscape-live-loop.mp4","rain-live-loop.mp4"].contains(url.lastPathComponent),
           let player=context.coordinator.player {
            CabinToneSmoke.shared.observeVideo(view:view,layer:view.playerLayer,player:player)
        }
        let previewArgs=ProcessInfo.processInfo.arguments
        if ((previewArgs.contains("--standard-video-token") &&
               ["window-live-loop.mp4","snow-live-loop.mp4","ocean-live-loop.mp4","fireplace-live-loop.mp4"].contains(url.lastPathComponent)) ||
            (previewArgs.contains("--rain-landscape-token") &&
               ["rain-landscape-live-loop.mp4","rain-live-loop.mp4"].contains(url.lastPathComponent))),
           let player=context.coordinator.player {
            StandardVideoCaptureSmoke.shared.observe(filename:url.lastPathComponent,view:view,layer:view.playerLayer,player:player)
        }
        if ProcessInfo.processInfo.arguments.contains("--preview-local-movie-fit"),let player=context.coordinator.player {
            LocalMovieStillSmoke.shared.observeVideo(filename:url.lastPathComponent,presentation:presentation,
                view:view,layer:view.playerLayer,player:player,aperture:trainApertureEvidence)
        }
        if ProcessInfo.processInfo.arguments.contains("--preview-local-movie-fit"),
           // AppStorage and native host geometry may publish on separate
           // updates; wait until this real view has the matching placement.
           (presentation.wantsCabin == (trainApertureEvidence != nil)),
           LocalMovieGeometrySmoke.shared.needsObservation(filename:url.lastPathComponent,presentation:presentation),
           context.coordinator.geometrySmokeTask == nil,let player=context.coordinator.player {
            let coordinator=context.coordinator
            let expected=presentation
            let filename=url.lastPathComponent
            let aperture=trainApertureEvidence
            coordinator.geometrySmokeTask=Task { @MainActor [weak view,weak coordinator,weak player] in
                defer {coordinator?.geometrySmokeTask=nil}
                for _ in 0..<110 {
                    guard !Task.isCancelled,let view,let coordinator,let player,
                          coordinator.player === player,coordinator.url?.lastPathComponent == filename,
                          LocalMovieGeometrySmoke.shared.needsObservation(filename:filename,presentation:expected) else {return}
                    if view.window != nil,coordinator.geometryFramePresented,
                       LocalMovieGeometrySmoke.shared.observe(filename:filename,presentation:expected,player:player,layer:view.playerLayer,
                                                              expectedAperture:aperture) {
                        return
                    }
                    do {try await Task.sleep(for:.milliseconds(200))} catch {return}
                }
            }
        }
        #endif
    }
    static func dismantleUIView(_ uiView: PlayerContainer, coordinator: Coordinator) {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") {
            SnowBedroomSmoke.shared.removeVideo(layer:uiView.playerLayer)
        }
        if ProcessInfo.processInfo.arguments.contains("--cabin-tone-token") ||
           ProcessInfo.processInfo.arguments.contains("--preview-window-glance") {
            CabinToneSmoke.shared.removeVideo(layer:uiView.playerLayer)
        }
        #endif
        uiView.playerLayer.player = nil
        coordinator.reset()
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--preview-local-movie-fit") {
            LocalMovieStillSmoke.shared.removeVideo(layer:uiView.playerLayer)
        }
        if ProcessInfo.processInfo.arguments.contains("--standard-video-token") || ProcessInfo.processInfo.arguments.contains("--rain-landscape-token") {
            StandardVideoCaptureSmoke.shared.remove(layer:uiView.playerLayer)
        }
        #endif
    }
}
