import Foundation

enum PresetVisualMode:String,CaseIterable,Codable,Identifiable {
    case film,photo,native
    var id:Self {self}
    var title:String {
        switch self {case .film:"实拍视频";case .photo:"摄影 + 实时天气";case .native:"原生渲染"}
    }
}

/// Local, self-contained ambient experience. Presets intentionally contain only
/// bundled scene identifiers, never imported paths, Bilibili links, or user tasks.
struct ScenePreset:Codable,Identifiable,Equatable {
    var id=UUID()
    var name:String
    var workspace:FocusWorkspaceMode
    var sceneKey:String
    var visualMode:PresetVisualMode = .film
    var hd:Bool = true
    var independentKey:String?
    var layerKey:String?
    var master:Double = 0.36
    var blend:Double = 0.35
    var sleepMinutes:Int = 30
    var fadeSeconds:Int = 30
    var dim:Double = 0.05
    // Optional for backward-compatible decoding of older local soundscapes.
    var sleepAutoDim:Bool?
    var sleepFinalDim:Double?
    var sleepDimLead:Int?
    static let sceneKeys:Set<String>=["rain","window","snow","ocean","creek","fireplace"]
    static let maxSaved=24

    func normalized()->ScenePreset? {
        var safe=self
        let clean=name.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !clean.isEmpty,Self.sceneKeys.contains(sceneKey) else {return nil}
        safe.name=String(clean.prefix(38))
        if let key=independentKey,!Self.sceneKeys.contains(key) {safe.independentKey=nil}
        if let key=layerKey,!Self.sceneKeys.contains(key) {safe.layerKey=nil}
        // Keep a stored secondary even if the selected visual matches it; the
        // player deduplicates at playback time and restores it on a future scene.
        safe.master=AmbientMixGains.unit(master)
        safe.blend=AmbientMixGains.unit(blend)
        safe.sleepMinutes=SleepRoutine.clampedMinutes(sleepMinutes)
        safe.fadeSeconds=SleepRoutine.supportedFades.contains(fadeSeconds) ? fadeSeconds:30
        let maxDim:Double=workspace == .sleep ? 0.65:0.4
        safe.dim=min(maxDim,max(0,dim.isFinite ? dim:0))
        if let final=sleepFinalDim {safe.sleepFinalDim=final.isFinite ? min(0.85,max(0.5,final)):0.78}
        if let lead=sleepDimLead {safe.sleepDimLead=SleepWindDownPolicy.fadeOptions.contains(lead) ? lead:10}
        return safe
    }

    /// Deduplicate restored records while preserving first-to-last display order.
    static func sanitize(_ values:[ScenePreset])->[ScenePreset] {
        var ids=Set<UUID>()
        return Array(values.compactMap {$0.normalized()}.filter {ids.insert($0.id).inserted}.prefix(maxSaved))
    }
}

enum ScenePresetCatalog {
    static let curated:[ScenePreset] = [
        ScenePreset(name:"长时间专注 · 林间细雨",workspace:.focus,sceneKey:"rain",visualMode:.photo,
                    layerKey:"creek",master:0.36,blend:0.20,sleepMinutes:30,fadeSeconds:30,dim:0.06),
        ScenePreset(name:"安静窗边 · 深度专注",workspace:.focus,sceneKey:"window",
                    layerKey:nil,master:0.34,blend:0.35,sleepMinutes:30,fadeSeconds:30,dim:0.10),
        ScenePreset(name:"森林流水 · 阅读时光",workspace:.focus,sceneKey:"creek",
                    layerKey:"rain",master:0.32,blend:0.18,sleepMinutes:30,fadeSeconds:30,dim:0.08),
        ScenePreset(name:"雨夜放松 · 30 分钟",workspace:.sleep,sceneKey:"rain",visualMode:.photo,
                    layerKey:"fireplace",master:0.30,blend:0.27,sleepMinutes:30,fadeSeconds:60,dim:0.36),
        ScenePreset(name:"夜海潮汐 · 45 分钟",workspace:.sleep,sceneKey:"ocean",
                    layerKey:nil,master:0.26,blend:0.20,sleepMinutes:45,fadeSeconds:60,dim:0.45),
        ScenePreset(name:"温暖壁炉 · 60 分钟",workspace:.sleep,sceneKey:"fireplace",
                    layerKey:"snow",master:0.29,blend:0.18,sleepMinutes:60,fadeSeconds:120,dim:0.42)
    ]
}
