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
    struct FavoriteReplacementRequest:Equatable {
        let old:ScenePreset
        let replacement:ScenePreset
        fileprivate let collection:[ScenePreset]
        fileprivate let owner:FocusWorkspaceMode
        fileprivate let visual:AmbientScene
        fileprivate let preferences:[String?]
        fileprivate let audio:AmbientSound.ArrivalRestAudioSnapshot
    }

    /// Capture the user's current actual built-in settings under the
    /// reviewed favorite's original identity, without applying anything.
    static func favoriteReplacementRequest(_ old:ScenePreset,owner:FocusWorkspaceMode,
            visual:AmbientScene,presets:ScenePresetStore,sound:AmbientSound)->FavoriteReplacementRequest? {
        let defaults=UserDefaults.standard
        let quietKey=owner == .sleep ? "sleep.quietWindow":"focus.quietWindow"
        let stillKey=owner == .sleep ? "sleep.stillScene":"focus.stillScene"
        guard old.workspace==owner,presets.saved.contains(old),
              !defaults.bool(forKey:"rain.useVideo"),!defaults.bool(forKey:"rain.useBilibili"),
              !defaults.bool(forKey:quietKey),!defaults.bool(forKey:stillKey),
              let audio=sound.favoriteReplacementSnapshot(owner:owner,visual:visual),
              var replacement=capture(name:old.name,workspace:owner,scene:visual,sound:sound) else {return nil}
        replacement.id=old.id
        // A focus favorite's pre-existing sleep fields are not part of the
        // reviewed focus ritual. Retain them, rather than importing unrelated
        // current night settings which a later complete application can use.
        if owner == .focus {
            replacement.sleepMinutes=old.sleepMinutes
            replacement.fadeSeconds=old.fadeSeconds
            replacement.sleepAutoDim=old.sleepAutoDim
            replacement.sleepFinalDim=old.sleepFinalDim
            replacement.sleepDimLead=old.sleepDimLead
        }
        guard replacement != old else {return nil}
        return FavoriteReplacementRequest(old:old,replacement:replacement,collection:presets.saved,
            owner:owner,visual:visual,preferences:naturePreferences(),audio:audio)
    }

    @discardableResult static func replaceFavorite(_ request:FavoriteReplacementRequest,
            presets:ScenePresetStore,sound:AmbientSound)->Bool {
        guard favoriteReplacementRequest(request.old,owner:request.owner,visual:request.visual,
                presets:presets,sound:sound)==request else {return false}
        return presets.replaceReviewed(request.old,with:request.replacement,expected:request.collection)
    }

    struct WindowRequest:Equatable {
        let preset:ScenePreset
        fileprivate let owner:FocusWorkspaceMode
        fileprivate let visual:AmbientScene
        fileprivate let preferences:[String?]
        fileprivate let automaticQuiet:Bool
        fileprivate let audio:AmbientSound.SavedWindowSoundRequest
    }

    // Only existing visual and sleep-display settings; never paths, URLs
    // or task names. Capture their actual values so a stale rendered
    // preset cannot override an intervening window/black-window choice.
    private static func windowPreferences()->[String?] {
        let defaults=UserDefaults.standard
        let keys=["workspace.mode","scene.v1","rain.useVideo","rain.useBilibili",LocalMoviePairSelection.defaultsKey,
                  "appearance.photoScenes","appearance.liveSceneVideos","rain.bundledVideo","appearance.hdScenes",
                  "appearance.rainLighting","rain.intensity","appearance.trainJourney","appearance.sleepSnowBedroom",
                  "focus.quietWindow","sleep.quietWindow","focus.stillScene","sleep.stillScene",
                  "appearance.sceneDim","appearance.sleepDim","sleep.autoDim","sleep.dimFinal","sleep.dimLead","sleep.durationMinutes"]
        return keys.map {key in defaults.object(forKey:key).map {String(describing:$0)}}
    }

    static func windowRequest(_ value:ScenePreset,owner:FocusWorkspaceMode,visual:AmbientScene,
                              sound:AmbientSound)->WindowRequest? {
        guard let preset=value.normalized(),preset.workspace==owner,
              let target=AmbientScene(rawValue:preset.sceneKey),
              let audio=sound.savedWindowSoundRequest(owner:owner,visual:visual,target:target) else {return nil}
        return WindowRequest(preset:preset,owner:owner,visual:visual,preferences:windowPreferences(),
                             automaticQuiet:sound.isSleepNightWindowVisible,audio:audio)
    }

    /// Resolve the actual current collection record, not a retained card.
    /// The current window and live sound must also still match.
    /// Synchronously pin the old actual/prospective recording first, then
    /// restore only legal built-in presentation settings. Never apply the
    /// preset's volume, layer, night schedule/dimming, or playback state.
    @discardableResult static func applyWindow(_ request:WindowRequest,presets:ScenePresetStore,saved:Bool,
                                               sound:AmbientSound,at now:Date = .now)->AmbientScene? {
        guard let value=(saved ? presets.saved:ScenePresetCatalog.curated).first(where:{$0.id==request.preset.id}),
              let current=windowRequest(value,owner:request.owner,visual:request.visual,sound:sound),
              current==request,let target=AmbientScene(rawValue:request.preset.sceneKey),
              sound.preserveSoundForSavedWindow(request.audio,at:now) else {return nil}
        applyBundledVisual(request.preset,scene:target,defaults:.standard,replaceExternal:false)
        return target
    }

    struct NatureRequest:Equatable {
        let preset:ScenePreset
        fileprivate let owner:FocusWorkspaceMode
        fileprivate let visual:AmbientScene
        fileprivate let preferences:[String?]
        fileprivate let automaticQuiet:Bool
        fileprivate let audio:AmbientSound.SavedNatureSoundRequest
    }

    private static func naturePreferences()->[String?] {
        // Compare actual external selections without reading files or network.
        // This process-local snapshot is never logged or persisted.
        let defaults=UserDefaults.standard
        let mediaKeys=["rain.videoFilename","rain.bilibiliURL","rain.localMoviePresentation"]
        let mediaValues:[String?]=mediaKeys.map {key in
            defaults.object(forKey:key).map {String(describing:$0)}
        }
        return windowPreferences()+mediaValues
    }

    static func natureRequest(_ value:ScenePreset,owner:FocusWorkspaceMode,visual:AmbientScene,
                              sound:AmbientSound)->NatureRequest? {
        guard let preset=value.normalized(),preset.workspace==owner,
              let audio=sound.savedNatureSoundRequest(preset,owner:owner,visual:visual) else {return nil}
        return NatureRequest(preset:preset,owner:owner,visual:visual,preferences:naturePreferences(),
                             automaticQuiet:sound.isSleepNightWindowVisible,audio:audio)
    }

    @discardableResult static func applyNature(_ request:NatureRequest,presets:ScenePresetStore,saved:Bool,
                                               sound:AmbientSound,at now:Date = .now)->Bool {
        guard let value=(saved ? presets.saved:ScenePresetCatalog.curated).first(where:{$0.id==request.preset.id}),
              natureRequest(value,owner:request.owner,visual:request.visual,sound:sound)==request else {return false}
        // No visual setter, media resolver, sleep preference or timer writer.
        return sound.applySavedNatureSound(request.audio,preset:request.preset,at:now)
    }

    struct NightPreparationRequest:Equatable {
        let preset:ScenePreset
        fileprivate let visual:AmbientScene
        fileprivate let preferences:[String?]
        fileprivate let audio:AmbientSound.ArrivalRestAudioSnapshot
        fileprivate let plan:SavedNightPreparation
    }

    static func nightPreparationRequest(_ value:ScenePreset,owner:FocusWorkspaceMode,visual:AmbientScene,
                                        sound:AmbientSound)->NightPreparationRequest? {
        guard owner == .sleep,let preset=value.normalized(),let plan=SavedNightPreparation(preset),
              let audio=sound.savedNightPreparationSnapshot(visual:visual) else {return nil}
        return NightPreparationRequest(preset:preset,visual:visual,preferences:naturePreferences(),
                                       audio:audio,plan:plan)
    }

    @discardableResult static func applyNightPreparation(_ request:NightPreparationRequest,presets:ScenePresetStore,
                                                         saved:Bool,sound:AmbientSound)->Bool {
        guard let value=(saved ? presets.saved:ScenePresetCatalog.curated).first(where:{$0.id==request.preset.id}),
              nightPreparationRequest(value,owner:.sleep,visual:request.visual,sound:sound)==request else {return false}
        return sound.applySavedNightPreparation(request.plan,expected:request.audio,visual:request.visual)
    }

    private static func applyBundledVisual(_ preset:ScenePreset,scene:AmbientScene,
                                           defaults:UserDefaults,replaceExternal:Bool) {
        // Only a complete original combination replaces an external choice.
        // The visual-only action rejects either current/target external rain
        // and never writes its flags, source paths or URLs.
        if replaceExternal {
            defaults.set(false,forKey:"rain.useVideo")
            defaults.set(false,forKey:"rain.useBilibili")
        }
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
    }

    @discardableResult static func apply(_ value:ScenePreset,sound:AmbientSound,
                                        defaults:UserDefaults = .standard)->AmbientScene? {
        guard let preset=value.normalized(),let scene=AmbientScene(rawValue:preset.sceneKey) else {return nil}
        // Complete existing combinations continue restoring all their
        // original visual and sound settings, exactly as before.
        applyBundledVisual(preset,scene:scene,defaults:defaults,replaceExternal:true)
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
