import Foundation
import Observation

/// Local-only saved combinations; the scene and audio services own playback.
@MainActor @Observable final class ScenePresetStore {
    private(set) var saved:[ScenePreset]=[]
    @ObservationIgnored private let defaults:UserDefaults
    init(defaults:UserDefaults = .standard) {
        self.defaults=defaults
        if let data=defaults.data(forKey:"ambient.presets.v1"),
           let values=try? JSONDecoder().decode([ScenePreset].self,from:data) {
            saved=ScenePreset.sanitize(values)
        }
    }
    @discardableResult func save(_ value:ScenePreset)->Bool {
        guard let preset=value.normalized() else {return false}
        if let index=saved.firstIndex(where:{$0.id==preset.id}) {saved[index]=preset}
        else {
            guard saved.count<ScenePreset.maxSaved else {return false}
            saved.insert(preset,at:0)
        }
        persist()
        return true
    }
    func remove(id:UUID) { saved.removeAll {$0.id==id};persist() }
    private func persist() {
        if let data=try? JSONEncoder().encode(saved) {defaults.set(data,forKey:"ambient.presets.v1")}
    }
}
