import SwiftUI
import Observation
import AVFoundation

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
    }
    func resolvedSource(visual scene:AmbientScene)->AmbientScene {
        AmbientScene(rawValue:sourceSelection.resolvedKey(visualKey:scene.rawValue)) ?? scene
    }
    func setSoundSource(_ source:AmbientScene?,visual scene:AmbientScene) {
        sourceSelection.choose(source?.rawValue)
        UserDefaults.standard.set(source?.rawValue,forKey:"ambient.independentSource")
        changeScene(scene)
    }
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
    private func releasePlayers() {
        fadeTask?.cancel(); fadeTask = nil
        retiringPlayer?.stop(); retiringPlayer = nil
        player?.stop(); player = nil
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
        isPlaying = player?.isPlaying ?? false
    }
    private func applyGain(fade: TimeInterval = 0.12) {
        let duration = Self.supportedSleepFades.contains(sleepFadeSeconds) ? sleepFadeSeconds : 30
        player?.setVolume(Float(min(max(volume, 0), 1) * sleepTimer.gain(fadeSeconds: Double(duration))), fadeDuration: fade)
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
