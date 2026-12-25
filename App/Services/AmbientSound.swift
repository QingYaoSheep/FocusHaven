import SwiftUI
import Observation
import AVFoundation

enum AmbientScene: String, CaseIterable, Identifiable {
    case rain, snow
    var id: Self { self }
    var title: String { self == .rain ? "雨林" : "雪夜" }
    var subtitle: String { self == .rain ? "细雨穿过树冠" : "静听窗外的风雪" }
    var symbol: String { self == .rain ? "cloud.rain.fill" : "snowflake" }
    var soundResource: String { self == .rain ? "rainforest" : "snowwind" }
    var accent: Color { self == .rain ? Color(red: 0.65, green: 0.91, blue: 0.81) : Color(red: 0.72, green: 0.83, blue: 1) }
}

@MainActor @Observable final class AmbientSound {
    private var player: AVAudioPlayer?
    var isPlaying = false
    var errorMessage: String?
    var volume: Double = 0.36 {
        didSet { player?.volume = Float(volume); UserDefaults.standard.set(volume, forKey: "ambient.volume") }
    }
    init() {
        if let saved = UserDefaults.standard.object(forKey: "ambient.volume") as? Double { volume = min(max(saved, 0), 1) }
    }
    func toggle(scene: AmbientScene) { if isPlaying { stop() } else { play(scene) } }
    func changeScene(_ scene: AmbientScene) { if isPlaying { play(scene) } }
    func play(_ scene: AmbientScene) {
        do {
            guard let url = Bundle.main.url(forResource: scene.soundResource, withExtension: "wav") else {
                errorMessage = "环境音资源缺失"
                stop()
                return
            }
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            let newPlayer = try AVAudioPlayer(contentsOf: url)
            newPlayer.numberOfLoops = -1
            newPlayer.volume = Float(volume)
            newPlayer.prepareToPlay()
            player?.stop()
            player = newPlayer
            isPlaying = newPlayer.play()
            errorMessage = isPlaying ? nil : "暂时无法播放环境音"
        } catch {
            stop()
            errorMessage = "环境音播放失败：\(error.localizedDescription)"
        }
    }
    func stop() { player?.stop(); player = nil; isPlaying = false }
    func refresh() { isPlaying = player?.isPlaying ?? false }
}
