import Foundation

enum PresetVisualMode:String,CaseIterable,Codable,Identifiable {
    case film,photo,native
    var id:Self {self}
    var title:String {
        switch self {case .film:"离线动态循环";case .photo:"摄影 + 实时天气";case .native:"原生渲染"}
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
    // Only existing, bundled visual choices. nil deliberately retains the
    // prior behavior of older favorites and the original curated combinations.
    var rainLightKey:String?
    var rainIntensity:Int?
    var focusTrainJourney:Bool?
    var sleepSnowBedroom:Bool?
    static let rainLightKeys:Set<String>=["overcast","daylight","night"]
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
        if sceneKey=="rain" {
            // Native drawing does not consume the photographic rain grade.
            if visualMode == .native {safe.rainLightKey=nil}
            else if let light=rainLightKey,!Self.rainLightKeys.contains(light) {safe.rainLightKey=nil}
            if let intensity=rainIntensity,!(0...2).contains(intensity) {safe.rainIntensity=nil}
            if workspace != .focus {safe.focusTrainJourney=nil}
        } else {
            safe.rainLightKey=nil;safe.rainIntensity=nil;safe.focusTrainJourney=nil
        }
        if workspace != .sleep || sceneKey != "snow" {safe.sleepSnowBedroom=nil}
        return safe
    }

    /// The already existing card can name the saved choice without claiming
    /// a native decoder is currently playing or adding another preset control.
    var visualSelectionTitle:String {
        guard let safe=normalized() else {return visualMode.title}
        var parts=[safe.visualMode.title]
        if safe.sleepSnowBedroom==true {parts=["卧室雪夜窗景"]}
        else if safe.sleepSnowBedroom==false {parts.append("雪夜全景")}
        if let train=safe.focusTrainJourney {parts.append(train ? "列车窗景":"雨林全景")}
        if let light=safe.rainLightKey {
            switch light {
            case "overcast":parts.append("阴雨")
            case "daylight":parts.append("原片")
            case "night":parts.append("夜色")
            default:break
            }
        }
        if let intensity=safe.rainIntensity {
            switch intensity {
            case 0:parts.append("细雨")
            case 1:parts.append("稳雨")
            case 2:parts.append("大雨")
            default:break
            }
        }
        return parts.joined(separator:" · ")
    }

    /// Deduplicate restored records while preserving first-to-last display order.
    static func sanitize(_ values:[ScenePreset])->[ScenePreset] {
        var ids=Set<UUID>()
        return Array(values.compactMap {$0.normalized()}.filter {ids.insert($0.id).inserted}.prefix(maxSaved))
    }
}

/// Explicit use of only a bundled visual must never silently select a
/// different recording, even when the current choice is only prospective.
enum SavedWindowAudioPlan:Equatable {
    case keepSelection
    case pinOriginal(String)

    static func resolve(visualKey:String,targetKey:String,independentKey:String?,requestedKey:String?,
                        playing:Bool,awaitingResume:Bool,localSelected:Bool,onlineSelected:Bool)->Self? {
        let keys=ScenePreset.sceneKeys
        guard keys.contains(visualKey),keys.contains(targetKey),!(playing && awaitingResume),
              !(visualKey=="rain" || targetKey=="rain") || (!localSelected && !onlineSelected) else {return nil}
        if let independentKey,!keys.contains(independentKey) {return nil}
        let active=playing || awaitingResume
        if active {
            guard let requestedKey,keys.contains(requestedKey) else {return nil}
        } else if requestedKey != nil {return nil}
        if targetKey==visualKey || independentKey != nil {return .keepSelection}
        return .pinOriginal(requestedKey ?? visualKey)
    }
}

/// One explicitly selected saved mix, independent of the currently visible window.
struct SavedNatureAudioPlan:Equatable {
    enum Stage:Equatable {case idle,held,playing}
    let stage:Stage
    let primaryKey:String
    let layerKey:String?
    let blend:Double

    static func resolve(_ preset:ScenePreset,playing:Bool,awaiting:Bool,requestedKey:String?)->Self? {
        guard let safe=preset.normalized(),!(playing && awaiting) else {return nil}
        let active=playing || awaiting
        if active {
            guard let requestedKey,ScenePreset.sceneKeys.contains(requestedKey) else {return nil}
        } else if requestedKey != nil {return nil}
        let primary=safe.independentKey ?? safe.sceneKey
        // Keep the original configured secondary, even if currently identical;
        // the existing mixer handles deduplication when actually playing.
        return Self(stage:playing ? .playing:awaiting ? .held:.idle,primaryKey:primary,
                    layerKey:safe.layerKey,blend:safe.blend)
    }
}

/// Existing sleep preferences only. Legacy missing dim fields retain their
/// current values; neither the scene grade nor the saved base dim is imported.
struct SavedNightPreparation:Equatable {
    let minutes:Int
    let fadeSeconds:Int
    let autoDim:Bool?
    let finalDim:Double?
    let dimLead:Int?
    init?(_ preset:ScenePreset) {
        guard let safe=preset.normalized(),safe.workspace == .sleep else {return nil}
        minutes=safe.sleepMinutes
        fadeSeconds=safe.fadeSeconds
        autoDim=safe.sleepAutoDim
        finalDim=safe.sleepFinalDim
        dimLead=safe.sleepDimLead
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
