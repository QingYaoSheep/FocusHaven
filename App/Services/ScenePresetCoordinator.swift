import Foundation

/// This gateway centralizes the shared visual preferences. AppStorage observers
/// stay in all workspaces, while audio changes are handled once by AmbientSound.
@MainActor enum ScenePresetCoordinator {
    private static func bool(_ defaults:UserDefaults,_ key:String,default fallback:Bool)->Bool {
        (defaults.object(forKey:key) as? Bool) ?? fallback
    }
    static func capture(name:String,workspace:FocusWorkspaceMode,scene:AmbientScene,sound:AmbientSound,
                        defaults:UserDefaults = .standard)->ScenePreset? {
        let photo=bool(defaults,"appearance.photoScenes",default:true)
        let video=bool(defaults,scene == .rain ? "rain.bundledVideo":"appearance.liveSceneVideos",default:true)
        let dimKey=workspace == .sleep ? "appearance.sleepDim":"appearance.sceneDim"
        let dim=defaults.object(forKey:dimKey) as? Double ?? (workspace == .sleep ? 0.24:0.05)
        let minutes=defaults.object(forKey:"sleep.durationMinutes") as? Int ?? 30
        var p=ScenePreset(name:name,workspace:workspace,sceneKey:scene.rawValue,
                          visualMode:!photo ? .native:video ? .film:.photo,
                          hd:bool(defaults,"appearance.hdScenes",default:true),
                          independentKey:sound.overrideScene?.rawValue,layerKey:sound.layerScene?.rawValue,
                          master:sound.volume,blend:sound.blendFraction,sleepMinutes:minutes,fadeSeconds:sound.sleepFadeSeconds,dim:dim)
        // A local or online rain selection still saves the existing built-in
        // fallback, never its private path, URL, presentation or an inferred
        // external visual grade. Only actual bundled choices get these fields.
        if scene == .rain,
           !bool(defaults,"rain.useVideo",default:false),!bool(defaults,"rain.useBilibili",default:false) {
            if photo {p.rainLightKey=defaults.string(forKey:"appearance.rainLighting") ?? "overcast"}
            p.rainIntensity=defaults.object(forKey:"rain.intensity")==nil ? 1:defaults.integer(forKey:"rain.intensity")
            if workspace == .focus {p.focusTrainJourney=bool(defaults,"appearance.trainJourney",default:true)}
        }
        if workspace == .sleep {
            if scene == .snow {p.sleepSnowBedroom=bool(defaults,"appearance.sleepSnowBedroom",default:false)}
            p.sleepAutoDim=bool(defaults,"sleep.autoDim",default:true)
            p.sleepFinalDim=defaults.object(forKey:"sleep.dimFinal") as? Double ?? 0.78
            p.sleepDimLead=defaults.object(forKey:"sleep.dimLead") as? Int ?? 10
        }
        return p.normalized()
    }
    @discardableResult static func apply(_ value:ScenePreset,sound:AmbientSound,
                                        defaults:UserDefaults = .standard)->AmbientScene? {
        guard let preset=value.normalized(),let scene=AmbientScene(rawValue:preset.sceneKey) else {return nil}
        // Stored combinations always restore built-in backgrounds, not private
        // files or network content, and never switch the focus/sleep workspace.
        defaults.set(false,forKey:"rain.useVideo")
        defaults.set(false,forKey:"rain.useBilibili")
        defaults.set(preset.visualMode != .native,forKey:"appearance.photoScenes")
        defaults.set(preset.visualMode == .film,forKey:scene == .rain ? "rain.bundledVideo":"appearance.liveSceneVideos")
        defaults.set(preset.hd,forKey:"appearance.hdScenes")
        // normalized() has already scoped these explicit optional choices to
        // the bundled scene/workspace. Missing legacy fields never overwrite
        // a user's newer preference, and explicit false is a real choice.
        if let light=preset.rainLightKey {defaults.set(light,forKey:"appearance.rainLighting")}
        if let rain=preset.rainIntensity {defaults.set(rain,forKey:"rain.intensity")}
        if let train=preset.focusTrainJourney {defaults.set(train,forKey:"appearance.trainJourney")}
        if let room=preset.sleepSnowBedroom {defaults.set(room,forKey:"appearance.sleepSnowBedroom")}
        defaults.set(preset.sceneKey,forKey:"scene.v1")
        defaults.set(preset.dim,forKey:preset.workspace == .sleep ? "appearance.sleepDim":"appearance.sceneDim")
        defaults.set(preset.sleepMinutes,forKey:"sleep.durationMinutes")
        if preset.workspace == .sleep {
            if let auto=preset.sleepAutoDim {defaults.set(auto,forKey:"sleep.autoDim")}
            if let final=preset.sleepFinalDim {defaults.set(final,forKey:"sleep.dimFinal")}
            if let lead=preset.sleepDimLead {defaults.set(lead,forKey:"sleep.dimLead")}
        }
        // The black-screen action remains an explicit sleep setting, never
        // enabled by applying a preset.
        sound.applySoundscape(preset,visual:scene)
        return scene
    }
}
