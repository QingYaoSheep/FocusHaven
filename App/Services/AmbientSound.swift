import SwiftUI
import Observation
import AVFoundation
#if DEBUG
import OSLog
#endif

enum AmbientScene: String, CaseIterable, Identifiable {
    case rain, window, snow, ocean, creek, fireplace
    var id: Self { self }
    var title: String {
        switch self {
        case .rain: "雨林"; case .window: "窗雨"; case .snow: "雪夜"
        case .ocean: "夜海"; case .creek: "溪流"; case .fireplace: "壁炉"
        }
    }
    var subtitle: String {
        switch self {
        case .rain: "真实林间雨滴 · 远处低沉雷声"
        case .window: "窗边雨点 · 室外雨幕"
        case .snow: "窗外风声 · 柔和空气层"
        case .ocean: "海浪与细石 · 缓慢潮汐"
        case .creek: "林间小溪 · 清澈流水"
        case .fireplace: "近处木火 · 轻柔噼啪"
        }
    }
    var symbol: String {
        switch self {
        case .rain: "cloud.rain.fill"; case .window: "window.vertical.closed"
        case .snow: "snowflake"; case .ocean: "water.waves"
        case .creek: "drop.fill"; case .fireplace: "flame.fill"
        }
    }
    var soundResource: String {
        switch self {
        case .rain: "rainforest"; case .window: "windowrain"
        case .snow: "snowwind"; case .ocean: "oceanwaves"
        case .creek: "forestcreek"; case .fireplace: "fireplace"
        }
    }
    var accent: Color {
        switch self {
        case .rain: Color(red: 0.65, green: 0.91, blue: 0.81)
        case .window: Color(red: 0.72, green: 0.85, blue: 0.98)
        case .snow: Color(red: 0.72, green: 0.83, blue: 1)
        case .ocean: Color(red: 0.70, green: 0.88, blue: 0.96)
        case .creek: Color(red: 0.65, green: 0.91, blue: 0.76)
        case .fireplace: Color(red: 1, green: 0.78, blue: 0.51)
        }
    }
}

