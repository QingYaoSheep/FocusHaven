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
    /// Change exactly one reviewed record, preserving its identity, name,
    /// position and all other favorites. Do not overwrite stale or damaged
    /// storage, even when an older mounted UI still owns a copy.
    @discardableResult func replaceReviewed(_ old:ScenePreset,with value:ScenePreset,
                                             expected:[ScenePreset])->Bool {
        guard saved==expected,let data=defaults.data(forKey:"ambient.presets.v1"),
              let persisted=try? JSONDecoder().decode([ScenePreset].self,from:data),persisted==saved,
              let index=saved.firstIndex(where:{$0.id==old.id}),saved[index]==old,
              let normalized=value.normalized(),normalized==value,
              value.id==old.id,value.name==old.name,value.workspace==old.workspace,value != old else {return false}
        var next=saved;next[index]=value
        guard let encoded=try? JSONEncoder().encode(next) else {return false}
        defaults.set(encoded,forKey:"ambient.presets.v1")
        saved=next
        return true
    }
    func remove(id:UUID) { saved.removeAll {$0.id==id};persist() }
    private func persist() {
        if let data=try? JSONEncoder().encode(saved) {defaults.set(data,forKey:"ambient.presets.v1")}
    }
}
