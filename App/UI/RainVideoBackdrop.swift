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

struct RainVideoBackdrop: UIViewRepresentable {
    let url: URL
    var playing: Bool
    var onFramePresentationChanged: ((Bool)->Void)? = nil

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
        func reset() {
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
        view.playerLayer.videoGravity = .resizeAspectFill
        return view
    }
    func updateUIView(_ view: PlayerContainer, context: Context) {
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
    }
    static func dismantleUIView(_ uiView: PlayerContainer, coordinator: Coordinator) {
        uiView.playerLayer.player = nil
        coordinator.reset()
    }
}
