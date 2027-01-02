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

    /// A selected imported movie is always a self-contained, local-only
    /// asset. Do not permit a QuickTime external/alias media reference.
    static func localAsset(for url:URL)->AVURLAsset? {
        guard url.isFileURL else {return nil}
        let asset=AVURLAsset(url:url,options:[
            AVURLAssetReferenceRestrictionsKey:NSNumber(value:AVAssetReferenceRestrictions.forbidAll.rawValue)
        ])
        return asset.referenceRestrictions == .forbidAll ? asset:nil
    }
    static func orientedFormat(for url:URL) async throws->LocalMovieOrientedFormat {
        guard let asset=localAsset(for:url) else {throw ImportError.invalidVideo}
        defer {asset.cancelLoading()}
        let protected=try await asset.load(.hasProtectedContent)
        let playable=try await asset.load(.isPlayable)
        let duration=try await asset.load(.duration)
        let tracks=try await asset.loadTracks(withMediaType:.video)
        guard !protected,playable,duration.seconds.isFinite,duration.seconds>0,
              tracks.count==1,let track=tracks.first else {throw ImportError.invalidVideo}
        let native=try await track.load(.naturalSize)
        let transform=try await track.load(.preferredTransform)
        try Task.checkCancellation()
        let oriented=CGRect(origin:.zero,size:native).applying(transform).standardized.size
        let format=LocalMovieOrientedFormat(width:Double(oriented.width),height:Double(oriented.height))
        guard format.orientation != nil else {throw LocalMovieFileTransaction.Failure.incompatibleOrientation}
        return format
    }
    /// Only resolve one effective URL after the caller has ruled out quiet.
    /// A missing/malformed companion never hides a still-valid primary.
    static func selectedURL(primary:String,pairRaw:String,size:CGSize)->URL? {
        guard let files=try? fileStore(),let original=files.existingURL(for:primary) else {return nil}
        guard let pair=LocalMoviePairSelection.decode(pairRaw,primary:primary),
              let first=files.existingSize(for:primary),let second=files.existingSize(for:pair.companion),
              LocalMoviePairSelection.withinBudget(primaryBytes:first,companionBytes:second) else {return original}
        return files.existingURL(for:pair.filename(width:Double(size.width),height:Double(size.height))) ?? original
    }

    /// Security scope is open through the complete copy, with no previous
    /// filename involved. Verify the actual app copy before returning it.
    static func prepareMovie(from source: URL,maximumBytes:Int=LocalMovieFileTransaction.maximumBytes) async throws -> String {
        let accessible = source.startAccessingSecurityScopedResource()
        defer { if accessible { source.stopAccessingSecurityScopedResource() } }
        let fileSize = try source.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard fileSize > 0 else { throw ImportError.invalidVideo }
        guard maximumBytes>0,maximumBytes<=LocalMovieFileTransaction.maximumBytes,
              fileSize<=maximumBytes else {throw ImportError.tooLarge}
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
        guard let asset=localAsset(for:candidate) else {throw ImportError.invalidVideo}
        let playable = try await asset.load(.isPlayable)
        let protected=try await asset.load(.hasProtectedContent)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        try Task.checkCancellation()
        guard !protected,playable,!tracks.isEmpty else {throw ImportError.invalidVideo}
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
    static var currentPairRaw:String {
        UserDefaults.standard.string(forKey:LocalMoviePairSelection.defaultsKey) ?? ""
    }

    /// Returns a warning only if the new, verified selection was committed but
    /// an explicitly authorized old-copy removal failed. Do not roll back the
    /// selected usable new file or silently delete unrelated copies.
    func replace(from source: URL, expected: String, removeConfirmed: Bool,
                 authorized: (String?) -> Bool, commit: (String) -> Void) async throws -> String? {
        // nil is the preflight; a nonnil value is this verified, uncommitted
        // copy. Neither check changes shared selection or retires any old copy.
        guard authorized(nil) else {throw CancellationError()}
        guard Self.currentPairRaw.isEmpty else {throw LocalMovieFileTransaction.Failure.companionPresent}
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
        guard lease.permitsCommit(token, actual: Self.currentFilename),Self.currentPairRaw.isEmpty else {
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

    /// Attach only a verified complementary copy to the unchanged selected
    /// primary. Both checks share the ORIGINAL cross-window transaction.
    /// The optional pair is published once, synchronously, as one value.
    func attachCompanion(from source:URL,expected:String,authorized:(String?)->Bool,
                         commit:(String)->Void) async throws {
        guard authorized(nil),Self.currentPairRaw.isEmpty,
              let token=lease.begin(expected:expected,actual:Self.currentFilename) else {
            throw LocalMovieFileTransaction.Failure.changedSelection
        }
        defer {lease.finish(token)}
        let files=try RainVideoStorage.fileStore()
        guard let primaryURL=files.existingURL(for:expected),
              let primaryBytes=files.existingSize(for:expected) else {throw RainVideoStorage.ImportError.invalidVideo}
        let primaryFormat=try await RainVideoStorage.orientedFormat(for:primaryURL)
        try Task.checkCancellation()
        guard authorized(nil),lease.permitsCommit(token,actual:Self.currentFilename),
              Self.currentPairRaw.isEmpty else {throw CancellationError()}
        let remaining=LocalMovieFileTransaction.maximumBytes-primaryBytes
        guard remaining>0 else {throw LocalMovieFileTransaction.Failure.tooLarge}
        let candidate=try await RainVideoStorage.prepareMovie(from:source,maximumBytes:remaining)
        var committed=false
        defer {
            // Only our own never-selected candidate may be removed.
            if !committed,Self.currentFilename != candidate,
               LocalMoviePairSelection.decode(Self.currentPairRaw,primary:Self.currentFilename)?.companion != candidate {
                try? files.removeOwnedCopy(candidate)
            }
        }
        guard let companionURL=files.existingURL(for:candidate),
              let companionBytes=files.existingSize(for:candidate),
              LocalMoviePairSelection.withinBudget(primaryBytes:primaryBytes,companionBytes:companionBytes) else {
            throw LocalMovieFileTransaction.Failure.tooLarge
        }
        let companionFormat=try await RainVideoStorage.orientedFormat(for:companionURL)
        let pair=LocalMoviePairSelection(primary:expected,companion:candidate,
            primaryFormat:primaryFormat,companionFormat:companionFormat)
        guard let raw=pair.encoded() else {throw LocalMovieFileTransaction.Failure.incompatibleOrientation}
        try Task.checkCancellation()
        guard authorized(candidate),lease.permitsCommit(token,actual:Self.currentFilename),
              Self.currentPairRaw.isEmpty,files.existingSize(for:expected)==primaryBytes,
              files.existingSize(for:candidate)==companionBytes else {throw LocalMovieFileTransaction.Failure.changedSelection}
        commit(raw)
        guard Self.currentPairRaw==raw,Self.currentFilename==expected else {throw LocalMovieFileTransaction.Failure.changedSelection}
        committed=true
    }

    /// Never infer deletion from a broken or stale association. Explicit
    /// unlink clears the atomic value first; only its valid known app copy
    /// is then removable. The primary/user original cannot be touched.
    func removeCompanion(expected:String,expectedRaw:String,commit:()->Void) throws ->String? {
        guard !expectedRaw.isEmpty,Self.currentPairRaw==expectedRaw,
              let token=lease.begin(expected:expected,actual:Self.currentFilename) else {
            throw LocalMovieFileTransaction.Failure.changedSelection
        }
        defer {lease.finish(token)}
        let pair=LocalMoviePairSelection.decode(expectedRaw,primary:expected)
        commit()
        guard Self.currentPairRaw.isEmpty,Self.currentFilename==expected else {throw LocalMovieFileTransaction.Failure.changedSelection}
        guard let pair else {return "已解除无效双画幅关联，未移除任何不明文件。"}
        let files=try RainVideoStorage.fileStore()
        guard files.existingURL(for:pair.companion) != nil else {return nil}
        do {try files.removeOwnedCopy(pair.companion);return nil}
        catch {return "已解除搭配；补充应用副本未能移除，主片和原文件不受影响。"}
    }

    func remove(expected: String, commit: () -> Void) throws {
        guard Self.currentPairRaw.isEmpty else {throw LocalMovieFileTransaction.Failure.companionPresent}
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
    private var sleepGalleryOriginalWindow:Identity?
    private var sleepGalleryRetiredWindow:ObjectIdentifier?
    private var rainPaneLayers=Set<ObjectIdentifier>()
    private var coastalLayers=Set<ObjectIdentifier>()
    private var retiredCoastalLayer:ObjectIdentifier?
    private var snowLayers=Set<ObjectIdentifier>()
    private var retiredSnowLayer:ObjectIdentifier?
    func observe(filename:String,view:UIView,layer:AVPlayerLayer,player:AVQueuePlayer) {
        self.filename=filename;self.view=view;self.layer=layer;self.player=player
        if filename=="window-live-loop.mp4",ProcessInfo.processInfo.arguments.contains("--preview-rain-pane") {
            rainPaneLayers.insert(ObjectIdentifier(layer))
        }
        if filename=="ocean-live-loop.mp4",ProcessInfo.processInfo.arguments.contains("--preview-coastal-window") {
            coastalLayers.insert(ObjectIdentifier(layer))
        }
        if filename=="snow-live-loop.mp4",ProcessInfo.processInfo.arguments.contains("--preview-snow-train-window") {
            snowLayers.insert(ObjectIdentifier(layer))
        }
    }
    func remove(layer:AVPlayerLayer) {
        rainPaneLayers.remove(ObjectIdentifier(layer))
        coastalLayers.remove(ObjectIdentifier(layer))
        snowLayers.remove(ObjectIdentifier(layer))
        if self.layer===layer {filename=nil;view=nil;self.layer=nil;player=nil}
    }
    /// Actual source and native geometry for a rejected coastal proof.
    /// No new player or fabricated readiness value.
    func coastDiagnostic(aperture:TrainJourneyPolicy.Aperture?,original:Identity)->String {
        let identity=ready(filename:"ocean-live-loop.mp4")
        let geometry=coastReady(aperture:aperture)
        let frame=view.flatMap {item in item.window.map{item.convert(item.bounds,to:$0)}}
        let layerInfo="layerBounds=\(String(describing:layer?.bounds)) videoRect=\(String(describing:layer?.videoRect))"
        return "coastalLayers=\(coastalLayers.count) nativeFirstFrame=\(identity != nil) sameIdentity=\(identity==original) exactGeometry=\(geometry != nil) exactSame=\(geometry==original) frame=\(String(describing:frame)) \(layerInfo)"
    }
    func rainPaneReady(aperture:TrainJourneyPolicy.Aperture?)->Identity? {
        guard rainPaneLayers.count==1,let identity=ready(filename:"window-live-loop.mp4"),
              rainPaneLayers.contains(identity.layer),let view,let layer,let window=view.window,
              window.isKeyWindow,window.windowScene?.activationState == .foregroundActive else {return nil}
        let frame=view.convert(view.bounds,to:window)
        let expected:CGRect
        if let aperture {
            expected=CGRect(x:CGFloat(aperture.x)+window.bounds.minX,y:CGFloat(aperture.y)+window.bounds.minY,
                            width:CGFloat(aperture.width),height:CGFloat(aperture.height))
            let source=layer.videoRect
            guard abs(aperture.width/aperture.height-16.0/9.0)<0.001,
                  layer.videoGravity == .resizeAspect,
                  abs(source.width-layer.bounds.width)<=2.5,abs(source.height-layer.bounds.height)<=2.5,
                  abs(source.midX-layer.bounds.midX)<=2.5,abs(source.midY-layer.bounds.midY)<=2.5 else {return nil}
        } else {
            expected=window.bounds
            guard layer.videoGravity == .resizeAspectFill else {return nil}
        }
        guard window.bounds.insetBy(dx:-2.5,dy:-2.5).contains(expected),
              abs(frame.minX-expected.minX)<=2.5,abs(frame.minY-expected.minY)<=2.5,
              abs(frame.width-expected.width)<=2.5,abs(frame.height-expected.height)<=2.5,
              abs(layer.bounds.width-expected.width)<=2.5,abs(layer.bounds.height-expected.height)<=2.5 else {return nil}
        return identity
    }
    func coastReady(aperture:TrainJourneyPolicy.Aperture?)->Identity? {
        guard coastalLayers.count==1,let identity=ready(filename:"ocean-live-loop.mp4"),
              coastalLayers.contains(identity.layer),let view,let layer,let window=view.window,
              window.isKeyWindow,window.windowScene?.activationState == .foregroundActive else {return nil}
        let frame=view.convert(view.bounds,to:window)
        let expected:CGRect
        if let aperture {
            expected=CGRect(x:CGFloat(aperture.x)+window.bounds.minX,y:CGFloat(aperture.y)+window.bounds.minY,
                            width:CGFloat(aperture.width),height:CGFloat(aperture.height))
            let source=layer.videoRect
            // The current mounted source is genuinely 1920x1080 and the
            // new 16:9 aperture retains that image without a tall crop.
            guard abs(aperture.width/aperture.height-16.0/9.0)<0.001,
                  layer.videoGravity == .resizeAspectFill,
                  abs(source.width-layer.bounds.width)<=2.5,abs(source.height-layer.bounds.height)<=2.5,
                  abs(source.midX-layer.bounds.midX)<=2.5,abs(source.midY-layer.bounds.midY)<=2.5 else {return nil}
        } else {expected=window.bounds}
        guard abs(frame.minX-expected.minX)<=2.5,abs(frame.minY-expected.minY)<=2.5,
              abs(frame.width-expected.width)<=2.5,abs(frame.height-expected.height)<=2.5,
              abs(layer.bounds.width-expected.width)<=2.5,abs(layer.bounds.height-expected.height)<=2.5 else {return nil}
        return identity
    }
    func coastalRetired(layer:AVPlayerLayer,player:AVQueuePlayer) {
        guard coastalLayers.contains(ObjectIdentifier(layer)),layer.player==nil,player.rate==0,
              player.items().isEmpty else {return}
        retiredCoastalLayer=ObjectIdentifier(layer)
    }
    func resetCoastalRetirement() {retiredCoastalLayer=nil}
    func coastReleased(_ old:Identity)->Bool {
        coastalLayers.isEmpty && retiredCoastalLayer==old.layer && ready(filename:"ocean-live-loop.mp4")==nil
    }
    func snowReady(aperture:TrainJourneyPolicy.Aperture?)->Identity? {
        guard snowLayers.count==1,let identity=ready(filename:"snow-live-loop.mp4"),
              snowLayers.contains(identity.layer),let view,let layer,let window=view.window,
              window.isKeyWindow,window.windowScene?.activationState == .foregroundActive else {return nil}
        let frame=view.convert(view.bounds,to:window)
        let expected:CGRect
        if let aperture {
            expected=CGRect(x:CGFloat(aperture.x)+window.bounds.minX,y:CGFloat(aperture.y)+window.bounds.minY,
                            width:CGFloat(aperture.width),height:CGFloat(aperture.height))
            let source=layer.videoRect
            // The original actual source-size guard is 1080x1920. Even
            // on a horizontal device this single pane fits all its pixels.
            guard abs(aperture.width/aperture.height-9.0/16.0)<0.001,
                  layer.videoGravity == .resizeAspect,
                  abs(source.width-layer.bounds.width)<=2.5,abs(source.height-layer.bounds.height)<=2.5,
                  abs(source.midX-layer.bounds.midX)<=2.5,abs(source.midY-layer.bounds.midY)<=2.5 else {return nil}
        } else {
            expected=window.bounds
            guard layer.videoGravity == .resizeAspectFill else {return nil}
        }
        guard window.bounds.insetBy(dx:-2.5,dy:-2.5).contains(expected),
              abs(frame.minX-expected.minX)<=2.5,abs(frame.minY-expected.minY)<=2.5,
              abs(frame.width-expected.width)<=2.5,abs(frame.height-expected.height)<=2.5,
              abs(layer.bounds.width-expected.width)<=2.5,abs(layer.bounds.height-expected.height)<=2.5 else {return nil}
        return identity
    }
    func snowRetired(layer:AVPlayerLayer,player:AVQueuePlayer) {
        guard snowLayers.contains(ObjectIdentifier(layer)),layer.player==nil,player.rate==0,
              player.items().isEmpty else {return}
        retiredSnowLayer=ObjectIdentifier(layer)
    }
    func resetSnowRetirement() {retiredSnowLayer=nil}
    func snowReleased(_ old:Identity)->Bool {
        snowLayers.isEmpty && retiredSnowLayer==old.layer && ready(filename:"snow-live-loop.mp4")==nil
    }
    func snowDiagnostic(aperture:TrainJourneyPolicy.Aperture?)->String {
        "layers=\(snowLayers.count) framedReady=\(snowReady(aperture:aperture) != nil) "+diagnostic(filename:"snow-live-loop.mp4")
    }
    func ready(filename expected:String)->Identity? {
        guard filename==expected,let view,let layer,let player,view.window != nil,
              layer.player===player,layer.isReadyForDisplay,layer.opacity==1,player.rate>0,
              player.isMuted,player.volume==0,layer.bounds.width>0,layer.bounds.height>0,
              layer.videoRect.width>0,layer.videoRect.height>0,
              let asset=player.currentItem?.asset as? AVURLAsset,asset.url.isFileURL,
              asset.url.lastPathComponent==expected else {return nil}
        // The current source-specific encoded dimensions must be the actual
        // mounted AVC/HEVC presentation size, not a simulated source label.
        let sourceSize:CGSize?
        switch expected {
        case "rain-live-loop.mp4","ocean-live-loop.mp4","window-live-loop.mp4","fireplace-live-loop.mp4","creek-live-loop.mp4":
            sourceSize=CGSize(width:1920,height:1080)
        case "snow-live-loop.mp4":
            sourceSize=CGSize(width:1080,height:1920)
        default:
            sourceSize=nil
        }
        if let sourceSize {
            guard let actual=player.currentItem?.presentationSize,
                  abs(actual.width-sourceSize.width)<=1,abs(actual.height-sourceSize.height)<=1 else {return nil}
        }
        return Identity(view:ObjectIdentifier(view),layer:ObjectIdentifier(layer),player:ObjectIdentifier(player))
    }
    /// The explicitly selected sleep gallery window must be the real
    /// new bundled movie in the actual immersive owner, not an old photo.
    func rememberActiveSleepGalleryWindow(filename:String,window:UIWindow)->Identity? {
        guard sleepGalleryWindowReady(filename:filename,window:window),let identity=ready(filename:filename) else {return nil}
        sleepGalleryOriginalWindow=identity;sleepGalleryRetiredWindow=nil
        return identity
    }
    func activeSleepGalleryWindowRetired(layer:AVPlayerLayer,player:AVQueuePlayer) {
        guard let original=sleepGalleryOriginalWindow,original.layer==ObjectIdentifier(layer),
              original.player==ObjectIdentifier(player),layer.player==nil,player.rate==0,player.items().isEmpty else {return}
        sleepGalleryRetiredWindow=original.layer
    }
    func activeSleepGalleryWindowReleased(_ original:Identity)->Bool {
        sleepGalleryOriginalWindow==original && sleepGalleryRetiredWindow==original.layer &&
            layer.map{ObjectIdentifier($0)} != original.layer && player.map{ObjectIdentifier($0)} != original.player
    }
    func sleepGalleryWindowReady(filename expected:String,window:UIWindow)->Bool {
        guard ["window-live-loop.mp4","window-hd-loop.mp4"].contains(expected),
              let identity=ready(filename:expected),let view,let player,
              view.window===window,window.isKeyWindow,!window.isHidden,
              let cover=window.rootViewController?.presentedViewController,
              let coverView=cover.viewIfLoaded,coverView.window===window,
              view.isDescendant(of:coverView),
              let asset=player.currentItem?.asset as? AVURLAsset,
              let bundled=Bundle.main.url(forResource:String(expected.dropLast(4)),withExtension:"mp4"),
              asset.url.standardizedFileURL==bundled.standardizedFileURL,
              let size=player.currentItem?.presentationSize,size.width>0,size.height>0,
              ObjectIdentifier(player)==identity.player else {return false}
        return window.bounds.insetBy(dx:-2.5,dy:-2.5).contains(view.convert(view.bounds,to:window))
    }
    func diagnostic(filename expected:String)->String {
        let asset=player?.currentItem?.asset as? AVURLAsset
        let matches=asset?.url.isFileURL==true && asset?.url.lastPathComponent==expected
        return "filenameMatches=\(filename==expected) nativeWindow=\(view?.window != nil) layer=\(layer != nil) player=\(player != nil) layerOwnsPlayer=\(layer?.player === player) ready=\(layer?.isReadyForDisplay == true) opacity=\(String(describing:layer?.opacity)) rate=\(String(describing:player?.rate)) muted=\(player?.isMuted == true) gain=\(String(describing:player?.volume)) bounds=\(String(describing:layer?.bounds)) videoRect=\(String(describing:layer?.videoRect)) pixels=\(String(describing:player?.currentItem?.presentationSize)) bundleMatches=\(matches)"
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

#endif

/// Actual UIView bounds, not a prior SwiftUI GeometryReader proposal.
/// Shared by the production mixer ownership gate and DEBUG fixture callers.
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

#if DEBUG && targetEnvironment(simulator)
/// A separate fixture probe for controls inside actual scrolling content.
/// Unlike the production owner probe, it can observe an attached off-screen
/// child solely to scroll it into view. A real action still requires an
/// entirely visible 44pt control in the current foreground native window.
@MainActor struct NativeScrollableControlProbe:UIViewRepresentable {
    var minimum:CGFloat=44
    let report:(UUID,UIView?)->Void
    final class Probe:UIView {
        let identity=UUID()
        var minimum:CGFloat=44
        var report:((UUID,UIView?)->Void)?
        func observe() {
            guard window != nil,bounds.width>=minimum,bounds.height>=minimum else {
                report?(identity,nil);return
            }
            report?(identity,self)
        }
        override func didMoveToWindow() {super.didMoveToWindow();observe()}
        override func layoutSubviews() {super.layoutSubviews();observe()}
    }
    func makeUIView(context:Context)->Probe {
        let view=Probe();view.minimum=minimum;view.report=report
        view.isUserInteractionEnabled=false;view.backgroundColor = .clear
        return view
    }
    func updateUIView(_ view:Probe,context:Context) {view.minimum=minimum;view.report=report;view.observe()}
    static func dismantleUIView(_ view:Probe,coordinator:()) {
        view.report?(view.identity,nil);view.report=nil
    }
}

/// Only real UIKit scrolling; never call an action on a clipped target.
@MainActor enum NativeSmokeScrollVisibility {
    private static func foregroundWindow(_ view:UIView)->UIWindow? {
        guard let window=view.window,!window.isHidden,window.windowScene?.activationState == .foregroundActive,
              view.bounds.width>=44,view.bounds.height>=44 else {return nil}
        return window
    }
    static func visible(_ view:UIView)->Bool {
        guard let window=foregroundWindow(view),!view.isHidden,view.alpha>0.01 else {return false}
        let frame=view.convert(view.bounds,to:window)
        guard window.bounds.insetBy(dx:-1,dy:-1).contains(frame) else {return false}
        var parent=view.superview
        while let ancestor=parent {
            guard !ancestor.isHidden,ancestor.alpha>0.01 else {return false}
            if ancestor.clipsToBounds &&
                !ancestor.convert(ancestor.bounds,to:window).insetBy(dx:-1,dy:-1).contains(frame) {return false}
            parent=ancestor.superview
        }
        return true
    }
    static func reveal(_ view:UIView)->Bool {
        if visible(view) {return true}
        guard let window=foregroundWindow(view),!view.isHidden else {return false}
        var parent=view.superview
        while let ancestor=parent {
            guard ancestor.window===window,!ancestor.isHidden,ancestor.alpha>0.01 else {return false}
            if let scroll=ancestor as? UIScrollView,scroll.isScrollEnabled {
                let target=view.convert(view.bounds,to:scroll)
                scroll.scrollRectToVisible(target,animated:false)
                scroll.layoutIfNeeded()
            }
            parent=ancestor.superview
        }
        // Layout or an animation may settle only on a later polling turn.
        return visible(view)
    }
    static func describe(_ view:UIView?)->String {
        guard let view else {return "no-view"}
        guard let window=view.window else {return "no-window"}
        let frame=view.convert(view.bounds,to:window)
        return "bounds=\(view.bounds) frame=\(frame) window=\(window.bounds) visible=\(visible(view)) foreground=\(window.windowScene?.activationState == .foregroundActive)"
    }
}
#endif

/// A weak actual native owner for the user's one explicit inspection.
@MainActor private final class LocalMovieInspectionOwner {
    private weak var view:UIView?
    private weak var window:UIWindow?
    private var id:UUID?
    func observe(id:UUID,view:UIView?) {
        if let view,let window=view.window {self.id=id;self.view=view;self.window=window}
        else if self.id==id {self.id=nil;self.view=nil}
    }
    var windowID:ObjectIdentifier? {window.map{ObjectIdentifier($0)}}
    var active:Bool {
        guard let window,window.isKeyWindow,!window.isHidden else {return false}
        return UIApplication.shared.applicationState == .active && window.windowScene?.activationState == .foregroundActive
    }
    var entryActive:Bool {active && view?.window===window && view != nil}
}

/// This button takes no action until the user opens the read-only ticket.
@MainActor struct LocalMovieInspectionEntry:View {
    let workspace:FocusWorkspaceMode
    let eligible:Bool
    let accent:Color
    @Environment(\.scenePhase) private var phase
    @AppStorage("rain.localMoviePresentation") private var observedFraming=""
    @AppStorage("rain.videoFilename") private var observedFilename=""
    @AppStorage(LocalMoviePairSelection.defaultsKey) private var observedPair=""
    @AppStorage("workspace.mode") private var observedWorkspace=""
    @State private var owner=LocalMovieInspectionOwner()
    @State private var request:LocalMovieInspectionRequest?
    @State private var requestWindow:ObjectIdentifier?

    private func currentAllowed(_ value:LocalMovieInspectionRequest)->Bool {
        value.permits(current:.capture(),activeID:request?.id,owner:workspace,
                      visible:eligible && owner.active && owner.windowID != nil &&
                          owner.windowID==requestWindow && phase != .background)
    }
    @discardableResult private func open()->Bool {
        guard request==nil,eligible,owner.entryActive,phase != .background,
              let window=owner.windowID,
              let choice=LocalMovieInspectionRequest(selection:.capture(),owner:workspace) else {return false}
        requestWindow=window;request=choice
        return true
    }
    private func close(_ id:UUID) {
        if request?.id==id {request=nil;requestWindow=nil}
    }
    var body:some View {
        Button {_=open()} label: {
            Label("原画检票",systemImage:"viewfinder")
                .font(.caption.weight(.medium)).frame(minWidth:44,minHeight:44)
        }.buttonStyle(.glass).tint(accent)
            .accessibilityHint("仅查看已选本地影片的实际像素和示意画幅，不切换或加载第二播放器")
            .background {
                NativeControlMountProbe {id,view in
                    owner.observe(id:id,view:view)
                    #if DEBUG && targetEnvironment(simulator)
                    if ProcessInfo.processInfo.arguments.contains("--preview-local-movie-fit") {
                        LocalMovieInspectionSmoke.shared.entry(id:id,view:view,action:open)
                    }
                    #endif
                }.allowsHitTesting(false).accessibilityHidden(true)
            }
            .sheet(item:$request) {value in
                LocalMovieInspectionSheet(request:value,allowed:{currentAllowed(value)},
                    close:{close(value.id)}).id(value.id)
                    .presentationDetents([.large])
            }
            .onDisappear {request=nil;requestWindow=nil}
            .onChange(of:phase) {_,value in if value != .active {request=nil;requestWindow=nil}}
            .onChange(of:eligible) {_,value in if !value {request=nil;requestWindow=nil}}
            .onChange(of:observedFraming) {_,_ in if let value=request,!currentAllowed(value) {close(value.id)}}
            .onChange(of:observedFilename) {_,_ in if let value=request,!currentAllowed(value) {close(value.id)}}
            .onChange(of:observedPair) {_,_ in if let value=request,!currentAllowed(value) {close(value.id)}}
            .onChange(of:observedWorkspace) {_,_ in if let value=request,!currentAllowed(value) {close(value.id)}}
            .onReceive(NotificationCenter.default.publisher(for:UIWindow.didResignKeyNotification)) {note in
                if let window=note.object as? UIWindow,ObjectIdentifier(window)==requestWindow {
                    request=nil;requestWindow=nil
                }
            }
            .onReceive(NotificationCenter.default.publisher(for:UserDefaults.didChangeNotification)) {_ in
                if let value=request,!currentAllowed(value) {close(value.id)}
            }
    }
}

/// No filename, path, artwork, video track samples or user metadata is rendered.
@MainActor private struct LocalMovieInspectionSheet:View {
    let request:LocalMovieInspectionRequest
    let allowed:@MainActor ()->Bool
    let close:@MainActor ()->Void
    @State private var format:LocalMovieOrientedFormat?
    @State private var unavailable=false
    @State private var landscape=false
    @Environment(\.dynamicTypeSize) private var dynamicType

    private var projected:LocalMovieInspectionGeometry? {
        guard let format else {return nil}
        return LocalMovieInspectionGeometry(format:format,width:landscape ? 16:9,height:landscape ? 9:16)
    }
    private func loadFormat() async {
        guard allowed(),let files=try? RainVideoStorage.fileStore(),
              let bytes=files.existingSize(for:request.selection.filename),bytes>0,bytes<=LocalMovieFileTransaction.maximumBytes,
              let url=files.existingURL(for:request.selection.filename) else {unavailable=true;return}
        do {
            let value=try await RainVideoStorage.orientedFormat(for:url)
            try Task.checkCancellation()
            guard allowed(),files.existingSize(for:request.selection.filename)==bytes,
                  files.existingURL(for:request.selection.filename)==url else {return}
            format=value
        } catch {
            if !Task.isCancelled,allowed() {unavailable=true}
        }
    }

    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    Text("已选本地影片 · 旋转调整后原画").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    if let format,let projected {
                        Text("\(Int(format.width.rounded())) × \(Int(format.height.rounded())) px")
                            .font(.system(.title,design:.rounded).weight(.medium)).monospacedDigit()
                            #if DEBUG && targetEnvironment(simulator)
                            .background {
                                if ProcessInfo.processInfo.arguments.contains("--preview-local-movie-fit") {
                                    NativeControlMountProbe(minimum:1) {id,view in
                                        LocalMovieInspectionSmoke.shared.detail(id:id,view:view,format:format,
                                            geometry:projected,landscape:landscape,allowed:allowed,close:close)
                                    }.allowsHitTesting(false).accessibilityHidden(true)
                                }
                            }
                            #endif
                        Text(format.orientation == .landscape ? "横画幅":"竖画幅").font(.subheadline)
                        Picker("示意窗口",selection:$landscape) {
                            Text("竖屏 9:16").tag(false);Text("横屏 16:9").tag(true)
                        }.pickerStyle(.segmented)
                        let layout=dynamicType.isAccessibilitySize ? AnyLayout(VStackLayout(spacing:12)):AnyLayout(HStackLayout(alignment:.top,spacing:14))
                        layout {
                            diagram("完整显示",frame:projected.fit,fill:false)
                            diagram("居中填满",frame:projected.fill,fill:true)
                        }.frame(maxWidth:.infinity)
                        Text("居中填满约保留 \(Int((projected.retainedArea*100).rounded()))% 原画面积；完整显示保留全部，可能留边。")
                            .font(.subheadline)
                        Text("按明确示意比例计算，不是当前真实窗洞或画质评分。影片与声音未改变。")
                            .font(.caption).foregroundStyle(.secondary)
                    } else if unavailable {
                        Text("未能核对原画尺寸和方向。原选择保持不变。").font(.subheadline)
                    } else {
                        ProgressView("读取原画尺寸…")
                    }
                }.padding(20)
            }.navigationTitle("原画检票").navigationBarTitleDisplayMode(.inline)
                .toolbar {ToolbarItem(placement:.confirmationAction){Button("关闭"){close()}}}
        }.task {await loadFormat()}
    }

    private func diagram(_ title:String,frame:LocalMovieFrame,fill:Bool)->some View {
        let w:Double=landscape ? 16:9, h:Double=landscape ? 9:16
        return VStack(spacing:8) {
            Canvas {context,size in
                let sx=Double(size.width)/w,sy=Double(size.height)/h
                let viewport=CGRect(origin:.zero,size:size)
                var clipped=context
                clipped.clip(to:Path(viewport))
                clipped.fill(Path(viewport),with:.color(Color(red:0.08,green:0.12,blue:0.15)))
                let rect=CGRect(x:CGFloat(frame.x*sx),y:CGFloat(frame.y*sy),
                                width:CGFloat(frame.width*sx),height:CGFloat(frame.height*sy))
                let pigment=fill ? Color(red:0.79,green:0.52,blue:0.21):Color(red:0.18,green:0.72,blue:0.66)
                clipped.fill(Path(rect),with:.color(pigment))
            }.frame(width:landscape ? 132:96,height:landscape ? 74.25:170.6667)
                .accessibilityHidden(true)
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if ProcessInfo.processInfo.arguments.contains("--preview-local-movie-fit") {
                        NativeControlMountProbe(minimum:1) {id,view in
                            LocalMovieInspectionSmoke.shared.diagram(id:id,view:view,fill:fill,frame:frame,landscape:landscape)
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
            Text(title).font(.caption.weight(.medium))
        }.frame(maxWidth:.infinity)
    }
}

#if DEBUG && targetEnvironment(simulator)
/// Actual mounted inspection entry, native sheet result and both diagrams.
@MainActor final class LocalMovieInspectionSmoke {
    static let shared=LocalMovieInspectionSmoke()
    private struct Entry {
        weak var view:UIView?
        let action:@MainActor ()->Bool
    }
    struct Detail {
        weak var view:UIView?
        let format:LocalMovieOrientedFormat
        let geometry:LocalMovieInspectionGeometry
        let landscape:Bool
        let allowed:@MainActor ()->Bool
        let close:@MainActor ()->Void
    }
    private struct Diagram {
        weak var view:UIView?
        let fill:Bool
        let frame:LocalMovieFrame
        let landscape:Bool
    }
    private var entries:[UUID:Entry]=[:]
    private var details:[UUID:Detail]=[:]
    private var diagrams:[UUID:Diagram]=[:]
    func entry(id:UUID,view:UIView?,action:@escaping @MainActor ()->Bool) {
        if let view {entries[id]=Entry(view:view,action:action)} else {entries[id]=nil}
    }
    func detail(id:UUID,view:UIView?,format:LocalMovieOrientedFormat,geometry:LocalMovieInspectionGeometry,
                landscape:Bool,allowed:@escaping @MainActor ()->Bool,close:@escaping @MainActor ()->Void) {
        if let view {details[id]=Detail(view:view,format:format,geometry:geometry,landscape:landscape,allowed:allowed,close:close)}
        else {details[id]=nil}
    }
    func diagram(id:UUID,view:UIView?,fill:Bool,frame:LocalMovieFrame,landscape:Bool) {
        if let view {diagrams[id]=Diagram(view:view,fill:fill,frame:frame,landscape:landscape)}
        else {diagrams[id]=nil}
    }
    private func live(_ view:UIView?,minimum:CGFloat)->Bool {
        guard let view,let window=view.window,window.isKeyWindow,window.windowScene?.activationState == .foregroundActive,
              view.bounds.width>=minimum,view.bounds.height>=minimum else {return false}
        return window.bounds.insetBy(dx:-1,dy:-1).contains(view.convert(view.bounds,to:window))
    }
    var entryReady:Bool {entries.values.filter{live($0.view,minimum:44)}.count==1}
    func open()->Bool {
        let values=entries.values.filter{live($0.view,minimum:44)}
        guard values.count==1,let one=values.first else {return false}
        return one.action()
    }
    var actualDetail:Detail? {
        let values=details.values.filter{live($0.view,minimum:1)}
        guard values.count==1,let one=values.first,one.allowed(),!one.landscape,
              diagrams.count==2 else {return nil}
        let fit=diagrams.values.filter{!$0.fill},fill=diagrams.values.filter{$0.fill}
        guard fit.count==1,fill.count==1,let a=fit.first,let b=fill.first,
              live(a.view,minimum:20),live(b.view,minimum:20),!a.landscape,!b.landscape,
              a.frame==one.geometry.fit,b.frame==one.geometry.fill,
              let av=a.view,let bv=b.view,abs(av.bounds.width/av.bounds.height-9.0/16.0)<0.035,
              abs(bv.bounds.width/bv.bounds.height-9.0/16.0)<0.035,
              av.window===bv.window,
              av.convert(av.bounds,to:av.window).maxX<=bv.convert(bv.bounds,to:bv.window).minX
        else {return nil}
        return one
    }
    var absent:Bool {details.isEmpty && diagrams.isEmpty}
}
#endif

#if DEBUG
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
    func inspectionMatches(_ format:LocalMovieOrientedFormat)->Bool {
        guard dynamicReady,let layer=videoLayer,let player=videoPlayer,
              originalLayer===layer,originalPlayer===player,
              let size=player.currentItem?.presentationSize,
              abs(Double(size.width)-format.width)<=2.5,abs(Double(size.height)-format.height)<=2.5,
              let actual=LocalMovieInspectionGeometry(format:format,width:Double(layer.bounds.width),
                                                      height:Double(layer.bounds.height)) else {return false}
        return abs(CGFloat(actual.fit.width)-layer.videoRect.width)<=2.5 &&
            abs(CGFloat(actual.fit.height)-layer.videoRect.height)<=2.5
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
            LocalMovieStillIdentity.capture(selectedFilename:identity.filename)==identity &&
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
                                    if ProcessInfo.processInfo.arguments.contains("--preview-local-movie-fit") ||
                                       ProcessInfo.processInfo.arguments.contains("--movie-pair-token") {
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

#if DEBUG && targetEnvironment(simulator)
/// Native layer/player evidence for the actual two-film aperture switch.
/// Weak references cannot retain an old decoder or manufacture readiness.
@MainActor final class LocalMoviePairSmoke {
    static let shared=LocalMoviePairSmoke()
    struct Identity:Equatable {
        let view:ObjectIdentifier
        let layer:ObjectIdentifier
        let player:ObjectIdentifier
        let filename:String
    }
    private final class Mount {
        let filename:String
        weak var view:UIView?
        weak var layer:AVPlayerLayer?
        weak var player:AVQueuePlayer?
        let aperture:CGSize?
        let framePresented:Bool
        let presentation:LocalMoviePresentation
        init(filename:String,view:UIView,layer:AVPlayerLayer,player:AVQueuePlayer,aperture:CGSize?,
             framePresented:Bool,presentation:LocalMoviePresentation) {
            self.filename=filename;self.view=view;self.layer=layer;self.player=player;self.aperture=aperture
            self.framePresented=framePresented;self.presentation=presentation
        }
    }
    private var mounts:[ObjectIdentifier:Mount]=[:]
    private weak var retiredPlayer:AVQueuePlayer?
    private var retiredPlayerID:ObjectIdentifier?
    private var retiringLayerID:ObjectIdentifier?
    private var detachedBeforeReplacement=false

    func observe(filename:String,view:UIView,layer:AVPlayerLayer,player:AVQueuePlayer,aperture:CGSize?,
                 framePresented:Bool,presentation:LocalMoviePresentation) {
        mounts[ObjectIdentifier(layer)]=Mount(filename:filename,view:view,layer:layer,player:player,
            aperture:aperture,framePresented:framePresented,presentation:presentation)
    }
    func beforeRetirement(layer:AVPlayerLayer,player:AVQueuePlayer) {
        retiredPlayer=player;retiredPlayerID=ObjectIdentifier(player);retiringLayerID=ObjectIdentifier(layer)
        detachedBeforeReplacement=false
    }
    func afterRetirement(layer:AVPlayerLayer) {
        guard retiringLayerID==ObjectIdentifier(layer) else {return}
        detachedBeforeReplacement=layer.player==nil &&
            (retiredPlayer?.items().isEmpty ?? true) && (retiredPlayer?.rate==0 || retiredPlayer==nil)
    }
    func remove(layer:AVPlayerLayer) {mounts[ObjectIdentifier(layer)]=nil}
    var noLivePlayers:Bool {mounts.values.allSatisfy{$0.player==nil && $0.layer?.player==nil}}
    // Failure cleanup may leave the bundled fallback mounted. Only our
    // fixture-owned local decoder must actually be detached before unlink.
    var noLocalPlayers:Bool {
        mounts.values.filter{LocalMovieFileTransaction.ownsFilename($0.filename)}
            .allSatisfy{$0.player==nil && $0.layer?.player==nil}
    }
    func released(_ prior:Identity)->Bool {
        retiredPlayerID==prior.player && retiringLayerID==prior.layer &&
            detachedBeforeReplacement && retiredPlayer==nil
    }
    func ready(filename:String,format:LocalMovieOrientedFormat)->Identity? {
        let live=mounts.values.filter{$0.player != nil || $0.layer?.player != nil}
        guard live.count==1,let m=live.first,m.filename==filename,m.framePresented,m.presentation == .cabinComplete,
              let view=m.view,view.window != nil,let layer=m.layer,let player=m.player,
              layer.player===player,layer.isReadyForDisplay,layer.opacity==1,player.rate>0,
              player.isMuted,player.volume==0,layer.videoGravity == .resizeAspect,
              let aperture=m.aperture,abs(aperture.width-layer.bounds.width)<=2.5,
              abs(aperture.height-layer.bounds.height)<=2.5,
              LocalMovieOrientedFormat(width:Double(aperture.width),height:Double(aperture.height)).orientation==format.orientation,
              let size=player.currentItem?.presentationSize,
              abs(Double(size.width)-format.width)<=1,abs(Double(size.height)-format.height)<=1,
              let expected=LocalMoviePresentation.cabinComplete.frame(width:Double(aperture.width),height:Double(aperture.height),
                  sourceWidth:Double(size.width),sourceHeight:Double(size.height)) else {return nil}
        let rect=layer.videoRect
        guard abs(rect.width-CGFloat(expected.width))<=2.5,abs(rect.height-CGFloat(expected.height))<=2.5,
              abs(rect.midX-layer.bounds.midX)<=2.5,abs(rect.midY-layer.bounds.midY)<=2.5,
              layer.bounds.insetBy(dx:-2.5,dy:-2.5).contains(rect) else {return nil}
        return Identity(view:ObjectIdentifier(view),layer:ObjectIdentifier(layer),player:ObjectIdentifier(player),filename:filename)
    }
}
#endif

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
    #if targetEnvironment(simulator)
    @Environment(\.nightSleeperAperture) private var nightSleeperAperture
    #endif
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
            let layer=view.playerLayer
            #if DEBUG && targetEnvironment(simulator)
            if ProcessInfo.processInfo.arguments.contains("--movie-pair-token"),let old=context.coordinator.player {
                LocalMoviePairSmoke.shared.beforeRetirement(layer:layer,player:old)
            }
            #endif
            // Detach, stop and empty the old queue before a replacement AV
            // object is constructed. One stable UIView/AVLayer per local URL
            // transition, even as the aperture changes from tall to wide.
            layer.opacity=0
            layer.player=nil
            context.coordinator.reset()
            #if DEBUG && targetEnvironment(simulator)
            if ProcessInfo.processInfo.arguments.contains("--movie-pair-token") {
                LocalMoviePairSmoke.shared.afterRetirement(layer:layer)
            }
            #endif
            let asset:AVURLAsset
            if LocalMovieFileTransaction.ownsFilename(url.lastPathComponent) {
                guard let local=RainVideoStorage.localAsset(for:url) else {return}
                asset=local
            } else {asset=AVURLAsset(url:url)}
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
            let item = AVPlayerItem(asset:asset)
            context.coordinator.looper = AVPlayerLooper(player: player, templateItem: item)
            context.coordinator.player = player
            context.coordinator.url = url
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
            (trainGlanceExterior && (cabinArgs.contains("--preview-window-glance") || cabinArgs.contains("--preview-pause-cabin")))),
           trainApertureEvidence != nil,
           ["rain-landscape-live-loop.mp4","rain-live-loop.mp4"].contains(url.lastPathComponent),
           let player=context.coordinator.player {
            CabinToneSmoke.shared.observeVideo(view:view,layer:view.playerLayer,player:player)
        }
        let previewArgs=ProcessInfo.processInfo.arguments
        if ((previewArgs.contains("--standard-video-token") &&
               ["window-live-loop.mp4","snow-live-loop.mp4","ocean-live-loop.mp4","fireplace-live-loop.mp4"].contains(url.lastPathComponent)) ||
            (previewArgs.contains("--rain-landscape-token") &&
               ["rain-landscape-live-loop.mp4","rain-live-loop.mp4"].contains(url.lastPathComponent)) ||
            (previewArgs.contains("--preview-snow-bedroom") &&
               ["window-live-loop.mp4","window-hd-loop.mp4"].contains(url.lastPathComponent))),
           let player=context.coordinator.player {
            StandardVideoCaptureSmoke.shared.observe(filename:url.lastPathComponent,view:view,layer:view.playerLayer,player:player)
        }
        if (ProcessInfo.processInfo.arguments.contains("--preview-local-movie-fit") ||
            ProcessInfo.processInfo.arguments.contains("--movie-pair-token")),let player=context.coordinator.player {
            LocalMovieStillSmoke.shared.observeVideo(filename:url.lastPathComponent,presentation:presentation,
                view:view,layer:view.playerLayer,player:player,aperture:trainApertureEvidence)
        }
        #if targetEnvironment(simulator)
        if SleepFinalDimPreviewSmoke.requested,let player=context.coordinator.player {
            SleepFinalDimPreviewSmoke.shared.video(name:url.lastPathComponent,view:view,layer:view.playerLayer,player:player)
        }
        if SleepNightSleeperSmoke.requested,nightSleeperAperture != nil,let player=context.coordinator.player {
            SleepNightSleeperSmoke.shared.video(name:url.lastPathComponent,view:view,layer:view.playerLayer,player:player)
        }
        if ProcessInfo.processInfo.arguments.contains("--movie-pair-token"),let player=context.coordinator.player {
            LocalMoviePairSmoke.shared.observe(filename:url.lastPathComponent,view:view,layer:view.playerLayer,
                player:player,aperture:trainApertureEvidence,framePresented:context.coordinator.geometryFramePresented,
                presentation:presentation)
        }
        #endif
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
           ProcessInfo.processInfo.arguments.contains("--preview-window-glance") ||
           ProcessInfo.processInfo.arguments.contains("--preview-pause-cabin") {
            CabinToneSmoke.shared.removeVideo(layer:uiView.playerLayer)
        }
        #endif
        #if DEBUG && targetEnvironment(simulator)
        if SleepFinalDimPreviewSmoke.requested {
            SleepFinalDimPreviewSmoke.shared.removeVideo(layer:uiView.playerLayer)
        }
        if SleepNightSleeperSmoke.requested,let old=coordinator.player {
            SleepNightSleeperSmoke.shared.beforeRetirement(layer:uiView.playerLayer,player:old)
        }
        if ProcessInfo.processInfo.arguments.contains("--movie-pair-token"),let old=coordinator.player {
            LocalMoviePairSmoke.shared.beforeRetirement(layer:uiView.playerLayer,player:old)
        }
        #endif
        #if DEBUG
        let coastalPlayer=ProcessInfo.processInfo.arguments.contains("--preview-coastal-window") ? coordinator.player:nil
        let snowPlayer=ProcessInfo.processInfo.arguments.contains("--preview-snow-train-window") ? coordinator.player:nil
        let sleepGalleryPlayer=ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") ? coordinator.player:nil
        #endif
        uiView.playerLayer.player = nil
        coordinator.reset()
        #if DEBUG
        if let coastalPlayer {
            StandardVideoCaptureSmoke.shared.coastalRetired(layer:uiView.playerLayer,player:coastalPlayer)
        }
        if let snowPlayer {
            StandardVideoCaptureSmoke.shared.snowRetired(layer:uiView.playerLayer,player:snowPlayer)
        }
        if let sleepGalleryPlayer {
            StandardVideoCaptureSmoke.shared.activeSleepGalleryWindowRetired(layer:uiView.playerLayer,player:sleepGalleryPlayer)
        }
        #endif
        #if DEBUG && targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("--movie-pair-token") {
            LocalMoviePairSmoke.shared.afterRetirement(layer:uiView.playerLayer)
            LocalMoviePairSmoke.shared.remove(layer:uiView.playerLayer)
        }
        #endif
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--preview-local-movie-fit") ||
           ProcessInfo.processInfo.arguments.contains("--movie-pair-token") {
            LocalMovieStillSmoke.shared.removeVideo(layer:uiView.playerLayer)
        }
        if ProcessInfo.processInfo.arguments.contains("--standard-video-token") ||
            ProcessInfo.processInfo.arguments.contains("--rain-landscape-token") ||
            ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") {
            StandardVideoCaptureSmoke.shared.remove(layer:uiView.playerLayer)
        }
        #endif
    }
}
