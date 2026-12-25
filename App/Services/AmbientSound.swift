import SwiftUI
import Observation
import AVFoundation

enum AmbientScene: String, CaseIterable, Identifiable {
    case rain, snow, ocean
    var id: Self { self }
    var title: String {
        switch self { case .rain: "雨林"; case .snow: "雪夜"; case .ocean: "夜海" }
    }
    var subtitle: String {
        switch self { case .rain: "细雨穿过树冠"; case .snow: "静听窗外的风雪"; case .ocean: "潮汐轻轻漫过沙岸" }
    }
    var symbol: String {
        switch self { case .rain: "cloud.rain.fill"; case .snow: "snowflake"; case .ocean: "water.waves" }
    }
    var soundResource: String {
        switch self { case .rain: "rainforest"; case .snow: "snowwind"; case .ocean: "oceanwaves" }
    }
    var accent: Color {
        switch self {
        case .rain: Color(red: 0.65, green: 0.91, blue: 0.81)
        case .snow: Color(red: 0.72, green: 0.83, blue: 1)
        case .ocean: Color(red: 0.70, green: 0.88, blue: 0.96)
        }
    }
}

@MainActor @Observable final class AmbientSound {
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var retiringPlayer: AVAudioPlayer?
    @ObservationIgnored private var fadeTask: Task<Void, Never>?
    @ObservationIgnored private var sleepTask: Task<Void, Never>?
    private(set) var sleepTimer = SleepTimerState()
    var isPlaying = false
    var errorMessage: String?
    var volume: Double = 0.36 {
        didSet {
            applyGain()
            UserDefaults.standard.set(volume, forKey: "ambient.volume")
        }
    }
    init() {
        if let saved = UserDefaults.standard.object(forKey: "ambient.volume") as? Double { volume = min(max(saved, 0), 1) }
    }
    func toggle(scene: AmbientScene) { if isPlaying { stop() } else { play(scene) } }
    func changeScene(_ scene: AmbientScene) { if isPlaying { play(scene) } }
    func play(_ scene: AmbientScene) {
        do {
            tickSleep()
            guard let url = Bundle.main.url(forResource: scene.soundResource, withExtension: "wav") else {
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
            guard newPlayer.play() else { errorMessage = "暂时无法播放环境音"; return }
            fadeTask?.cancel()
            retiringPlayer?.stop()
            retiringPlayer = player
            player = newPlayer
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
    func stop() {
        fadeTask?.cancel(); fadeTask = nil
        retiringPlayer?.stop(); retiringPlayer = nil
        player?.stop(); player = nil
        isPlaying = false
        cancelSleepTimer()
    }
    func refresh() {
        tickSleep()
        isPlaying = player?.isPlaying ?? false
    }
    private func applyGain(fade: TimeInterval = 0.12) {
        player?.setVolume(Float(min(max(volume, 0), 1) * sleepTimer.gain()), fadeDuration: fade)
    }
    func startSleepTimer(minutes: Int, scene: AmbientScene) {
        if !isPlaying { play(scene) }
        guard isPlaying else { return }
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
