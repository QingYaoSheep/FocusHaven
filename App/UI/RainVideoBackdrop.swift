import SwiftUI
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
    static func folder() throws -> URL {
        guard let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { throw ImportError.noFolder }
        let directory = root.appendingPathComponent("BackgroundMovies", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }
    static func url(for filename: String) -> URL? {
        guard !filename.isEmpty, filename == (filename as NSString).lastPathComponent,
              filename.hasPrefix("rain-"), let directory = try? folder() else { return nil }
        let path = directory.appendingPathComponent(filename)
        return FileManager.default.fileExists(atPath: path.path) ? path : nil
    }
    static func importMovie(from source: URL, replacing previous: String) async throws -> String {
        let accessible = source.startAccessingSecurityScopedResource()
        defer { if accessible { source.stopAccessingSecurityScopedResource() } }
        let fileSize = try source.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard fileSize > 0 else { throw ImportError.invalidVideo }
        guard fileSize <= 300 * 1024 * 1024 else { throw ImportError.tooLarge }
        let asset = AVURLAsset(url: source)
        let playable = try await asset.load(.isPlayable)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        guard playable, !tracks.isEmpty else { throw ImportError.invalidVideo }
        let ext = source.pathExtension.lowercased()
        guard ["mp4","mov","m4v"].contains(ext) else { throw ImportError.invalidVideo }
        let name = "rain-" + UUID().uuidString + "." + ext
        let destination = try folder().appendingPathComponent(name)
        // Copy while the security scope is still open; do not access any other document.
        try await Task.detached(priority: .userInitiated) {
            try FileManager.default.copyItem(at: source, to: destination)
        }.value
        // Only remove our app-owned previous copy once replacement has been stored.
        if let old = url(for: previous), old != destination { try? FileManager.default.removeItem(at: old) }
        return name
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
        uiView.playerLayer.player = nil
        coordinator.reset()
    }
}