@MainActor @Observable final class AmbientSound {
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var retiringPlayer: AVAudioPlayer?
    @ObservationIgnored private var layerPlayer: AVAudioPlayer?
    @ObservationIgnored private var retiringLayer: AVAudioPlayer?
    @ObservationIgnored private var layerFadeTask: Task<Void,Never>?
    @ObservationIgnored private var playingLayerScene: AmbientScene?
    private(set) var layerScene: AmbientScene?
    var blendFraction: Double = 0.35 {
        didSet {
            UserDefaults.standard.set(AmbientMixGains.unit(blendFraction),forKey:"ambient.blendFraction")
            applyGain(fade:0.15)
        }
    }
    @ObservationIgnored private var fadeTask: Task<Void, Never>?
    @ObservationIgnored private var sleepTask: Task<Void, Never>?
    private(set) var sleepTimer = SleepTimerState()
    private var interruption = AmbientInterruptionState()
    private var sourceSelection = AmbientSourceSelection()
    var overrideScene: AmbientScene? { sourceSelection.independentKey.flatMap(AmbientScene.init(rawValue:)) }
    @ObservationIgnored private var requestedScene: AmbientScene?
    private(set) var isPlaying = false
    var isAwaitingResume: Bool { interruption.isAwaitingResume }
    var hasPlaybackRequest: Bool { isPlaying || isAwaitingResume }
    var playbackLabel: String {
        isAwaitingResume ? "取消环境音自动恢复" : (isPlaying ? "关闭环境音" : "播放环境音")
    }
    var errorMessage: String?
    static let supportedSleepFades = [0, 15, 30, 60, 120]
    var sleepFadeSeconds: Int = 30 {
        didSet {
            UserDefaults.standard.set(sleepFadeSeconds, forKey: "ambient.sleepFadeSeconds")
            applyGain(fade: 0.3)
        }
    }
    var volume: Double = 0.36 {
        didSet {
            applyGain()
            UserDefaults.standard.set(volume, forKey: "ambient.volume")
        }
    }
    init() {
        if let saved = UserDefaults.standard.object(forKey: "ambient.volume") as? Double { volume = min(max(saved, 0), 1) }
        if let saved = UserDefaults.standard.object(forKey: "ambient.sleepFadeSeconds") as? Int,
           Self.supportedSleepFades.contains(saved) { sleepFadeSeconds = saved }
        if let raw=UserDefaults.standard.string(forKey:"ambient.independentSource"),let value=AmbientScene(rawValue:raw) {
            sourceSelection.choose(value.rawValue)
        }
        if let raw=UserDefaults.standard.string(forKey:"ambient.layerScene") {
            layerScene=AmbientScene(rawValue:raw)
        }
        if let saved=UserDefaults.standard.object(forKey:"ambient.blendFraction") as? Double {
            blendFraction=AmbientMixGains.unit(saved)
        }
    }
    func resolvedSource(visual scene:AmbientScene)->AmbientScene {
        AmbientScene(rawValue:sourceSelection.resolvedKey(visualKey:scene.rawValue)) ?? scene
    }
    func setSoundSource(_ source:AmbientScene?,visual scene:AmbientScene) {
        sourceSelection.choose(source?.rawValue)
        UserDefaults.standard.set(source?.rawValue,forKey:"ambient.independentSource")
        changeScene(scene)
    }
    func distinctLayer(visual scene:AmbientScene)->AmbientScene? {
        guard let layerScene, layerScene != resolvedSource(visual:scene) else {return nil}
        return layerScene
    }
    func setLayer(_ layer:AmbientScene?) {
        tickSleep()
        layerScene=layer
        UserDefaults.standard.set(layer?.rawValue,forKey:"ambient.layerScene")
        // Changing a mix while muted or interrupted never starts audio.
        guard isPlaying, let source=requestedScene else {return}
        syncLayer(for:source)
    }
    #if DEBUG
    /// CI-only playback check; both real offline recordings must have a player.
    func validateMixerPreview(scene:AmbientScene) async {
        let log=Logger(subsystem:"com.focushaven.study",category:"MixerSmoke")
        toggle(scene:scene)
        do {try await Task.sleep(for:.milliseconds(1500))} catch {stop();return}
        if player?.isPlaying == true && layerPlayer?.isPlaying == true {
            log.notice("both layers playing")
        } else {log.error("mixed playback did not start")}
        stop()
        if player == nil && layerPlayer == nil && retiringPlayer == nil && retiringLayer == nil {
            log.notice("both layers stopped")
        }
    }
    #endif
    func toggle(scene: AmbientScene) {
        tickSleep()
        if hasPlaybackRequest { stop() } else { play(resolvedSource(visual:scene)) }
    }
    func changeScene(_ scene: AmbientScene) {
        // A scene change is never a new playback request. If the sleep deadline
        // passed while suspended, don't let switching scenes wake the audio.
        tickSleep()
        let source=resolvedSource(visual:scene)
        if isAwaitingResume { requestedScene = source }
        else if isPlaying && requestedScene != source {
            play(source, respectingSleepDeadline: true)
        }
    }
    private func play(_ scene: AmbientScene, respectingSleepDeadline: Bool = false) {
        let continuationDeadline = respectingSleepDeadline ? sleepTimer.deadline : nil
        do {
            guard SleepTimerState.permitsAutomaticPlayback(deadline: continuationDeadline) else { stop(); return }
            tickSleep()
            interruption.cancel()
            guard let url = Bundle.main.url(forResource: scene.soundResource, withExtension: "m4a") else {
                if player?.isPlaying != true { stop() }
                errorMessage = "环境音资源缺失"
                return
            }
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            let newPlayer = try AVAudioPlayer(contentsOf: url)
            newPlayer.numberOfLoops = -1
            newPlayer.volume = 0
            newPlayer.prepareToPlay()
            guard SleepTimerState.permitsAutomaticPlayback(deadline: continuationDeadline) else { stop(); return }
            guard newPlayer.play() else {
                if player?.isPlaying != true { stop() }
                errorMessage = "暂时无法播放环境音"
                return
            }
            fadeTask?.cancel()
            retiringPlayer?.stop()
            retiringPlayer = player
            player = newPlayer
            requestedScene = scene
            isPlaying = true
            errorMessage = nil
            retiringPlayer?.setVolume(0, fadeDuration: 0.8)
            syncLayer(for:scene)
            guard isPlaying else {return}
            applyGain(fade: 0.8)
            fadeTask = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(850))
                guard !Task.isCancelled else { return }
                self?.retiringPlayer?.stop()
                self?.retiringPlayer = nil
            }
        } catch {
            if player?.isPlaying != true { stop() }
            errorMessage = "环境音播放失败：\(error.localizedDescription)"
        }
    }
    /// The secondary layer never changes the shared audio session or restarts
    /// the primary recording. Both players share the sleep deadline and master gain.
    private func syncLayer(for primary:AmbientScene) {
        let wanted=(layerScene == primary ? nil:layerScene)
        if wanted == playingLayerScene, wanted == nil || layerPlayer?.isPlaying == true {
            applyGain(fade:0.8);return
        }
        let deadline=sleepTimer.deadline
        guard SleepTimerState.permitsAutomaticPlayback(deadline:deadline) else {stop();return}
        var replacement:AVAudioPlayer?
        if let wanted {
            do {
                if let url=Bundle.main.url(forResource:wanted.soundResource,withExtension:"m4a") {
                    let new=try AVAudioPlayer(contentsOf:url)
                    new.numberOfLoops = -1;new.volume=0
                    new.prepareToPlay()
                    guard SleepTimerState.permitsAutomaticPlayback(deadline:deadline) else {stop();return}
                    if new.play() {replacement=new}
                    else {errorMessage="暂时无法播放混合音景"}
                } else {errorMessage="混合音景资源缺失"}
            } catch {
                errorMessage="混合音景播放失败：\(error.localizedDescription)"
            }
        }
        layerFadeTask?.cancel()
        retiringLayer?.stop()
        retiringLayer=layerPlayer
        layerPlayer=replacement
        playingLayerScene=replacement == nil ? nil:wanted
        retiringLayer?.setVolume(0,fadeDuration:0.8)
        applyGain(fade:0.8)
        layerFadeTask=Task { @MainActor [weak self] in
            try? await Task.sleep(for:.milliseconds(850))
            guard !Task.isCancelled else {return}
            self?.retiringLayer?.stop(); self?.retiringLayer=nil
        }
    }
    private func releasePlayers() {
        fadeTask?.cancel(); fadeTask = nil
        layerFadeTask?.cancel(); layerFadeTask=nil
        retiringPlayer?.stop(); retiringPlayer = nil
        retiringLayer?.stop(); retiringLayer=nil
        player?.stop(); player = nil
        layerPlayer?.stop();layerPlayer=nil;playingLayerScene=nil
        isPlaying = false
    }
    func stop() {
        interruption.cancel()
        requestedScene = nil
        releasePlayers()
        cancelSleepTimer()
    }
    /// Call and Siri interruptions suspend playback but leave the sleep deadline intact.
    func handleInterruption(_ notification: Notification) {
        guard let typeValue = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else { return }
        switch type {
        case .began:
            interruption.begin(wasRequested: requestedScene != nil)
            if interruption.isAwaitingResume { releasePlayers() }
            tickSleep()
        case .ended:
            let raw = notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            let shouldResume = AVAudioSession.InterruptionOptions(rawValue: raw).contains(.shouldResume)
            switch interruption.end(shouldResume: shouldResume, sleepExpired: sleepTimer.isExpired(at: .now)) {
            case .ignore: return
            case .stop: stop()
            case .resume:
                guard let scene = requestedScene else { stop(); return }
                play(scene, respectingSleepDeadline: true)
                if !isPlaying { stop() }
            }
        @unknown default: break
        }
    }
    /// An unplugged or disconnected output must not unexpectedly continue on speakers.
    func handleRouteChange(_ notification: Notification) {
        guard let raw = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
              AVAudioSession.RouteChangeReason(rawValue: raw) == .oldDeviceUnavailable else { return }
        if requestedScene != nil || isAwaitingResume { stop() }
    }
    /// Media services may have recreated their audio objects; next explicit play makes a new player.
    func handleMediaServicesReset() { stop() }
    func refresh() {
        tickSleep()
        if isPlaying && player?.isPlaying != true {stop()}
    }
    private func applyGain(fade: TimeInterval = 0.12) {
        let duration = Self.supportedSleepFades.contains(sleepFadeSeconds) ? sleepFadeSeconds : 30
        let gains=AmbientMixGains.make(master:volume,blend:blendFraction,
                                      sleepGain:sleepTimer.gain(fadeSeconds:Double(duration)),
                                      hasDistinctSecondary:layerPlayer?.isPlaying == true)
        player?.setVolume(Float(gains.primary),fadeDuration:fade)
        layerPlayer?.setVolume(Float(gains.secondary),fadeDuration:fade)
    }
    func startSleepTimer(minutes: Int, scene: AmbientScene) {
        // This is a fresh, user-initiated timer; expired audio doesn't restart
        // unless the user explicitly chooses this action.
        tickSleep()
        if !hasPlaybackRequest { play(resolvedSource(visual:scene)) }
        guard hasPlaybackRequest else { return }
        sleepTimer.start(minutes: minutes)
        applyGain()
        sleepTask?.cancel()
        sleepTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, let self else { return }
                self.tickSleep()
                if !self.sleepTimer.isActive { return }
            }
        }
    }
    func cancelSleepTimer() {
        sleepTask?.cancel(); sleepTask = nil
        sleepTimer.cancel()
        applyGain(fade: 0.3)
    }
    func tickSleep(now: Date = .now) {
        guard sleepTimer.isActive else { return }
        if sleepTimer.isExpired(at: now) { stop() }
        else { applyGain(fade: 0.95) }
    }
}
