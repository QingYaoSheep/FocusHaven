#if DEBUG
import SwiftUI
import UIKit
import OSLog

/// DEBUG-only exact comparison for the existing Live Activity navigation
/// fixture. Keep private text and route/device identifiers out of diagnostics.
struct LiveActivityReturnSmokeSnapshot:Equatable {
    let focus:FocusSession
    let sleep:SleepTimerState
    let requested:Bool
    let playing:Bool
    let awaitingResume:Bool
    let sceneKey:String
    let independentSource:AmbientScene?
    let layer:AmbientScene?
    let volume:Double
    let blend:Double
    let fade:Int
    let nightLead:Int
    let sleepQuiet:Bool
    let focusQuiet:Bool
    let automaticQuiet:Bool

    @MainActor static func capture(store:StudyStore,sound:AmbientSound)->Self {
        let defaults=UserDefaults.standard
        return Self(focus:store.session,sleep:sound.sleepTimer,requested:sound.hasPlaybackRequest,
                    playing:sound.isPlaying,awaitingResume:sound.isAwaitingResume,
                    sceneKey:defaults.string(forKey:"scene.v1") ?? AmbientScene.rain.rawValue,
                    independentSource:sound.overrideScene,layer:sound.layerScene,volume:sound.volume,
                    blend:sound.blendFraction,fade:sound.sleepFadeSeconds,nightLead:sound.sleepNightWindowMinutes,
                    sleepQuiet:defaults.bool(forKey:"sleep.quietWindow"),focusQuiet:defaults.bool(forKey:"focus.quietWindow"),
                    automaticQuiet:sound.isSleepNightWindowVisible)
    }
    func differences(from other:Self)->String {
        let checks:[(String,Bool)]=[
            ("focus",focus == other.focus),("sleep",sleep == other.sleep),
            ("request",requested == other.requested),("playing",playing == other.playing),
            ("awaiting",awaitingResume == other.awaitingResume),("scene",sceneKey == other.sceneKey),
            ("source",independentSource == other.independentSource),("layer",layer == other.layer),
            ("volume",volume == other.volume),("blend",blend == other.blend),("fade",fade == other.fade),
            ("nightLead",nightLead == other.nightLead),("sleepQuiet",sleepQuiet == other.sleepQuiet),
            ("focusQuiet",focusQuiet == other.focusQuiet),("automaticQuiet",automaticQuiet == other.automaticQuiet)
        ]
        return checks.filter{ !$0.1 }.map{ $0.0 }.joined(separator:",")
    }
}

#if targetEnvironment(simulator)
/// The utility-plan proof uses the same real Dashboard plan header, not a
/// generated view or a later broad unified-log query.
@MainActor final class UtilityPlanNativeSmoke {
    static let shared=UtilityPlanNativeSmoke()
    static var requested:Bool {ProcessInfo.processInfo.arguments.contains("--utility-plan-token")}
    private struct Mount {weak var view:UIView?}
    private var mounts:[UUID:Mount]=[:]
    var appeared=false
    func observe(id:UUID,view:UIView?) {
        if let view {mounts[id]=Mount(view:view)} else {mounts[id]=nil}
    }
    func owner()->UUID? {
        let live=mounts.filter {$0.value.view?.window != nil}
        guard appeared,live.count==1,let item=live.first,let view=item.value.view,
              let window=view.window,window.isKeyWindow,!window.isHidden,
              window.rootViewController?.presentedViewController==nil,
              let root=window.rootViewController?.viewIfLoaded,view.isDescendant(of:root),
              NativeSmokeScrollVisibility.visible(view) else {return nil}
        return item.key
    }
}

/// Observe the actual returning Dashboard render. A suspended older View's
/// @AppStorage-backed binding can retain an earlier scene value even after
/// the real sheet dismissed and the live scene preference/render restored.
@MainActor final class SoundscapeDashboardSceneSmoke {
    static let shared=SoundscapeDashboardSceneSmoke()
    private struct Stage {
        let sceneKey:String
        let workspaceKey:String
        weak var view:UIView?
    }
    private var stages:[UUID:Stage]=[:]
    func observe(id:UUID,view:UIView?,sceneKey:String,workspaceKey:String) {
        if let view {stages[id]=Stage(sceneKey:sceneKey,workspaceKey:workspaceKey,view:view)}
        else {stages[id]=nil}
    }
    func owner(sceneKey:String,workspaceKey:String)->UUID? {
        guard stages.count==1,let entry=stages.first,
              entry.value.sceneKey==sceneKey,entry.value.workspaceKey==workspaceKey,
              let view=entry.value.view,let window=view.window,window.isKeyWindow,!window.isHidden,
              window.rootViewController?.presentedViewController==nil,
              NativeSmokeScrollVisibility.visible(view) else {return nil}
        return entry.key
    }
    var diagnostic:String {
        "stages=\(stages.count) scene=\(stages.values.first?.sceneKey ?? "none") workspace=\(stages.values.first?.workspaceKey ?? "none") "+NativeSmokeScrollVisibility.describe(stages.values.first?.view)
    }
}
#endif

/// Per-dashboard lifetime flags, not persisted and never used by release code.
struct WorkspacePreviewFlags {
    var didPrepareTimerPreview = false
    var didPrepareCompletionPreview = false
    var didPrepareSleepWorkspacePreview = false
    var didPrepareNightWindowPreview = false
    var didPreparePresetPreview = false
    var didPrepareFocusRoutinePreview = false
    var didPrepareFocusRoutineRun = false
    var didPrepareFocusTicketPreview = false
    var didPrepareMultiRoutePreview = false
    var didPrepareShortcutPreview = false
    var didPrepareQuietPreview = false
    var didOpenMixerUtility = false
    var didRequestRainOrientation = false
    var didApplyInitialWorkspacePreview = false
    var didOpenNightTimeline = false
    var didPrepareResetProtection = false
    var didPrepareLocalMovieFit=false
    var didPrepareStandardVideo=false
    var didPrepareUtilityPlan=false
    var resetProtectionDeadline:Date?
}

/// The debug scenarios manipulate the original stores and live UI bindings.
/// No preview owns a replacement timer or captures a ScenePhase snapshot.
@MainActor struct WorkspacePreviewDriver {
    let store:StudyStore
    let sound:AmbientSound
    let presets:ScenePresetStore
    let shortcutBridge:FocusShortcutBridge
    @Binding var flags:WorkspacePreviewFlags
    @Binding var workspaceKey:String
    @Binding var immersive:Bool
    @Binding var sceneKey:String
    @Binding var sleepQuiet:Bool
    @Binding var focusQuiet:Bool
    @Binding var focusStill:Bool
    @Binding var focusDialKey:String
    @Binding var focusRoutine:Bool
    @Binding var presetLibrary:Bool
    @Binding var customDurationPanel:Bool
    @Binding var useRainVideo:Bool
    @Binding var useBilibili:Bool
    @Binding var rainVideoFilename:String
    @Binding var localMoviePresentationKey:String
    let openPlanner:()->Void
    let openAmbience:()->Void
    let openNight:()->Void
    let closeAmbience:()->Void
    let selectPlanner:()->Void
    let plannerIsOpen:()->Bool

    private var scene:AmbientScene { AmbientScene(rawValue:sceneKey) ?? .rain }
    private var quietWindow:Bool {
        workspaceKey == FocusWorkspaceMode.sleep.rawValue
            ? sleepQuiet || sound.isSleepNightWindowVisible:focusQuiet
    }
    private var showPlannerInPreview:Bool {
        ProcessInfo.processInfo.arguments.contains("--preview-planner")
    }

    /// Wait for the host to genuinely capture the complete full-screen fit
    /// before switching its actual same movie into the actual cabin. The
    /// random token and PID prevent old simulator files authorizing a phase.
    private func waitForLocalMovieFitCapture() async ->Bool {
        let args=ProcessInfo.processInfo.arguments
        guard let index=args.firstIndex(of:"--local-movie-token"),index+1<args.count,
              UUID(uuidString:args[index+1]) != nil else {return false}
        let token=args[index+1]
        let directory=FileManager.default.temporaryDirectory.appendingPathComponent("local-movie-"+token,isDirectory:true)
        let ack=directory.appendingPathComponent("captured")
        let expected="\(getpid()) \(token) captured\n"
        for _ in 0..<900 {
            if (try? String(contentsOf:ack,encoding:.utf8)) == expected {return true}
            do {try await Task.sleep(for:.milliseconds(200))} catch {return false}
        }
        return false
    }

    /// Existing soundscape fixture: verify real shared visual preferences
    /// and an isolated local preset store, never create a private media link.
    private func verifyFavoriteWindowChoices(focusBefore:FocusSession,originalPreset:ScenePreset) async -> Bool {
        let log=Logger(subsystem:"com.focushaven.study",category:"SoundscapeSmoke")
        let defaults=UserDefaults.standard
        // The original fixture already explicitly applied its bundled rain
        // preset. Never activate a local/online source for the extra checks.
        guard !sound.hasPlaybackRequest,!sound.sleepTimer.isActive,
              !defaults.bool(forKey:"rain.useVideo"),!defaults.bool(forKey:"rain.useBilibili"),
              store.session==focusBefore else {return false}
        let keys=["workspace.mode","scene.v1","appearance.photoScenes","rain.bundledVideo","appearance.liveSceneVideos",
                  "appearance.hdScenes","appearance.rainLighting","rain.intensity","appearance.trainJourney","appearance.sleepSnowBedroom",
                  "appearance.sceneDim","appearance.sleepDim","sleep.durationMinutes","sleep.autoDim","sleep.dimFinal","sleep.dimLead",
                  "rain.useVideo","rain.useBilibili"]
        let originalValues=keys.map{defaults.object(forKey:$0)}
        let protectedKeys=["focus.quietWindow","sleep.quietWindow","focus.stillScene","sleep.stillScene",
                           "sleep.blankOnComplete","rain.videoFilename","rain.bilibiliURL"]
        let protectedValues:[NSObject?]=protectedKeys.map{defaults.object(forKey:$0) as? NSObject}
        let suite="focushaven-favorite-window-"+UUID().uuidString
        guard let isolated=UserDefaults(suiteName:suite) else {return false}
        let fixtureStore=ScenePresetStore(defaults:isolated)
        defer {
            sound.stop()
            // Only the original bundled preset and exact initial preference
            // values in this isolated DEBUG case are restored. No original
            // user film or online reference is read, written or activated.
            _=ScenePresetCoordinator.apply(originalPreset,sound:sound)
            for (key,value) in zip(keys,originalValues) {
                if let value {defaults.set(value,forKey:key)} else {defaults.removeObject(forKey:key)}
            }
            isolated.removePersistentDomain(forName:suite)
        }
        func protectedUnchanged()->Bool {
            let observed:[NSObject?]=protectedKeys.map{defaults.object(forKey:$0) as? NSObject}
            return observed==protectedValues && store.session==focusBefore &&
                !defaults.bool(forKey:"rain.useVideo") && !defaults.bool(forKey:"rain.useBilibili")
        }
        func isCurrent(_ workspace:FocusWorkspaceMode,_ scene:AmbientScene)->Bool {
            defaults.string(forKey:"workspace.mode")==workspace.rawValue &&
                defaults.string(forKey:"scene.v1")==scene.rawValue
        }

        // Isolated defaults model an external choice without setting any
        // actual online/local selection in the running app; no URL/path is
        // supplied to the fixture or ever part of the preset model.
        isolated.set(true,forKey:"rain.useVideo")
        isolated.set("night",forKey:"appearance.rainLighting")
        isolated.set(2,forKey:"rain.intensity")
        isolated.set(true,forKey:"appearance.trainJourney")
        guard let external=ScenePresetCoordinator.capture(name:"测试外部选择",workspace:.focus,scene:.rain,sound:sound,defaults:isolated),
              external.rainLightKey==nil,external.rainIntensity==nil,external.focusTrainJourney==nil else {
            log.error("external local preference leaked into saved window style");return false
        }
        isolated.set(false,forKey:"rain.useVideo")
        isolated.set(true,forKey:"rain.useBilibili")
        guard let online=ScenePresetCoordinator.capture(name:"测试联网选择",workspace:.focus,scene:.rain,sound:sound,defaults:isolated),
              online.rainLightKey==nil,online.rainIntensity==nil,online.focusTrainJourney==nil else {
            log.error("external online preference leaked into saved window style");return false
        }
        isolated.set(false,forKey:"rain.useBilibili")

        // Two explicit existing bundled selections, not automatic workspace
        // switching from application of a preset.
        workspaceKey=FocusWorkspaceMode.focus.rawValue
        sceneKey=AmbientScene.rain.rawValue
        defaults.set(true,forKey:"appearance.photoScenes")
        defaults.set(false,forKey:"rain.bundledVideo")
        defaults.set("night",forKey:"appearance.rainLighting")
        defaults.set(2,forKey:"rain.intensity")
        defaults.set(true,forKey:"appearance.trainJourney")
        guard let nightRail=ScenePresetCoordinator.capture(name:"测试夜色列车",workspace:.focus,scene:.rain,sound:sound),
              nightRail.rainLightKey=="night",nightRail.rainIntensity==2,nightRail.focusTrainJourney==true,
              nightRail.sleepSnowBedroom==nil,fixtureStore.save(nightRail),
              let savedRail=ScenePresetStore(defaults:isolated).saved.first(where:{$0.id==nightRail.id}),
              savedRail==nightRail else {log.error("rain window favorite was not captured and reloaded");return false}
        defaults.set("overcast",forKey:"appearance.rainLighting")
        defaults.set(0,forKey:"rain.intensity")
        defaults.set(false,forKey:"appearance.trainJourney")
        guard ScenePresetCoordinator.apply(savedRail,sound:sound) == .rain,isCurrent(.focus,.rain),
              defaults.string(forKey:"appearance.rainLighting")=="night",defaults.integer(forKey:"rain.intensity")==2,
              defaults.bool(forKey:"appearance.trainJourney"),
              !sound.hasPlaybackRequest,!sound.sleepTimer.isActive,protectedUnchanged() else {
            log.error("explicit rain favorite did not restore actual bundled selections while silent");return false
        }
        log.notice("actual saved rain window restored chosen light amount and cabin without starting playback")

        workspaceKey=FocusWorkspaceMode.sleep.rawValue
        sceneKey=AmbientScene.snow.rawValue
        defaults.set(true,forKey:"appearance.sleepSnowBedroom")
        guard let room=ScenePresetCoordinator.capture(name:"测试雪夜卧室",workspace:.sleep,scene:.snow,sound:sound),
              room.sleepSnowBedroom==true,room.rainLightKey==nil,room.rainIntensity==nil,room.focusTrainJourney==nil,
              fixtureStore.save(room),let savedRoom=ScenePresetStore(defaults:isolated).saved.first(where:{$0.id==room.id}),
              savedRoom==room else {log.error("sleep room favorite was not captured and reloaded");return false}
        defaults.set(false,forKey:"appearance.sleepSnowBedroom")
        guard ScenePresetCoordinator.apply(savedRoom,sound:sound) == .snow,isCurrent(.sleep,.snow),
              defaults.bool(forKey:"appearance.sleepSnowBedroom"),
              !sound.hasPlaybackRequest,!sound.sleepTimer.isActive,protectedUnchanged() else {
            log.error("explicit snow room favorite did not restore actual bundled selection while silent");return false
        }
        // Older combinations are optional nil and must not unexpectedly
        // disable the saved preference when they are explicitly applied.
        guard originalPreset.sleepSnowBedroom==nil,
              ScenePresetCoordinator.apply(originalPreset,sound:sound) == .rain,
              defaults.bool(forKey:"appearance.sleepSnowBedroom"),
              ScenePresetCoordinator.apply(savedRoom,sound:sound) == .snow,
              isCurrent(.sleep,.snow),protectedUnchanged(),!sound.hasPlaybackRequest,!sound.sleepTimer.isActive else {
            log.error("legacy preference or actual bundled room selection was overwritten");return false
        }
        log.notice("actual saved snow room preference restored; legacy nil preserved choice and external media excluded")

        // A separately explicit real timer start is a test precondition,
        // never an action performed by applying the favorite.
        sound.startSleepTimer(minutes:30,scene:.snow)
        let sleep=sound.sleepTimer
        var audio=sound.previewSleepControlAudio()
        for _ in 0..<25 {
            guard audio==nil else {break}
            do {try await Task.sleep(for:.milliseconds(100))} catch {return false}
            audio=sound.previewSleepControlAudio()
        }
        guard sleep.isActive,let audio,sound.sleepTimer==sleep,
              ScenePresetCoordinator.apply(savedRoom,sound:sound) == .snow,
              sound.sleepTimer==sleep,sound.previewSleepControlAudio()==audio,
              isCurrent(.sleep,.snow),protectedUnchanged() else {
            log.error("explicit existing favorite changed the real cutoff or actual two sound players");return false
        }
        log.notice("explicit saved room application kept exact actual sleep cutoff both sound players and independent focus")

        // Explicitly choose the original existing follow mode and a real
        // distinct layer as test setup, then capture the actual new pair.
        // This is not an automatic transition of the visual-only action.
        sound.setSoundSource(nil,visual:.snow)
        sound.setLayer(.fireplace)
        var beforeVisualOnly=sound.previewSleepControlAudio()
        for _ in 0..<25 {
            guard beforeVisualOnly==nil else {break}
            do {try await Task.sleep(for:.milliseconds(100))} catch {return false}
            beforeVisualOnly=sound.previewSleepControlAudio()
        }
        guard let before=beforeVisualOnly,sound.sleepTimer==sleep,
              before.overrideSource==nil,before.source == .snow,before.layer == .fireplace,
              let request=sound.visualOnlyWindowRequest(owner:.sleep,visual:.snow),
              isCurrent(.sleep,.snow),protectedUnchanged() else {
            log.error("visual-only fixture lacked genuine followed timed pair");return false
        }
        let actualPlayback=sound.playbackControlIntent
        // A different actual workspace owner cannot consume the retained
        // menu selection; no media choice or audio is changed.
        workspaceKey=FocusWorkspaceMode.focus.rawValue
        guard !sound.preserveSoundForWindow(request,owner:.sleep,visual:.snow,target:.window),
              sound.previewSleepControlAudio()==before,sound.playbackControlIntent==actualPlayback,
              protectedUnchanged() else {log.error("stale visual-only owner affected actual audio");return false}
        workspaceKey=FocusWorkspaceMode.sleep.rawValue
        guard sound.preserveSoundForWindow(request,owner:.sleep,visual:.snow,target:.window) else {
            log.error("explicit current visual-only choice was not accepted");return false
        }
        // The same shared scene binding used by the actual menu callback.
        sceneKey=AmbientScene.window.rawValue
        guard let after=sound.previewSleepControlAudio(),
              after.primary==before.primary,after.secondary==before.secondary,
              after.source==before.source,after.layer==before.layer,
              after.overrideSource == .snow,after.configuredLayer==before.configuredLayer,
              after.volume==before.volume,after.blend==before.blend,
              after.fade==before.fade,after.nightLead==before.nightLead,
              sound.sleepTimer==sleep,sound.playbackControlIntent==actualPlayback,
              sound.sourcePresentation(visual:.window).primaryKey==AmbientScene.snow.rawValue,
              isCurrent(.sleep,.window),protectedUnchanged(),
              !sound.preserveSoundForWindow(request,owner:.sleep,visual:.window,target:.creek) else {
            log.error("visual-only changed either real player or allowed stale menu request");return false
        }
        log.notice("actual visual-only built-in scene change pinned original followed source; both player identities cutoff and independent focus unchanged; stale owner rejected")

        // Explicitly restore the original 'follow background' behavior;
        // this can legitimately switch the recording. Then exercise the
        // real deactivation-hold code using an explicit fixture input, not
        // an invented OS notification or recommendation.
        sound.setSoundSource(nil,visual:.window)
        var following=sound.previewSleepControlAudio()
        for _ in 0..<25 {
            guard following==nil else {break}
            do {try await Task.sleep(for:.milliseconds(100))} catch {return false}
            following=sound.previewSleepControlAudio()
        }
        guard let followed=following,followed.source == .window,followed.overrideSource==nil,
              sound.sleepTimer==sleep,sound.previewHoldVisualOnlyRecovery(),
              sound.previewVisualOnlyAwaitingWithoutPlayers,sound.sleepTimer==sleep,
              let pending=sound.visualOnlyWindowRequest(owner:.sleep,visual:.window) else {
            log.error("actual fixture-only held request was not established");return false
        }
        let pendingPlayback=sound.playbackControlIntent
        guard pending.intent.awaitingResume,
              sound.preserveSoundForWindow(pending,owner:.sleep,visual:.window,target:.snow) else {
            log.error("explicit visual-only pending source selection failed");return false
        }
        sceneKey=AmbientScene.snow.rawValue
        let pendingProjection=sound.sourcePresentation(visual:.snow)
        guard sound.previewVisualOnlyAwaitingWithoutPlayers,sound.playbackControlIntent==pendingPlayback,
              sound.sleepTimer==sleep,sound.overrideScene == .window,
              pendingProjection.stage == .awaitingResume,pendingProjection.primaryKey==AmbientScene.window.rawValue,
              isCurrent(.sleep,.snow),protectedUnchanged() else {
            log.error("visual-only attempted resumption or changed actual held cutoff");return false
        }
        log.notice("fixture-invoked real audio hold retained pending source and cutoff through visual-only change; no player or resumption created")

        // The same actual collection gateway used by the new small card
        // action. Deliberately conflicting saved audio/night defaults must
        // not be applied when the user chooses only its built-in view.
        var visualRain=ScenePreset(name:"测试仅用窗景",workspace:.sleep,sceneKey:"rain",visualMode:.photo,
            hd:false,independentKey:"ocean",layerKey:"creek",master:0.13,blend:0.84,
            sleepMinutes:93,fadeSeconds:15,dim:0.61)
        visualRain.rainLightKey="night";visualRain.rainIntensity=2
        visualRain.sleepAutoDim=false;visualRain.sleepFinalDim=0.85;visualRain.sleepDimLead=10
        guard fixtureStore.save(visualRain),let rainFavorite=fixtureStore.saved.first(where:{$0.id==visualRain.id}) else {return false}
        let displayKeys=["appearance.sceneDim","appearance.sleepDim","sleep.durationMinutes","sleep.autoDim","sleep.dimFinal","sleep.dimLead"]
        @MainActor func displayValues()->[NSObject?] {displayKeys.map{defaults.object(forKey:$0) as? NSObject}}

        // Explicit existing follow selection while still genuinely pending;
        // it may update the intended source but never resumes either player.
        sound.setSoundSource(nil,visual:.snow)
        let heldPlayback=sound.playbackControlIntent,heldDisplay=displayValues()
        let heldVolume=sound.volume,heldBlend=sound.blendFraction,heldFade=sound.sleepFadeSeconds,heldLayer=sound.layerScene
        guard sound.previewVisualOnlyAwaitingWithoutPlayers,sound.overrideScene==nil,sound.sleepTimer==sleep,
              let heldRequest=ScenePresetCoordinator.windowRequest(rainFavorite,owner:.sleep,visual:.snow,sound:sound),
              ScenePresetCoordinator.applyWindow(heldRequest,presets:fixtureStore,saved:true,sound:sound) == .rain,
              sound.previewVisualOnlyAwaitingWithoutPlayers,sound.playbackControlIntent==heldPlayback,sound.sleepTimer==sleep,
              sound.overrideScene == .snow,sound.sourcePresentation(visual:.rain).primaryKey=="snow",
              sound.volume==heldVolume,sound.blendFraction==heldBlend,sound.sleepFadeSeconds==heldFade,sound.layerScene==heldLayer,
              displayValues()==heldDisplay,isCurrent(.sleep,.rain),protectedUnchanged() else {
            log.error("saved window changed real pending playback, cutoff or sleep display settings");return false
        }
        log.notice("actual saved window kept pending original source and real cutoff without recreating either player or applying audio defaults")

        // Explicitly stop the test request. A silent follow selection then
        // keeps the previously planned source, not the favorite's recorded
        // audio, and stale updated/deleted cards must be rejected.
        sound.stop();sound.setSoundSource(nil,visual:.rain)
        sound.volume=0.47;sound.blendFraction=0.23;sound.sleepFadeSeconds=120
        defaults.set(0.38,forKey:"appearance.sleepDim")
        defaults.set(42,forKey:"sleep.durationMinutes")
        defaults.set(true,forKey:"sleep.autoDim")
        let silentPlayback=sound.playbackControlIntent,silentTimer=sound.sleepTimer
        let silentDisplay=displayValues(),silentLayer=sound.layerScene
        guard sound.previewSleepControlStopped(),sound.overrideScene==nil,
              let stale=ScenePresetCoordinator.windowRequest(savedRoom,owner:.sleep,visual:.rain,sound:sound) else {return false}
        var editedRoom=savedRoom
        editedRoom.name="测试新版窗景";editedRoom.sleepSnowBedroom=false
        guard fixtureStore.save(editedRoom),
              ScenePresetCoordinator.applyWindow(stale,presets:fixtureStore,saved:true,sound:sound)==nil else {return false}
        fixtureStore.remove(id:savedRoom.id)
        guard ScenePresetCoordinator.applyWindow(stale,presets:fixtureStore,saved:true,sound:sound)==nil,
              fixtureStore.save(savedRoom),isCurrent(.sleep,.rain),sound.previewSleepControlStopped(),
              sound.playbackControlIntent==silentPlayback,sound.sleepTimer==silentTimer,displayValues()==silentDisplay,
              let fresh=ScenePresetCoordinator.windowRequest(savedRoom,owner:.sleep,visual:.rain,sound:sound) else {return false}
        workspaceKey=FocusWorkspaceMode.focus.rawValue
        guard ScenePresetCoordinator.applyWindow(fresh,presets:fixtureStore,saved:true,sound:sound)==nil,
              sound.previewSleepControlStopped(),sound.playbackControlIntent==silentPlayback else {return false}
        workspaceKey=FocusWorkspaceMode.sleep.rawValue
        guard let current=ScenePresetCoordinator.windowRequest(savedRoom,owner:.sleep,visual:.rain,sound:sound),
              ScenePresetCoordinator.applyWindow(current,presets:fixtureStore,saved:true,sound:sound) == .snow,
              isCurrent(.sleep,.snow),defaults.bool(forKey:"appearance.sleepSnowBedroom"),
              sound.overrideScene == .rain,sound.sourcePresentation(visual:.snow).primaryKey=="rain",
              sound.previewSleepControlStopped(),sound.playbackControlIntent==silentPlayback,sound.sleepTimer==silentTimer,
              sound.volume==0.47,sound.blendFraction==0.23,sound.sleepFadeSeconds==120,sound.layerScene==silentLayer,
              displayValues()==silentDisplay,protectedUnchanged() else {
            log.error("saved window did not retain exact silent prospective source and current preferences");return false
        }
        log.notice("actual saved window kept silent prospective source and preferences while restoring bundled room; edited deleted and stale owner rejected")

        // Explicit existing follow and real dual sound plus actual timed
        // sleep. A stale request cannot consume a replacement real schedule.
        sound.setSoundSource(nil,visual:.snow);sound.setLayer(.fireplace)
        sound.startSleepTimer(minutes:30,scene:.snow)
        var activeAudio=sound.previewSleepControlAudio()
        for _ in 0..<25 {
            if activeAudio != nil {break}
            do {try await Task.sleep(for:.milliseconds(100))} catch {return false}
            activeAudio=sound.previewSleepControlAudio()
        }
        let firstCutoffRevision=sound.sleepScheduleRevision
        guard let activeBefore=activeAudio,let firstCutoff=sound.sleepTimer.deadline,
              let oldTimed=ScenePresetCoordinator.windowRequest(rainFavorite,owner:.sleep,visual:.snow,sound:sound),
              let oldNature=ScenePresetCoordinator.natureRequest(rainFavorite,owner:.sleep,visual:.snow,sound:sound),
              sound.cancelSleepTimerKeepingSound(expectedDeadline:firstCutoff,expectedRevision:firstCutoffRevision),
              !sound.sleepTimer.isActive,sound.previewSleepControlAudio() != nil else {return false}
        sound.startSleepTimer(minutes:31,scene:.snow)
        let realSleep=sound.sleepTimer,realPlayback=sound.playbackControlIntent
        guard realSleep.isActive,realSleep.deadline != firstCutoff,let beforeActive=sound.previewSleepControlAudio(),
              beforeActive.primary==activeBefore.primary,beforeActive.secondary==activeBefore.secondary,
              ScenePresetCoordinator.applyWindow(oldTimed,presets:fixtureStore,saved:true,sound:sound)==nil,
              !ScenePresetCoordinator.applyNature(oldNature,presets:fixtureStore,saved:true,sound:sound),
              isCurrent(.sleep,.snow),sound.previewSleepControlAudio()==beforeActive,
              let activeRequest=ScenePresetCoordinator.windowRequest(rainFavorite,owner:.sleep,visual:.snow,sound:sound) else {return false}
        let activeDisplay=displayValues()
        guard ScenePresetCoordinator.applyWindow(activeRequest,presets:fixtureStore,saved:true,sound:sound) == .rain,
              let afterActive=sound.previewSleepControlAudio(),afterActive.primary==beforeActive.primary,
              afterActive.secondary==beforeActive.secondary,afterActive.source==beforeActive.source,
              afterActive.layer==beforeActive.layer,afterActive.configuredLayer==beforeActive.configuredLayer,
              afterActive.volume==beforeActive.volume,afterActive.blend==beforeActive.blend,
              afterActive.fade==beforeActive.fade,afterActive.nightLead==beforeActive.nightLead,
              sound.overrideScene == .snow,sound.playbackControlIntent==realPlayback,sound.sleepTimer==realSleep,
              displayValues()==activeDisplay,isCurrent(.sleep,.rain),protectedUnchanged(),
              defaults.string(forKey:"appearance.rainLighting")=="night",defaults.integer(forKey:"rain.intensity")==2,
              defaults.bool(forKey:"appearance.photoScenes"),!defaults.bool(forKey:"rain.bundledVideo"),
              !defaults.bool(forKey:"appearance.hdScenes") else {
            log.error("saved only-window changed either actual player, real cutoff or protected display settings");return false
        }
        log.notice("actual saved window pinned original followed dual players and kept replacement real cutoff; stale schedule rejected and bundled rain restored")

        // Use the same actual selective-menu gateway. The old live window,
        // every displayed visual setting, full cutoff and original master
        // remain exact even though the user explicitly changes the mix.
        let natureKeys=keys+protectedKeys+["rain.localMoviePresentation"]
        @MainActor func natureVisuals()->[NSObject?] {natureKeys.map{defaults.object(forKey:$0) as? NSObject}}
        let originalVisuals=natureVisuals(),master=sound.volume,fade=sound.sleepFadeSeconds,lead=sound.sleepNightWindowMinutes
        guard let activeNature=ScenePresetCoordinator.natureRequest(rainFavorite,owner:.sleep,visual:.rain,sound:sound),
              sound.previewSleepControlAudio()==afterActive else {return false}
        workspaceKey=FocusWorkspaceMode.focus.rawValue
        guard !ScenePresetCoordinator.applyNature(activeNature,presets:fixtureStore,saved:true,sound:sound),
              sound.previewSleepControlAudio()==afterActive,sound.sleepTimer==realSleep else {return false}
        workspaceKey=FocusWorkspaceMode.sleep.rawValue
        guard ScenePresetCoordinator.applyNature(activeNature,presets:fixtureStore,saved:true,sound:sound) else {
            log.error("actual saved nature sound rejected current active route or request");return false
        }
        var changed:AmbientSound.SleepControlAudioEvidence?
        for _ in 0..<30 {
            if let actual=sound.previewSleepControlAudio(),actual.source == .ocean,actual.layer == .creek {
                changed=actual;break
            }
            do {try await Task.sleep(for:.milliseconds(100))} catch {return false}
        }
        guard let changed,changed.primary != afterActive.primary,changed.secondary != afterActive.secondary,
              changed.overrideSource == .ocean,changed.configuredLayer == .creek,
              changed.volume==master,changed.blend==rainFavorite.blend,
              changed.fade==fade,changed.nightLead==lead,sound.sleepTimer==realSleep,
              sound.playbackControlIntent==realPlayback,natureVisuals()==originalVisuals,protectedUnchanged(),
              !ScenePresetCoordinator.applyNature(activeNature,presets:fixtureStore,saved:true,sound:sound) else {
            log.error("actual saved nature mix did not preserve cutoff master window or reject stale active mix");return false
        }
        log.notice("explicit saved nature mix crossfaded actual dual sound on existing request; original master cutoff window focus retained and stale owner schedule rejected")

        guard sound.previewHoldVisualOnlyRecovery(),sound.previewVisualOnlyAwaitingWithoutPlayers,
              let heldNature=ScenePresetCoordinator.natureRequest(savedRoom,owner:.sleep,visual:.rain,sound:sound) else {return false}
        let heldNatureIntent=sound.playbackControlIntent
        let roomPrimary=savedRoom.independentKey ?? savedRoom.sceneKey
        guard ScenePresetCoordinator.applyNature(heldNature,presets:fixtureStore,saved:true,sound:sound),
              sound.previewVisualOnlyAwaitingWithoutPlayers,sound.playbackControlIntent==heldNatureIntent,
              sound.sourcePresentation(visual:.rain).primaryKey==roomPrimary,sound.overrideScene?.rawValue==roomPrimary,
              sound.layerScene?.rawValue==savedRoom.layerKey,sound.blendFraction==savedRoom.blend,
              sound.volume==master,sound.sleepFadeSeconds==fade,sound.sleepNightWindowMinutes==lead,
              sound.sleepTimer==realSleep,natureVisuals()==originalVisuals,protectedUnchanged() else {
            log.error("saved nature mix resumed held audio or changed the real night or window");return false
        }
        log.notice("explicit saved nature mix updated actual held source without starting either player or changing cutoff and window")

        sound.stop()
        let idleIntent=sound.playbackControlIntent,idleTimer=sound.sleepTimer
        guard let idleNature=ScenePresetCoordinator.natureRequest(rainFavorite,owner:.sleep,visual:.rain,sound:sound) else {return false}
        var changedFavorite=rainFavorite;changedFavorite.blend=0.12
        guard fixtureStore.save(changedFavorite),
              !ScenePresetCoordinator.applyNature(idleNature,presets:fixtureStore,saved:true,sound:sound) else {return false}
        fixtureStore.remove(id:rainFavorite.id)
        guard !ScenePresetCoordinator.applyNature(idleNature,presets:fixtureStore,saved:true,sound:sound),
              fixtureStore.save(rainFavorite),
              let freshNature=ScenePresetCoordinator.natureRequest(rainFavorite,owner:.sleep,visual:.rain,sound:sound),
              ScenePresetCoordinator.applyNature(freshNature,presets:fixtureStore,saved:true,sound:sound),
              sound.previewSleepControlStopped(),sound.playbackControlIntent==idleIntent,sound.sleepTimer==idleTimer,
              sound.sourcePresentation(visual:.rain).primaryKey=="ocean",sound.overrideScene == .ocean,
              sound.layerScene == .creek,sound.blendFraction==rainFavorite.blend,sound.volume==master,
              sound.sleepFadeSeconds==fade,sound.sleepNightWindowMinutes==lead,
              natureVisuals()==originalVisuals,protectedUnchanged() else {
            log.error("saved nature silent choice started audio or changed the original window or receipt");return false
        }
        log.notice("explicit saved nature mix kept silent future recording only; edited and deleted favorite rejected")
        // Actual existing saved optional dim fields, not the preset base
        // grade. Reject stale edits, owner, held and active states separately.
        var nightFavorite=rainFavorite
        nightFavorite.sleepMinutes=45;nightFavorite.fadeSeconds=15
        nightFavorite.sleepAutoDim=false;nightFavorite.sleepFinalDim=0.63;nightFavorite.sleepDimLead=20
        guard fixtureStore.save(nightFavorite),
              let obsolete=ScenePresetCoordinator.nightPreparationRequest(nightFavorite,owner:.sleep,visual:.rain,sound:sound) else {return false}
        var editedNight=nightFavorite;editedNight.sleepMinutes=46
        guard fixtureStore.save(editedNight),
              !ScenePresetCoordinator.applyNightPreparation(obsolete,presets:fixtureStore,saved:true,sound:sound) else {return false}
        fixtureStore.remove(id:nightFavorite.id)
        guard !ScenePresetCoordinator.applyNightPreparation(obsolete,presets:fixtureStore,saved:true,sound:sound),
              fixtureStore.save(nightFavorite) else {return false}
        workspaceKey=FocusWorkspaceMode.focus.rawValue
        guard !ScenePresetCoordinator.applyNightPreparation(obsolete,presets:fixtureStore,saved:true,sound:sound) else {return false}
        workspaceKey=FocusWorkspaceMode.sleep.rawValue
        let oldPreparationRevision=sound.sleepScheduleRevision
        let oldRelative=SleepRelativeStartDraft(revision:oldPreparationRevision,minutes:25)
        let beforeNight=sound.arrivalRestAudioSnapshot(visual:.rain)
        let protectedNightKeys=natureKeys.filter{!["sleep.durationMinutes","sleep.autoDim","sleep.dimFinal","sleep.dimLead"].contains($0)}
        let beforeNightValues:[NSObject?]=protectedNightKeys.map{defaults.object(forKey:$0) as? NSObject}
        guard beforeNight != nil,
              let freshNight=ScenePresetCoordinator.nightPreparationRequest(nightFavorite,owner:.sleep,visual:.rain,sound:sound),
              ScenePresetCoordinator.applyNightPreparation(freshNight,presets:fixtureStore,saved:true,sound:sound),
              sound.previewSleepControlStopped(),sound.sleepScheduleRevision==oldPreparationRevision &+ 1,
              defaults.integer(forKey:"sleep.durationMinutes")==45,sound.sleepFadeSeconds==15,
              !defaults.bool(forKey:"sleep.autoDim"),defaults.double(forKey:"sleep.dimFinal")==0.63,
              defaults.integer(forKey:"sleep.dimLead")==20,
              protectedNightKeys.map({defaults.object(forKey:$0) as? NSObject})==beforeNightValues,
              sound.overrideScene == .ocean,sound.layerScene == .creek,sound.volume==master,sound.blendFraction==rainFavorite.blend,
              sound.sleepNightWindowMinutes==lead,store.session==focusBefore,
              !sound.startSleepTimer(relative:oldRelative,scene:.rain),sound.previewSleepControlStopped(),
              !ScenePresetCoordinator.applyNightPreparation(freshNight,presets:fixtureStore,saved:true,sound:sound) else {
            log.error("saved night preparation did not preserve silence window original sound or revoke stale draft");return false
        }
        let acceptedRevision=sound.sleepScheduleRevision
        let startLower=Date.now
        guard let idleNight=ScenePresetCoordinator.nightPreparationRequest(nightFavorite,owner:.sleep,visual:.rain,sound:sound),
              sound.startSleepTimer(relative:SleepRelativeStartDraft(revision:acceptedRevision,minutes:45),scene:.rain) else {return false}
        let startUpper=Date.now,acceptedCutoff=sound.sleepTimer
        var nightPlayers=sound.previewSleepControlAudio()
        for _ in 0..<25 {
            if nightPlayers != nil {break}
            do {try await Task.sleep(for:.milliseconds(100))} catch {return false}
            nightPlayers=sound.previewSleepControlAudio()
        }
        guard let nightPlayers,let cutoff=acceptedCutoff.deadline,acceptedCutoff.isActive,
              cutoff>=startLower.addingTimeInterval(2700),cutoff<=startUpper.addingTimeInterval(2700),
              !ScenePresetCoordinator.applyNightPreparation(idleNight,presets:fixtureStore,saved:true,sound:sound),
              ScenePresetCoordinator.nightPreparationRequest(nightFavorite,owner:.sleep,visual:.rain,sound:sound)==nil,
              sound.sleepTimer==acceptedCutoff,sound.previewSleepControlAudio()==nightPlayers,
              sound.cancelSleepTimerKeepingSound(expectedDeadline:cutoff,expectedRevision:sound.sleepScheduleRevision),
              !sound.sleepTimer.isActive,sound.previewSleepControlAudio()==nightPlayers,
              ScenePresetCoordinator.nightPreparationRequest(nightFavorite,owner:.sleep,visual:.rain,sound:sound)==nil,
              !ScenePresetCoordinator.applyNightPreparation(idleNight,presets:fixtureStore,saved:true,sound:sound),
              sound.previewSleepControlAudio()==nightPlayers,
              sound.startSleepTimer(relative:SleepRelativeStartDraft(revision:sound.sleepScheduleRevision,minutes:45),scene:.rain),
              sound.previewSleepControlAudio()==nightPlayers else {
            log.error("saved night preparation accepted active or untimed playback or disturbed the original dual players");return false
        }
        let heldCutoff=sound.sleepTimer
        guard heldCutoff.isActive,sound.previewHoldVisualOnlyRecovery(),sound.previewVisualOnlyAwaitingWithoutPlayers,
              ScenePresetCoordinator.nightPreparationRequest(nightFavorite,owner:.sleep,visual:.rain,sound:sound)==nil,
              !ScenePresetCoordinator.applyNightPreparation(idleNight,presets:fixtureStore,saved:true,sound:sound),
              sound.sleepTimer==heldCutoff,sound.previewVisualOnlyAwaitingWithoutPlayers,store.session==focusBefore else {
            log.error("saved night preparation accepted live or held request or disturbed the real cutoff");return false
        }
        sound.stop()
        log.notice("actual saved night preparation changed only next settings and revoked stale draft; active and held cutoff rejected with real audio preserved")
        return true
    }

    #if targetEnvironment(simulator)
    /// Exercise the same mounted selective native menu before the original
    /// soundscape library screenshot. Curated legacy nil dim options stay
    /// unchanged. The fixture restores the original presentation afterward.
    private func verifyMountedFavoriteReplacement(_ preset:ScenePreset,focusBefore:FocusSession,
                                                   limit:ContinuousClock.Instant) async->Bool {
        let clock=ContinuousClock(),native=FavoriteReplacementNativeSmoke.shared
        let log=Logger(subsystem:"com.focushaven.study",category:"SoundscapeSmoke")
        guard let visual=AmbientScene(rawValue:preset.sceneKey),
              let request=ScenePresetCoordinator.favoriteReplacementRequest(preset,owner:.sleep,
                        visual:visual,presets:presets,sound:sound),
              let audio=sound.favoriteReplacementSnapshot(owner:.sleep,visual:visual),
              let window=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                  .first(where:{$0.activationState == .foregroundActive})?.windows.first(where:{$0.isKeyWindow}),
              let owner=window.rootViewController?.presentedViewController else {return false}
        let original=presets.saved,originalRevision=sound.sleepScheduleRevision,originalTimer=sound.sleepTimer
        let originalPlayback=sound.playbackControlIntent
        guard let index=original.firstIndex(of:preset) else {return false}
        var expected=original;expected[index]=request.replacement
        @MainActor func same()->Bool {
            guard var current=ScenePresetCoordinator.capture(name:preset.name,workspace:.sleep,scene:visual,sound:sound) else {return false}
            current.id=preset.id
            return presetLibrary && window.isKeyWindow && window.rootViewController?.presentedViewController===owner &&
                store.session==focusBefore && workspaceKey==FocusWorkspaceMode.sleep.rawValue &&
                sound.sleepScheduleRevision==originalRevision && sound.sleepTimer==originalTimer &&
                sound.playbackControlIntent==originalPlayback &&
                sound.favoriteReplacementSnapshot(owner:.sleep,visual:visual)==audio &&
                current==request.replacement
        }
        @MainActor func within(_ condition:()->Bool) async->Bool {
            while !Task.isCancelled && clock.now<limit {
                if condition() {return true}
                do {try await Task.sleep(for:.milliseconds(100))} catch {return false}
            }
            return false
        }
        @MainActor func mount(_ part:FavoriteReplacementNativeSmoke.Part)->FavoriteReplacementNativeSmoke.Mount? {
            native.visible(part,request:request,window:window,owner:owner)
        }
        @MainActor func stillOld()->Bool {
            same() && presets.saved==original &&
                ScenePresetCoordinator.favoriteReplacementRequest(preset,owner:.sleep,visual:visual,
                    presets:presets,sound:sound)==request
        }
        guard await within({stillOld() && native.attached(.entry,request:request,window:window,owner:owner) != nil}),
              let entry=native.attached(.entry,request:request,window:window,owner:owner),
              let scroll=native.scroll(entry) else {return false}
        let originalOffset=scroll.contentOffset
        // Restoring this exact fixture record is cleanup. Never replace a
        // changed collection or unrelated favorite.
        defer {
            if presets.saved==expected {
                _=presets.replaceReviewed(request.replacement,with:preset,expected:expected)
            }
            scroll.setContentOffset(originalOffset,animated:false)
        }
        guard await within({stillOld() && mount(.entry) != nil}),
              let ask=mount(.entry),ask.action(),
              await within({stillOld() && mount(.original) != nil}),let oldShown=mount(.original),
              await within({stillOld() && mount(.current) != nil}),let newShown=mount(.current),
              oldShown.lease==newShown.lease,
              await within({stillOld() && mount(.confirm) != nil}),let stale=mount(.confirm),
              stale.lease==newShown.lease,
              await within({stillOld() && mount(.keep) != nil}),let keep=mount(.keep),
              keep.lease==stale.lease,keep.action(),
              await within({stillOld() && native.reviewAbsent}),!stale.action(),
              await within({stillOld() && mount(.entry) != nil}),let again=mount(.entry),again.action(),
              await within({stillOld() && mount(.original) != nil}),let freshOld=mount(.original),
              await within({stillOld() && mount(.current) != nil}),let freshNew=mount(.current),
              freshOld.lease==freshNew.lease,freshNew.lease != stale.lease,
              await within({stillOld() && mount(.confirm) != nil}),let confirm=mount(.confirm),
              confirm.lease==freshNew.lease,!stale.action(),confirm.action(),
              same(),presets.saved==expected,ScenePresetStore().saved==expected,
              await within({same() && native.reviewAbsent}),!confirm.action(),
              presets.saved==expected,same() else {
            if clock.now<limit,stillOld(),let cancel=mount(.keep) {_=cancel.action()}
            log.error("actual favorite update review, visible actions, persisted identity or unchanged state failed: \(native.diagnostic,privacy:.public)")
            return false
        }
        guard presets.replaceReviewed(request.replacement,with:preset,expected:expected),
              presets.saved==original,ScenePresetStore().saved==original,same() else {return false}
        return true
    }

    private func verifyMountedNightPreparation(_ preset:ScenePreset,focusBefore:FocusSession) async ->Bool {
        let defaults=UserDefaults.standard
        let log=Logger(subsystem:"com.focushaven.study",category:"SoundscapeSmoke")
        let keys=["sleep.durationMinutes","sleep.autoDim","sleep.dimFinal","sleep.dimLead"]
        let original=keys.map{defaults.object(forKey:$0)}
        let originalFade=sound.sleepFadeSeconds,source=sound.overrideScene,layer=sound.layerScene
        let master=sound.volume,blend=sound.blendFraction,nightLead=sound.sleepNightWindowMinutes
        let manual=defaults.object(forKey:"appearance.sleepDim") as? Double
        let originalTimer=sound.sleepTimer
        let revision=sound.sleepScheduleRevision
        defer {
            sound.sleepFadeSeconds=originalFade
            for (key,value) in zip(keys,original) {
                if let value {defaults.set(value,forKey:key)} else {defaults.removeObject(forKey:key)}
            }
        }
        let stage=SoundscapeDashboardSceneSmoke.shared
        let expectedWorkspace=FocusWorkspaceMode.sleep.rawValue
        // The actual stage must first display the original restored scene,
        // not merely have its canonical preference written by the fixture.
        for _ in 0..<50 {
            if stage.owner(sceneKey:preset.sceneKey,workspaceKey:expectedWorkspace) != nil {break}
            do {try await Task.sleep(for:.milliseconds(100))} catch {return false}
        }
        guard let originalOwner=stage.owner(sceneKey:preset.sceneKey,workspaceKey:expectedWorkspace),
              defaults.string(forKey:"scene.v1")==preset.sceneKey else {
            log.error("actual restored original night stage missing before menu: \(stage.diagnostic,privacy:.public)")
            return false
        }
        defaults.set(17,forKey:"sleep.durationMinutes")
        sound.sleepFadeSeconds=15
        presetLibrary=true
        let marker=NightPreparationMenuSmoke.shared
        for _ in 0..<100 {
            if marker.mounted(preset.id) {break}
            do {try await Task.sleep(for:.milliseconds(100))} catch {return false}
        }
        guard marker.mounted(preset.id),marker.choose(preset.id) else {
            log.error("actual mounted night preparation native menu action unavailable or rejected");return false
        }
        let previousDim=original.dropFirst().map{$0 as? NSObject}
        // Dismissal and SwiftUI's bound preferences may settle on different
        // main-run-loop turns. Require every original exact predicate
        // together within the same existing finite window.
        @MainActor func mismatches()->[String] {
            let currentDim=keys.dropFirst().map{defaults.object(forKey:$0) as? NSObject}
            let currentManual=defaults.object(forKey:"appearance.sleepDim") as? Double
            let checks:[(String,Bool)]=[
                ("sheetDismissed",!presetLibrary),("nativeDetached",!marker.stillAttached(preset.id)),
                ("silent",sound.previewSleepControlStopped()),
                ("sameTimer",sound.sleepTimer==originalTimer),("noDeadline",sound.sleepTimer.deadline==nil),
                ("revision",sound.sleepScheduleRevision==revision &+ 1),
                ("duration",defaults.integer(forKey:"sleep.durationMinutes")==preset.sleepMinutes),
                ("fade",sound.sleepFadeSeconds==preset.fadeSeconds),("legacyDim",currentDim==previousDim),
                ("source",sound.overrideScene==source),("layer",sound.layerScene==layer),
                ("volume",sound.volume==master),("blend",sound.blendFraction==blend),
                ("nightLead",sound.sleepNightWindowMinutes==nightLead),("manualDim",currentManual==manual),
                ("boundScene",stage.owner(sceneKey:preset.sceneKey,workspaceKey:expectedWorkspace)==originalOwner),
                ("storedScene",defaults.string(forKey:"scene.v1")==preset.sceneKey),
                ("workspace",workspaceKey==expectedWorkspace),
                ("focus",store.session==focusBefore)
            ]
            return checks.filter{!$0.1}.map{$0.0}
        }
        for _ in 0..<50 {
            if mismatches().isEmpty {break}
            do {try await Task.sleep(for:.milliseconds(100))} catch {return false}
        }
        let failed=mismatches()
        guard failed.isEmpty else {
            let fields=failed.joined(separator:",")
            let diagnostic=stage.diagnostic
            log.error("mounted night preparation did not dismiss or preserve exact original silent state; failed fields: \(fields,privacy:.public); actual returning stage: \(diagnostic,privacy:.public)");return false
        }
        log.notice("actual mounted selective night preparation applied duration and fade while preserving legacy dim and idle state")
        return true
    }
    #endif

    /// The original natural-arrival screen and recording must be captured
    /// before the same isolated simulator process can exercise task edits.
    /// Old or unrelated captures cannot authorize these later fixtures.
    private func waitForTaskBoundaryCapture() async -> Bool {
        let args=ProcessInfo.processInfo.arguments
        guard let index=args.firstIndex(of:"--completion-task-token"),index+1<args.count,
              UUID(uuidString:args[index+1]) != nil else {return false}
        let token=args[index+1]
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent("completion-task-"+token,isDirectory:true)
        let ack=folder.appendingPathComponent("captured")
        let expected="\(getpid()) \(token) captured\n"
        for _ in 0..<1000 {
            guard !Task.isCancelled else {return false}
            if (try? String(contentsOf:ack,encoding:.utf8)) == expected {return true}
            do {try await Task.sleep(for:.milliseconds(200))} catch {return false}
        }
        return false
    }

    @MainActor private func verifyTerminalDestinationNavigation(originalDeadline:Date) async -> Bool {
        #if targetEnvironment(simulator)
        guard let bridge=PureControlsCaptureBridge(argument:"--completion-task-token",directoryPrefix:"completion-task-"),
              bridge.received("captured"),bridge.received("destination-action-mounted"),
              let receipt=store.arrivalSnapshot,receipt.kind == .countdown,receipt.completedAt==originalDeadline,
              let original=FocusDestinationNavigationIntent(receipt:receipt,session:store.session),
              !sound.hasPlaybackRequest,!sound.sleepTimer.isActive else {return false}
        let source=sound.overrideScene,layer=sound.layerScene,volume=sound.volume,blend=sound.blendFraction
        let sceneBefore=sceneKey,workspaceBefore=workspaceKey
        defer {
            sound.stop()
            sound.setSoundSource(source,visual:scene)
            sound.setLayer(layer)
            sound.volume=volume;sound.blendFraction=blend
        }
        guard sound.prepareMixerPreview(scene:scene) else {return false}
        sound.volume=0.36;sound.blendFraction=0.35
        sound.startSleepTimer(minutes:30,scene:scene)
        guard await bridge.wait(seconds:12,condition:{sound.previewSleepControlAudio() != nil}),
              let audio=sound.previewSleepControlAudio(),sound.sleepTimer.isActive else {return false}
        let sleep=sound.sleepTimer
        let revision=sound.sleepScheduleRevision,playback=sound.playbackControlIntent
        @MainActor func unchanged()->Bool {
            original.matches(current:store.session,arrival:store.arrivalSnapshot) &&
                sound.sleepTimer==sleep && sound.sleepScheduleRevision==revision &&
                sound.playbackControlIntent==playback && sound.previewSleepControlAudio()==audio &&
                sceneKey==sceneBefore && workspaceKey==workspaceBefore
        }
        // The original natural completion capture and recording have already
        // been accepted. This new read-only ticket must use the very same
        // receipt and existing two real players and cutoff.
        let native=WindowGlanceNativeSmoke.shared,ticketProbe=FocusArrivalTicketNativeSmoke.shared
        guard let ticket=FocusArrivalTicket(receipt:receipt,session:store.session),ticket.minutes==1,
              await bridge.wait(seconds:20,condition:{
                  ticketProbe.openAction(receipt:receipt,session:store.session) != nil &&
                      native.musicOwner != nil && native.normalTimelineOwner != nil
              }),let ticketAction=ticketProbe.openAction(receipt:receipt,session:store.session),
              let musicOwner=native.musicOwner,let timelineOwner=native.normalTimelineOwner else {
            bridge.fail("actual completed countdown ticket entry or original readout/music owner missing",category:"TaskBoundarySmoke");return false
        }
        @MainActor func sameTicketState()->Bool {
            unchanged() && immersive && !focusRoutine && native.musicOwner==musicOwner &&
                native.normalTimelineOwner==timelineOwner
        }
        @MainActor func ticketFailure(_ phase:String)->Bool {
            let detail="phase=\(phase) exactState=\(unchanged()) immersive=\(immersive) musicSame=\(native.musicOwner==musicOwner) timelineSame=\(native.normalTimelineOwner==timelineOwner) \(ticketProbe.diagnostic)"
            Logger(subsystem:"com.focushaven.study",category:"TaskBoundarySmoke").error("arrival ticket native detail: \(detail,privacy:.public)")
            bridge.fail("actual anonymous arrival ticket rejected: "+phase,category:"TaskBoundarySmoke")
            return false
        }
        guard sameTicketState(),ticketProbe.absent,bridge.publish("arrival-ticket-entry"),ticketAction(),
              await bridge.wait(seconds:25,condition:{ticketProbe.mounted(ticket) != nil && sameTicketState()}),
              let ticketID=ticketProbe.mounted(ticket),!ticketAction(),ticketProbe.mounted(ticket)==ticketID,
              sameTicketState(),bridge.publish("arrival-ticket-ready"),
              await bridge.wait(seconds:100,condition:{bridge.received("arrival-ticket-captured")}),
              sameTicketState(),ticketProbe.mounted(ticket)==ticketID,
              bridge.publish("arrival-ticket-accepted") else {return ticketFailure("mount-capture-or-duplicate")}
        guard ticketProbe.close(ticket,requestID:ticketID),
              await bridge.wait(seconds:25,condition:{
                  ticketProbe.absent && sameTicketState() &&
                      ticketProbe.openAction(receipt:receipt,session:store.session) != nil
              }),sameTicketState(),bridge.publish("arrival-ticket-closed") else {return ticketFailure("close-original-owner")}
        guard unchanged(),bridge.publish("destination-proceed"),
              await bridge.wait(seconds:110,condition:{bridge.received("destination-complete")}),
              unchanged(),!immersive,!focusRoutine,
              bridge.publish("destination-audio-verified") else {
            bridge.fail("actual destination open and cancel changed real terminal, sleep cutoff or dual sound",category:"TaskBoundarySmoke");return false
        }
        guard !ticketAction(),ticketProbe.absent,unchanged(),
              bridge.publish("arrival-ticket-old-owner-rejected"),bridge.publish("arrival-ticket-complete") else {
            return ticketFailure("revoked-cover-action")
        }
        Logger(subsystem:"com.focushaven.study",category:"TaskBoundarySmoke")
            .notice("actual terminal new destination navigation preserved original receipt history and active sleep with both original players")
        #endif
        return true
    }

    private func verifyTaskMutationsAtRealCutoff(originalDeadline:Date,originalPause:FocusPrimaryControlIntent,
                                                  originalSettingsSession:FocusSession) async {
        let log=Logger(subsystem:"com.focushaven.study",category:"TaskBoundarySmoke")
        // The earlier genuine arrival must still exist after the host's
        // strictly validated image; these tests never produce that original
        // image or substitute their markers for the old CompletionSmoke gate.
        guard let original=store.arrivalSnapshot,original.kind == .countdown,
              original.completedAt==originalDeadline,original.isCurrent(for:store.session),
              !sound.hasPlaybackRequest,!sound.sleepTimer.isActive else {
            log.error("original natural arrival or isolated audio baseline missing");return
        }
        let originalArrivalSession=store.session
        let originalMessage=store.completionMessage,originalPulse=store.completionPulseID
        let originalPulseAt=store.completionPulseAt,originalSleep=sound.sleepTimer
        let originalSound=sound.playbackControlIntent
        guard CompletionPrimaryControlEvidence.shared.observed==originalPause,
              originalPause.action == .pause,
              !store.performPrimaryControl(originalPause),
              store.session==originalArrivalSession,store.arrivalSnapshot==original,
              store.completionMessage==originalMessage,store.completionPulseID==originalPulse,
              store.completionPulseAt==originalPulseAt,sound.sleepTimer==originalSleep,
              sound.playbackControlIntent==originalSound else {
            log.error("actual mounted original pause missing or stale pause replaced real captured arrival");return
        }
        log.notice("actual previously mounted normal pause rejected after captured natural arrival without clearing receipt or starting time")
        let openedDraft=TimerSettingsDraft(session:originalSettingsSession)
        let untouched=TimerSettingsSaveIntent(opened:originalSettingsSession,openedArrival:nil,edited:openedDraft)
        var changedDuration=openedDraft
        changedDuration.countdown=2
        let olderSettingsEdit=TimerSettingsSaveIntent(opened:originalSettingsSession,openedArrival:nil,edited:changedDuration)
        guard store.applyTimerSettings(untouched,confirmed:false),
              !store.applyTimerSettings(olderSettingsEdit,confirmed:true),
              store.session==originalArrivalSession,store.arrivalSnapshot==original,
              store.completionMessage==originalMessage,store.completionPulseID==originalPulse,
              store.completionPulseAt==originalPulseAt,sound.sleepTimer==originalSleep,
              sound.playbackControlIntent==originalSound else {
            log.error("old settings draft changed captured genuine arrival or independently silent audio");return
        }
        log.notice("actual captured natural arrival preserved across untouched old settings and stale timing confirmation")
        let originalSource=sound.overrideScene,originalLayer=sound.layerScene
        let originalVolume=sound.volume,originalBlend=sound.blendFraction
        var created:[UUID]=[]
        defer {
            store.resetTimer()
            for id in created {store.delete(id)}
            sound.stop()
            sound.setSoundSource(originalSource,visual:scene)
            sound.setLayer(originalLayer)
            sound.volume=originalVolume;sound.blendFraction=originalBlend
        }
        store.resetTimer()
        guard sound.prepareMixerPreview(scene:scene) else {log.error("distinct sound fixture unavailable");return}
        sound.volume=0.36;sound.blendFraction=0.35
        sound.startSleepTimer(minutes:30,scene:scene)
        let sleep=sound.sleepTimer
        var observedAudio=sound.previewSleepControlAudio()
        for _ in 0..<20 {
            guard observedAudio==nil else {break}
            do {try await Task.sleep(for:.milliseconds(100))} catch {return}
            observedAudio=sound.previewSleepControlAudio()
        }
        guard sleep.isActive,let audio=observedAudio,store.focusIntention==nil else {
            log.error("actual original two sound players or private goal fixture unavailable");return
        }
        func soundUnchanged()->Bool {
            sound.sleepTimer==sleep && sound.previewSleepControlAudio()==audio
        }
        func makeTask(_ title:String)->StudyTask {
            let item=StudyTask(title:title)
            store.addTask(item);created.append(item.id)
            return item
        }
        func begin(task:StudyTask,alreadyDue:Bool)->Date? {
            let now=Date.now
            var session=FocusSession()
            session.changeMode(.countdown,at:now)
            session.configure(focus:25,rest:5,countdown:1,at:now)
            session.selectTask(task.id,at:now)
            session.start(at:now.addingTimeInterval(alreadyDue ? -61:-10))
            guard let cutoff=session.deadline,(alreadyDue ? cutoff<=Date.now:cutoff>Date.now) else {return nil}
            // The real original state machine receives an actual deadline.
            // The next synchronous Store action runs before its async ticker.
            store.session=session
            return cutoff
        }
        func arrivalMatches(task:StudyTask,deadline:Date)->Bool {
            guard let receipt=store.arrivalSnapshot,receipt.kind == .countdown,
                  receipt.completedAt==deadline,receipt.destination==task.title,
                  receipt.isCurrent(for:store.session),receipt.focusSeconds==60,
                  store.session.finishedCountdown,!store.session.isRunning,
                  let records=store.session.history,records.count==1,let record=records.first,
                  record.taskID==task.id,record.end==deadline,
                  record.end.timeIntervalSince(record.start)==60,
                  store.session.completedFocusSessions==0 else {return false}
            return soundUnchanged()
        }

        // Reconcile a due-but-not-yet-published actual countdown in the
        // production action, with both independently playing real sources.
        let duePauseTask=makeTask("测试截止暂停")
        guard let duePauseDeadline=begin(task:duePauseTask,alreadyDue:true) else {return}
        let duePause=FocusPrimaryControlIntent(session:store.session)
        guard duePause.action == .pause,!store.performPrimaryControl(duePause),
              arrivalMatches(task:duePauseTask,deadline:duePauseDeadline) else {
            log.error("actual due normal pause started a new interval or lost history/audio");return
        }
        log.notice("actual due normal pause reconciled natural cutoff and preserved exact independent sound and record")

        // A real Pomodoro phase transition, not a manually set result or
        // a fabricated rest receipt. Existing study history must be retained.
        let restReference=Date.now
        var rest=FocusSession()
        rest.configure(focus:1,rest:1,countdown:1,at:restReference)
        rest.configurePomodoro(longBreak:1,rounds:2,autoAdvance:false)
        rest.start(at:restReference.addingTimeInterval(-121))
        guard rest.reconcile(at:restReference.addingTimeInterval(-61)),rest.phase == .rest,
              rest.completedFocusSessions==1 else {log.error("real prepared rest setup missing");return}
        let preparedRest=rest,restHistory=rest.history
        rest.start(at:restReference.addingTimeInterval(-61))
        guard let restDeadline=rest.deadline,restDeadline<=Date.now,
              let expiredSkip=FocusRestSkipIntent(session:rest) else {return}
        store.session=rest
        guard !store.performRestSkip(expiredSkip),
              let restReceipt=store.arrivalSnapshot,restReceipt.kind == .pomodoroRest,
              restReceipt.completedAt==restDeadline,restReceipt.focusSeconds==0,
              restReceipt.isCurrent(for:store.session),!store.session.isRunning,
              store.session.phase == .focus,store.session.history==restHistory,
              store.session.completedFocusSessions==1,
              store.completionMessage=="休息结束，准备下一轮",soundUnchanged() else {
            log.error("late rest skip erased real natural rest arrival or changed history/audio");return
        }
        // A fresh, actually running rest can still be explicitly skipped
        // before its real cutoff. That is not a natural rest completion.
        var freshRest=preparedRest
        freshRest.start(at:.now)
        store.session=freshRest
        guard let freshSkip=FocusRestSkipIntent(session:store.session),
              store.performRestSkip(freshSkip),store.session.phase == .focus,
              !store.session.isRunning,store.session.history==restHistory,
              store.session.completedFocusSessions==1,store.arrivalSnapshot==nil,
              store.completionMessage=="已跳过休息，准备下一轮",soundUnchanged() else {
            log.error("fresh explicit rest skip did not preserve original study and audio");return
        }
        log.notice("actual natural rest cutoff rejected stale skip and fresh explicit rest skip preserved study and sound")

        // Open an actual 45-minute idle settings snapshot, then let a
        // different real study begin. The old untouched or non-reset rule
        // edit must not restore old timing, and a fresh destructive edit
        // still requires approval and keeps the exact actual study record.
        store.resetTimer()
        store.setMode(.countdown)
        store.configure(focus:25,rest:5,countdown:45)
        store.configureRules(longBreak:15,rounds:4,autoAdvance:false)
        let settingsOrigin=store.session,settingsOriginDraft=TimerSettingsDraft(session:store.session)
        let settingsTask=makeTask("测试设置保护任务")
        guard let settingsDeadline=begin(task:settingsTask,alreadyDue:false) else {return}
        let runningSettings=store.session
        let olderUntouched=TimerSettingsSaveIntent(opened:settingsOrigin,openedArrival:nil,edited:settingsOriginDraft)
        guard store.applyTimerSettings(olderUntouched,confirmed:false),store.session==runningSettings,
              store.session.deadline==settingsDeadline,soundUnchanged() else {
            log.error("untouched old timer settings rolled back a different real running duration");return
        }
        var changedRule=settingsOriginDraft
        changedRule.autoAdvance=true
        let onlyRule=TimerSettingsSaveIntent(opened:settingsOrigin,openedArrival:nil,edited:changedRule)
        guard store.applyTimerSettings(onlyRule,confirmed:false),
              store.session.rules.autoAdvance,store.session.countdownMinutes==1,
              store.session.startedAt==runningSettings.startedAt,store.session.deadline==settingsDeadline,
              store.session.selectedTaskID==settingsTask.id,store.session.history==runningSettings.history,
              store.arrivalSnapshot==nil,soundUnchanged() else {
            log.error("edited auto-advance rule did not preserve current actual timing or prior history");return
        }
        let exactRunningSettings=store.session
        var actualTimeEdit=TimerSettingsDraft(session:exactRunningSettings)
        actualTimeEdit.countdown=2
        let freshSettings=TimerSettingsSaveIntent(opened:exactRunningSettings,openedArrival:nil,edited:actualTimeEdit)
        guard !store.applyTimerSettings(freshSettings,confirmed:false),
              store.session==exactRunningSettings,soundUnchanged() else {
            log.error("unconfirmed fresh timing edit reset an active session");return
        }
        let settingsApprovedAt=Date.now
        guard store.applyTimerSettings(freshSettings,confirmed:true,at:settingsApprovedAt),
              !store.session.isRunning,store.session.countdownMinutes==2,
              store.session.selectedTaskID==settingsTask.id,store.arrivalSnapshot==nil,
              let saved=store.session.history?.last,saved.taskID==settingsTask.id,
              saved.start==runningSettings.startedAt,saved.end==settingsApprovedAt,saved.end>saved.start,
              saved.end<settingsDeadline,soundUnchanged() else {
            log.error("fresh confirmed timing edit did not retain exact actual task history and independent audio");return
        }
        log.notice("actual unchanged old settings and field-edited rule kept real cutoff; confirmed current timing reset retained real task record and both sounds")

        // The custom duration has the original displayed mode/range, not
        // a number to apply to a later mode on sheet dismissal.
        let previousCustom=TimerQuickConfigurationContext(session:store.session,arrival:store.arrivalSnapshot)
        guard previousCustom.displayedMinutes==2,previousCustom.durationRange==(1...240),
              let oldCustom=TimerQuickConfigurationIntent(context:previousCustom,change:.duration(4)) else {
            log.error("actual original custom duration context missing");return
        }
        store.setMode(.pomodoro)
        let changedQuickMode=store.session
        guard !store.applyQuickTimerConfiguration(oldCustom,confirmed:true),
              store.session==changedQuickMode,soundUnchanged() else {
            log.error("old custom countdown changed a different real mode");return
        }
        guard begin(task:settingsTask,alreadyDue:false) != nil,
              store.performPrimaryControl(FocusPrimaryControlIntent(session:store.session)) else {return}
        let firstQuickPause=store.session
        let pausedContext=TimerQuickConfigurationContext(session:firstQuickPause,arrival:store.arrivalSnapshot)
        guard !firstQuickPause.isRunning,firstQuickPause.elapsed>0,
              let oldMode=TimerQuickConfigurationIntent(context:pausedContext,change:.mode(.stopwatch)),
              let oldDuration=TimerQuickConfigurationIntent(context:pausedContext,change:.duration(3)),
              !store.applyQuickTimerConfiguration(oldMode,confirmed:false),
              !store.applyQuickTimerConfiguration(oldDuration,confirmed:false),
              store.session==firstQuickPause,soundUnchanged(),
              store.performPrimaryControl(FocusPrimaryControlIntent(session:store.session)) else {
            log.error("actual paused quick edit changed without confirmation");return
        }
        do {try await Task.sleep(for:.milliseconds(350))} catch {return}
        guard store.performPrimaryControl(FocusPrimaryControlIntent(session:store.session)) else {return}
        let newerQuickPause=store.session
        guard newerQuickPause != firstQuickPause,
              !store.applyQuickTimerConfiguration(oldMode,confirmed:true),
              !store.applyQuickTimerConfiguration(oldDuration,confirmed:true),
              store.session==newerQuickPause,soundUnchanged(),
              let freshQuick=TimerQuickConfigurationIntent(
                context:TimerQuickConfigurationContext(session:newerQuickPause,arrival:store.arrivalSnapshot),change:.duration(3)),
              store.applyQuickTimerConfiguration(freshQuick,confirmed:true),
              !store.session.isRunning,store.session.countdownMinutes==3,
              store.session.history==newerQuickPause.history,store.session.selectedTaskID==settingsTask.id,
              soundUnchanged() else {
            log.error("stale mode/custom altered newer pause or fresh exact edit lost records");return
        }

        // An actual near-deadline pause, then real continuation and natural
        // arrival. Both old mode and custom-duration approvals must fail.
        let nearNow=Date.now
        var near=FocusSession()
        near.changeMode(.countdown,at:nearNow)
        near.configure(focus:25,rest:5,countdown:1,at:nearNow)
        near.selectTask(settingsTask.id,at:nearNow)
        near.start(at:nearNow.addingTimeInterval(-59))
        near.pause(at:nearNow)
        store.session=near
        let nearContext=TimerQuickConfigurationContext(session:near,arrival:store.arrivalSnapshot)
        guard let dueMode=TimerQuickConfigurationIntent(context:nearContext,change:.mode(.stopwatch)),
              let dueCustom=TimerQuickConfigurationIntent(context:nearContext,change:.duration(4)),
              store.performPrimaryControl(FocusPrimaryControlIntent(session:store.session)),
              let quickDeadline=store.session.deadline else {return}
        for _ in 0..<120 {
            guard Date.now<quickDeadline else {break}
            do {try await Task.sleep(for:.milliseconds(100))} catch {return}
        }
        guard Date.now>=quickDeadline,!store.applyQuickTimerConfiguration(dueMode,confirmed:true),
              let arrivedQuickReceipt=store.arrivalSnapshot,arrivedQuickReceipt.kind == .countdown,
              arrivedQuickReceipt.completedAt==quickDeadline,arrivedQuickReceipt.isCurrent(for:store.session),
              store.session.finishedCountdown,!store.session.isRunning,
              let quickRecords=store.session.history,quickRecords.last?.end==quickDeadline,
              abs(quickRecords.reduce(0){$0+$1.end.timeIntervalSince($1.start)}-60)<0.02,
              soundUnchanged() else {
            log.error("old mode approval erased actual natural arrival or records");return
        }
        let actualQuickArrival=store.session
        guard !store.applyQuickTimerConfiguration(dueCustom,confirmed:true),
              store.session==actualQuickArrival,store.arrivalSnapshot==arrivedQuickReceipt,
              soundUnchanged() else {log.error("old custom approval erased actual arrival");return}
        log.notice("actual stale mode and custom duration rejected changed mode newer pause and natural arrival; fresh confirmation preserved real records and sound")

        let early=makeTask("测试目标A")
        let unrelated=makeTask("测试次要目标")
        guard let earlyDeadline=begin(task:early,alreadyDue:false) else {return}
        let running=store.session
        store.toggle(unrelated.id)
        guard store.session==running,soundUnchanged() else {
            log.error("unrelated task checkoff changed actual focus or audio");return
        }
        store.toggle(early.id)
        guard let completedEarly=store.tasks.first(where:{$0.id==early.id}),
              completedEarly.isDone,let actionTime=completedEarly.completedAt,
              store.session.isRunning,store.session.selectedTaskID==nil,
              let currentDeadline=store.session.deadline,
              abs(currentDeadline.timeIntervalSince(earlyDeadline))<0.000001,
              let earlyRecords=store.session.history,earlyRecords.count==1,let interval=earlyRecords.first,
              interval.taskID==early.id,interval.end==actionTime,interval.end.timeIntervalSince(interval.start)>0,
              interval.end<earlyDeadline,store.arrivalSnapshot==nil,soundUnchanged() else {
            log.error("early checkoff did not close only actual task interval");return
        }
        log.notice("actual early task checkoff split original interval without moving cutoff")

        let due=makeTask("测试目标B")
        guard let dueDeadline=begin(task:due,alreadyDue:true) else {return}
        store.toggle(due.id)
        guard let completed=store.tasks.first(where:{$0.id==due.id}),completed.isDone,
              let completedAt=completed.completedAt,completedAt>=dueDeadline,
              store.session.selectedTaskID==nil,arrivalMatches(task:due,deadline:dueDeadline) else {
            log.error("due task checkoff did not retain genuine previous arrival goal");return
        }

        let renamed=makeTask("测试目标C")
        guard let renameDeadline=begin(task:renamed,alreadyDue:true) else {return}
        store.rename(renamed.id,to:"测试修改后C")
        guard store.tasks.first(where:{$0.id==renamed.id})?.title=="测试修改后C",
              store.session.selectedTaskID==renamed.id,arrivalMatches(task:renamed,deadline:renameDeadline) else {
            log.error("due rename lost the previous task arrival goal");return
        }

        let toEdit=makeTask("测试目标D")
        guard let editDeadline=begin(task:toEdit,alreadyDue:true) else {return}
        var edited=toEdit
        edited.title="测试修改后D"
        store.edit(edited)
        guard store.tasks.first(where:{$0.id==toEdit.id})?.title==edited.title,
              store.session.selectedTaskID==toEdit.id,arrivalMatches(task:toEdit,deadline:editDeadline) else {
            log.error("due task edit lost the previous arrival goal");return
        }
        log.notice("actual due task checkoff and edits preserved original arrival goal and attribution")
        log.notice("task boundary fixture kept exact independent sleep and both original sound players")
        #if targetEnvironment(simulator)
        guard let bridge=PureControlsCaptureBridge(argument:"--completion-task-token",directoryPrefix:"completion-task-"),
              store.onwardDepartureOptions.isEmpty else {return}
        // A fresh real due interval with the original two audio players still
        // active. An edited prior task must invalidate its captured action.
        let priorTask=makeTask("测试继续的旧任务")
        guard let priorDeadline=begin(task:priorTask,alreadyDue:true) else {return}
        store.tick()
        guard arrivalMatches(task:priorTask,deadline:priorDeadline),
              let stale=store.onwardDepartureOptions.first else {
            bridge.fail("actual prior onset for onward stale task missing",category:"TaskBoundarySmoke");return
        }
        let priorSession=store.session,priorReceipt=store.arrivalSnapshot
        store.rename(priorTask.id,to:"测试修改后的继续任务")
        guard store.onwardDepartureOptions.isEmpty,!store.departAfterArrival(stale),
              store.session==priorSession,store.arrivalSnapshot==priorReceipt,soundUnchanged() else {
            bridge.fail("actual renamed arrival task authorized stale continuation",category:"TaskBoundarySmoke");return
        }
        let onwardTask=makeTask("测试继续专注任务")
        guard let onwardDeadline=begin(task:onwardTask,alreadyDue:true) else {return}
        store.tick()
        guard arrivalMatches(task:onwardTask,deadline:onwardDeadline),
              let request=store.onwardDepartureOptions.first(where:{$0.minutes==5}),
              store.onwardDepartureOptions.map(\.minutes)==FocusOnwardDepartureIntent.choices,
              let receipt=store.arrivalSnapshot else {
            bridge.fail("actual fresh terminal onward options missing",category:"TaskBoundarySmoke");return
        }
        let originalHistory=store.session.history,originalTotal=store.session.completedFocusSessions
        let goalBefore=store.focusIntention,beforeScene=sceneKey,actualPlayback=sound.playbackControlIntent
        guard bridge.publish("onward-fixture-prepared") else {return}
        immersive=true
        guard await bridge.wait(seconds:40,condition:{bridge.received("onward-menu-mounted")}),
              store.session==request.session,store.arrivalSnapshot==receipt,soundUnchanged(),
              store.focusIntention==goalBefore else {
            bridge.fail("actual onward menu or original terminal receipt missing",category:"TaskBoundarySmoke");return
        }
        let selectedAt=Date.now
        guard bridge.publish("onward-proceed"),
              await bridge.wait(seconds:25,condition:{store.session.isRunning}),
              store.session.activeRoute==nil,store.session.mode == .countdown,
              store.session.countdownMinutes==5,let actualStart=store.session.startedAt,
              actualStart>=selectedAt,store.session.deadline==actualStart.addingTimeInterval(300),
              store.session.history==originalHistory,store.session.completedFocusSessions==originalTotal,
              store.session.selectedTaskID==onwardTask.id,store.focusIntention==goalBefore,
              store.arrivalSnapshot==nil,store.completionMessage==nil,
              sceneKey==beforeScene,sound.playbackControlIntent==actualPlayback,soundUnchanged() else {
            bridge.fail("actual explicit short onward departure changed original records or independent night",category:"TaskBoundarySmoke");return
        }
        let fresh=store.session
        guard !store.departAfterArrival(request),store.session==fresh,soundUnchanged(),
              bridge.publish("onward-complete") else {
            bridge.fail("actual old onward action replaced its new running countdown",category:"TaskBoundarySmoke");return
        }
        log.notice("actual mounted terminal onward choice started one new short cutoff with original attribution, records and dual sound; old choice refused")
        // Host must first archive the entire previous actual onward proof.
        // Then reuse this new genuine running five-minute single countdown.
        let probe=FocusCountdownExtensionNativeSmoke.shared,native=WindowGlanceNativeSmoke.shared,cabin=CabinToneSmoke.shared
        let category="TaskBoundarySmoke"
        @MainActor func failExtension(_ reason:String) {
            bridge.fail("actual active countdown extension: "+reason+" "+probe.diagnostics,category:category)
        }
        guard await bridge.wait(seconds:120,condition:{bridge.received("extension-start")}),
              let initial=FocusCountdownExtensionIntent(session:fresh,at:.now),
              store.session==fresh,let oldDeadline=fresh.deadline,let initialStart=fresh.startedAt,
              let window=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                .first(where:{$0.activationState == .foregroundActive})?.windows.first(where:{$0.isKeyWindow}),
              let root=window.rootViewController,let cover=root.presentedViewController,cover.viewIfLoaded?.window===window,
              let music=native.musicOwner,let normalClock=native.normalTimelineOwner,
              let exterior=cabin.mounted,cabin.captureBaseline(tone:exterior.tone,landscape:false,perspective:exterior.perspective) else {
            failExtension("original newly departed single session, owner or media missing");return
        }
        let originalTasks=store.tasks,originalRevision=sound.sleepScheduleRevision
        @MainActor func independent()->Bool {
            soundUnchanged() && sound.sleepScheduleRevision==originalRevision &&
                sound.playbackControlIntent==actualPlayback && sceneKey==beforeScene &&
                store.tasks==originalTasks && store.focusIntention==goalBefore &&
                workspaceKey==FocusWorkspaceMode.focus.rawValue && immersive &&
                window.windowScene?.activationState == .foregroundActive &&
                root.presentedViewController===cover && cover.viewIfLoaded?.window===window &&
                native.musicOwner==music && native.normalTimelineOwner==normalClock &&
                cabin.matches(tone:exterior.tone,aperture:exterior.aperture,landscape:false,perspective:exterior.perspective)
        }
        @MainActor func closed(_ session:FocusSession)->Bool {
            store.session==session && store.arrivalSnapshot==nil && independent() && probe.closed &&
                cover.presentedViewController==nil && cover.transitionCoordinator==nil && probe.clockMatches(session)
        }
        @MainActor func nativeSheet(_ intent:FocusCountdownExtensionIntent)->FocusExtensionSheetRequest? {
            guard let sheet=cover.presentedViewController,sheet.viewIfLoaded?.window===window,
                  !sheet.isBeingPresented,!sheet.isBeingDismissed,sheet.transitionCoordinator==nil,
                  store.session==intent.session,independent() else {return nil}
            return probe.request(intent)
        }
        guard await bridge.wait(seconds:25,condition:{closed(fresh) && probe.canOpen(initial)}),
              bridge.publish("extension-original"),probe.open(initial),
              await bridge.wait(seconds:30,condition:{nativeSheet(initial) != nil}),
              let cancelled=nativeSheet(initial),let oldConfirm=probe.action(cancelled,minutes:5),
              let cancel=probe.action(cancelled,minutes:0),cancel(),
              await bridge.wait(seconds:25,condition:{closed(fresh) && probe.canOpen(initial)}),
              !oldConfirm(),closed(fresh),bridge.publish("extension-cancelled"),
              probe.open(initial),await bridge.wait(seconds:30,condition:{nativeSheet(initial) != nil}),
              let currentRequest=nativeSheet(initial),currentRequest.id != cancelled.id,
              let confirm=probe.action(currentRequest,minutes:5),
              bridge.publish("extension-menu-ready"),
              await bridge.wait(seconds:100,condition:{bridge.received("extension-menu-captured")}),
              nativeSheet(initial)==currentRequest,independent() else {
            failExtension("native visible confirmation, cancel, stale owner or original capture missing");return
        }
        var extended=fresh
        guard extended.extendCountdown(initial,minutes:5,at:.now),confirm(),
              store.session==extended,store.session.startedAt==initialStart,
              let extendedDeadline=store.session.deadline,
              abs(extendedDeadline.timeIntervalSince(oldDeadline)-300)<0.000001,
              store.session.history==originalHistory,store.session.selectedTaskID==onwardTask.id,
              store.session.completedFocusSessions==originalTotal,store.arrivalSnapshot==nil,
              await bridge.wait(seconds:25,condition:{closed(extended)}),
              !confirm(),!store.extendCountdown(initial,minutes:5),closed(extended),
              let secondIntent=FocusCountdownExtensionIntent(session:extended,at:.now),
              probe.canOpen(secondIntent),bridge.publish("extension-confirmed"),
              bridge.publish("extension-active-ready"),
              await bridge.wait(seconds:100,condition:{bridge.received("extension-active-captured")}),
              closed(extended),probe.canOpen(secondIntent) else {
            failExtension("actual five minutes, original history/AV/deadline or fresh readout missing");return
        }
        let pausedAt=Date.now
        var paused=extended
        paused.pause(at:pausedAt)
        guard store.performPrimaryControl(FocusPrimaryControlIntent(session:extended),at:pausedAt),
              store.session==paused,!paused.isRunning,paused.history?.last?.start==initialStart,
              paused.history?.last?.end==pausedAt,paused.history?.last?.taskID==onwardTask.id,
              FocusCountdownExtensionIntent(session:paused,at:pausedAt)==nil,
              !store.extendCountdown(secondIntent,minutes:5),store.session==paused,
              store.arrivalSnapshot==nil,independent(),
              bridge.publish("extension-paused-rejected"),bridge.publish("extension-complete") else {
            failExtension("actual explicit subsequent pause, recorded prefix or stale action changed state");return
        }
        log.notice("actual mounted extension confirmation moved only the same active countdown by five minutes; stale and paused actions rejected with exact independent night and actual records")
        // Preserve the original extension's independently archived full
        // receipt. The new paused review shares only the existing 120s
        // handoff window; it cannot extend the old arrival wait.
        let handoffClock=ContinuousClock()
        let handoffLimit=handoffClock.now.advanced(by:.seconds(120))
        @MainActor func handoffRemaining(_ condition:()->Bool) async->Bool {
            let delta=handoffClock.now.duration(to:handoffLimit).components
            let seconds=Double(delta.seconds)+Double(delta.attoseconds)/1e18
            guard seconds>0 else {return false}
            return await bridge.wait(seconds:seconds,condition:{handoffClock.now<handoffLimit && condition()})
        }
        guard await handoffRemaining({bridge.received("paused-adjustment-start") || bridge.received("arrival-task-start")}),
              bridge.received("extension-complete"),store.session==paused,independent() else {return}
        if bridge.received("paused-adjustment-start") {
            let adjustmentLimit=min(handoffLimit,handoffClock.now.advanced(by:.seconds(20)))
            guard await verifyPausedCountdownAdjustment(bridge:bridge,original:paused,window:window,cover:cover,
                limit:adjustmentLimit,independent:independent) else {return}
        }
        // Independent real one-minute terminal after original completion,
        // anonymous ticket, task boundary and extension. The exact paused
        // session must be intact regardless of the new review's result.
        guard await handoffRemaining({bridge.received("arrival-task-start")}),
              store.session==paused,independent() else {return}
        let checkoff=FocusArrivalTaskNativeSmoke.shared
        let previousTasks=store.tasks,previousHistory=store.session.history,previousTotal=store.session.completedFocusSessions
        let target=makeTask("测试本次关联任务")
        guard store.tasks==previousTasks+[target],
              let single=FocusSingleDeparture(minutes:1),let linked=FocusDepartureTaskSelection(task:target) else {
            bridge.fail("actual independent linked departure fixture unavailable",category:category);return
        }
        let goal="测试本次自然抵达"
        let draft=FocusDepartureDraft(destination:.single(single),intention:goal,withSound:false,
                                      enterImmersive:false,taskSelection:linked)
        let departure=FocusDepartureIntent(session:store.session,draft:draft)
        guard store.depart(departure,currentDraft:draft,confirmed:true),store.session.isRunning,
              store.session.history==previousHistory,store.session.completedFocusSessions==previousTotal,
              store.session.selectedTaskID==target.id,store.focusIntention==goal,
              let start=store.session.startedAt,let cutoff=store.session.deadline,
              cutoff==start.addingTimeInterval(60),store.arrivalSnapshot==nil,
              store.arrivalTaskCompletion==nil,checkoff.absent,
              bridge.publish("arrival-task-running") else {
            bridge.fail("actual independent natural one-minute countdown or prearrival absence rejected",category:category);return
        }
        let approachProof=FocusArrivalApproachNativeSmoke.shared
        approachProof.begin(session:store.session,window:window,cover:cover,bridge:bridge)
        @MainActor func originalEnvironment()->Bool {
            soundUnchanged() && sound.sleepScheduleRevision==originalRevision &&
                sound.playbackControlIntent==actualPlayback && sceneKey==beforeScene &&
                store.focusIntention==goal && workspaceKey==FocusWorkspaceMode.focus.rawValue && immersive &&
                window.isKeyWindow && !window.isHidden &&
                window.windowScene?.activationState == .foregroundActive &&
                root.presentedViewController===cover && cover.viewIfLoaded?.window===window &&
                native.musicOwner==music && native.singleTimeline(glance:false) &&
                cabin.matches(tone:exterior.tone,aperture:exterior.aperture,landscape:false,perspective:exterior.perspective)
        }
        // No backdated start or advanced mock deadline. The actual store
        // ticker must observe the real natural minute before a task action.
        guard await bridge.wait(seconds:85,condition:{
                  store.arrivalSnapshot?.completedAt==cutoff && store.session.finishedCountdown &&
                      !store.session.isRunning && store.arrivalTaskCompletion != nil
              }),let result=store.arrivalSnapshot,result.kind == .countdown,result.focusSeconds==60,
              result.permitsHomeward(for:store.session),result.completedAt==cutoff,
              let newRecord=store.session.history?.last,newRecord.start==start,newRecord.end==cutoff,
              newRecord.taskID==target.id,store.session.history==Optional((previousHistory ?? [])+[newRecord]),
              // Countdown commits the exact study record but does not
              // increment the separate Pomodoro completed-round counter.
              store.session.completedFocusSessions==previousTotal,store.tasks==previousTasks+[target],
              originalEnvironment(),let ticket=FocusArrivalTicket(receipt:result,session:store.session),
              let first=store.arrivalTaskCompletion else {
            let receipt=store.arrivalSnapshot
            let record=store.session.history?.last
            let timing="finished=\(store.session.finishedCountdown) running=\(store.session.isRunning) receiptKind=\(String(describing:receipt?.kind)) deadlineSame=\(receipt?.completedAt==cutoff) recordedSeconds=\(String(describing:receipt?.focusSeconds))"
            let records="recordStart=\(record?.start==start) recordEnd=\(record?.end==cutoff) recordTask=\(record?.taskID==target.id) count=\(store.session.history?.count ?? 0) expectedCount=\((previousHistory?.count ?? 0)+1) roundCount=\(store.session.completedFocusSessions) expectedRounds=\(previousTotal)"
            let state="tasksSame=\(store.tasks==previousTasks+[target]) stillLinked=\(store.session.selectedTaskID==target.id) currentReceipt=\(receipt?.isCurrent(for:store.session)==true) actualEnvironment=\(originalEnvironment()) actualOffer=\(store.arrivalTaskCompletion != nil)"
            bridge.fail("actual natural arrival did not preserve original records or linked task: "+timing+"; "+records+"; "+state,category:category);return
        }
        let terminal=store.session
        let approachClock=ContinuousClock()
        let approachLimit=approachClock.now.advanced(by:.seconds(25))
        guard await bridge.wait(seconds:25,condition:{checkoff.action(first,window:window) != nil}),
              let oldAction=checkoff.action(first,window:window),originalEnvironment() else {
            bridge.fail("actual terminal native task checkoff unavailable: "+checkoff.diagnostic,category:category);return
        }
        // The existing natural minute also exercises the actual final
        // approach. Its independent failure must not demote the original
        // already genuine task/receipt gate or change the old timer.
        // The original terminal control can mount before the two old
        // readout probes have physically left their native window. Use
        // only the remainder of the already existing 25-second budget.
        var approachFinished=approachProof.finish(receipt:result,terminal:terminal)
        if !approachFinished,approachClock.now<approachLimit {
            let remaining=approachClock.now.duration(to:approachLimit).components
            let seconds=Double(remaining.seconds)+Double(remaining.attoseconds)/1e18
            if seconds>0 {
                approachFinished=await bridge.wait(seconds:seconds,condition:{
                    approachClock.now<approachLimit &&
                        store.session==terminal && store.arrivalSnapshot==result &&
                        checkoff.action(first,window:window) != nil && originalEnvironment() &&
                        approachProof.finish(receipt:result,terminal:terminal)
                })
            }
        }
        if !approachFinished {
            bridge.diagnostic("approach-rejected",approachProof.diagnostic)
            _=bridge.publish("approach-rejected")
        }
        // Real task title edit revokes the original offered command; it
        // cannot complete a renamed task or fabricate a new arrival.
        let alteredTitle="测试本次关联任务（更名）"
        store.rename(target.id,to:alteredTitle)
        guard await bridge.wait(seconds:20,condition:{store.arrivalTaskCompletion==nil && checkoff.absent}),
              !oldAction(),store.session==terminal,store.arrivalSnapshot==result,
              store.tasks.last?.title==alteredTitle,store.tasks.last?.isDone==false,
              originalEnvironment(),bridge.publish("arrival-task-renamed-rejected") else {
            bridge.fail("actual changed task or obsolete native action mutated the original terminal",category:category);return
        }
        store.rename(target.id,to:target.title)
        guard await bridge.wait(seconds:25,condition:{
                  store.arrivalTaskCompletion==first && checkoff.action(first,window:window) != nil
              }),let actualAction=checkoff.action(first,window:window),
              store.tasks==previousTasks+[target],store.session==terminal,store.arrivalSnapshot==result,
              originalEnvironment(),bridge.publish("arrival-task-ready"),
              await bridge.wait(seconds:90,condition:{bridge.received("arrival-task-captured")}),
              checkoff.action(first,window:window) != nil,store.arrivalTaskCompletion==first,
              store.session==terminal,store.arrivalSnapshot==result,store.tasks==previousTasks+[target],
              originalEnvironment(),bridge.publish("arrival-task-accepted") else {
            bridge.fail("actual correct incomplete task, original terminal or native capture missing",category:category);return
        }
        let checkAt=Date.now
        guard actualAction(),let done=store.tasks.last,done.id==target.id,done.isDone,
              let completedAt=done.completedAt,completedAt>=checkAt,completedAt<=Date.now else {
            bridge.fail("actual explicit native task checkoff did not record the correct task",category:category);return
        }
        var expectedDone=target
        expectedDone.toggleCompletion(at:completedAt)
        var unlinked=terminal;unlinked.selectTask(nil,at:completedAt)
        let ticketProbe=FocusArrivalTicketNativeSmoke.shared
        @MainActor func checked()->Bool {
            store.tasks==previousTasks+[expectedDone] && store.session==unlinked &&
                store.arrivalSnapshot==result && result.permitsHomeward(for:store.session) &&
                FocusArrivalTicket(receipt:result,session:store.session)==ticket &&
                store.arrivalTaskCompletion==nil && originalEnvironment()
        }
        guard await bridge.wait(seconds:25,condition:{checked() && checkoff.absent}),
              !actualAction(),!oldAction(),checked(),bridge.publish("arrival-task-checked"),
              await bridge.wait(seconds:25,condition:{ticketProbe.openAction(receipt:result,session:unlinked) != nil}),
              let open=ticketProbe.openAction(receipt:result,session:unlinked),open(),
              await bridge.wait(seconds:25,condition:{ticketProbe.mounted(ticket) != nil}),
              let ticketID=ticketProbe.mounted(ticket),checked(),ticketProbe.close(ticket,requestID:ticketID),
              await bridge.wait(seconds:25,condition:{ticketProbe.absent && checked()}),
              !actualAction(),checked(),bridge.publish("arrival-task-receipt-retained"),
              bridge.publish("arrival-task-complete") else {
            bridge.fail("actual task changed outside the single authorized checkoff, old action or original anonymous receipt changed",category:category);return
        }
        #endif
    }

    #if targetEnvironment(simulator)
    /// Verify the actual current native sheet and its real choice actions.
    /// A missing new receipt is a failure, but a genuinely restored exact
    /// original paused session lets the independent old arrival proceed.
    @MainActor private func verifyPausedCountdownAdjustment(bridge:PureControlsCaptureBridge,
        original:FocusSession,window:UIWindow,cover:UIViewController,limit:ContinuousClock.Instant,
        independent:()->Bool) async->Bool {
        let probe=FocusPausedCountdownNativeSmoke.shared,readout=FocusCountdownExtensionNativeSmoke.shared
        let clock=ContinuousClock(),category="TaskBoundarySmoke",firstRevision=store.nextStopRevision
        let originalTask=store.selectedTask,originalIntention=store.focusIntention
        var latestReview:FocusPausedCountdownSheetRequest?
        @MainActor func remaining(_ predicate:()->Bool) async->Bool {
            let delta=clock.now.duration(to:limit).components
            let seconds=Double(delta.seconds)+Double(delta.attoseconds)/1e18
            guard seconds>0 else {return false}
            return await bridge.wait(seconds:seconds,condition:{clock.now<limit && predicate()})
        }
        @MainActor func exact(_ session:FocusSession)->Bool {
            store.session==session && store.arrivalSnapshot==nil && independent() &&
                !session.isRunning && session.startedAt==nil && session.deadline==nil &&
                !session.finishedCountdown && session.history==original.history &&
                session.selectedTaskID==original.selectedTaskID && session.elapsed==original.elapsed &&
                store.selectedTask==originalTask && store.focusIntention==originalIntention
        }
        @MainActor func closed(_ session:FocusSession)->Bool {
            exact(session) && probe.closed && cover.presentedViewController==nil &&
                cover.transitionCoordinator==nil && readout.clockMatches(session)
        }
        @MainActor func offer(_ session:FocusSession)->FocusPausedCountdownOffer? {
            guard exact(session),let intent=FocusPausedCountdownAdjustmentIntent(session:session,at:.now) else {return nil}
            return FocusPausedCountdownOffer(intent:intent,
                context:FocusPausedCountdownContext(revision:store.nextStopRevision,task:originalTask,intention:originalIntention))
        }
        @MainActor func openReview(_ expected:FocusPausedCountdownOffer) async->FocusPausedCountdownSheetRequest? {
            guard await remaining({closed(expected.intent.session) &&
                      probe.entry(expected,window:window,cover:cover) != nil}),
                  let open=probe.entry(expected,window:window,cover:cover),open(),
                  await remaining({exact(expected.intent.session) &&
                      probe.request(expected,window:window,cover:cover) != nil}),
                  let request=probe.request(expected,window:window,cover:cover) else {return nil}
            latestReview=request
            return request
        }
        @MainActor func rejected(_ stage:String)->Bool {
            let safe=closed(original)
            let seconds=max(0,clock.now.duration(to:limit).components.seconds)
            bridge.diagnostic("paused-adjustment-rejected","stage=\(stage) safe=\(safe) originalSame=\(store.session==original) remaining=\(seconds) "+probe.diagnostic)
            if !safe {bridge.fail("actual paused adjustment did not leave the original native paused context",category:category);return false}
            _=bridge.publish("paused-adjustment-rejected")
            return bridge.publish("paused-adjustment-safe")
        }
        guard let initial=offer(original) else {return rejected("initial actual paused offer")}
        let preferredDelta:Int? = initial.intent.choices.contains(-5) ? -5 :
            (initial.intent.choices.contains(5) ? 5:nil)
        guard let delta=preferredDelta else {return rejected("actual bounded delta unavailable")}
        var adjusted=original
        guard adjusted.adjustPausedCountdown(initial.intent,delta:delta,at:.now),
              let reverseIntent=FocusPausedCountdownAdjustmentIntent(session:adjusted,at:.now),
              reverseIntent.choices.contains(-delta) else {return rejected("actual reversible legal choices")}
        let changed=adjusted
        @MainActor func recover(_ stage:String) async->Bool {
            // Never assign a synthetic snapshot. Only cancel a genuine
            // still-mounted original review; restore the total using a
            // fresh visible real reverse action and the old remaining bound.
            if exact(original),!probe.closed,let request=latestReview,
               await remaining({probe.action(request,delta:0,window:window,cover:cover) != nil}),
               let cancel=probe.action(request,delta:0,window:window,cover:cover),cancel() {
                _=await remaining({closed(original)})
            } else if exact(changed),let reverse=offer(changed) {
                let request:FocusPausedCountdownSheetRequest?
                if let latestReview,latestReview.offer==reverse,
                   probe.action(latestReview,delta:-delta,window:window,cover:cover) != nil {
                    request=latestReview
                } else {request=await openReview(reverse)}
                if let request,let restore=probe.action(request,delta:-delta,window:window,cover:cover),restore() {
                    _=await remaining({closed(original)})
                }
            }
            return rejected(stage)
        }
        guard let first=await openReview(initial),
              let stale=probe.action(first,delta:delta,window:window,cover:cover),
              let cancel=probe.action(first,delta:0,window:window,cover:cover),
              bridge.publish("paused-adjustment-mounted"),cancel(),
              await remaining({closed(original)}),!stale(),closed(original),
              bridge.publish("paused-adjustment-cancelled") else {return await recover("actual review/cancel or stale action")}
        guard let second=await openReview(initial),second.id != first.id,
              let confirm=probe.action(second,delta:delta,window:window,cover:cover),confirm(),
              store.nextStopRevision != firstRevision,exact(changed),
              await remaining({closed(changed)}),!confirm(),closed(changed),
              bridge.publish("paused-adjustment-changed"),let reverse=offer(changed) else {
            return await recover("actual new remaining or paused readout")
        }
        let changedRevision=store.nextStopRevision
        guard let third=await openReview(reverse),third.id != second.id,third.id != first.id,
              let restore=probe.action(third,delta:-delta,window:window,cover:cover),restore(),
              store.nextStopRevision != firstRevision,store.nextStopRevision != changedRevision,
              await remaining({closed(original)}),!restore(),!confirm(),!stale(),
              !store.adjustPausedCountdown(initial.intent,delta:delta,expectedRevision:firstRevision,
                  expectedTask:originalTask,expectedIntention:originalIntention),closed(original),
              bridge.publish("paused-adjustment-restored"),bridge.publish("paused-adjustment-complete"),
              bridge.publish("paused-adjustment-safe") else {return await recover("actual exact restore or ABA rejection")}
        return true
    }
    #endif

    private func waitForStillCapture(_ stage:String) async -> Bool {
        let args=ProcessInfo.processInfo.arguments
        guard let index=args.firstIndex(of:"--still-scene-token"),index+1<args.count,
              UUID(uuidString:args[index+1]) != nil else {return false}
        let token=args[index+1]
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent("still-scene-"+token,isDirectory:true)
        let ack=folder.appendingPathComponent(stage)
        let expected="\(getpid()) \(token) \(stage)\n"
        for _ in 0..<900 {
            if (try? String(contentsOf:ack,encoding:.utf8)) == expected {return true}
            do {try await Task.sleep(for:.milliseconds(200))} catch {return false}
        }
        return false
    }
    private func verifyStillSceneAfterDynamicCapture() async {
        let log=Logger(subsystem:"com.focushaven.study",category:"RainOrientationSmoke")
        guard await waitForStillCapture("dynamic") else {log.error("train still fixture missed original dynamic capture");return}
        guard !focusStill,!focusQuiet,store.session.isRunning else {log.error("train still original focus state invalid");return}
        let originalFocus=store.session,originalSleep=sound.sleepTimer
        let request=sound.hasPlaybackRequest,playing=sound.isPlaying,originalScene=sceneKey
        let video=useRainVideo,online=useBilibili,filename=rainVideoFilename,presentation=localMoviePresentationKey
        let otherStill=UserDefaults.standard.bool(forKey:"sleep.stillScene")
        let evidence=StillScenePreviewEvidence.shared
        let selection=WindowSceneSelection.binding(quiet:$focusQuiet,still:$focusStill)
        evidence.begin()
        selection.wrappedValue = .quiet
        defer {selection.wrappedValue = .dynamic}
        guard await evidence.wait(for:0),focusQuiet,!focusStill,
              store.session == originalFocus,sound.sleepTimer == originalSleep,
              sound.hasPlaybackRequest == request,sound.isPlaying == playing,sceneKey == originalScene else {
            log.error("three-way scene choice did not mount original black quiet branch");return
        }
        evidence.expectStill()
        selection.wrappedValue = .still
        guard await evidence.wait(for:2),await waitForStillCapture("still"),
              focusStill,!focusQuiet,store.session == originalFocus,sound.sleepTimer == originalSleep,
              sound.hasPlaybackRequest == request,sound.isPlaying == playing,sceneKey == originalScene,
              useRainVideo == video,useBilibili == online,rainVideoFilename == filename,localMoviePresentationKey == presentation,
              UserDefaults.standard.bool(forKey:"sleep.stillScene") == otherStill else {
            log.error("train still photo phase or original shared state not verified");return
        }
        evidence.expectDynamic()
        selection.wrappedValue = .dynamic
        guard await evidence.wait(for:4),!focusStill,!focusQuiet,
              store.session == originalFocus,sound.sleepTimer == originalSleep,
              sound.hasPlaybackRequest == request,sound.isPlaying == playing,sceneKey == originalScene,
              useRainVideo == video,useBilibili == online,rainVideoFilename == filename,localMoviePresentationKey == presentation,
              UserDefaults.standard.bool(forKey:"sleep.stillScene") == otherStill else {
            log.error("train dynamic restoration or independent original state not verified");return
        }
        log.notice("train still and dynamic restoration preserved actual focus sleep audio source and other workspace preference")
    }

    #if targetEnvironment(simulator)
    @MainActor private func verifyElapsedPerspectiveAfterPortrait() async {
        let category="RainOrientationSmoke"
        guard let bridge=PureControlsCaptureBridge(argument:"--standalone-rain-portrait-token",
                                                    directoryPrefix:"rain-portrait-"),
              await bridge.wait(seconds:300,condition:{bridge.received("elapsed-start")}),
              bridge.received("complete"),bridge.received("clock-pair-verified") else {return}
        // Only after the original native pair has been archived establish
        // a new actual single Countdown. The prior pair also allowed a
        // Pomodoro phase; never pretend it was a single Countdown.
        store.resetTimer();store.setMode(.countdown)
        store.configure(focus:25,rest:5,countdown:25)
        store.toggleTimer()
        guard store.session.mode == .countdown,store.session.isRunning,
              store.session.activeRoute==nil,store.session.countdownMinutes==25 else {
            bridge.fail("elapsed perspective independent actual countdown setup rejected",category:category);return
        }
        guard sound.prepareMixerPreview(scene:scene) else {
            bridge.fail("elapsed perspective real audio setup rejected",category:category);return
        }
        sound.startSleepTimer(minutes:30,scene:scene)
        let focus=store.session,sleep=sound.sleepTimer,revision=sound.sleepScheduleRevision
        let native=FocusElapsedPerspectiveNativeSmoke.shared
        guard sleep.isActive,FocusElapsedPerspective(session:focus,at:.now) != nil,
              await bridge.wait(seconds:15,condition:{sound.previewSleepControlAudio() != nil}),
              let audio=sound.previewSleepControlAudio(),
              store.session==focus,sound.sleepTimer==sleep,sound.sleepScheduleRevision==revision else {
            bridge.fail("elapsed perspective actual original timer and dual natural players missing",category:category);return
        }
        // Capture the real stabilized audio request, not an intermediate
        // player-start state from before the actual dual AV readiness.
        let playback=sound.playbackControlIntent
        @MainActor func unchanged()->Bool {
            workspaceKey==FocusWorkspaceMode.focus.rawValue && !immersive &&
            sceneKey==AmbientScene.rain.rawValue && !focusQuiet && !focusStill && !useRainVideo && !useBilibili &&
            store.session==focus && FocusElapsedPerspective(session:focus,at:.now) != nil &&
            sound.sleepTimer==sleep && sound.sleepScheduleRevision==revision &&
            sound.playbackControlIntent==playback && sound.previewSleepControlAudio()==audio
        }
        guard await bridge.wait(seconds:10,condition:{unchanged() && native.restored(session:focus)}),
              let open=native.action(session:focus,elapsed:false),open(),
              await bridge.wait(seconds:15,condition:{unchanged() && native.ready(session:focus)}),
              !open(),bridge.publish("elapsed-ready"),
              await bridge.wait(seconds:70,condition:{bridge.received("elapsed-captured")}),
              unchanged() else {
            bridge.fail("elapsed perspective actual native open/duplicate refusal or capture missing",category:category);return
        }
        let args=ProcessInfo.processInfo.arguments
        guard let index=args.firstIndex(of:"--standalone-rain-portrait-token"),index+1<args.count,
              UUID(uuidString:args[index+1]) != nil else {
            bridge.fail("elapsed capture token missing",category:category);return
        }
        let file=FileManager.default.temporaryDirectory.appendingPathComponent("rain-portrait-"+args[index+1])
            .appendingPathComponent("actual-clock-elapsed.png")
        defer {try? FileManager.default.removeItem(at:file)}
        guard await native.verify(file:file,session:focus) else {
            bridge.fail("elapsed actual OCR or same mounted Text rejected: "+native.diagnostic,category:category);return
        }
        guard unchanged(),bridge.publish("elapsed-ocr-verified") else {
            bridge.fail("elapsed original real focus sleep and dual audio not retained after actual OCR: "+native.diagnostic,category:category);return
        }
        bridge.diagnostic("elapsed-ocr-verified",native.diagnostic)
        guard let close=native.action(session:focus,elapsed:true),close() else {
            bridge.fail("elapsed actual visible restore action rejected: "+native.diagnostic,category:category);return
        }
        guard await bridge.wait(seconds:10,condition:{unchanged() && native.restored(session:focus)}) else {
            bridge.fail("elapsed original clock restoration rejected: unchanged=\(unchanged()) "+native.diagnostic,category:category);return
        }
        guard !close(),bridge.publish("elapsed-restored"),bridge.publish("elapsed-complete") else {
            bridge.fail("elapsed old restore action accepted or final receipt missing: "+native.diagnostic,category:category);return
        }
    }

    @MainActor private func verifyActualRainLandscape() async ->Bool {
        let category="RainOrientationSmoke"
        guard let bridge=PureControlsCaptureBridge(argument:"--rain-landscape-token",directoryPrefix:"rain-landscape-"),
              let url=Bundle.main.url(forResource:"rain-landscape-live-loop",withExtension:"mp4") ??
                      Bundle.main.url(forResource:"rain-live-loop",withExtension:"mp4") else {return false}
        let probe=StandardVideoCaptureSmoke.shared,filename=url.lastPathComponent
        let train=ProcessInfo.processInfo.arguments.contains("--preview-train-window")
        if train {
            guard await bridge.wait(seconds:15,condition:{sound.previewSleepControlAudio() != nil}) else {
                bridge.fail("actual landscape train original dual players not ready",category:category);return false
            }
        }
        let focus=store.session,sleep=sound.sleepTimer,playback=sound.playbackControlIntent
        let audio=sound.previewSleepControlAudio()
        var phases:[String]=["landscape-first-frame","landscape-poster-removed","landscape-safe-stage"]
        if train {
            phases.append(contentsOf:["landscape-train-exterior","landscape-train-aperture","landscape-train-safe-rail",
                                     "landscape-train-summary","landscape-train-rail","landscape-train-route"])
        }
        @MainActor func stateValid()->Bool {
            workspaceKey==FocusWorkspaceMode.focus.rawValue && !immersive &&
                sceneKey==AmbientScene.rain.rawValue && !focusQuiet && !focusStill && !useRainVideo && !useBilibili &&
                (!train || (store.session==focus && focus.isRunning && sound.sleepTimer==sleep &&
                    sound.playbackControlIntent==playback && sound.previewSleepControlAudio()==audio && audio != nil))
        }
        guard await bridge.wait(seconds:90,condition:{
            stateValid() && phases.allSatisfy{bridge.received($0)} &&
                probe.landscapeReady(filename:filename) != nil
        }),let original=probe.landscapeReady(filename:filename),bridge.publish("landscape-ready") else {
            let missing=phases.filter{!bridge.received($0)}.joined(separator:",")
            bridge.fail("actual landscape renderer/geometry missing: "+missing+" state=\(stateValid()) native=\(probe.landscapeReady(filename:filename) != nil)",category:category);return false
        }
        @MainActor func unchanged()->Bool {
            stateValid() && probe.landscapeReady(filename:filename)==original
        }
        guard await bridge.wait(seconds:180,condition:{
            bridge.received("landscape-captured") || bridge.received("landscape-retry-request")
        }) else {bridge.fail("actual landscape capture not acknowledged",category:category);return false}
        if bridge.received("landscape-retry-request") {
            guard unchanged(),bridge.publish("landscape-retry-ready"),
                  await bridge.wait(seconds:75,condition:{bridge.received("landscape-captured")}) else {
                bridge.fail("actual landscape retry lost original native layer or owner",category:category);return false
            }
        }
        guard unchanged(),bridge.publish("landscape-complete") else {
            bridge.fail("actual landscape capture changed original native layer or state",category:category);return false
        }
        return true
    }

    private func verifyCabinLightingAfterCapture(landscape:Bool) async {
        guard let bridge=PureControlsCaptureBridge(argument:"--cabin-tone-token",directoryPrefix:"cabin-tone-") else {return}
        let category="RainOrientationSmoke"
        let log=Logger(subsystem:"com.focushaven.study",category:category)
        let probe=CabinToneSmoke.shared
        let defaults=UserDefaults.standard
        let originalTone=TrainCabinTone(rainLightKey:"overcast",sceneDim:0.05)
        let nightTone=TrainCabinTone(rainLightKey:"night",sceneDim:0.05)
        let dimTone=TrainCabinTone(rainLightKey:"night",sceneDim:0.25)
        guard await bridge.wait(seconds:240,condition:{bridge.received("base-captured")}),
              defaults.string(forKey:"appearance.rainLighting")=="overcast",
              defaults.double(forKey:"appearance.sceneDim")==0.05,
              TrainSeatPerspective(stored:defaults.string(forKey:"appearance.trainSeatPerspective") ?? "") == .rightSeat,
              await bridge.wait(seconds:25,condition:{probe.captureBaseline(tone:originalTone,landscape:landscape)}),
              let aperture=probe.mounted?.aperture,let audio=sound.previewSleepControlAudio(),
              store.session.isRunning,sound.sleepTimer.isActive,!focusQuiet,!focusStill else {
            bridge.fail("original actual cabin exterior, tone or independent dual audio missing",category:category);return
        }
        let baseline=LiveActivityReturnSmokeSnapshot.capture(store:store,sound:sound)
        let source=(useRainVideo,useBilibili,rainVideoFilename,localMoviePresentationKey)
        let otherStill=defaults.bool(forKey:"sleep.stillScene")
        func unchanged()->Bool {
            LiveActivityReturnSmokeSnapshot.capture(store:store,sound:sound)==baseline &&
                sound.previewSleepControlAudio()==audio && !focusQuiet && !focusStill &&
                useRainVideo==source.0 && useBilibili==source.1 &&
                rainVideoFilename==source.2 && localMoviePresentationKey==source.3 &&
                defaults.bool(forKey:"sleep.stillScene")==otherStill
        }
        defer {
            defaults.set("overcast",forKey:"appearance.rainLighting")
            defaults.set(0.05,forKey:"appearance.sceneDim")
            defaults.set(TrainSeatPerspective.rightSeat.rawValue,forKey:"appearance.trainSeatPerspective")
        }
        // The original Picker and dim control use these exact AppStorage
        // keys. No alternate preview material, media grade or clock.
        defaults.set("night",forKey:"appearance.rainLighting")
        guard await bridge.wait(seconds:30,condition:{probe.matches(tone:nightTone,aperture:aperture,landscape:landscape)}),
              unchanged(),bridge.publish("night-ready"),
              await bridge.wait(seconds:120,condition:{bridge.received("night-captured")}),
              probe.matches(tone:nightTone,aperture:aperture,landscape:landscape),unchanged() else {
            bridge.fail("actual night cabin capture changed aperture, source, audio or timer",category:category);return
        }
        if landscape {
            log.notice("cabin night actual landscape material and original native muted player layer unchanged")
            guard bridge.publish("lighting-night-verified") else {return}
        } else {
            log.notice("cabin night actual portrait material and native photo weather aperture unchanged")
        }
        // Independently change only the existing dim. Require real material
        // observation before restoring either original preference.
        defaults.set(0.25,forKey:"appearance.sceneDim")
        guard await bridge.wait(seconds:30,condition:{probe.matches(tone:dimTone,aperture:aperture,landscape:landscape)}),
              unchanged() else {
            bridge.fail("existing dim did not reach actual cabin material",category:category);return
        }
        log.notice("cabin original scene dim changes actual material without changing exterior identity or independent states")
        if landscape {guard bridge.publish("lighting-dim-verified") else {return}}
        defaults.set("overcast",forKey:"appearance.rainLighting")
        defaults.set(0.05,forKey:"appearance.sceneDim")
        guard await bridge.wait(seconds:30,condition:{probe.matches(tone:originalTone,aperture:aperture,landscape:landscape)}),
              unchanged() else {
            bridge.fail("original cabin light and material not restored",category:category);return
        }
        log.notice("cabin original lighting restored with same aperture and real focus sleep dual audio")
        if landscape {guard bridge.publish("lighting-restored") else {return}}
        // Use the same explicit Picker preference and the original visible
        // cabin. The photo/decode or native player, aperture, clocks, rail
        // and dual natural audio must survive all three interior positions.
        defaults.set(TrainSeatPerspective.leftSeat.rawValue,forKey:"appearance.trainSeatPerspective")
        guard await bridge.wait(seconds:25,condition:{probe.matches(tone:originalTone,aperture:aperture,landscape:landscape,perspective:.leftSeat)}),
              unchanged(),bridge.publish("seat-left-ready"),
              await bridge.wait(seconds:100,condition:{bridge.received("seat-left-captured")}),
              probe.matches(tone:originalTone,aperture:aperture,landscape:landscape,perspective:.leftSeat),
              unchanged(),bridge.publish("seat-left-verified") else {
            bridge.fail("actual left cabin foreground, original aperture/media or independent state changed",category:category);return
        }
        let deskLimit=ContinuousClock().now.advanced(by:.seconds(85))
        defaults.set(TrainSeatPerspective.windowFirst.rawValue,forKey:"appearance.trainSeatPerspective")
        guard await bridge.wait(seconds:25,condition:{probe.matches(tone:originalTone,aperture:aperture,landscape:landscape,perspective:.windowFirst)}),
              unchanged(),bridge.publish("seat-window-verified") else {
            bridge.fail("actual seat-free cabin did not retain original exterior and states",category:category);return
        }
        defaults.set(TrainSeatPerspective.rightSeat.rawValue,forKey:"appearance.trainSeatPerspective")
        guard await bridge.wait(seconds:25,condition:{probe.matches(tone:originalTone,aperture:aperture,landscape:landscape)}),
              unchanged(),bridge.publish("seat-original-restored") else {
            bridge.fail("original seat perspective did not restore its native geometry and states",category:category);return
        }
        log.notice("actual alternate cabin foreground and seat-free window restored original single exterior and independent focus sleep audio")
        guard bridge.publish("complete") else {return}
        if !landscape,UIDevice.current.userInterfaceIdiom == .phone {
            await verifyStudyDeskPerspective(bridge:bridge,tone:originalTone,aperture:aperture,limit:deskLimit,unchanged:unchanged)
        }
    }

    @MainActor private func verifyStudyDeskPerspective(bridge:PureControlsCaptureBridge,tone:TrainCabinTone,
            aperture:TrainJourneyPolicy.Aperture,limit:ContinuousClock.Instant,unchanged:()->Bool) async {
        let native=StudyDeskPerspectiveNativeSmoke.shared,cabin=CabinToneSmoke.shared
        let clock=ContinuousClock(),category="RainOrientationSmoke",defaults=UserDefaults.standard
        @MainActor func within(_ predicate:()->Bool) async->Bool {
            let delta=clock.now.duration(to:limit).components
            let seconds=Double(delta.seconds)+Double(delta.attoseconds)/1e18
            guard seconds>0 else {return false}
            return await bridge.wait(seconds:seconds,condition:{clock.now<limit && predicate()})
        }
        @MainActor func fail(_ stage:String) {
            bridge.fail("actual study desk "+stage+" "+native.diagnostic,category:category)
        }
        let tasks=store.tasks,goal=store.focusIntention,revision=sound.sleepScheduleRevision
        // Old lighting and seat receipts are already complete in the
        // app, but the host may still be archiving them. Without a distinct
        // start, report only the independent missing proof.
        guard await within({bridge.received("study-desk-start")}) else {
            bridge.diagnostic("study-desk-rejected","new independent start did not arrive within original bound")
            return
        }
        guard unchanged(),!immersive,
              let scene=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                .first(where:{$0.activationState == .foregroundActive}),
              scene.effectiveGeometry.interfaceOrientation.isPortrait,
              let window=scene.windows.first(where:{$0.isKeyWindow}),let root=window.rootViewController,
              let region=TrainStudyDeskPolicy.region(width:Double(window.bounds.width),height:Double(window.bounds.height)),
              region.y>aperture.y+aperture.height,
              let music=native.action(.music,window:window,root:root)?.0,
              cabin.matches(tone:tone,aperture:aperture,landscape:false) else {fail("original native viewport");return}
        @MainActor func same()->Bool {
            unchanged() && !immersive && workspaceKey==FocusWorkspaceMode.focus.rawValue &&
                store.tasks==tasks && store.focusIntention==goal && sound.sleepScheduleRevision==revision &&
                native.action(.music,window:window,root:root)?.0==music &&
                window.isKeyWindow && window.rootViewController===root && root.presentedViewController==nil &&
                scene.effectiveGeometry.interfaceOrientation.isPortrait
        }
        @MainActor func deskReady()->Bool {
            same() && defaults.string(forKey:"appearance.trainSeatPerspective")==TrainSeatPerspective.studyDesk.rawValue &&
                cabin.matchesStudyDesk(tone:tone,aperture:aperture,region:region) &&
                native.choiceAbsent && native.action(.open,window:window,root:root) != nil
        }
        guard await within({same() && native.action(.open,window:window,root:root) != nil}),
              let open=native.action(.open,window:window,root:root),open.1(),
              await within({same() && native.choice(displayed:.rightSeat,window:window,root:root) != nil}),
              let choose=native.choice(displayed:.rightSeat,window:window,root:root),
              bridge.publish("study-desk-picker-mounted"),choose(.studyDesk),
              await within({same() && cabin.matchesStudyDesk(tone:tone,aperture:aperture,region:region) &&
                  native.action(.close,window:window,root:root) != nil}),
              let close=native.action(.close,window:window,root:root),close.1(),
              await within({deskReady()}),bridge.publish("study-desk-ready"),
              await within({bridge.received("study-desk-captured")}),deskReady(),
              !choose(.leftSeat),bridge.publish("study-desk-accepted") else {fail("real picker, desk or capture");return}
        guard let reopen=native.action(.open,window:window,root:root),reopen.1(),
              await within({same() && native.choice(displayed:.studyDesk,window:window,root:root) != nil}),
              let restore=native.choice(displayed:.studyDesk,window:window,root:root),restore(.rightSeat),
              await within({same() && cabin.matches(tone:tone,aperture:aperture,landscape:false) &&
                  native.action(.close,window:window,root:root) != nil}),
              let returned=native.action(.close,window:window,root:root),returned.1(),
              await within({same() && native.choiceAbsent && cabin.matches(tone:tone,aperture:aperture,landscape:false)}),
              !choose(.studyDesk),!restore(.studyDesk),
              defaults.string(forKey:"appearance.trainSeatPerspective")==TrainSeatPerspective.rightSeat.rawValue,
              bridge.publish("study-desk-complete") else {fail("actual original selection and stale rejection");return}
        await verifyStudyDeskCabin(bridge:bridge,tone:tone,originalAperture:aperture,
                                  limit:limit,unchanged:unchanged)
    }

    @MainActor private func verifyStudyDeskCabin(bridge:PureControlsCaptureBridge,tone:TrainCabinTone,
            originalAperture:TrainJourneyPolicy.Aperture,limit:ContinuousClock.Instant,unchanged:()->Bool) async {
        let clock=ContinuousClock(),native=StudyDeskPerspectiveNativeSmoke.shared,cabin=CabinToneSmoke.shared
        let ownerProof=WindowGlanceNativeSmoke.shared,defaults=UserDefaults.standard
        @MainActor func within(_ predicate:()->Bool,line: Int = #line) async->Bool {
            let delta=clock.now.duration(to:limit).components
            let seconds=Double(delta.seconds)+Double(delta.attoseconds)/1e18
            guard seconds>0 else {return false}
            var firstPending:ContinuousClock.Instant?
            var refreshed=false
            return await bridge.wait(seconds:seconds,condition:{
                guard clock.now<limit else {return false}
                if predicate() {return true}
                if firstPending==nil || (!refreshed && firstPending.map{clock.now >= $0.advanced(by:.seconds(3))}==true) {
                    let key=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                        .flatMap({$0.windows}).first(where:{$0.isKeyWindow})
                    let root=key?.rootViewController
                    let dashboardMusic:Bool
                    if let key,let root {dashboardMusic=native.action(.music,window:key,root:root) != nil}
                    else {dashboardMusic=false}
                    bridge.diagnostic("desk-cabin-pending","pending at source line \(line) immersive=\(immersive) unchanged=\(unchanged()) presented=\(root?.presentedViewController != nil) dashboardMusic=\(dashboardMusic) noImmersiveTimeline=\(ownerProof.noTimeline) mounted=\(String(describing:cabin.mounted)) "+cabin.returnedPortraitDiagnostic+" "+native.diagnostic)
                    if firstPending==nil {firstPending=clock.now} else {refreshed=true}
                }
                return false
            })
        }
        @MainActor func reject(_ stage:String) {
            let window=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                .flatMap({$0.windows}).first(where:{$0.isKeyWindow})
            let parts:[StudyDeskPerspectiveNativeSmoke.Part]=[.clock,.goal,.current,.next,.remaining,.pause,.coverMusic,.leave]
            let mounted=parts.map {part in
                guard let window,let cover=window.rootViewController?.presentedViewController else {return "\(part)=no-cover"}
                return "\(part)=\(String(describing:native.cover(part,window:window,owner:cover)?.rect))"
            }.joined(separator:" ")
            bridge.diagnostic("desk-cabin-rejected","stage="+stage+" immersive=\(immersive) unchanged=\(unchanged()) cabin=\(String(describing:cabin.mounted)) "+mounted+" "+native.diagnostic)
        }
        // Old cabin/desk archives remain independent even when the next
        // capture cannot finish in the original 85s absolute remainder.
        guard await within({bridge.received("desk-cabin-start")}) else {reject("independent start unavailable");return}
        let focus=store.session,tasks=store.tasks,intention=store.focusIntention,revision=sound.sleepScheduleRevision
        guard unchanged(),!immersive,focus.isRunning,focus.isStudyPhase,focus.mode == .countdown,
              let scene=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                .first(where:{$0.activationState == .foregroundActive}),
              scene.effectiveGeometry.interfaceOrientation.isPortrait,
              let window=scene.windows.first(where:{$0.isKeyWindow}),let root=window.rootViewController,
              let originalRoute=focus.activeRoute,originalRoute.isValid else {reject("actual original active route unavailable");return}
        let safe=window.safeAreaInsets
        guard let layout=TrainStudyDeskPolicy.cabin(width:Double(window.bounds.width),height:Double(window.bounds.height),
                 top:Double(safe.top),bottom:Double(safe.bottom),leading:Double(safe.left),trailing:Double(safe.right),route:true),
              let originalDesk=TrainStudyDeskPolicy.region(width:Double(window.bounds.width),height:Double(window.bounds.height)) else {
            reject("actual source-shaped geometry unavailable");return
        }
        @MainActor func same()->Bool {
            unchanged() && store.session==focus && store.tasks==tasks && store.focusIntention==intention &&
                sound.sleepScheduleRevision==revision && workspaceKey==FocusWorkspaceMode.focus.rawValue &&
                window.isKeyWindow && window.rootViewController===root &&
                scene.effectiveGeometry.interfaceOrientation.isPortrait
        }
        @MainActor func dashboard()->Bool {
            same() && !immersive && root.presentedViewController==nil &&
                native.action(.music,window:window,root:root) != nil
        }
        guard await within({dashboard() && native.action(.open,window:window,root:root) != nil}),
              let open=native.action(.open,window:window,root:root),open.1(),
              await within({dashboard() && native.choice(displayed:.rightSeat,window:window,root:root) != nil}),
              let choose=native.choice(displayed:.rightSeat,window:window,root:root),choose(.studyDesk),
              await within({dashboard() && cabin.matchesStudyDesk(tone:tone,aperture:originalAperture,region:originalDesk) &&
                  native.action(.close,window:window,root:root) != nil}),
              let close=native.action(.close,window:window,root:root),close.1(),
              await within({dashboard() && native.choiceAbsent && native.action(.enter,window:window,root:root) != nil}),
              let enter=native.action(.enter,window:window,root:root),enter.1(),
              await within({same() && immersive && root.presentedViewController != nil &&
                  cabin.mounted?.aperture==layout.aperture && cabin.mounted?.studyDesk==layout.desk &&
                  cabin.captureBaseline(tone:tone,landscape:false,perspective:.studyDesk)}),
              let cover=root.presentedViewController,bridge.publish("desk-cabin-entered") else {
            reject("real selection, native entry or complete source");return
        }
        let aperture=CGRect(x:CGFloat(layout.aperture.x),y:CGFloat(layout.aperture.y),
                            width:CGFloat(layout.aperture.width),height:CGFloat(layout.aperture.height))
        let table=CGRect(x:CGFloat(layout.desk.x),y:CGFloat(layout.desk.y),
                         width:CGFloat(layout.desk.width),height:CGFloat(layout.desk.height))
        @MainActor func mount(_ part:StudyDeskPerspectiveNativeSmoke.Part)->StudyDeskPerspectiveNativeSmoke.CoverMount? {
            native.cover(part,window:window,owner:cover)
        }
        @MainActor func ready()->Bool {
            let journey=FocusJourney(session:focus,intention:intention,taskTitle:store.selectedTask?.title,at:.now)
            guard same(),immersive,root.presentedViewController===cover,
                  ownerProof.singleTimeline(glance:true),ownerProof.musicOwner != nil,
                  cabin.matchesStudyDesk(tone:tone,aperture:layout.aperture,region:layout.desk),
                  defaults.string(forKey:"appearance.trainSeatPerspective")==TrainSeatPerspective.studyDesk.rawValue,
                  let route=journey.routePresentation.glance,let next=route.compactNextTitle,
                  let clockMount=mount(.clock),let seconds=clockMount.seconds,
                  abs(focus.displaySeconds(at:.now)-seconds)<=1,clockMount.text==JourneyClockLabel.format(seconds:seconds),
                  clockMount.rect.width>=84,clockMount.rect.height>=30,
                  let goal=mount(.goal),goal.text==journey.destination,
                  let current=mount(.current),current.text==route.compactCurrentTitle,
                  let following=mount(.next),following.text==[next,route.compactNextDetail].compactMap({$0}).joined(separator:" · "),
                  let remaining=mount(.remaining),let pause=mount(.pause),
                  pause.intent==FocusPrimaryControlIntent(session:focus),pause.intent?.action == .pause,
                  let music=mount(.coverMusic),let exit=mount(.leave),
                  aperture.maxY<table.minY,window.bounds.contains(aperture),window.bounds.contains(table),
                  !exit.rect.intersects(aperture),exit.rect.width>=44,exit.rect.height>=44 else {return false}
            let below=[clockMount,goal,current,following,remaining,pause,music]
            return below.allSatisfy{$0.rect.minY>=table.maxY && !$0.rect.intersects(aperture)} &&
                pause.rect.width>=44 && pause.rect.height>=44 &&
                remaining.rect.width>=44 && remaining.rect.height>=44 && music.rect.height>=44
        }
        guard await within({ready()}),let music=ownerProof.musicOwner,let clockUI=mount(.clock)?.id,
              let pauseUI=mount(.pause)?.id,let musicUI=mount(.coverMusic)?.id,
              bridge.publish("desk-cabin-ready"),await within({bridge.received("desk-cabin-captured")}),
              ready(),ownerProof.musicOwner==music,mount(.clock)?.id==clockUI,mount(.pause)?.id==pauseUI,
              mount(.coverMusic)?.id==musicUI,bridge.publish("desk-cabin-accepted"),
              let leave=mount(.leave),leave.action(),
              await within({dashboard() && cabin.mounted?.aperture==originalAperture &&
                  cabin.mounted?.studyDesk==originalDesk && ownerProof.noTimeline &&
                  cabin.captureBaseline(tone:tone,landscape:false,perspective:.studyDesk)}),
              bridge.publish("desk-cabin-returned"),
              let reopen=native.action(.open,window:window,root:root),reopen.1(),
              await within({dashboard() && native.choice(displayed:.studyDesk,window:window,root:root) != nil}),
              let restore=native.choice(displayed:.studyDesk,window:window,root:root),restore(.rightSeat),
              await within({dashboard() && cabin.matches(tone:tone,aperture:originalAperture,landscape:false) &&
                  native.action(.close,window:window,root:root) != nil}),
              let returned=native.action(.close,window:window,root:root),returned.1(),
              await within({dashboard() && native.choiceAbsent &&
                  cabin.matches(tone:tone,aperture:originalAperture,landscape:false)}),
              !restore(.studyDesk),defaults.string(forKey:"appearance.trainSeatPerspective")==TrainSeatPerspective.rightSeat.rawValue,
              bridge.publish("desk-cabin-complete") else {reject("actual geometry, screenshot, return or old picker");return}
    }
    #endif

    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func verifyNightSleeperEntry(bridge:PureControlsCaptureBridge,focus:FocusSession,
                                                   limit:ContinuousClock.Instant) async {
        let clock=ContinuousClock(),native=SleepNightSleeperSmoke.shared
        @MainActor func within(_ predicate:()->Bool,line: Int = #line) async->Bool {
            let delta=clock.now.duration(to:limit).components
            let seconds=Double(delta.seconds)+Double(delta.attoseconds)/1e18
            guard seconds>0 else {return false}
            var firstPending:ContinuousClock.Instant?
            var refreshed=false
            return await bridge.wait(seconds:seconds,condition:{
                guard clock.now<limit else {return false}
                if predicate() {return true}
                if firstPending==nil || (!refreshed && firstPending.map{clock.now >= $0.advanced(by:.seconds(3))}==true) {
                    bridge.diagnostic("sleeper-entry-pending","pending at source line \(line) immersive=\(immersive) sameFocus=\(store.session==focus) sleep=\(sound.sleepTimer.isActive) "+native.diagnostic)
                    if firstPending==nil {firstPending=clock.now} else {refreshed=true}
                }
                return false
            })
        }
        @MainActor func reject(_ stage:String) {
            bridge.diagnostic("sleeper-rejected","entry "+stage+" "+native.diagnostic)
        }
        guard await within({bridge.received("sleeper-start")}) else {reject("new start unavailable");return}
        guard store.session==focus,workspaceKey==FocusWorkspaceMode.sleep.rawValue,
              sceneKey==AmbientScene.rain.rawValue,!immersive,!sound.sleepTimer.isActive,
              sound.previewSleepControlStopped(),
              let scene=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                .first(where:{$0.activationState == .foregroundActive}),
              let window=scene.windows.first(where:{$0.isKeyWindow}),let root=window.rootViewController,
              root.presentedViewController==nil else {reject("actual original idle sleep");return}
        // The original preparation case is already archived. Configure a
        // distinct real pair while idle, only for this new explicit Start.
        guard sound.prepareMixerPreview(scene:.rain) else {reject("distinct idle sources");return}
        sound.volume=0.36;sound.blendFraction=0.35
        native.limit=limit
        guard await within({store.session==focus && !immersive &&
                  native.mount(.enter,window:window,owner:root) != nil}),
              let enter=native.mount(.enter,window:window,owner:root),enter.action(),
              await within({bridge.received("sleeper-restored") && immersive &&
                  store.session==focus && sound.previewSleepControlStopped()}),
              let cover=root.presentedViewController,
              let leave=native.mount(.exit,window:window,owner:cover),leave.action(),
              await within({!immersive && root.presentedViewController==nil && store.session==focus &&
                  sound.previewSleepControlStopped() && !sound.sleepTimer.isActive}),
              workspaceKey==FocusWorkspaceMode.sleep.rawValue,sceneKey==AmbientScene.rain.rawValue,
              bridge.publish("sleeper-complete") else {reject("actual full cover, explicit Stop or exit");return}
    }
    #endif

    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func verifyActualStopwatchNextJourney(bridge:PureControlsCaptureBridge,
                                                           limit:ContinuousClock.Instant) async {
        let clock=ContinuousClock(),native=StopwatchNextNativeSmoke.shared
        let visual=WindowGlanceNativeSmoke.shared
        @MainActor func within(_ predicate:()->Bool,line: Int = #line) async->Bool {
            let delta=clock.now.duration(to:limit).components
            let seconds=Double(delta.seconds)+Double(delta.attoseconds)/1e18
            guard seconds>0 else {return false}
            var firstPending:ContinuousClock.Instant?
            var refreshed=false
            return await bridge.wait(seconds:seconds,condition:{
                guard clock.now<limit else {return false}
                if predicate() {return true}
                if firstPending==nil || (!refreshed && firstPending.map{clock.now >= $0.advanced(by:.seconds(3))}==true) {
                    bridge.diagnostic("stopwatch-next-pending","pending at source line \(line) immersive=\(immersive) mode=\(store.session.mode.rawValue) running=\(store.session.isRunning) "+native.diagnostic)
                    if firstPending==nil {firstPending=clock.now} else {refreshed=true}
                }
                return false
            })
        }
        @MainActor func reject(_ stage:String) {
            bridge.diagnostic("stopwatch-next-rejected","stage="+stage+" immersive=\(immersive) mode=\(store.session.mode.rawValue) running=\(store.session.isRunning) "+native.diagnostic)
        }
        // The actual ticket11 archive must already be complete on the host.
        // No new activity is allowed outside the original 100s remainder.
        guard await within({bridge.received("stopwatch-next-start")}) else {reject("new start unavailable");return}
        guard immersive,workspaceKey==FocusWorkspaceMode.focus.rawValue,sound.previewSleepControlStopped(),
              let window=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                .first(where:{$0.activationState == .foregroundActive})?.windows.first(where:{$0.isKeyWindow}),
              let cover=window.rootViewController?.presentedViewController,let music=visual.musicOwner else {
            reject("original actual cover and silent sound");return
        }
        let originalSleep=sound.sleepTimer,originalRevision=sound.sleepScheduleRevision,originalPlayback=sound.playbackControlIntent
        let originalScene=sceneKey,volume=sound.volume,blend=sound.blendFraction,layer=sound.layerScene,source=sound.overrideScene
        @MainActor func same()->Bool {
            immersive && workspaceKey==FocusWorkspaceMode.focus.rawValue && window.isKeyWindow &&
                window.rootViewController?.presentedViewController===cover && visual.musicOwner==music &&
                sound.sleepTimer==originalSleep && sound.sleepScheduleRevision==originalRevision &&
                sound.playbackControlIntent==originalPlayback && sound.previewSleepControlStopped() &&
                sceneKey==originalScene && sound.volume==volume && sound.blendFraction==blend &&
                sound.layerScene==layer && sound.overrideScene==source
        }
        @MainActor func primary(_ session:FocusSession,reveal:Bool=false)->StopwatchNextNativeSmoke.Mount? {
            native.mount(.primary,window:window,cover:cover,primary:FocusPrimaryControlIntent(session:session),reveal:reveal)
        }
        // Only now retire the separate original ticket run using its actual
        // record semantics. Start the independent stopwatch through the
        // existing real mounted primary; no time injection/backdating.
        store.setMode(.stopwatch)
        let task=StudyTask(title:"自由复习")
        store.addTask(task);store.selectTask(task.id)
        let ready=store.session,tasks=store.tasks
        guard ready.mode == .stopwatch,!ready.isRunning,ready.elapsed==0,
              await within({same() && primary(ready,reveal:true) != nil}),
              let start=primary(ready),start.action(),let startedAt=store.session.startedAt,
              store.session.mode == .stopwatch,store.session.isRunning else {reject("real free-study departure");return}
        let running=store.session
        guard await within({same() && store.session==running && running.elapsedAt(.now)>=1.2 &&
                  primary(running,reveal:true) != nil}),
              let pause=primary(running),pause.action() else {reject("real elapsed and native Pause");return}
        let paused=store.session,revision=store.nextStopRevision,goal=store.focusIntention
        guard let request=FocusStopwatchNextJourneyIntent(session:paused),request.minutes==1,
              let last=paused.history?.last,last.mode == .stopwatch,last.taskID==task.id,last.start==startedAt,
              abs(last.end.timeIntervalSince(last.start)-paused.elapsed)<0.025,
              paused.selectedTaskID==task.id,same(),bridge.publish("stopwatch-next-paused") else {
            reject("actual attributed paused history");return
        }
        @MainActor func pausedSame()->Bool {
            same() && store.session==paused && store.nextStopRevision==revision &&
                store.tasks==tasks && store.focusIntention==goal && store.arrivalSnapshot==nil
        }
        @MainActor func mount(_ part:StopwatchNextNativeSmoke.Part,reveal:Bool=false)->StopwatchNextNativeSmoke.Mount? {
            native.mount(part,window:window,cover:cover,intent:request,revision:revision,reveal:reveal)
        }
        @MainActor func previewReady()->Bool {
            guard pausedSame(),let confirm=mount(.confirm,reveal:true),let cancel=mount(.cancel),
                  let warning=mount(.warning),let shown=confirm.preview,cancel.preview==shown,warning.preview==shown,
                  warning.text==request.confirmationText else {return false}
            return !warning.frame.intersects(confirm.frame) && !warning.frame.intersects(cancel.frame)
        }
        guard await within({pausedSame() && mount(.ask,reveal:true) != nil}),let ask=mount(.ask),ask.action(),
              await within({previewReady()}),let stale=mount(.confirm),let cancel=mount(.cancel),cancel.action(),
              await within({pausedSame() && native.previewAbsent}),!stale.action(),
              bridge.publish("stopwatch-next-cancelled"),
              await within({pausedSame() && mount(.ask,reveal:true) != nil}),let again=mount(.ask),again.action(),
              await within({previewReady()}),let confirm=mount(.confirm),confirm.preview != stale.preview,!stale.action(),
              bridge.publish("stopwatch-next-preview-ready"),
              await within({bridge.received("stopwatch-next-preview-captured")}),
              previewReady(),mount(.confirm)?.preview==confirm.preview,
              bridge.publish("stopwatch-next-accepted") else {reject("actual review, keep, reopen, stale action or capture");return}
        var expected=paused
        guard expected.prepareNextJourneyFromStopwatch(request,confirmed:true,at:.now),confirm.action(),
              store.session==expected,store.nextStopRevision != revision,same(),store.tasks==tasks,
              store.session.history==paused.history,store.session.selectedTaskID==task.id,
              !store.session.isRunning,store.session.deadline==nil,store.arrivalSnapshot==nil,store.focusIntention==nil,
              !confirm.action(),!store.prepareNextJourneyFromStopwatch(request,expectedRevision:revision,expectedTask:task,expectedIntention:goal),
              await within({same() && store.session==expected && native.previewAbsent && primary(expected,reveal:true) != nil}),
              bridge.publish("stopwatch-next-prepared"),let depart=primary(expected),depart.action(),
              let departure=store.session.startedAt,store.session.deadline==departure.addingTimeInterval(60),
              store.session.mode == .countdown,store.session.isRunning,store.session.history==paused.history,
              store.session.selectedTaskID==task.id,store.tasks==tasks,same(),!depart.action(),
              bridge.publish("stopwatch-next-departed"),bridge.publish("stopwatch-next-complete") else {
            reject("exact ready countdown, stale refusal or explicit original departure");return
        }
    }
    #endif

    private func verifyEarlyStopoverAfterCapture() async {
        let args=ProcessInfo.processInfo.arguments
        let log=Logger(subsystem:"com.focushaven.study",category:"MultiRouteSmoke")
        guard let index=args.firstIndex(of:"--stopover-token"),index+1<args.count,
              UUID(uuidString:args[index+1]) != nil else {return}
        let token=args[index+1]
        let ack=FileManager.default.temporaryDirectory.appendingPathComponent("early-stop-"+token,isDirectory:true)
            .appendingPathComponent("captured")
        let expected="\(getpid()) \(token) captured\n"
        var captured=false
        #if targetEnvironment(simulator)
        let lounge=StopoverLoungeNativeSmoke.shared,cabin=CabinToneSmoke.shared
        let visual=WindowGlanceNativeSmoke.shared
        let loungeBridge=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-")
        let loungeSession=store.session,loungeSleep=sound.sleepTimer,loungeRevision=sound.sleepScheduleRevision
        let loungePlayback=sound.playbackControlIntent,loungeAudio=sound.previewSleepControlAudio()
        let loungeScene=sceneKey,loungeVolume=sound.volume,loungeBlend=sound.blendFraction
        let loungeTasks=store.tasks,loungeGoal=store.focusIntention,loungeArrival=store.arrivalSnapshot
        var loungeBaseline:StopoverLoungeNativeSmoke.Ready?
        var loungeCabin:CabinToneSmoke.Mounted?
        var loungeMusic:UUID?,loungeTimeline:UUID?
        weak var loungeWindow:UIWindow?
        weak var loungeCover:UIViewController?
        @MainActor func loungeSame()->Bool {
            immersive && store.session==loungeSession && sound.sleepTimer==loungeSleep &&
                sound.sleepScheduleRevision==loungeRevision && sound.playbackControlIntent==loungePlayback &&
                sound.previewSleepControlAudio()==loungeAudio && sceneKey==loungeScene &&
                sound.volume==loungeVolume && sound.blendFraction==loungeBlend &&
                store.tasks==loungeTasks && store.focusIntention==loungeGoal && store.arrivalSnapshot==loungeArrival &&
                loungeSession.deadline.map{$0>Date.now}==true
        }
        @MainActor func observeLounge() {
            guard loungeBaseline==nil,loungeSame(),let mounted=cabin.mounted,
                  let scene=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                    .first(where:{$0.activationState == .foregroundActive}),
                  let window=scene.windows.first(where:{$0.isKeyWindow}),
                  let cover=window.rootViewController?.presentedViewController,
                  let measured=lounge.ready(session:loungeSession,aperture:mounted.aperture,window:window,cover:cover),
                  let music=visual.musicOwner,let timeline=visual.normalTimelineOwner,
                  cabin.captureBaseline(tone:mounted.tone,landscape:false,perspective:mounted.perspective),
                  loungeBridge?.publish("stopover-lounge-ready")==true else {return}
            loungeBaseline=measured;loungeCabin=mounted;loungeMusic=music;loungeTimeline=timeline
            loungeWindow=window;loungeCover=cover
        }
        #endif
        for _ in 0..<900 {
            if (try? String(contentsOf:ack,encoding:.utf8)) == expected {captured=true;break}
            #if targetEnvironment(simulator)
            observeLounge()
            #endif
            do {try await Task.sleep(for:.milliseconds(200))} catch {return}
        }
        guard captured,immersive,store.session.isRunning,!store.session.isStudyPhase,
              store.session.activeRoute?.segmentIndex == 1,
              let deadline=store.session.deadline,Date.now<deadline else {
            log.error("original actual stopover image not acknowledged within real stop deadline");return
        }
        #if targetEnvironment(simulator)
        guard PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-")?.publish("route-stop-captured") == true else {return}
        let loungeAccepted:Bool
        if let baseline=loungeBaseline,let mounted=loungeCabin,
           let window=loungeWindow,let cover=loungeCover,loungeSame(),
           visual.musicOwner==loungeMusic,visual.normalTimelineOwner==loungeTimeline,
           cabin.matches(tone:mounted.tone,aperture:mounted.aperture,landscape:false,perspective:mounted.perspective),
           lounge.ready(session:loungeSession,aperture:mounted.aperture,window:window,cover:cover)==baseline,
           loungeBridge?.publish("stopover-lounge-accepted")==true {
            loungeAccepted=true
        } else {
            loungeAccepted=false
            loungeBridge?.diagnostic("stopover-lounge-rejected","actual first stop layout or original capture state missing: "+lounge.diagnostic)
        }
        #endif

        // A second actual route has a sufficient stop window even on slow CI
        // hosts. The original 1-minute stop and its real screenshot remain
        // untouched before acknowledgement. The test owns its own new route.
        sound.startSleepTimer(minutes:30,scene:scene)
        let originalSleep=sound.sleepTimer,originalRequest=sound.hasPlaybackRequest,originalPlaying=sound.isPlaying
        let originalScene=sceneKey,originalVolume=sound.volume,originalBlend=sound.blendFraction
        guard originalSleep.isActive,originalRequest,originalPlaying,
              let plan=FocusRoutePlan(goal:"完成两组数学练习",studyMinutes:[1,2],stopMinutes:3,
                                      stationNames:["基础题","错题复盘"]) else {
            log.error("early stopover fixture could not establish independent actual sleep and sound");return
        }
        store.resetTimer()
        guard store.startRoute(plan,at:Date.now.addingTimeInterval(-55)),
              let firstDeadline=store.session.deadline else {log.error("early stopover fixture did not depart");return}
        let waitLimit=firstDeadline.addingTimeInterval(12)
        while !store.session.finishedCountdown && Date.now<waitLimit {
            do {try await Task.sleep(for:.milliseconds(250))} catch {return}
        }
        guard store.session.finishedCountdown,store.session.activeRoute?.segmentIndex == 0,
              Date.now>=firstDeadline,let last=store.session.history?.last,last.end == firstDeadline,
              abs(last.end.timeIntervalSince(last.start)-60)<0.02 else {
            log.error("early stopover fixture first study did not naturally arrive");return
        }
        let outcomeLimit=Date.now.addingTimeInterval(30)
        #if targetEnvironment(simulator)
        guard await verifyOnlyUpcomingStop(outcomeLimit:outcomeLimit) else {return}
        #endif
        store.toggleTimer()
        guard store.session.isRunning,!store.session.isStudyPhase,
              store.session.activeRoute?.segmentIndex == 1 else {log.error("early stopover fixture stop did not begin");return}
        let stopHistory=store.session.history,oldCount=store.session.completedFocusSessions
        let oldStopStarted=store.session.startedAt
        while store.session.activeRoute?.segmentIndex == 1 && Date.now<outcomeLimit {
            do {try await Task.sleep(for:.milliseconds(200))} catch {return}
        }
        let next=store.session
        guard let route=next.activeRoute,route.segmentIndex == 2,route.isValid,next.isRunning,next.isStudyPhase,
              let shortened=route.actualShortenedStop(at:1),shortened>0,shortened<180,
              let started=next.startedAt,let oldStopStarted,
              abs(started.timeIntervalSince(oldStopStarted)-shortened)<0.02,
              next.deadline == started.addingTimeInterval(120),
              store.departurePulse?.matches(next)==true,
              next.history == stopHistory,next.completedFocusSessions == oldCount,
              !next.finishedCountdown,store.arrivalSnapshot == nil,
              sound.sleepTimer == originalSleep,sound.hasPlaybackRequest == originalRequest,sound.isPlaying == originalPlaying,
              sceneKey == originalScene,sound.volume == originalVolume,sound.blendFraction == originalBlend else {
            log.error("actual early stopover changed history, failed next deadline, or changed independent audio or sleep");return
        }
        log.notice("actual confirmed early stopover started next study without changing prior history or independent sleep and audio")
        #if targetEnvironment(simulator)
        guard let bridge=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-"),
              await bridge.wait(seconds:25,condition:{bridge.received("route-early-modal-restored")}),
              immersive,store.session==next,bridge.publish("route-early-started"),
              await bridge.wait(seconds:80,condition:{bridge.received("route-early-captured")}),
              immersive,store.session.isRunning,store.session.isStudyPhase,store.session.activeRoute==next.activeRoute,
              store.session.deadline==next.deadline,store.session.history==next.history,
              sound.sleepTimer==originalSleep,sound.hasPlaybackRequest==originalRequest,
              sound.isPlaying==originalPlaying,sceneKey==originalScene,
              sound.volume==originalVolume,sound.blendFraction==originalBlend,
              store.session.completedFocusSessions==oldCount,store.arrivalSnapshot==nil else {return}
        // Prove the compact running stop retired after the original real
        // early departure into the following study. No extra wait or scene.
        if loungeAccepted,let mounted=loungeCabin,let window=loungeWindow,let cover=loungeCover,
           window.rootViewController?.presentedViewController===cover,
           lounge.loungeAbsent,visual.normalTimelineOwner != nil,visual.musicOwner==loungeMusic,
           cabin.matches(tone:mounted.tone,aperture:mounted.aperture,landscape:false,perspective:mounted.perspective) {
            _=bridge.publish("stopover-lounge-complete")
        } else if loungeAccepted {
            bridge.diagnostic("stopover-lounge-rejected","actual following study did not restore original readout or same cabin: "+lounge.diagnostic)
        }
        // First preserve every original shortened-stop capture and proof.
        // The next isolated real route exercises only the native adjustment
        // menu, with its own actual linked task, dual players and sleep cutoff.
        guard await verifyUpcomingStudyAdjustment(bridge:bridge) else {return}
        _=bridge.publish("route-complete")
        #endif
    }

    #if targetEnvironment(simulator)
    private func verifyOnlyUpcomingStop(outcomeLimit:Date) async->Bool {
        guard let bridge=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-"),
              let request=FocusNextStopAdjustmentIntent(session:store.session),request.minutes==3,
              let receipt=store.arrivalSnapshot,let audio=sound.previewSleepControlAudio(),
              let scene=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                .first(where:{$0.activationState == .foregroundActive}),
              let window=scene.windows.first(where:{$0.isKeyWindow}),let cover=window.rootViewController?.presentedViewController else {
            // No new mutation happened. The original early-stop proof may
            // still run; missing independent new receipts fail on the host.
            return true
        }
        let original=store.session,originalSleep=sound.sleepTimer,originalScene=sceneKey
        let originalRevision=store.nextStopRevision
        let tasks=store.tasks,lastPlan=store.lastRoutePlan,intention=store.focusIntention
        let probe=UpcomingStopMenuEvidence.shared
        let clock=ContinuousClock()
        let bound=min(10,max(0,outcomeLimit.timeIntervalSinceNow))
        let limit=clock.now.advanced(by:.seconds(bound))
        @MainActor func remaining(_ predicate:()->Bool) async->Bool {
            let delta=clock.now.duration(to:limit).components
            let seconds=Double(delta.seconds)+Double(delta.attoseconds)/1e18
            guard seconds>0 else {return false}
            return await bridge.wait(seconds:seconds,condition:{clock.now<limit && predicate()})
        }
        @MainActor func same()->Bool {
            immersive && window.isKeyWindow && window.rootViewController?.presentedViewController===cover &&
                workspaceKey==FocusWorkspaceMode.focus.rawValue && store.tasks==tasks &&
                store.lastRoutePlan==lastPlan && store.focusIntention==intention &&
                sound.sleepTimer==originalSleep && sound.previewSleepControlAudio()==audio && sceneKey==originalScene
        }
        guard await remaining({probe.mounted(request,window:window,cover:cover)}),
              same(),store.session==original,store.arrivalSnapshot==receipt,
              bridge.publish("route-next-stop-mounted"),probe.choose(request,minutes:2,window:window,cover:cover) else {
            return same() && store.session==original && store.arrivalSnapshot==receipt
        }
        let edited=store.session,editedRevision=store.nextStopRevision
        var exact=original
        guard exact.adjustNextStop(ifUnchanged:request,minutes:2,at:.now),edited==exact,
              let revisedReceipt=receipt.afterUpcomingStopAdjustment(before:original,after:edited,request:request,minutes:2,at:.now),
              store.arrivalSnapshot==revisedReceipt,same(),edited.deadline==nil,
              !store.adjustUpcomingStop(request,minutes:4,expectedRevision:originalRevision),store.session==edited,
              let revised=FocusNextStopAdjustmentIntent(session:edited),revised.minutes==2,
              await remaining({probe.mounted(revised,window:window,cover:cover)}),
              bridge.publish("route-next-stop-adjusted"),
              probe.choose(revised,minutes:3,window:window,cover:cover),
              store.session==original,store.arrivalSnapshot==receipt,same(),
              !store.adjustUpcomingStop(revised,minutes:3,expectedRevision:editedRevision),
              !store.adjustUpcomingStop(request,minutes:4,expectedRevision:originalRevision),
              await remaining({probe.mounted(request,window:window,cover:cover)}),
              bridge.publish("route-next-stop-restored"),bridge.publish("route-next-stop-complete") else {
            // Do not manufacture a restore or a new old receipt. An actual
            // unsafe change stops the prior route; a safe unchanged return
            // may preserve its originally independent acceptance.
            let restored=same() && store.session==original && store.arrivalSnapshot==receipt
            bridge.diagnostic("route-next-stop-rejected","sameOriginal=\(restored)")
            if !restored {bridge.fail("actual adjusted stop did not return the original real waiting route",category:"MultiRouteSmoke")}
            return restored
        }
        return true
    }

    private func verifyUpcomingStudyAdjustment(bridge:PureControlsCaptureBridge) async ->Bool {
        let category="MultiRouteSmoke"
        // All pre-ready stages share the original host's 155s window.
        let readyClock=ContinuousClock()
        let readyLimit=readyClock.now.advanced(by:.seconds(145))
        @MainActor func untilReady(_ maximum:TimeInterval,_ condition:()->Bool) async->Bool {
            let delta=readyClock.now.duration(to:readyLimit).components
            let remaining=Double(delta.seconds)+Double(delta.attoseconds)/1e18
            guard remaining>0 else {return false}
            return await bridge.wait(seconds:min(maximum,remaining),condition:{readyClock.now<readyLimit && condition()})
        }
        @MainActor func fail(_ reason:String)->Bool {bridge.fail(reason,category:category);return false}
        guard sound.prepareMixerPreview(scene:scene),
              let plan=FocusRoutePlan(goal:"分站复习",studyMinutes:[1,2,3],stopMinutes:4,
                                      stationNames:["基础题","错题","总结"]) else {
            return fail("next study fixture could not prepare actual distinct audio and route")
        }
        sound.volume=0.36;sound.blendFraction=0.35
        sound.startSleepTimer(minutes:30,scene:scene)
        let originalSleep=sound.sleepTimer,originalScene=sceneKey
        // Reset saves the earlier active study. Backdating a new route
        // would overlap that actual record and rightly invalidate proof.
        store.resetTimer()
        let task=StudyTask(title:"分站复习练习")
        store.addTask(task);store.selectTask(task.id)
        let prefix=store.session.history ?? []
        let departedAt=Date.now
        guard prefix.allSatisfy({$0.end<=departedAt}),
              store.startRoute(plan,at:departedAt),store.session.startedAt==departedAt,
              let firstCutoff=store.session.deadline,firstCutoff==departedAt.addingTimeInterval(60),
              (store.session.history ?? [])==prefix else {
            return fail("next study could not start its real nonoverlapping first study")
        }
        // Audio readiness and the real first minute progress together.
        // Neither the original records nor the real clock is manipulated.
        guard await untilReady(12,{sound.previewSleepControlAudio() != nil}),
              let audio=sound.previewSleepControlAudio(),sound.sleepTimer==originalSleep,sound.sleepTimer.isActive,
              sceneKey==originalScene else {
            return fail("next study actual dual players or independent sleep cutoff absent")
        }
        guard await untilReady(65,{
                  store.session.finishedCountdown && store.session.activeRoute?.segmentIndex==0
              }),
              Date.now>=firstCutoff,let records=store.session.history,records.count==prefix.count+1,
              Array(records.dropLast())==prefix,let firstRecord=records.last,
              firstRecord.start==departedAt,firstRecord.end==firstCutoff,
              firstRecord.taskID==task.id,firstRecord.mode == .countdown,
              sound.sleepTimer==originalSleep,sound.previewSleepControlAudio()==audio,sceneKey==originalScene,
              store.performPrimaryControl(FocusPrimaryControlIntent(session:store.session)),
              store.session.isRunning,!store.session.isStudyPhase else {
            return fail("next study real first minute, original nonoverlapping records or explicit stop unavailable")
        }
        let before=store.session
        let previousHistory=before.history,originalCount=before.completedFocusSessions,originalTask=store.selectedTask
        let originalReceipt=store.arrivalSnapshot,originalIntention=store.focusIntention
        let probe=UpcomingStudyMenuEvidence.shared
        guard let displayed=FocusNextStudyAdjustmentIntent(session:before),
              displayed.station==2,displayed.minutes==2,displayed.choices.contains(7) else {
            return fail("real upcoming study intent unavailable before native mount")
        }
        guard await untilReady(20,{probe.mounted(displayed)}),
              store.session==before,bridge.publish("route-adjust-next-mounted") else {
            return fail("actual upcoming study menu not mounted with original stop: "+probe.diagnostics(displayed)+" focusSame=\(store.session==before) immersive=\(immersive) workspace=\(workspaceKey) foreground=\(UIApplication.shared.applicationState == .active)")
        }
        guard probe.choose(displayed,minutes:7) else {
            return fail("actual mounted upcoming study action rejected: "+probe.diagnostics(displayed)+" focusSame=\(store.session==before) immersive=\(immersive) workspace=\(workspaceKey) foreground=\(UIApplication.shared.applicationState == .active)")
        }
        let edited=store.session
        let stationSwapLimit=min(readyLimit,readyClock.now.advanced(by:.seconds(15)))
        guard let route=edited.activeRoute,route.plan.studyMinutes==[1,7,3],
              route.plan.stationNames==plan.stationNames,route.plan.goal==plan.goal,
              route.plan.stopMinutes==plan.stopMinutes,route.plan.totalMinutes==plan.totalMinutes+5,
              route.segmentIndex==before.activeRoute?.segmentIndex,route.current==before.activeRoute?.current,
              edited.isRunning,!edited.isStudyPhase,edited.deadline==before.deadline,
              edited.startedAt==before.startedAt,edited.elapsed==before.elapsed,
              edited.history==previousHistory,edited.completedFocusSessions==originalCount,
              edited.selectedTaskID==task.id,store.selectedTask==originalTask,
              store.lastRoutePlan==plan,store.focusIntention==originalIntention,
              store.arrivalSnapshot==originalReceipt,sound.sleepTimer==originalSleep,
              sound.previewSleepControlAudio()==audio,sceneKey==originalScene,
              !store.adjustUpcomingStudy(displayed,minutes:12),store.session==edited,
              let revised=FocusNextStudyAdjustmentIntent(session:edited),revised.minutes==7,
              await untilReady(15,{probe.mounted(revised)}),
              bridge.publish("route-adjust-next-verified") else {
            return fail("next study edit mutated original stop/history/task/audio or accepted a stale request")
        }
        // The old revised menu already passed. The separate station swap
        // may only consume the remainder of that original 15s window and
        // must leave its exact original state before the old early departure.
        guard await verifyUpcomingStationSwap(bridge:bridge,original:edited,limit:stationSwapLimit) else {return false}
        // A separate explicit early departure proves the edited next study
        // is used only when that new real interval actually begins.
        guard let advance=FocusStopoverAdvanceIntent(session:edited),
              store.endStopoverEarly(ifUnchanged:advance,confirmed:true),
              store.session.isRunning,store.session.isStudyPhase,
              store.session.activeRoute?.segmentIndex==2,
              store.session.activeRoute?.current?.minutes==7,
              let started=store.session.startedAt,store.session.deadline==started.addingTimeInterval(420),
              store.session.history==previousHistory,store.session.selectedTaskID==task.id,
              store.session.completedFocusSessions==originalCount,store.arrivalSnapshot==nil,
              store.lastRoutePlan==plan,sound.sleepTimer==originalSleep,
              sound.previewSleepControlAudio()==audio,sceneKey==originalScene else {
            return fail("explicit next study did not receive exactly the revised real deadline")
        }
        guard bridge.publish("route-adjust-next-departed") else {return false}
        return await verifyActualRemainingRoute(bridge:bridge,originalSleep:originalSleep,originalAudio:audio,
                                                readyLimit:readyLimit)
    }

    @MainActor private func verifyUpcomingStationSwap(bridge:PureControlsCaptureBridge,original:FocusSession,
                                                      limit:ContinuousClock.Instant) async->Bool {
        let native=WindowGlanceNativeSmoke.shared,cabin=CabinToneSmoke.shared,probe=UpcomingStationSwapEvidence.shared
        guard let originalIntent=FocusUpcomingStationSwapIntent(session:original),
              let audio=sound.previewSleepControlAudio(),
              let scene=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                .first(where:{$0.activationState == .foregroundActive}),
              let window=scene.windows.first(where:{$0.isKeyWindow}),
              let cover=window.rootViewController?.presentedViewController,
              let mounted=cabin.mounted,let music=native.musicOwner,let clockOwner=native.normalTimelineOwner,
              cabin.captureBaseline(tone:mounted.tone,landscape:false,perspective:mounted.perspective) else {
            // No new action occurred; the older adjusted route can proceed.
            bridge.diagnostic("route-station-swap-rejected","actual original swap owner or media unavailable")
            return store.session==original
        }
        let clock=ContinuousClock(),initialRevision=store.nextStopRevision
        let originalSleep=sound.sleepTimer,sleepRevision=sound.sleepScheduleRevision
        let tasks=store.tasks,lastPlan=store.lastRoutePlan,intention=store.focusIntention
        let receipt=store.arrivalSnapshot,originalScene=sceneKey
        @MainActor func remaining(_ predicate:()->Bool) async->Bool {
            let delta=clock.now.duration(to:limit).components
            let seconds=Double(delta.seconds)+Double(delta.attoseconds)/1e18
            guard seconds>0 else {return false}
            return await bridge.wait(seconds:seconds,condition:{clock.now<limit && predicate()})
        }
        @MainActor func same()->Bool {
            immersive && workspaceKey==FocusWorkspaceMode.focus.rawValue && window.isKeyWindow &&
                window.rootViewController?.presentedViewController===cover && cover.viewIfLoaded?.window===window &&
                store.tasks==tasks && store.lastRoutePlan==lastPlan && store.focusIntention==intention &&
                store.arrivalSnapshot==receipt && sound.sleepTimer==originalSleep && sound.sleepScheduleRevision==sleepRevision &&
                sound.previewSleepControlAudio()==audio && sceneKey==originalScene &&
                native.musicOwner==music && native.normalTimelineOwner==clockOwner &&
                cabin.matches(tone:mounted.tone,aperture:mounted.aperture,landscape:false,perspective:mounted.perspective)
        }
        @MainActor func mount(_ part:UpcomingStationSwapEvidence.Part,intent:FocusUpcomingStationSwapIntent,
                              revision:UUID)->(UUID?,UpcomingStationSwapEvidence.Action)? {
            probe.mounted(part,intent:intent,revision:revision,window:window,cover:cover)
        }
        @MainActor func recover(_ stage:String) async->Bool {
            // Do not mutate the model to fake a rollback. Cancel only the
            // real still-mounted original preview, within the old bound.
            if same(),store.session==original,!probe.previewAbsent,
               let current=FocusUpcomingStationSwapIntent(session:original),
               await remaining({mount(.cancel,intent:current,revision:store.nextStopRevision) != nil}),
               let cancel=mount(.cancel,intent:current,revision:store.nextStopRevision),cancel.1() {
                _=await remaining({probe.previewAbsent})
            }
            let restored=same() && store.session==original && probe.previewAbsent
            let remainingSeconds=max(0,clock.now.duration(to:limit).components.seconds)
            let coverStable=window.rootViewController?.presentedViewController===cover &&
                cover.viewIfLoaded?.window===window && !cover.isBeingPresented &&
                !cover.isBeingDismissed && cover.presentedViewController==nil && cover.transitionCoordinator==nil
            bridge.diagnostic("route-station-swap-rejected","stage=\(stage) sameOriginal=\(restored) available=\(store.upcomingStationSwapAvailable) arrivalAbsent=\(store.arrivalSnapshot==nil) exactIntent=\(FocusUpcomingStationSwapIntent(session:store.session)==originalIntent) revisionSame=\(store.nextStopRevision==initialRevision) coverStable=\(coverStable) remainingSeconds=\(remainingSeconds) "+probe.diagnostic)
            if !restored {bridge.fail("actual station swap did not return the original real stop",category:"MultiRouteSmoke")}
            return restored
        }
        // The current proof is a synchronous store property. If it is
        // unavailable even after the genuine first minute, the same
        // unchanged stop cannot acquire one by waiting for native layout.
        guard store.upcomingStationSwapAvailable else {return await recover("actual traversal proof unavailable")}
        guard await remaining({same() && store.session==original && mount(.ask,intent:originalIntent,revision:initialRevision) != nil}),
              let ask=mount(.ask,intent:originalIntent,revision:initialRevision),
              bridge.publish("route-station-swap-mounted"),ask.1(),
              await remaining({same() && store.session==original && mount(.preview,intent:originalIntent,revision:initialRevision) != nil}),
              let preview=mount(.preview,intent:originalIntent,revision:initialRevision),let previewID=preview.0,
              let confirm=mount(.confirm,intent:originalIntent,revision:initialRevision),confirm.0==previewID,
              bridge.publish("route-station-swap-previewed"),confirm.1() else {return await recover("initial preview")}
        let changed=store.session,revisedRevision=store.nextStopRevision
        var exact=original
        guard exact.swapUpcomingStations(ifUnchanged:originalIntent,at:.now),changed==exact,same(),initialRevision != revisedRevision,
              changed.activeRoute?.plan.studyMinutes==[1,3,7],changed.activeRoute?.plan.stationNames==["基础题","总结","错题"],
              changed.deadline==original.deadline,changed.history==original.history,
              !confirm.1(),!store.swapUpcomingStations(originalIntent,expectedRevision:initialRevision),
              let revised=FocusUpcomingStationSwapIntent(session:changed),
              await remaining({same() && store.session==changed && mount(.ask,intent:revised,revision:revisedRevision) != nil}),
              bridge.publish("route-station-swap-changed"),
              let again=mount(.ask,intent:revised,revision:revisedRevision),again.1(),
              await remaining({same() && store.session==changed && mount(.preview,intent:revised,revision:revisedRevision) != nil}),
              let restoredPreview=mount(.preview,intent:revised,revision:revisedRevision),let restoreID=restoredPreview.0,
              restoreID != previewID,let restore=mount(.confirm,intent:revised,revision:revisedRevision),restore.0==restoreID,
              restore.1(),store.session==original,same(),
              !restore.1(),!store.swapUpcomingStations(originalIntent,expectedRevision:initialRevision),
              bridge.publish("route-station-swap-restored"),
              await remaining({same() && store.session==original && probe.previewAbsent &&
                  mount(.ask,intent:originalIntent,revision:store.nextStopRevision) != nil}),
              bridge.publish("route-station-swap-complete") else {return await recover("actual swap or explicit return")}
        return true
    }

    /// After all original three-station edit/early-departure proofs. The
    /// same real active study, shortened prior stop and revised future
    /// plan belong to the actual native readout button and real sheet.
    @MainActor private func verifyActualRemainingRoute(bridge:PureControlsCaptureBridge,originalSleep:SleepTimerState,
                                                      originalAudio:AmbientSound.SleepControlAudioEvidence,
                                                      readyLimit:ContinuousClock.Instant) async->Bool {
        let category="MultiRouteSmoke",readyClock=ContinuousClock()
        @MainActor func untilReady(_ maximum:TimeInterval,_ condition:()->Bool) async->Bool {
            let delta=readyClock.now.duration(to:readyLimit).components
            let remaining=Double(delta.seconds)+Double(delta.attoseconds)/1e18
            guard remaining>0 else {return false}
            return await bridge.wait(seconds:min(maximum,remaining),condition:{readyClock.now<readyLimit && condition()})
        }
        let native=WindowGlanceNativeSmoke.shared,cabin=CabinToneSmoke.shared
        let displayed=store.session,receipt=store.arrivalSnapshot,tasks=store.tasks,goal=store.focusIntention
        let keys=["scene.v1","appearance.trainJourney","appearance.trainSeatPerspective","appearance.rainLighting",
                  "appearance.sceneDim","appearance.photoScenes","appearance.hdScenes","rain.bundledVideo",
                  "rain.useVideo","rain.useBilibili","focus.stillScene","focus.quietWindow"]
        let defaults=UserDefaults.standard
        let settings:[NSObject?]=keys.map{defaults.object(forKey:$0) as? NSObject}
        let sleepRevision=sound.sleepScheduleRevision
        @MainActor func unchanged()->Bool {
            store.session==displayed && store.arrivalSnapshot==receipt && store.tasks==tasks &&
                store.focusIntention==goal && store.session.selectedTaskID==displayed.selectedTaskID &&
                sound.sleepTimer==originalSleep && sound.sleepScheduleRevision==sleepRevision &&
                sound.previewSleepControlAudio()==originalAudio &&
                keys.map{defaults.object(forKey:$0) as? NSObject}==settings &&
                immersive && workspaceKey==FocusWorkspaceMode.focus.rawValue
        }
        @MainActor func realRoot()->UIViewController? {
            guard let scene=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                .first(where:{$0.activationState == .foregroundActive}),
                  scene.effectiveGeometry.interfaceOrientation.isPortrait,
                  let window=scene.windows.first(where:{$0.isKeyWindow}) else {return nil}
            return window.rootViewController
        }
        let evidence=RouteRemainingNativeSmoke.shared
        guard ProcessInfo.processInfo.arguments.contains("--preview-route-ticket"),
              displayed.isRunning,displayed.activeRoute?.segmentIndex==2,
              displayed.activeRoute?.current?.minutes==7,let deadline=displayed.deadline,
              await untilReady(35,{
                  guard let root=realRoot(),let cover=root.presentedViewController else {return false}
                  return cover.presentedViewController==nil && cover.viewIfLoaded?.window != nil &&
                      evidence.canOpen(displayed) && native.normalTimelineOwner != nil && native.musicOwner != nil &&
                      cabin.mounted.map{$0.aperture.portrait}==true && unchanged()
              }),let root=realRoot(),let cover=root.presentedViewController,
              let mounted=cabin.mounted,let clockOwner=native.normalTimelineOwner,let musicOwner=native.musicOwner,
              cabin.captureBaseline(tone:mounted.tone,landscape:false,perspective:mounted.perspective),
              bridge.publish("route-ticket-entry"),evidence.open(displayed) else {
            bridge.fail("actual route ticket 44pt entry, original real portrait cabin/readout or state missing",category:category);return false
        }
        @MainActor func exteriorSame()->Bool {
            native.normalTimelineOwner==clockOwner && native.musicOwner==musicOwner &&
                cabin.matches(tone:mounted.tone,aperture:mounted.aperture,landscape:false,perspective:mounted.perspective)
        }
        @MainActor func matches(_ request:RouteRemainingRequest)->Bool {
            let snapshot=request.snapshot
            guard let expected=FocusRouteRemainingSnapshot(session:displayed,at:snapshot.reference),
                  expected==snapshot,snapshot.matches(current:displayed),
                  snapshot.phase == .running,snapshot.currentIndex==2,
                  snapshot.currentRemaining>0,snapshot.currentRemaining<=420,
                  snapshot.studyRemaining==snapshot.currentRemaining+180,snapshot.stopRemaining==240,
                  snapshot.conditionalArrival==deadline.addingTimeInterval(420),snapshot.legs.count==5,
                  snapshot.legs[1].state == .shortened,snapshot.legs[1].shortenedSeconds==displayed.activeRoute?.actualShortenedStop(at:1),
                  snapshot.legs[2].stationName=="错题",snapshot.legs[2].plannedMinutes==7,
                  snapshot.legs[4].stationName=="总结",snapshot.legs[4].plannedMinutes==3 else {return false}
            return true
        }
        @MainActor func detail()->String {
            let request=evidence.summaryRequest
            let sheet=cover.presentedViewController
            let arithmetic=request.map{matches($0)} ?? false
            return evidence.diagnostics+" arithmetic=\(arithmetic) native=\(sheet?.viewIfLoaded?.window != nil) transition=\(sheet?.transitionCoordinator != nil) coverSame=\(root.presentedViewController===cover) unchanged=\(unchanged()) exteriorSame=\(exteriorSame()) clockSame=\(native.normalTimelineOwner==clockOwner) musicSame=\(native.musicOwner==musicOwner)"
        }
        @MainActor func nativeSheet()->UIViewController? {
            guard root.presentedViewController===cover,let sheet=cover.presentedViewController,
                  sheet.viewIfLoaded?.window != nil,!sheet.isBeingPresented,
                  !sheet.isBeingDismissed,sheet.transitionCoordinator==nil else {return nil}
            return sheet
        }
        guard await untilReady(35,{
            guard let summary=evidence.summaryRequest else {return false}
            return nativeSheet() != nil && matches(summary) && unchanged() && exteriorSame()
        }),let sheet=nativeSheet(),let summary=evidence.summaryRequest,
              bridge.publish("route-ticket-model-native") else {
            bridge.fail("actual remaining ticket native sheet/model missing: "+detail(),category:category);return false
        }
        @MainActor func sheetReady()->Bool {
            guard let request=evidence.mountedSnapshot,request.id==summary.id else {return false}
            return nativeSheet()===sheet && matches(request) && unchanged() && exteriorSame()
        }
        guard await untilReady(25,{sheetReady()}),
              let request=evidence.mountedSnapshot,bridge.publish("route-ticket-ready") else {
            bridge.fail("actual remaining ticket rows or 44pt Close missing: "+detail(),category:category);return false
        }
        guard await bridge.wait(seconds:120,condition:{bridge.received("route-ticket-captured")}),
              sheetReady(),evidence.mountedSnapshot?.id==request.id,bridge.publish("route-ticket-accepted"),
              evidence.close(request) else {
            bridge.fail("actual remaining ticket capture or explicit Close changed state: "+detail(),category:category);return false
        }
        guard await bridge.wait(seconds:25,condition:{
            evidence.absent && root.presentedViewController===cover && cover.presentedViewController==nil &&
                unchanged() && exteriorSame() && evidence.canOpen(displayed)
        }),bridge.publish("route-ticket-restored") else {
            bridge.fail("actual remaining ticket Close did not restore exact original owner/state: "+detail(),category:category);return false
        }
        Logger(subsystem:"com.focushaven.study",category:category)
            .notice("actual revised named remaining route ticket mounted, captured and closed; original focus sleep dual audio and portrait cabin unchanged")
        return true
    }
    #endif

    func run() {
        #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("--standard-video-token"),!flags.didPrepareStandardVideo {
            flags.didPrepareStandardVideo=true
            Task { @MainActor in
                let args=ProcessInfo.processInfo.arguments,category="StandardVideoSmoke"
                guard let index=args.firstIndex(of:"--standard-video-file"),args.indices.contains(index+1),
                      let bridge=PureControlsCaptureBridge(argument:"--standard-video-token",directoryPrefix:"standard-video-") else {return}
                let filename=args[index+1],probe=StandardVideoCaptureSmoke.shared
                guard ["window","snow","ocean","fireplace"].contains(sceneKey),
                      filename==sceneKey+"-live-loop.mp4",
                      await bridge.wait(seconds:60,condition:{
                          immersive && workspaceKey==FocusWorkspaceMode.focus.rawValue && !focusQuiet && !focusStill &&
                              probe.ready(filename:filename) != nil
                      }),let original=probe.ready(filename:filename),bridge.publish("standard-native-ready") else {
                    let defaults=UserDefaults.standard
                    let detail="space=\(workspaceKey) immersive=\(immersive) sceneMatches=\(filename==sceneKey+"-live-loop.mp4") quiet=\(focusQuiet) still=\(focusStill) economy=\(defaults.bool(forKey:"appearance.economyRendering")) photos=\(defaults.bool(forKey:"appearance.photoScenes")) videos=\(defaults.bool(forKey:"appearance.liveSceneVideos")) systemReduceMotion=\(UIAccessibility.isReduceMotionEnabled) lowPower=\(ProcessInfo.processInfo.isLowPowerModeEnabled) thermal=\(ProcessInfo.processInfo.thermalState.rawValue) "+probe.diagnostic(filename:filename)
                    bridge.fail("actual requested standard video first frame not mounted: "+detail,category:category);return
                }
                @MainActor func unchanged()->Bool {
                    immersive && workspaceKey==FocusWorkspaceMode.focus.rawValue && !focusQuiet && !focusStill &&
                        filename==sceneKey+"-live-loop.mp4" && probe.ready(filename:filename)==original
                }
                guard await bridge.wait(seconds:180,condition:{
                    bridge.received("standard-captured") || bridge.received("standard-retry-request")
                }) else {bridge.fail("actual standard video capture not acknowledged",category:category);return}
                if bridge.received("standard-retry-request") {
                    guard unchanged(),bridge.publish("standard-retry-ready"),
                          await bridge.wait(seconds:70,condition:{bridge.received("standard-captured")}) else {
                        bridge.fail("actual standard video lost original native player on host retry",category:category);return
                    }
                }
                guard unchanged(),bridge.publish("standard-complete") else {
                    bridge.fail("actual standard video source or native layer changed during capture",category:category);return
                }
            }
        }
        #endif
        if ProcessInfo.processInfo.arguments.contains("--preview-local-movie-fit"),!flags.didPrepareLocalMovieFit {
            flags.didPrepareLocalMovieFit=true
            workspaceKey=FocusWorkspaceMode.focus.rawValue
            immersive=false
            sceneKey=AmbientScene.rain.rawValue
            focusQuiet=false;focusStill=false
            Task { @MainActor in
                let log=Logger(subsystem:"com.focushaven.study",category:"LocalMovieSmoke")
                #if targetEnvironment(simulator)
                let launchTrace=PureControlsCaptureBridge(argument:"--local-movie-token",directoryPrefix:"local-movie-")
                #endif
                @MainActor func trace(_ phase:String,_ detail:String) {
                    log.notice("local movie native progress \(phase,privacy:.public): \(detail,privacy:.public)")
                    #if targetEnvironment(simulator)
                    launchTrace?.diagnostic(phase,detail)
                    #endif
                }
                trace("local-launch-entered","actual existing fixture launched")
                var activeWindow: UIWindowScene?
                for _ in 0..<40 {
                    guard !Task.isCancelled else {return}
                    if let window=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                        .first(where:{$0.activationState == .foregroundActive}) {
                        activeWindow=window;break
                    }
                    do {try await Task.sleep(for:.milliseconds(250))} catch {return}
                }
                guard let activeWindow else {log.error("local movie fixture could not find active window");return}
                activeWindow.windows.first(where:{$0.isKeyWindow})?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
                activeWindow.requestGeometryUpdate(.iOS(interfaceOrientations:.portrait)) { error in
                    log.error("local movie portrait geometry request denied: \(error.localizedDescription,privacy:.public)")
                }
                // Already bundled, verified licensed, completely silent
                // landscape footage. Exercise the same real import path;
                // the test adds no media or app resource and fetches nothing.
                guard let source=Bundle.main.url(forResource:"rain-live-loop",withExtension:"mp4") else {
                    log.error("local movie fixture source unavailable");return
                }
                do {
                    // Only this fixture-generated app copy is ever explicitly
                    // retired by the following checks. Do not delete any prior
                    // selection from another launch or any bundled original.
                    trace("local-first-copy-start","existing bundled silent fixture")
                    let previousFixture=try await RainVideoStorage.prepareMovie(from:source)
                    guard !Task.isCancelled,RainVideoStorage.url(for:previousFixture) != nil else {
                        try? RainVideoStorage.fileStore().removeOwnedCopy(previousFixture)
                        return
                    }
                    trace("local-first-copy-ready","actual verified owned copy exists")
                    rainVideoFilename=previousFixture
                    store.resetTimer()
                    store.setMode(.countdown)
                    store.configure(focus:25,rest:5,countdown:25)
                    store.toggleTimer()
                    trace("local-mixer-setup","actual focusRunning=\(store.session.isRunning)")
                    guard sound.prepareMixerPreview(scene:scene) else {
                        log.error("local movie fixture distinct sound sources unavailable");return
                    }
                    trace("local-mixer-prepared","actual existing mixer setup returned")
                    sound.volume=0.36;sound.blendFraction=0.35
                    sound.startSleepTimer(minutes:30,scene:scene)
                    let focusBefore=store.session,sleepBefore=sound.sleepTimer
                    let requestedBefore=sound.hasPlaybackRequest,playingBefore=sound.isPlaying
                    trace("local-audio-wait","focus=\(focusBefore.isRunning) sleep=\(sleepBefore.isActive) request=\(requestedBefore) playing=\(playingBefore)")
                    var mountedAudio=sound.previewSleepControlAudio()
                    for _ in 0..<20 {
                        guard mountedAudio==nil else {break}
                        do {try await Task.sleep(for:.milliseconds(100))} catch {return}
                        mountedAudio=sound.previewSleepControlAudio()
                    }
                    guard focusBefore.isRunning,sleepBefore.isActive,requestedBefore,playingBefore,
                          store.session==focusBefore,sound.sleepTimer==sleepBefore,
                          let audioBefore=mountedAudio else {
                        log.error("local movie fixture independent timers or actual two sound players not active");return
                    }
                    trace("local-audio-ready","actual dual AV and both original clocks")
                    let files=try RainVideoStorage.fileStore()
                    let beforeNames=Set(try FileManager.default.contentsOfDirectory(atPath:files.directory.path))
                    let invalid=FileManager.default.temporaryDirectory.appendingPathComponent("focushaven-invalid-"+UUID().uuidString+".mp4")
                    try Data([0,1,2,3]).write(to:invalid)
                    defer { try? FileManager.default.removeItem(at:invalid) }
                    let coordinator=RainVideoFileCoordinator.shared
                    var rejectedCommit=false
                    trace("local-invalid-copy-start","actual invalid owned-copy rejection")
                    do {
                        _=try await coordinator.replace(from:invalid,expected:previousFixture,removeConfirmed:true,
                                                        authorized:{_ in true}) { _ in
                            rejectedCommit=true
                        }
                        log.error("invalid copied movie unexpectedly accepted");return
                    } catch {}
                    let afterFailure=Set(try FileManager.default.contentsOfDirectory(atPath:files.directory.path))
                    guard !rejectedCommit,beforeNames == afterFailure,
                          rainVideoFilename == previousFixture,
                          RainVideoStorage.url(for:previousFixture) != nil,
                          store.session == focusBefore,sound.sleepTimer == sleepBefore,
                          sound.hasPlaybackRequest == requestedBefore,sound.isPlaying == playingBefore else {
                        log.error("failed actual local movie replacement changed selection files or independent state");return
                    }
                    trace("local-invalid-copy-rejected","actual previous files and state preserved")
                    trace("local-stale-copy-start","actual stale selected pointer rejection")
                    do {
                        _=try await coordinator.replace(from:source,expected:"",removeConfirmed:true,
                                                        authorized:{_ in true}) { _ in
                            rejectedCommit=true
                        }
                        log.error("stale local movie fixture expected pointer unexpectedly accepted");return
                    } catch {}
                    guard !rejectedCommit,rainVideoFilename == previousFixture,
                          RainVideoStorage.url(for:previousFixture) != nil else {
                        log.error("stale confirmed local movie operation changed active copy");return
                    }
                    // A genuinely verified new App copy reaches the final
                    // authorized callback. Revoke that selection after an
                    // actual shared framing change, then restore the old
                    // preference. The earlier intent still cannot commit.
                    trace("local-stale-copy-rejected","actual prior owned selection retained")
                    let originalSelection=LocalMovieSelectionSnapshot.capture()
                    guard originalSelection.filename==previousFixture else {
                        log.error("local movie fixture shared selection not current");return
                    }
                    var stale=LocalMovieImportIntent(snapshot:originalSelection,replacing:true)
                    let staleID=stale.id
                    guard stale.confirm(id:staleID,current:originalSelection,eligible:true),
                          stale.beginCopy(id:staleID,current:originalSelection,eligible:true) else {return}
                    coordinator.claimImportIntent(staleID)
                    var revokedCandidate:String?
                    var actualRevocation=false
                    trace("local-revocation-copy-start","real verified copy then revocation")
                    do {
                        _=try await coordinator.replace(from:source,expected:previousFixture,removeConfirmed:stale.removeConfirmed,
                            authorized:{candidate in
                                if let candidate {
                                    guard RainVideoStorage.url(for:candidate) != nil,
                                          candidate != previousFixture else {return false}
                                    revokedCandidate=candidate
                                    localMoviePresentationKey=originalSelection.framing==LocalMoviePresentation.fill.rawValue ?
                                        LocalMoviePresentation.complete.rawValue:LocalMoviePresentation.fill.rawValue
                                    let changed=LocalMovieSelectionSnapshot.capture()
                                    guard !stale.reconcile(activeID:coordinator.currentImportIntentID,current:changed,eligible:true) else {
                                        localMoviePresentationKey=originalSelection.framing
                                        return false
                                    }
                                    coordinator.releaseImportIntent(staleID)
                                    localMoviePresentationKey=originalSelection.framing
                                    let restored=LocalMovieSelectionSnapshot.capture()
                                    actualRevocation=restored==originalSelection &&
                                        !stale.permits(id:staleID,phase:.copy,current:restored,eligible:true) &&
                                        coordinator.currentImportIntentID != staleID
                                }
                                return coordinator.currentImportIntentID==staleID &&
                                    stale.permits(id:staleID,phase:.copy,current:.capture(),eligible:true)
                            }) { _ in rejectedCommit=true }
                        log.error("revoked verified local movie unexpectedly selected");return
                    } catch is CancellationError {} catch {
                        log.error("local movie candidate failed before actual revocation");return
                    }
                    let afterRevocation=Set(try FileManager.default.contentsOfDirectory(atPath:files.directory.path))
                    guard !rejectedCommit,actualRevocation,let revokedCandidate,
                          RainVideoStorage.url(for:revokedCandidate)==nil,beforeNames==afterRevocation,
                          RainVideoStorage.url(for:previousFixture) != nil,FileManager.default.fileExists(atPath:source.path),
                          LocalMovieSelectionSnapshot.capture()==originalSelection,store.session==focusBefore,
                          sound.sleepTimer==sleepBefore,sound.previewSleepControlAudio()==audioBefore else {
                        log.error("revoked verified copy changed prior files selection or actual independent state");return
                    }
                    trace("local-revocation-copy-rejected","actual revoked uncommitted copy removed with original state")
                    log.notice("actual verified local candidate revoked after shared choice changed then restored; only uncommitted copy removed")
                    log.notice("revoked local import kept exact shared selection focus sleep and both original sound players")

                    var accepted=LocalMovieImportIntent(snapshot:originalSelection,replacing:true)
                    let acceptedID=accepted.id
                    guard accepted.confirm(id:acceptedID,current:originalSelection,eligible:true),
                          accepted.beginCopy(id:acceptedID,current:originalSelection,eligible:true) else {return}
                    coordinator.claimImportIntent(acceptedID)
                    let probe=LocalMovieGeometrySmoke.shared
                    trace("local-accepted-copy-start","actual explicit replacement begins")
                    let warning=try await coordinator.replace(from:source,expected:previousFixture,removeConfirmed:accepted.removeConfirmed,
                        authorized:{_ in coordinator.currentImportIntentID==acceptedID &&
                            accepted.permits(id:acceptedID,phase:.copy,current:.capture(),eligible:true)}) { name in
                        coordinator.releaseImportIntent(acceptedID)
                        probe.begin(filename:name)
                        LocalMovieStillSmoke.shared.begin(filename:name)
                        rainVideoFilename=name
                        localMoviePresentationKey=LocalMoviePresentation.complete.rawValue
                        useBilibili=false
                        useRainVideo=true
                    }
                    let filename=rainVideoFilename
                    guard warning == nil,filename != previousFixture,
                          RainVideoStorage.url(for:filename) != nil,
                          RainVideoStorage.url(for:previousFixture) == nil,
                          FileManager.default.fileExists(atPath:source.path),
                          store.session == focusBefore,sound.sleepTimer == sleepBefore,
                          sound.hasPlaybackRequest == requestedBefore,sound.isPlaying == playingBefore,
                          sound.previewSleepControlAudio()==audioBefore else {
                        log.error("actual local movie commit or explicit old fixture removal failed");return
                    }
                    trace("local-accepted-copy-ready","actual verified replacement committed; awaiting real native frame")
                    log.notice("actual local movie transaction kept old copy on failure and stale intent then committed verified replacement")
                    guard await probe.wait(for:1) else {log.error("actual complete local movie frame not verified");return}
                    localMoviePresentationKey=LocalMoviePresentation.fill.rawValue
                    guard await probe.wait(for:2) else {log.error("actual local fill or player identity not verified");return}
                    localMoviePresentationKey=LocalMoviePresentation.complete.rawValue
                    guard await probe.wait(for:3) else {log.error("actual complete frame restoration not verified");return}
                    guard store.session == focusBefore,sound.sleepTimer == sleepBefore,
                          sound.hasPlaybackRequest == requestedBefore,sound.isPlaying == playingBefore,
                          rainVideoFilename == filename,useRainVideo,!useBilibili,
                          localMoviePresentationKey == LocalMoviePresentation.complete.rawValue,
                          sound.previewSleepControlAudio()==audioBefore else {
                        log.error("local frame change mutated independent state");return
                    }
                    trace("local-framing-cycle-ready","actual complete fill and restore same state")
                    log.notice("actual local movie framing cycle kept focus sleep and audio unchanged")
                    guard await waitForLocalMovieFitCapture() else {
                        log.error("host did not capture actual complete local movie frame");return
                    }
                    localMoviePresentationKey=LocalMoviePresentation.cabinComplete.rawValue
                    guard await probe.wait(for:4) else {log.error("actual cabin complete frame or player identity not verified");return}
                    localMoviePresentationKey=LocalMoviePresentation.cabinFill.rawValue
                    guard await probe.wait(for:5) else {log.error("actual cabin fill frame or player identity not verified");return}
                    localMoviePresentationKey=LocalMoviePresentation.cabinComplete.rawValue
                    guard await probe.wait(for:6) else {log.error("actual cabin restored fit or player identity not verified");return}
                    guard store.session == focusBefore,sound.sleepTimer == sleepBefore,
                          sound.hasPlaybackRequest == requestedBefore,sound.isPlaying == playingBefore,
                          rainVideoFilename == filename,useRainVideo,!useBilibili,
                          localMoviePresentationKey == LocalMoviePresentation.cabinComplete.rawValue,
                          sound.previewSleepControlAudio()==audioBefore else {
                        log.error("local cabin frame change mutated independent state");return
                    }
                    log.notice("actual local movie cabin cycle kept focus sleep and audio unchanged")
                    #if targetEnvironment(simulator)
                    guard let bridge=PureControlsCaptureBridge(argument:"--local-movie-token",directoryPrefix:"local-movie-"),
                          await bridge.wait(seconds:100,condition:{bridge.received("local-cabin-captured")}),
                          let selectedURL=RainVideoStorage.url(for:filename) else {return}
                    let stillProbe=LocalMovieStillSmoke.shared
                    let otherStill=UserDefaults.standard.bool(forKey:"sleep.stillScene")
                    let otherQuiet=UserDefaults.standard.bool(forKey:"sleep.quietWindow")
                    @MainActor func unchanged()->Bool {
                        store.session==focusBefore && sound.sleepTimer==sleepBefore &&
                            sound.previewSleepControlAudio()==audioBefore &&
                            workspaceKey==FocusWorkspaceMode.focus.rawValue && sceneKey==AmbientScene.rain.rawValue &&
                            rainVideoFilename==filename && useRainVideo && !useBilibili &&
                            RainVideoStorage.url(for:filename)==selectedURL &&
                            UserDefaults.standard.bool(forKey:"sleep.stillScene")==otherStill &&
                            UserDefaults.standard.bool(forKey:"sleep.quietWindow")==otherQuiet
                    }
                    let launchPreferences=UserDefaults.standard.volatileDomain(forName:UserDefaults.argumentDomain)
                    guard stillProbe.rememberDynamic(),unchanged(),!focusStill,!focusQuiet,
                          launchPreferences["focus.quietWindow"]==nil,launchPreferences["focus.stillScene"]==nil,
                          !UserDefaults.standard.bool(forKey:"focus.quietWindow"),
                          !UserDefaults.standard.bool(forKey:"focus.stillScene") else {
                        bridge.fail("actual original native local cabin player missing after original capture",category:"LocalMovieSmoke");return
                    }
                    let inspection=LocalMovieInspectionSmoke.shared
                    let inspectedSelection=LocalMovieSelectionSnapshot.capture()
                    let originalTask=store.selectedTask,originalTasks=store.tasks
                    let originalGoal=store.focusIntention,originalArrival=store.arrivalSnapshot
                    let revision=sound.sleepScheduleRevision
                    @MainActor func inspectionUnchanged()->Bool {
                        unchanged() && LocalMovieSelectionSnapshot.capture()==inspectedSelection &&
                            store.selectedTask==originalTask && store.tasks==originalTasks &&
                            store.focusIntention==originalGoal && store.arrivalSnapshot==originalArrival &&
                            sound.sleepScheduleRevision==revision && sound.hasPlaybackRequest==requestedBefore &&
                            sound.isPlaying==playingBefore && FileManager.default.fileExists(atPath:source.path)
                    }
                    openAmbience()
                    guard await bridge.wait(seconds:30,condition:{
                        inspection.entryReady && WindowSourceStatusSmoke.shared.matches(.local,animatedPhoto:false,titleIncludes:"已选 · 本地影片")
                    }),inspectionUnchanged(),bridge.publish("local-source-status"),
                          inspection.open(),await bridge.wait(seconds:35,condition:{inspection.actualDetail != nil}),
                          let detail=inspection.actualDetail,detail.format.orientation == .landscape,
                          stillProbe.inspectionMatches(detail.format),inspectionUnchanged(),
                          detail.geometry==LocalMovieInspectionGeometry(format:detail.format,width:9,height:16),
                          bridge.publish("local-inspection-ready"),
                          await bridge.wait(seconds:100,condition:{bridge.received("local-inspection-captured")}),
                          inspection.actualDetail?.format==detail.format,stillProbe.inspectionMatches(detail.format),
                          inspectionUnchanged(),bridge.publish("local-inspection-accepted") else {
                        bridge.fail("actual original movie inspection, source geometry, native diagrams or original playback missing",category:"LocalMovieSmoke");return
                    }
                    detail.close()
                    guard await bridge.wait(seconds:25,condition:{inspection.absent && inspection.entryReady}),
                          !detail.allowed(),inspectionUnchanged(),stillProbe.inspectionMatches(detail.format),
                          inspection.open(),await bridge.wait(seconds:35,condition:{inspection.actualDetail != nil}),
                          let staleDetail=inspection.actualDetail,staleDetail.format==detail.format,
                          !detail.allowed() else {
                        bridge.fail("actual inspection Close or new exact native ticket failed",category:"LocalMovieSmoke");return
                    }
                    // An intervening real framing choice revokes even a
                    // loaded inspection. Changing back cannot revive it.
                    localMoviePresentationKey=LocalMoviePresentation.cabinFill.rawValue
                    guard await bridge.wait(seconds:25,condition:{inspection.absent && !staleDetail.allowed()}) else {
                        bridge.fail("actual changed framing did not revoke stale inspection",category:"LocalMovieSmoke");return
                    }
                    localMoviePresentationKey=inspectedSelection.framing
                    closeAmbience()
                    guard await bridge.wait(seconds:35,condition:{
                        inspection.absent && !inspection.entryReady && stillProbe.inspectionMatches(detail.format)
                    }),!staleDetail.allowed(),!detail.allowed(),inspectionUnchanged(),
                          bridge.publish("local-inspection-revoked"),bridge.publish("local-inspection-complete") else {
                        bridge.fail("actual restored local movie or stale inspection rejection lost independent state",category:"LocalMovieSmoke");return
                    }
                    let selection=WindowSceneSelection.binding(quiet:$focusQuiet,still:$focusStill)
                    selection.wrappedValue = .still
                    guard await bridge.wait(seconds:35,condition:{stillProbe.stillReady(.cabinComplete)}),
                          stillProbe.rememberStill(),focusStill,!focusQuiet,unchanged(),
                          bridge.publish("local-still-fit-verified") else {
                        bridge.fail("real selected local movie static frame or native complete window not ready",category:"LocalMovieSmoke");return
                    }
                    log.notice("actual local movie own static frame kept original oriented source and complete cabin; video player released")
                    localMoviePresentationKey=LocalMoviePresentation.cabinFill.rawValue
                    guard await bridge.wait(seconds:15,condition:{stillProbe.stillReady(.cabinFill,sameFrame:true)}),
                          unchanged(),bridge.publish("local-still-ready"),
                          await bridge.wait(seconds:120,condition:{bridge.received("local-still-captured")}),
                          stillProbe.stillReady(.cabinFill,sameFrame:true),focusStill,!focusQuiet,unchanged() else {
                        bridge.fail("actual static cabin fill or verified still pair acknowledgment failed",category:"LocalMovieSmoke");return
                    }
                    log.notice("actual native static local frame reused its original pixels for cabin fill and verified two unchanged backgrounds")
                    selection.wrappedValue = .quiet
                    guard await bridge.wait(seconds:25,condition:{stillProbe.blackReady}),focusQuiet,focusStill,unchanged(),
                          UserDefaults.standard.bool(forKey:"focus.quietWindow"),
                          UserDefaults.standard.bool(forKey:"focus.stillScene"),
                          bridge.publish("local-still-quiet-verified") else {
                        let defaultsQuiet=UserDefaults.standard.bool(forKey:"focus.quietWindow")
                        let defaultsStill=UserDefaults.standard.bool(forKey:"focus.stillScene")
                        let details="\(stillProbe.diagnostics) quiet=\(focusQuiet) still=\(focusStill) defaultsQuiet=\(defaultsQuiet) defaultsStill=\(defaultsStill) unchanged=\(unchanged()) focusSame=\(store.session==focusBefore) sleepSame=\(sound.sleepTimer==sleepBefore) audioSame=\(sound.previewSleepControlAudio()==audioBefore)"
                        bridge.fail("actual quiet window did not remove local static image and video: "+details,category:"LocalMovieSmoke");return
                    }
                    log.notice("actual quiet window removed own still image and video while preserving old local choice and independent states")
                    localMoviePresentationKey=LocalMoviePresentation.cabinComplete.rawValue
                    selection.wrappedValue = .dynamic
                    guard await bridge.wait(seconds:35,condition:{stillProbe.restoredDynamicReady}),
                          !focusStill,!focusQuiet,unchanged(),bridge.publish("local-still-complete") else {
                        bridge.fail("actual same authorized local movie dynamic restoration failed: "+stillProbe.diagnostics,category:"LocalMovieSmoke");return
                    }
                    log.notice("actual own local static-to-dynamic restoration kept exact focus sleep and both sound players and original local copy")
                    #endif
                } catch {log.error("local movie fixture import failed")}
            }
        }
        if ProcessInfo.processInfo.arguments.contains("--preview-reset-protection"),!flags.didPrepareResetProtection {
            flags.didPrepareResetProtection=true
            workspaceKey=FocusWorkspaceMode.focus.rawValue
            immersive=false
            Task { @MainActor in
                await Task.yield()
                guard !Task.isCancelled,workspaceKey == FocusWorkspaceMode.focus.rawValue,!immersive else {return}
                let log=Logger(subsystem:"com.focushaven.study",category:"ResetProtectionSmoke")
                let sleepBefore=sound.sleepTimer
                let playbackBefore=sound.hasPlaybackRequest
                let sceneBefore=sceneKey
                store.setMode(.countdown)
                store.configure(focus:25,rest:5,countdown:25)
                store.toggleTimer()
                let before=store.session
                let request=FocusResetIntent(session:before)
                guard before.isRunning,before.deadline != nil,request.protection == .interval,
                      !store.resetTimer(ifUnchanged:request,confirmed:false),store.session == before,
                      sound.sleepTimer == sleepBefore,sound.hasPlaybackRequest == playbackBefore,sceneKey == sceneBefore else {
                    log.error("reset fixture changed real protected session or audio");return
                }
                flags.resetProtectionDeadline=before.deadline
                log.notice("real countdown started and unconfirmed reset rejected; sleep audio scene unchanged")
            }
        }
        if ProcessInfo.processInfo.arguments.contains("--preview-night-timeline"),!flags.didOpenNightTimeline {
            flags.didOpenNightTimeline=true
            workspaceKey=FocusWorkspaceMode.sleep.rawValue
            immersive=false
            Task { @MainActor in
                await Task.yield()
                let log=Logger(subsystem:"com.focushaven.study",category:"SleepTimelineSmoke")
                guard !Task.isCancelled,workspaceKey == FocusWorkspaceMode.sleep.rawValue,!immersive,
                      !sound.sleepTimer.isActive,sound.sleepNightWindowMinutes == 5,sound.sleepFadeSeconds == 30 else {
                    log.error("night timeline fixture preconditions not met");return
                }
                // The original five-boundary fixture uses real mutable visual
                // preferences, not argument-domain values that cannot be edited.
                UserDefaults.standard.set(0.24,forKey:"appearance.sleepDim")
                UserDefaults.standard.set(0.78,forKey:"sleep.dimFinal")
                UserDefaults.standard.set(true,forKey:"sleep.autoDim")
                UserDefaults.standard.set(10,forKey:"sleep.dimLead")
                // A real, long study leg is stable throughout this short test;
                // the night choices must not change even a running focus session.
                store.setMode(.countdown)
                store.configure(focus:25,rest:5,countdown:25)
                store.toggleTimer()
                let focusBefore=store.session
                let sceneBefore=sceneKey
                let manualSleepBefore=sleepQuiet
                let manualFocusBefore=focusQuiet
                guard focusBefore.isRunning,focusBefore.duration == 1500,
                      sound.prepareMixerPreview(scene:scene) else {
                    log.error("night control fixture could not establish real independent focus and distinct sound");return
                }
                // Reuse this real night case for the new concrete local
                // cutoff. Pick an actual minute roughly 15–16 minutes away;
                // the simulated sleep timer itself still uses the real clock.
                let idleBefore=sound.sleepTimer
                let rejectedDraft=SleepExactCutoffDraft(revision:sound.sleepScheduleRevision,selected:Date.now.addingTimeInterval(-60))
                guard !sound.startSleepTimer(exact:rejectedDraft,scene:scene),sound.sleepTimer == idleBefore,
                      !sound.hasPlaybackRequest,store.session == focusBefore else {
                    log.error("past exact sleep draft started audio or changed state");return
                }

                // The same actual audio control is used for a relative
                // menu/primary-button start. Verify its true new absolute
                // cutoff, then refuse both old and active fresh menu drafts.
                let relative=SleepRelativeStartDraft(revision:sound.sleepScheduleRevision,minutes:20)
                let relativeRequest=Date.now
                guard sound.startSleepTimer(relative:relative,scene:scene),
                      let relativeDeadline=sound.sleepTimer.deadline,
                      sound.sleepTimer.duration == 1200,
                      relativeDeadline >= relativeRequest.addingTimeInterval(1200),
                      relativeDeadline <= Date.now.addingTimeInterval(1200),
                      store.session == focusBefore,sceneKey == sceneBefore else {
                    log.error("relative sleep start failed actual explicit cutoff");return
                }
                let relativeCutoffRevision=sound.sleepScheduleRevision
                do {try await Task.sleep(for:.milliseconds(1000))} catch {return}
                let relativeState=sound.sleepTimer
                let freshActiveRelative=SleepRelativeStartDraft(revision:sound.sleepScheduleRevision,minutes:45)
                guard let relativeAudio=sound.previewSleepControlAudio(),
                      !sound.startSleepTimer(relative:relative,scene:scene),
                      !sound.startSleepTimer(relative:freshActiveRelative,scene:scene),
                      sound.sleepTimer == relativeState,sound.previewSleepControlAudio() == relativeAudio,
                      SleepControlActions.cancelOnly(sound,deadline:relativeDeadline,revision:relativeCutoffRevision),
                      !sound.sleepTimer.isActive,
                      !sound.startSleepTimer(relative:freshActiveRelative,scene:scene),
                      sound.previewSleepControlAudio() == relativeAudio,
                      store.session == focusBefore,sceneKey == sceneBefore else {
                    log.error("stale or active relative start changed real timer or audio");return
                }
                guard SleepControlActions.stopNow(sound,intent:sound.playbackControlIntent),
                      sound.previewSleepControlStopped(),store.session == focusBefore else {
                    log.error("relative fixture did not return to original silent preparation");return
                }
                log.notice("relative start actual cutoff and active stale rejection preserved independent timers and audio")

                let requestTime=Date.now
                guard let chosen=Calendar.current.dateInterval(of:.minute,for:requestTime.addingTimeInterval(16*60))?.start else {
                    log.error("exact sleep fixture could not create local minute");return
                }
                let draft=SleepExactCutoffDraft(revision:sound.sleepScheduleRevision,selected:chosen)
                guard sound.startSleepTimer(exact:draft,scene:scene),
                      let deadline=sound.sleepTimer.deadline,deadline == chosen,
                      sound.sleepTimer.duration>=899,sound.sleepTimer.duration<=960,
                      deadline.addingTimeInterval(-sound.sleepTimer.duration)>=requestTime,
                      sound.isPlaying,store.session == focusBefore,sceneKey == sceneBefore else {
                    log.error("night timeline failed to start exact real sleep with independent focus");return
                }
                let actualSleep=sound.sleepTimer
                let freshButActive=SleepExactCutoffDraft(revision:sound.sleepScheduleRevision,selected:chosen.addingTimeInterval(60))
                guard !sound.startSleepTimer(exact:draft,scene:scene),
                      !sound.startSleepTimer(exact:freshButActive,scene:scene),sound.sleepTimer == actualSleep,
                      sound.isPlaying,store.session == focusBefore,sceneKey == sceneBefore else {
                    log.error("stale or active exact draft replaced the actual night schedule");return
                }
                log.notice("exact local sleep cutoff committed without rounding or replacing active timer")
                #if targetEnvironment(simulator)
                guard let dimBridge=PureControlsCaptureBridge(argument:"--night-controls-token",directoryPrefix:"night-controls-"),
                      let originalAudio=sound.previewSleepControlAudio() else {
                    log.error("actual night main clock phase fixture missing");return
                }
                let originalRevision=sound.sleepScheduleRevision
                guard await SleepEffectiveDimmingSmoke.shared.verifyMainClockPhases(sound:sound,bridge:dimBridge,unchanged:{
                    store.session==focusBefore && sound.sleepTimer==actualSleep &&
                        sound.sleepScheduleRevision==originalRevision && sound.previewSleepControlAudio()==originalAudio &&
                        sceneKey==sceneBefore && sleepQuiet==manualSleepBefore && focusQuiet==manualFocusBefore
                }) else {return}
                #endif
                openNight()
                guard sound.sleepTimer.deadline == deadline,sound.isPlaying,store.session == focusBefore,sceneKey == sceneBefore else {
                    log.error("night settings unexpectedly changed timer or playback");return
                }
                log.notice("night utility opened with real sleep while focus and scene unchanged")
                // The mounted settings fixture will receive the host's real
                // capture acknowledgement, cancel only, then stop explicitly.
                // Verify independent focus / visual selection throughout the
                // extra same-PID dim capture and after both original actions.
                // This is a finite DEBUG-only allowance for the actual capture.
                for _ in 0..<1200 {
                    guard !Task.isCancelled else {return}
                    guard store.session==focusBefore,sceneKey==sceneBefore,
                          sleepQuiet==manualSleepBefore,focusQuiet==manualFocusBefore else {
                        log.error("night active visual choice changed independent focus scene or quiet");return
                    }
                    if !sound.sleepTimer.isActive && !sound.hasPlaybackRequest {
                        if sound.sleepCompletedAt == nil,store.session == focusBefore,sceneKey == sceneBefore,
                           sleepQuiet == manualSleepBefore,focusQuiet == manualFocusBefore {
                            log.notice("night controls retained independent running focus and manual quiet preferences")
                            // After both original explicit actions and all
                            // original images, prove the common actual
                            // safety-stop operation and visible explanation.
                            // Causes are fixture inputs, not hardware events.
                            guard await sound.validateSafetyStopPreview(scene:scene),store.session==focusBefore,
                                  sceneKey==sceneBefore,sleepQuiet==manualSleepBefore,focusQuiet==manualFocusBefore,
                                  !sound.sleepTimer.isActive,!sound.hasPlaybackRequest,sound.sleepCompletedAt==nil else {
                                log.error("safety-stop feedback fixture changed independent focus, scene or original quiet choice");return
                            }
                            log.notice("safety-stop fixture finished with independent focus scene and manual quiet unchanged")
                        } else {log.error("night controls changed focus, scene, quiet or completion state")}
                        return
                    }
                    try? await Task.sleep(for:.milliseconds(250))
                }
                log.error("night controls choices not observed within the fixture")
            }
        }
        let rainLandscape=ProcessInfo.processInfo.arguments.contains("--preview-rain-landscape")
        let rainPortrait=ProcessInfo.processInfo.arguments.contains("--preview-rain-portrait")
        if (rainLandscape || rainPortrait),!flags.didRequestRainOrientation {
            flags.didRequestRainOrientation=true
            Task { @MainActor in
                let log=Logger(subsystem:"com.focushaven.study",category:"RainOrientationSmoke")
                if ProcessInfo.processInfo.arguments.contains("--standalone-rain-portrait-token") ||
                    ProcessInfo.processInfo.arguments.contains("--rain-landscape-token") {
                    // This existing ordinary fixture must never inherit
                    // a previous test's static/quiet choice or cover.
                    workspaceKey=FocusWorkspaceMode.focus.rawValue;immersive=false
                    focusQuiet=false;focusStill=false
                }
                if ProcessInfo.processInfo.arguments.contains("--preview-train-window") {
                    workspaceKey=FocusWorkspaceMode.focus.rawValue;immersive=false
                    focusQuiet=false
                    focusStill=false
                    #if targetEnvironment(simulator)
                    if ProcessInfo.processInfo.arguments.contains("--cabin-tone-token") {
                        // Establish a familiar actual theme and truly
                        // independent dual natural players before the old
                        // original route/decode/geometry screenshot.
                        UserDefaults.standard.set("overcast",forKey:"appearance.rainLighting")
                        UserDefaults.standard.set(0.05,forKey:"appearance.sceneDim")
                        UserDefaults.standard.set(TrainSeatPerspective.rightSeat.rawValue,forKey:"appearance.trainSeatPerspective")
                        guard sound.prepareMixerPreview(scene:scene) else {
                            log.error("cabin tone real independent audio fixture setup failed");return
                        }
                        sound.startSleepTimer(minutes:30,scene:scene)
                        guard sound.sleepTimer.isActive,sound.isPlaying else {
                            log.error("cabin tone actual independent sleep missing");return
                        }
                    }
                    #endif
                    let audio=sound.hasPlaybackRequest,sleep=sound.sleepTimer.deadline
                    let now=Date.now
                    // A representative in-progress route in DEBUG. The real
                    // deadline and rail proportions still come from FocusSession.
                    store.resetTimer()
                    guard let route=FocusRoutePlan(goal:"雨夜学习旅途",studyMinutes:[25,20,15],stopMinutes:5),
                          store.startRoute(route,at:now.addingTimeInterval(-6*60)),
                          store.session.isRunning,store.session.activeRoute?.segmentIndex == 0,
                          let deadline=store.session.deadline,deadline>now,
                          sound.hasPlaybackRequest == audio,sound.sleepTimer.deadline == sleep else {
                        log.error("train fixture real route or independent audio invalid");return
                    }
                    log.notice("train fixture real running multi-station route; independent audio and sleep unchanged")
                    RainLandscapeReceipt.publish("landscape-train-route")
                }
                for _ in 0..<40 {
                    guard !Task.isCancelled else {return}
                    if let windowScene=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                        .first(where:{$0.activationState == .foregroundActive}) {
                        windowScene.windows.first(where:{$0.isKeyWindow})?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
                        windowScene.requestGeometryUpdate(.iOS(interfaceOrientations:rainLandscape ? .landscape:.portrait)) { error in
                            log.error("rain geometry request denied: \(error.localizedDescription,privacy:.public)")
                        }
                        if rainPortrait,ProcessInfo.processInfo.arguments.contains("--still-scene-token") {
                            await verifyStillSceneAfterDynamicCapture()
                        }
                        #if targetEnvironment(simulator)
                        if ProcessInfo.processInfo.arguments.contains("--rain-landscape-token") {
                            guard await verifyActualRainLandscape() else {return}
                        }
                        if ProcessInfo.processInfo.arguments.contains("--standalone-rain-portrait-token") {
                            await verifyElapsedPerspectiveAfterPortrait()
                        }
                        if ProcessInfo.processInfo.arguments.contains("--cabin-tone-token") {
                            await verifyCabinLightingAfterCapture(landscape:rainLandscape)
                        }
                        #endif
                        return
                    }
                    try? await Task.sleep(for:.milliseconds(250))
                }
                log.error("rain orientation fixture could not find an active window scene")
            }
        }
        if ProcessInfo.processInfo.arguments.contains("--preview-mixer"),!flags.didOpenMixerUtility {
            flags.didOpenMixerUtility=true
            workspaceKey=FocusWorkspaceMode.focus.rawValue
            immersive=false
            Task { @MainActor in
                await Task.yield()
                guard !Task.isCancelled,workspaceKey == FocusWorkspaceMode.focus.rawValue,!immersive else {return}
                openAmbience()
                Logger(subsystem:"com.focushaven.study",category:"MixerSmoke").notice("mixer ambience utility requested")
            }
        }
        // Launch-only fixture intent must not reopen a cover when the real
        // dashboard comes back from a user-visible dismissal.
        if !flags.didApplyInitialWorkspacePreview {
            flags.didApplyInitialWorkspacePreview=true
            if showPlannerInPreview {openPlanner()}
            if ProcessInfo.processInfo.arguments.contains("--preview-sleep-workspace") {
                #if targetEnvironment(simulator)
                if let bridge=PureControlsCaptureBridge(argument:"--sleep-preparation-token",directoryPrefix:"sleep-preparation-") {
                    // Real independent long focus, no fabricated time or
                    // audio. The ready sleep screen must not affect it.
                    store.resetTimer();store.setMode(.countdown)
                    store.configure(focus:25,rest:5,countdown:25);store.toggleTimer()
                    let focusBefore=store.session,sleepBefore=sound.sleepTimer
                    let playback=sound.playbackControlIntent,source=sceneKey
                    if focusBefore.isRunning,!sleepBefore.isActive,bridge.publish("preparation-baseline") {
                        Task { @MainActor in
                            let clock=ContinuousClock(),oldEnd=clock.now.advanced(by:.seconds(240))
                            var captureEnd:ContinuousClock.Instant?
                            guard await bridge.wait(seconds:240,condition:{
                                  if captureEnd==nil,bridge.received("preparation-captured") {
                                      captureEnd=clock.now.advanced(by:.seconds(100))
                                  }
                                  return bridge.received("preparation-restored")
                                  }),
                                  store.session==focusBefore,sound.sleepTimer==sleepBefore,
                                  sound.playbackControlIntent==playback,sceneKey==source else {
                                bridge.fail("actual preparation changed independent focus sleep audio or scene",category:"SleepPreparationSmoke");return
                            }
                            Logger(subsystem:"com.focushaven.study",category:"SleepPreparationSmoke")
                                .notice("actual sleep preparation preserved independent running focus real idle sleep audio and scene")
                            guard bridge.publish("preparation-complete") else {
                                bridge.fail("could not preserve actual independent preparation evidence",category:"SleepPreparationSmoke");return
                            }
                            if SleepNightSleeperSmoke.requested,let captureEnd {
                                await verifyNightSleeperEntry(bridge:bridge,focus:focusBefore,
                                    limit:min(captureEnd,oldEnd))
                            }
                        }
                    } else {bridge.fail("real independent focus preparation baseline missing",category:"SleepPreparationSmoke")}
                }
                #endif
                workspaceKey=FocusWorkspaceMode.sleep.rawValue
            } else if ProcessInfo.processInfo.arguments.contains("--preview-immersive") {
                workspaceKey=FocusWorkspaceMode.focus.rawValue
                immersive = true
            }
            if ProcessInfo.processInfo.arguments.contains("--preview-sleep-immersive") {
                workspaceKey=FocusWorkspaceMode.sleep.rawValue
                immersive=true
            }
        }
        if ProcessInfo.processInfo.arguments.contains("--preview-night-window"), !flags.didPrepareNightWindowPreview {
            flags.didPrepareNightWindowPreview = true
            workspaceKey=FocusWorkspaceMode.sleep.rawValue
            Task { @MainActor in
                try? await Task.sleep(for:.seconds(2))
                guard !Task.isCancelled else { return }
                let log = Logger(subsystem:"com.focushaven.study",category:"NightWindowSmoke")
                let home=ProcessInfo.processInfo.arguments.contains("--night-window-home-token")
                #if targetEnvironment(simulator)
                let bridge=PureControlsCaptureBridge(argument:home ? "--night-window-home-token":"--night-window-token",directoryPrefix:"night-window-")
                // The iPad original no-token fixture also inherits a
                // preceding short real route. Give every isolated night case
                // a real independent long focus interval before comparison.
                store.resetTimer()
                guard store.startProgram(.classic,intention:"安静阅读"),store.session.isRunning,
                      let cutoff=store.session.deadline,cutoff.timeIntervalSinceNow>600 else {
                    log.error("actual independent focus baseline unavailable")
                    bridge?.fail("actual independent focus baseline unavailable",category:"NightWindowSmoke");return
                }
                #endif
                let focusSnapshot = store.session
                let sceneSnapshot = sceneKey
                let manualQuiet = sleepQuiet
                #if targetEnvironment(simulator)
                if let bridge {
                    // Establish an actual distinct pair in this isolated
                    // fixture only, before the original natural black window.
                    guard sound.prepareMixerPreview(scene:scene) else {
                        bridge.fail("night window actual dual source setup unavailable",category:"NightWindowSmoke");return
                    }
                    sound.volume=0.36;sound.blendFraction=0.35
                } else if home || ProcessInfo.processInfo.arguments.contains("--night-window-token") {
                    log.error("night window capture bridge invalid");return
                }
                #endif
                sound.previewSleepNightWindow(scene:scene)
                let deadline = sound.sleepTimer.deadline
                try? await Task.sleep(for:.seconds(7))
                guard !Task.isCancelled else { return }
                guard sound.isSleepNightWindowVisible && sound.hasPlaybackRequest && deadline != nil &&
                    deadline == sound.sleepTimer.deadline && focusSnapshot == store.session &&
                    sceneSnapshot == sceneKey && sleepQuiet == manualQuiet && !manualQuiet &&
                    store.session.isRunning else {
                    let detail="black=\(sound.isSleepNightWindowVisible) requested=\(sound.hasPlaybackRequest) hasDeadline=\(deadline != nil) deadlineSame=\(deadline==sound.sleepTimer.deadline) focusSame=\(focusSnapshot==store.session) focusRunning=\(store.session.isRunning) sceneSame=\(sceneSnapshot==sceneKey) manualSame=\(sleepQuiet==manualQuiet) manualQuiet=\(manualQuiet)"
                    log.error("night window failed to preserve playback, sleep deadline, focus or manual quiet: \(detail,privacy:.public)")
                    #if targetEnvironment(simulator)
                    bridge?.fail(detail,category:"NightWindowSmoke")
                    #endif
                    return
                }
                log.notice("night window kept audio, deadlines and scene unchanged")
                #if targetEnvironment(simulator)
                if let bridge {
                    let originalSleep=sound.sleepTimer
                    let originalPlayback=sound.playbackControlIntent
                    guard let audio=sound.previewSleepControlAudio(),originalSleep.isActive else {
                        bridge.fail("night window original actual two sound players or cutoff missing",category:"NightWindowSmoke");return
                    }
                    @MainActor func unchanged()->Bool {
                        sound.sleepTimer==originalSleep && sound.playbackControlIntent==originalPlayback &&
                        sound.previewSleepControlAudio()==audio && store.session==focusSnapshot &&
                        sceneKey==sceneSnapshot && sleepQuiet==manualQuiet && !manualQuiet && immersive == !home &&
                        workspaceKey==FocusWorkspaceMode.sleep.rawValue && store.session.isRunning &&
                        deadline.map({Date.now < $0}) == true
                    }
                    let native=NightWindowNativeSmoke.shared
                    @MainActor func blackReady()->Bool {
                        unchanged() && sound.isSleepNightWindowVisible &&
                            bridge.received("night-black-mounted") && native.ready(black:true)
                    }
                    @MainActor func restoredReady()->Bool {
                        unchanged() && !sound.isSleepNightWindowVisible && sound.hasRestoredCurrentSleepWindow &&
                            bridge.received("night-live-mounted") && native.ready(black:false)
                    }
                    // A host may request exactly one replacement of a
                    // missing screenshot from the current actual phase.
                    // Never extend the real deadline or reuse an earlier
                    // mounted receipt as proof of the replacement state.
                    @MainActor func waitCapture(_ phase:String,seconds:TimeInterval,ready:()->Bool) async->Bool {
                        await bridge.wait(seconds:seconds,condition:{
                            if bridge.received("failure") {return false}
                            if bridge.received(phase+"-retry-request"),!bridge.received(phase+"-retry-ready") {
                                guard ready() else {
                                    bridge.fail("actual same night state lost before host-only retry: "+phase+" "+native.diagnostics,category:"NightWindowSmoke")
                                    return false
                                }
                                guard bridge.publish(phase+"-retry-ready") else {return false}
                            }
                            return bridge.received(phase+"-captured")
                        })
                    }
                    guard await bridge.wait(seconds:25,condition:{blackReady()}),bridge.publish("night-black-ready"),
                          await waitCapture("night-black",seconds:150,ready:{blackReady()}),
                          blackReady(),bridge.publish("night-black-accepted") else {
                        bridge.fail("night black actual scene removal/state/capture not retained: "+native.diagnostics+" unchanged=\(unchanged()) captured=\(bridge.received("night-black-captured"))",category:"NightWindowSmoke");return
                    }
                    if home {
                        guard bridge.publish("night-window-home-complete") else {return}
                        return
                    }
                    // Invoke exactly the existing user restore action, only
                    // after the host has acknowledged the real black picture.
                    sound.restoreSleepNightWindow()
                    guard await bridge.wait(seconds:25,condition:{restoredReady()}),bridge.publish("night-restored-ready") else {
                        bridge.fail("night restored actual scene or original two sounds/cutoff changed: "+native.diagnostics+" unchanged=\(unchanged())",category:"NightWindowSmoke");return
                    }
                    log.notice("night window restored this session without changing audio, deadline or manual quiet")
                    guard await waitCapture("night-restored",seconds:135,ready:{restoredReady()}),
                          restoredReady(),bridge.publish("night-window-complete") else {
                        bridge.fail("night restored screenshot lost actual original state: "+native.diagnostics+" unchanged=\(unchanged()) captured=\(bridge.received("night-restored-captured"))",category:"NightWindowSmoke");return
                    }
                    return
                }
                #endif
                if ProcessInfo.processInfo.arguments.contains("--preview-night-window-restore") {
                    // DEBUG only: hold the real black window for a slow simulator
                    // capture, then invoke exactly the user-visible restore action.
                    try? await Task.sleep(for:.seconds(35))
                    guard !Task.isCancelled, sound.isSleepNightWindowVisible,
                          sound.hasPlaybackRequest, deadline == sound.sleepTimer.deadline else {
                        log.error("night window restore preconditions not met")
                        return
                    }
                    let beforeRestoreFocus = store.session
                    sound.restoreSleepNightWindow()
                    try? await Task.sleep(for:.milliseconds(500))
                    guard !Task.isCancelled else { return }
                    if !sound.isSleepNightWindowVisible && sound.hasPlaybackRequest &&
                       deadline == sound.sleepTimer.deadline && sceneSnapshot == sceneKey &&
                       sleepQuiet == manualQuiet && store.session == beforeRestoreFocus {
                        log.notice("night window restored this session without changing audio, deadline or manual quiet")
                    } else { log.error("night window restore changed state or did not restore") }
                }
            }
        }
        if (ProcessInfo.processInfo.arguments.contains("--preview-quiet-focus") || ProcessInfo.processInfo.arguments.contains("--preview-quiet-sleep")), !flags.didPrepareQuietPreview {
            flags.didPrepareQuietPreview=true
            let sleeping=ProcessInfo.processInfo.arguments.contains("--preview-quiet-sleep")
            workspaceKey=sleeping ? FocusWorkspaceMode.sleep.rawValue:FocusWorkspaceMode.focus.rawValue
            Task { @MainActor in
                let log=Logger(subsystem:"com.focushaven.study",category:"QuietWindowSmoke")
                log.notice("quiet preview preparing")
                try? await Task.sleep(for:.seconds(2))
                guard !Task.isCancelled else { return }
                if sleeping {sound.startSleepTimer(minutes:30,scene:scene)}
                else {
                    // Keep an existing running journey, including its goal and deadline.
                    // Only seed a real countdown when there is no running focus.
                    if !store.session.isRunning {
                        store.resetTimer()
                        guard store.startProgram(.sprint,intention:"安静阅读") else {
                            log.error("quiet focus preview could not start timer")
                            return
                        }
                    }
                    if !sound.hasPlaybackRequest {sound.toggle(scene:scene)}
                }
                let before=store.session
                let deadline=sound.sleepTimer.deadline
                let selection=sceneKey
                if sleeping {sleepQuiet=true} else {focusQuiet=true}
                if quietWindow && sound.hasPlaybackRequest && before == store.session &&
                    deadline == sound.sleepTimer.deadline && selection == sceneKey &&
                    (sleeping ? sound.sleepTimer.isActive : store.session.isRunning) {
                    if sleeping {log.notice("sleep quiet window preserves timer, audio and selection")}
                    else {log.notice("focus quiet window preserves timer, audio and selection")}
                } else {log.error("quiet preview failed to preserve active timer, selection or audio")}
                immersive=true
                #if targetEnvironment(simulator)
                if sleeping,let bridge=PureControlsCaptureBridge(argument:"--quiet-sleep-token",directoryPrefix:"quiet-sleep-") {
                    let night=sound.sleepTimer,request=sound.playbackControlIntent
                    @MainActor func unchangedQuiet()->Bool {
                        immersive && sleepQuiet && quietWindow && sound.hasPlaybackRequest &&
                            sound.sleepTimer==night && night.isActive && sound.playbackControlIntent==request &&
                            store.session==before && sceneKey==selection && night.deadline==deadline
                    }
                    guard await bridge.wait(seconds:30,condition:{bridge.received("quiet-black-mounted") && unchangedQuiet()}),
                          bridge.publish("quiet-ready") else {bridge.fail("actual quiet sleep not ready",category:"QuietWindowSmoke");return}
                    guard await bridge.wait(seconds:180,condition:{bridge.received("quiet-captured") || bridge.received("quiet-retry-request")}) else {
                        bridge.fail("actual quiet sleep capture not acknowledged",category:"QuietWindowSmoke");return
                    }
                    if bridge.received("quiet-retry-request") {
                        guard unchangedQuiet(),bridge.publish("quiet-retry-ready"),
                              await bridge.wait(seconds:70,condition:{bridge.received("quiet-captured")}) else {
                            bridge.fail("actual quiet sleep retry lost original state",category:"QuietWindowSmoke");return
                        }
                    }
                    guard unchangedQuiet(),bridge.publish("quiet-complete") else {
                        bridge.fail("actual quiet sleep changed during capture",category:"QuietWindowSmoke");return
                    }
                }
                #endif
            }
        }
        if ProcessInfo.processInfo.arguments.contains("--preview-focus-routine-run"),!flags.didPrepareFocusRoutineRun {
            flags.didPrepareFocusRoutineRun=true
            workspaceKey=FocusWorkspaceMode.focus.rawValue
            Task { @MainActor in
                try? await Task.sleep(for:.seconds(2))
                guard !Task.isCancelled else {return}
                if store.startProgram(.deep,intention:"专注阅读") {
                    focusDialKey=ImmersiveDialStyle.journey.rawValue
                    let journey=FocusJourney(session:store.session,intention:store.focusIntention,taskTitle:nil,at:.now)
                    if journey.stage == .traveling && journey.destination == "专注阅读" {
                        Logger(subsystem:"com.focushaven.study",category:"FocusRoutineSmoke").notice("deep focus routine started; journey goal verified")
                    }
                    immersive=true
                }
            }
        }
        if (ProcessInfo.processInfo.arguments.contains("--preview-focus-ticket") ||
            ProcessInfo.processInfo.arguments.contains("--preview-focus-ticket-run")), !flags.didPrepareFocusTicketPreview {
            flags.didPrepareFocusTicketPreview = true
            let log = Logger(subsystem: "com.focushaven.study", category: "FocusTicketSmoke")
            log.notice("ticket debug hook entered")
            #if targetEnvironment(simulator)
            let ticketBridge=PureControlsCaptureBridge(argument:"--ticket-token",directoryPrefix:"ticket-capture-")
            guard ticketBridge?.publish("ticket-entered") != false else {return}
            #endif
            workspaceKey = FocusWorkspaceMode.focus.rawValue
            Task { @MainActor in
                do { try await Task.sleep(for: .seconds(2)) }
                catch { log.error("ticket launch wait cancelled"); return }
                log.notice("ticket launch wait completed")
                // Deterministic ID avoids filling the six slots across preview launches.
                guard let ticket = FocusTicket(id: UUID(uuidString: "09EAE63E-D62E-45BF-ACFD-E47CF223F035")!,
                                               title: "数学晚自习", minutes: 37, goal: "完成三道解析几何题") else { log.error("ticket factory failed"); return }
                let before = store.session
                let playback = sound.hasPlaybackRequest
                let sleepDeadline = sound.sleepTimer.deadline
                guard store.saveTicket(ticket) else { log.error("ticket save rejected"); return }
                guard store.session == before,
                      sound.hasPlaybackRequest == playback, sound.sleepTimer.deadline == sleepDeadline else {
                    log.error("ticket save changed active session or audio")
                    return
                }
                log.notice("ticket saved without changing session or audio")
                #if targetEnvironment(simulator)
                guard ticketBridge?.publish("ticket-saved") != false else {return}
                #endif
                if ProcessInfo.processInfo.arguments.contains("--preview-focus-ticket-run") {
                    // Actual stale confirmation checks use the same Store
                    // action as the UI, with a genuinely paused focus session,
                    // live independent sleep cutoff and two playing recordings.
                    guard !playback,sleepDeadline==nil,sound.prepareMixerPreview(scene:scene) else {
                        log.error("departure original silent fixture unavailable");return
                    }
                    sound.startSleepTimer(minutes:30,scene:scene)
                    guard let actualAudio=sound.previewSleepControlAudio(),sound.sleepTimer.isActive else {
                        log.error("departure independent real dual audio missing");return
                    }
                    let actualSleep=sound.sleepTimer
                    @MainActor func audioUnchanged()->Bool {
                        sound.sleepTimer==actualSleep && sound.previewSleepControlAudio()==actualAudio
                    }
                    store.resetTimer()
                    let previousTask=StudyTask(title:"测试旧关联")
                    let staleTask=StudyTask(title:"测试待修改关联")
                    let freshTask=StudyTask(title:"测试实际新关联")
                    for task in [previousTask,staleTask,freshTask] {store.addTask(task)}
                    defer {
                        for task in [previousTask,staleTask,freshTask] {store.delete(task.id)}
                    }
                    store.selectTask(previousTask.id)
                    store.setMode(.countdown)
                    store.configure(focus:25,rest:5,countdown:25)
                    store.toggleTimer()
                    do {try await Task.sleep(for:.milliseconds(1100))}
                    catch {return}
                    store.toggleTimer()
                    let firstPause=store.session
                    let draft=FocusDepartureDraft(destination:.ticket(ticket),intention:ticket.goal,
                                                  withSound:false,enterImmersive:true)
                    let old=FocusDepartureIntent(session:firstPause,draft:draft)
                    guard firstPause.elapsed>0,!firstPause.isRunning,old.requiresConfirmation(at:.now),audioUnchanged(),
                          !store.depart(old,currentDraft:draft,confirmed:false),store.session==firstPause,audioUnchanged(),
                          let edited=FocusTicket(id:ticket.id,title:ticket.title,minutes:41,goal:ticket.goal),
                          store.saveTicket(edited),!store.depart(old,currentDraft:draft,confirmed:true),
                          store.session==firstPause,audioUnchanged() else {
                        log.error("old departure edited ticket or missing approval changed real pause/audio");return
                    }
                    store.deleteTicket(ticket.id)
                    guard !store.depart(old,currentDraft:draft,confirmed:true),store.session==firstPause,audioUnchanged(),
                          store.saveTicket(ticket) else {
                        log.error("deleted departure ticket changed actual paused journey or audio");return
                    }
                    let changedDraft=FocusDepartureDraft(destination:.ticket(ticket),intention:"另一目标",
                                                         withSound:true,enterImmersive:false)
                    guard !store.depart(old,currentDraft:changedDraft,confirmed:true),
                          store.session==firstPause,audioUnchanged() else {
                        log.error("old confirmation accepted a changed explicit departure draft");return
                    }
                    guard firstPause.history?.last?.taskID==previousTask.id,
                          let staleChoice=FocusDepartureTaskSelection(task:staleTask),
                          let linkedChoice=FocusDepartureTaskSelection(task:freshTask) else {
                        log.error("actual previous pause task record or new task choice missing");return
                    }
                    let staleDraft=FocusDepartureDraft(destination:.program(.sprint),intention:"临时专注",
                                                       withSound:false,enterImmersive:false,taskSelection:staleChoice)
                    let staleIntent=FocusDepartureIntent(session:firstPause,draft:staleDraft)
                    store.rename(staleTask.id,to:"测试已换题")
                    guard !store.depart(staleIntent,currentDraft:staleDraft,confirmed:true),
                          store.session==firstPause,audioUnchanged(),
                          let updatedTask=store.tasks.first(where:{$0.id==staleTask.id}),
                          let updatedChoice=FocusDepartureTaskSelection(task:updatedTask) else {
                        log.error("renamed departure task accepted stale confirmation");return
                    }
                    let updatedDraft=FocusDepartureDraft(destination:.program(.sprint),intention:"临时专注",
                                                         withSound:false,enterImmersive:false,taskSelection:updatedChoice)
                    let updatedIntent=FocusDepartureIntent(session:firstPause,draft:updatedDraft)
                    store.toggle(staleTask.id)
                    guard !store.depart(updatedIntent,currentDraft:updatedDraft,confirmed:true),
                          store.session==firstPause,audioUnchanged() else {
                        log.error("completed departure task accepted stale confirmation");return
                    }
                    store.delete(staleTask.id)
                    guard !store.depart(updatedIntent,currentDraft:updatedDraft,confirmed:true),
                          store.session==firstPause,audioUnchanged() else {
                        log.error("deleted departure task accepted stale confirmation");return
                    }
                    let newDraft=FocusDepartureDraft(destination:.program(.sprint),intention:"临时专注",
                                                     withSound:false,enterImmersive:false,taskSelection:linkedChoice)
                    let newIntent=FocusDepartureIntent(session:firstPause,draft:newDraft)
                    let attributedStart=Date.now
                    guard store.depart(newIntent,currentDraft:newDraft,confirmed:true,at:attributedStart),
                          store.session.selectedTaskID==freshTask.id,store.focusIntention=="临时专注",
                          store.session.history==firstPause.history,audioUnchanged() else {
                        log.error("new explicit exact confirmed linked departure unavailable");return
                    }
                    do {try await Task.sleep(for:.milliseconds(1100))}
                    catch {return}
                    store.toggleTimer()
                    let secondPause=store.session
                    guard !secondPause.isRunning,secondPause.elapsed>0,secondPause != firstPause,
                          let actualRecord=secondPause.history?.last,actualRecord.taskID==freshTask.id,
                          actualRecord.start==attributedStart,actualRecord.end>actualRecord.start,
                          Array((secondPause.history ?? []).dropLast())==(firstPause.history ?? []),
                          !store.depart(old,currentDraft:draft,confirmed:true),store.session==secondPause,audioUnchanged() else {
                        log.error("old confirmation replaced a different real paused session");return
                    }
                    log.notice("actual stale departure rejected changed or deleted ticket draft and newer pause without changing independent night")
                    #if targetEnvironment(simulator)
                    guard ticketBridge?.publish("ticket-stale-confirmation-verified") != false else {return}
                    #endif
                    guard let custom=FocusSingleDeparture(minutes:35) else {return}
                    let oneOff=FocusDepartureDraft(destination:.single(custom),intention:"测试临时目的地",
                        withSound:false,enterImmersive:false,taskSelection:linkedChoice)
                    let oneOffIntent=FocusDepartureIntent(session:secondPause,draft:oneOff)
                    let previousTickets=store.focusTickets
                    let oneOffStart=Date.now
                    guard !store.depart(oneOffIntent,currentDraft:oneOff,confirmed:false,at:oneOffStart),
                          store.session==secondPause,audioUnchanged(),
                          store.depart(oneOffIntent,currentDraft:oneOff,confirmed:true,at:oneOffStart),
                          store.session.isRunning,store.session.mode == .countdown,
                          store.session.countdownMinutes==35,store.session.activeRoute==nil,
                          store.session.deadline==oneOffStart.addingTimeInterval(2100),
                          store.session.selectedTaskID==freshTask.id,store.focusIntention=="测试临时目的地",
                          store.session.history==secondPause.history,store.focusTickets==previousTickets,
                          audioUnchanged() else {
                        log.error("actual one-off departure did not keep exact task history, custom deadline or independent audio");return
                    }
                    do {try await Task.sleep(for:.milliseconds(500))} catch {return}
                    guard store.performPrimaryControl(FocusPrimaryControlIntent(session:store.session)),
                          let oneOffRecord=store.session.history?.last,oneOffRecord.taskID==freshTask.id,
                          oneOffRecord.start==oneOffStart,oneOffRecord.end>oneOffRecord.start,
                          Array((store.session.history ?? []).dropLast())==(secondPause.history ?? []),
                          store.focusTickets==previousTickets,audioUnchanged() else {
                        log.error("actual one-off did not preserve real task time without adding a ticket");return
                    }
                    let thirdPause=store.session
                    log.notice("actual one-time 35 minute departure preserved original real history and independent audio and created no ticket")
                    #if targetEnvironment(simulator)
                    guard ticketBridge?.publish("ticket-one-off-verified") != false else {return}
                    #endif
                    let nextDraft=FocusDepartureDraft(destination:draft.destination,intention:draft.intention,
                        withSound:draft.withSound,enterImmersive:draft.enterImmersive,taskSelection:.unlinked)
                    let fresh=FocusDepartureIntent(session:thirdPause,draft:nextDraft)
                    let ticketStart = Date.now
                    guard store.depart(fresh,currentDraft:nextDraft,confirmed:true,at:ticketStart),
                          store.session.selectedTaskID==nil,store.session.history==thirdPause.history,
                          audioUnchanged() else {
                        log.error("fresh exact confirmed ticket departure rejected");return
                    }
                    log.notice("actual fresh exact confirmed ticket preserved original dual audio and sleep cutoff")
                    #if targetEnvironment(simulator)
                    guard ticketBridge?.publish("ticket-fresh-confirmation-verified") != false else {return}
                    #endif
                    log.notice("actual task rename completion deletion rejected stale departure; new linked interval kept distinct real old and new records and next explicit unlink")
                    #if targetEnvironment(simulator)
                    guard ticketBridge?.publish("ticket-task-attribution-verified") != false else {return}
                    #endif
                    // Restore the ticket preview's original silent state only
                    // after the real departure proof, then keep its old image
                    // and real deadline/goal checks unchanged.
                    sound.stop()
                    guard sound.previewSleepControlStopped(),sound.hasPlaybackRequest==playback,
                          sound.sleepTimer.deadline==sleepDeadline else {
                        log.error("ticket fixture did not restore original silent audio");return
                    }
                    let journey = FocusJourney(session: store.session, intention: store.focusIntention, taskTitle: nil, at: .now)
                    if store.session.mode == .countdown && store.session.countdownMinutes == ticket.minutes &&
                       store.session.activeRoute == nil && store.session.isRunning &&
                       (store.session.deadline.map { $0 > .now && abs($0.timeIntervalSince(ticketStart) - Double(ticket.minutes * 60)) < 10 } ?? false) &&
                       journey.stage == .traveling && journey.destination == ticket.goal &&
                       sound.hasPlaybackRequest == playback && sound.sleepTimer.deadline == sleepDeadline {
                        log.notice("custom ticket started with real countdown and private goal")
                        immersive = true
                        #if targetEnvironment(simulator)
                        if let bridge=ticketBridge {
                            let running=store.session,goal=store.focusIntention
                            @MainActor func unchanged()->Bool {
                                immersive && store.session==running && store.focusIntention==goal &&
                                    store.session.isRunning && (store.session.deadline.map {$0>Date.now} ?? false) &&
                                    sound.hasPlaybackRequest==playback && sound.sleepTimer.deadline==sleepDeadline &&
                                    sound.previewSleepControlStopped()
                            }
                            guard bridge.publish("ticket-started"),
                                  await bridge.wait(seconds:40,condition:{bridge.received("ticket-visible-clock") && unchanged()}) else {
                                bridge.fail("actual ticket mounted countdown capture changed original state",category:"FocusTicketSmoke");return
                            }
                            let stopwatchEnd=ContinuousClock().now.advanced(by:.seconds(100))
                            guard bridge.publish("ticket-ready"),
                                  await bridge.wait(seconds:100,condition:{bridge.received("ticket-captured")}),
                                  unchanged(),bridge.publish("ticket-complete") else {
                                bridge.fail("actual ticket mounted countdown capture changed original state",category:"FocusTicketSmoke");return
                            }
                            if StopwatchNextNativeSmoke.requested {
                                await verifyActualStopwatchNextJourney(bridge:bridge,limit:stopwatchEnd)
                            }
                        }
                        #endif
                    } else { log.error("ticket did not install expected deadline, goal and independent audio state") }
                } else { focusRoutine = true }
            }
        }
        if ProcessInfo.processInfo.arguments.contains("--preview-multi-route"), !flags.didPrepareMultiRoutePreview {
            flags.didPrepareMultiRoutePreview = true
            let log = Logger(subsystem:"com.focushaven.study",category:"MultiRouteSmoke")
            log.notice("multi-route debug hook entered")
            #if targetEnvironment(simulator)
            _=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-")?.publish("route-entered")
            #endif
            workspaceKey = FocusWorkspaceMode.focus.rawValue
            Task { @MainActor in
                do {try await Task.sleep(for:.seconds(2))}
                catch {log.error("multi-route launch wait cancelled");return}
                log.notice("multi-route launch wait completed")
                guard let plan = FocusRoutePlan(goal:"完成两组数学练习",studyMinutes:[1,2],stopMinutes:1,
                                                stationNames:["基础题","错题复盘"]) else {
                    log.error("multi-route test plan could not validate")
                    return
                }
                #if targetEnvironment(simulator)
                if ProcessInfo.processInfo.arguments.contains("--preview-continuation-resize") {
                    store.previewContinuationModalVerified=false
                    guard sound.prepareMixerPreview(scene:scene) else {
                        log.error("continuation modal independent audio fixture setup failed");return
                    }
                    sound.startSleepTimer(minutes:30,scene:scene)
                    guard sound.sleepTimer.isActive,sound.isPlaying else {
                        log.error("continuation modal actual independent sleep missing");return
                    }
                }
                #endif
                let oldAudio = sound.hasPlaybackRequest
                let oldSleep = sound.sleepTimer.deadline
                log.notice("multi-route before reset")
                store.resetTimer()
                log.notice("multi-route after reset")
                // Debug-only representative countdown using the production clock.
                let now = Date.now
                guard store.startRoute(plan,at:now.addingTimeInterval(-55)) else {
                    log.error("multi-route startRoute rejected")
                    return
                }
                guard let deadline = store.session.deadline, deadline > Date.now,
                      store.session.isRunning, store.session.activeRoute?.segmentIndex == 0 else {
                    log.error("multi-route did not install a future running first-station deadline")
                    return
                }
                log.notice("multi-route departed on real deadline")
                #if targetEnvironment(simulator)
                _=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-")?.publish("route-departed")
                #endif
                immersive = true
                // Observe, never manually tick. Only the production foreground
                // reconciler may put the journey into its completed waiting state.
                let limit = deadline.addingTimeInterval(12)
                while !store.session.finishedCountdown && Date.now < limit {
                    do {try await Task.sleep(for:.milliseconds(250))}
                    catch {log.error("multi-route natural deadline wait cancelled");return}
                }
                guard Date.now >= deadline, !store.session.isRunning, store.session.deadline == nil, store.session.finishedCountdown,
                      store.session.routeActionTitle == "开始停靠",store.session.activeRoute?.segmentIndex == 0,
                      let lastRecord = store.session.history?.last,
                      abs(lastRecord.end.timeIntervalSince(deadline)) < 0.02,
                      abs(lastRecord.end.timeIntervalSince(lastRecord.start) - 60) < 0.02,
                      sound.hasPlaybackRequest == oldAudio,sound.sleepTimer.deadline == oldSleep else {
                    log.error("route failed to wait before stop at the naturally reconciled deadline")
                    return
                }
                log.notice("multi-route waiting at first station; audio and sleep unchanged")
                #if targetEnvironment(simulator)
                _=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-")?.publish("route-waiting")
                #endif
                // Current real waiting state, using the same save handler as
                // the user. The test note is local; only generic facts are logged.
                let waiting=store.session
                let cue="停靠前整理练习页"
                store.previewContinuationMounted=false
                guard store.updateContinuationCue(cue,ifUnchanged:waiting),
                      store.session.continuationCue == cue,store.session.hasSameTimerState(as:waiting),
                      sound.hasPlaybackRequest == oldAudio,sound.sleepTimer.deadline == oldSleep else {
                    log.error("continuation cue changed real route or independent audio");return
                }
                log.notice("waiting cue saved without changing real progress or audio")
                #if targetEnvironment(simulator)
                _=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-")?.publish("route-cue-saved")
                #endif
                let mountedBy=Date.now.addingTimeInterval(12)
                while !store.previewContinuationMounted && Date.now < mountedBy {
                    do {try await Task.sleep(for:.milliseconds(250))}
                    catch {return}
                }
                guard store.previewContinuationMounted,store.session.continuationCue == cue else {
                    log.error("actual waiting-route cue control did not mount");return
                }
                #if targetEnvironment(simulator)
                if ProcessInfo.processInfo.arguments.contains("--preview-continuation-resize") {
                    let before=LiveActivityReturnSmokeSnapshot.capture(store:store,sound:sound)
                    let arrival=store.arrivalSnapshot
                    guard let audio=sound.previewSleepControlAudio(),before.sleep.isActive else {
                        log.error("continuation modal original dual actual audio missing");return
                    }
                    let clock=ContinuousClock()
                    let limit=clock.now.advanced(by:.seconds(220))
                    var clear=false
                    while !Task.isCancelled,clock.now<limit {
                        if store.previewContinuationModalVerified,
                           let scene=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                            .first(where:{$0.activationState == .foregroundActive}),
                           scene.effectiveGeometry.interfaceOrientation.isPortrait,
                           let window=scene.windows.first(where:{
                               $0.rootViewController?.presentedViewController?.viewIfLoaded?.window != nil
                           }),
                           window.bounds.height>window.bounds.width,
                           let cover=window.rootViewController?.presentedViewController,
                           cover.viewIfLoaded?.window != nil,cover.presentedViewController == nil {
                            clear=true;break
                        }
                        do {try await Task.sleep(for:.milliseconds(250))} catch {return}
                    }
                    let after=LiveActivityReturnSmokeSnapshot.capture(store:store,sound:sound)
                    guard clear,before==after,store.arrivalSnapshot==arrival,
                          sound.previewSleepControlAudio()==audio,immersive,
                          store.session.continuationCue==cue,
                          oldAudio==sound.hasPlaybackRequest,oldSleep==sound.sleepTimer.deadline else {
                        log.error("continuation cancel did not preserve real fullscreen route sleep and dual player identities");return
                    }
                    log.notice("actual continuation cancelled after portrait return retained original cue focus sleep and both players")
                    #if targetEnvironment(simulator)
                    _=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-")?.publish("route-editor-cancelled")
                    #endif
                }
                #endif
                let recorded = store.session.history
                // The explicit action happens only after natural completion.
                store.toggleTimer()
                if store.session.isRunning,!store.session.isStudyPhase,
                   store.session.activeRoute?.current?.isStop == true,store.session.history == recorded,
                   store.session.continuationCue == nil {
                    log.notice("explicit continuation cleared the temporary cue")
                    #if targetEnvironment(simulator)
                    _=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-")?.publish("route-cue-cleared")
                    #endif
                    log.notice("multi-route explicit stop started; study history unchanged")
                    #if targetEnvironment(simulator)
                    _=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-")?.publish("route-stop-started")
                    #endif
                    if ProcessInfo.processInfo.arguments.contains("--stopover-token") {
                        await verifyEarlyStopoverAfterCapture()
                    }
                } else {log.error("multi-route stop did not start correctly")}
            }
        }
        if (ProcessInfo.processInfo.arguments.contains("--preview-quick-shortcut") ||
            ProcessInfo.processInfo.arguments.contains("--preview-protected-shortcut")), !flags.didPrepareShortcutPreview {
            flags.didPrepareShortcutPreview = true
            let log = Logger(subsystem:"com.focushaven.study",category:"ShortcutSmoke")
            log.notice("shortcut debug hook entered")
            Task { @MainActor in
                do { try await Task.sleep(for: .seconds(2)) }
                catch { log.error("shortcut launch wait cancelled"); return }
                log.notice("shortcut launch wait completed")
                let limit = Date.now.addingTimeInterval(12)
                // The previous View value can carry an inactive environment
                // snapshot. Read UIApplication's live state only for this fixture.
                while UIApplication.shared.applicationState != .active && Date.now < limit {
                    do { try await Task.sleep(for:.milliseconds(250)) }
                    catch { log.error("shortcut active wait cancelled"); return }
                }
                guard UIApplication.shared.applicationState == .active else { log.error("shortcut foreground was not active"); return }
                log.notice("shortcut live foreground active")
                store.resetTimer()
                log.notice("shortcut debug reset for fixture")
                if ProcessInfo.processInfo.arguments.contains("--preview-protected-shortcut") {
                    guard let plan = FocusRoutePlan(goal: "保护正在进行的旅途", studyMinutes: [15,25], stopMinutes: 5),
                          store.startRoute(plan), store.session.isRunning,
                          store.session.activeRoute?.segmentIndex == 0,
                          (store.session.deadline.map { $0 > .now } ?? false) else {
                        log.error("shortcut protected route fixture failed")
                        return
                    }
                    log.notice("shortcut protected route fixture started")
                }
                // Exercise the same one-shot handoff as the AppIntent;
                // this is not a system Siri or Shortcuts-app invocation.
                shortcutBridge.enqueue(.startClassic)
                log.notice("shortcut request enqueued for foreground consumption")
                // Use the same current-view onChange/foreground consumer as a
                // real AppIntent; never consume from this earlier View snapshot.
                let consumeLimit=Date.now.addingTimeInterval(10)
                while shortcutBridge.pending != nil && Date.now < consumeLimit {
                    do {try await Task.sleep(for:.milliseconds(250))}
                    catch {log.error("shortcut consumption wait cancelled");return}
                }
                if shortcutBridge.pending == nil {log.notice("shortcut pending request consumed")}
                else {log.error("shortcut request was not consumed by active view");return}
                if ProcessInfo.processInfo.arguments.contains("--preview-live-activity-return") {
                    // Exercise only the same app bridge the system tap uses;
                    // a simulator is not proof of Lock Screen/Island delivery.
                    guard store.liveActivityEnabled,store.session.isRunning,store.session.activeRoute != nil else {
                        log.error("live activity return fixture lacks opted-in protected route");return
                    }
                    sound.startSleepTimer(minutes:30,scene:scene)
                    let before=LiveActivityReturnSmokeSnapshot.capture(store:store,sound:sound)
                    guard before.sleep.isActive,before.requested,before.playing,
                          before.focus.isRunning,before.focus.activeRoute != nil else {
                        log.error("live activity return fixture could not start real independent sleep audio");return
                    }
                    store.previewLiveActivityReturnBaseline=before
                    store.previewLiveActivitySleepMounted=false
                    store.previewLiveActivityReturnNavigated=false
                    workspaceKey=FocusWorkspaceMode.sleep.rawValue
                    immersive=true
                    let presentLimit=Date.now.addingTimeInterval(20)
                    var coverPresented=false
                    while Date.now < presentLimit {
                        guard !Task.isCancelled else {return}
                        if store.previewLiveActivitySleepMounted,
                           let scene=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                            .first(where:{$0.activationState == .foregroundActive}),
                           let presenter=scene.windows.first(where:{$0.isKeyWindow})?.rootViewController,
                           presenter.presentedViewController?.viewIfLoaded?.window != nil {
                            coverPresented=true;break
                        }
                        try? await Task.sleep(for:.milliseconds(250))
                    }
                    guard coverPresented else {log.error("live activity fixture could not present real sleep cover");return}
                    let atCover=LiveActivityReturnSmokeSnapshot.capture(store:store,sound:sound)
                    guard before == atCover else {
                        log.error("live activity sleep cover changed baseline fields: \(atCover.differences(from:before),privacy:.public)")
                        return
                    }
                    log.notice("live activity return fixture real sleep cover presented")
                    log.notice("live activity return mounted sleep cover matches original exact snapshot")
                    shortcutBridge.enqueue(.showLiveActivity)
                    // The v0.61 launch-only View snapshot observed stale
                    // AppStorage after actual navigation. Only the actual
                    // returning Dashboard stage may validate this same initial
                    // snapshot; host still requires the old final marker.
                    log.notice("live activity return awaits actual focus stage validation")
                }
            }
        }
        if ProcessInfo.processInfo.arguments.contains("--preview-focus-routine"),!flags.didPrepareFocusRoutinePreview {
            flags.didPrepareFocusRoutinePreview=true
            workspaceKey=FocusWorkspaceMode.focus.rawValue
            Task { @MainActor in
                try? await Task.sleep(for:.seconds(2))
                guard !Task.isCancelled else {return}
                #if targetEnvironment(simulator)
                if ProcessInfo.processInfo.arguments.contains("--departure-board-token") {
                    // Explicit clean preparation fixture (no user action or
                    // persisted fake countdown). The board itself starts nothing.
                    store.resetTimer()
                }
                #endif
                focusRoutine=true
            }
        }
        if ProcessInfo.processInfo.arguments.contains("--preview-soundscapes"),!flags.didPreparePresetPreview {
            flags.didPreparePresetPreview=true
            workspaceKey=FocusWorkspaceMode.sleep.rawValue
            Task { @MainActor in
                try? await Task.sleep(for:.seconds(2))
                guard !Task.isCancelled else {return}
                let before=store.session
                if let preset=ScenePresetCatalog.curated.first(where:{$0.workspace == .sleep}) {
                    _=ScenePresetCoordinator.apply(preset,sound:sound)
                    guard !sound.hasPlaybackRequest,!sound.sleepTimer.isActive,store.session==before,
                          await verifyFavoriteWindowChoices(focusBefore:before,originalPreset:preset),
                          !sound.hasPlaybackRequest,!sound.sleepTimer.isActive,store.session==before,
                          workspaceKey==FocusWorkspaceMode.sleep.rawValue else {
                        Logger(subsystem:"com.focushaven.study",category:"SoundscapeSmoke")
                            .error("actual saved window fixture or original silent preset restoration failed")
                        return
                    }
                    #if targetEnvironment(simulator)
                    guard await verifyMountedNightPreparation(preset,focusBefore:before) else {return}
                    #endif
                    Logger(subsystem:"com.focushaven.study",category:"SoundscapeSmoke").notice("preset applied without playback")
                    _=presets.save(preset)
                    presetLibrary=true
                    #if targetEnvironment(simulator)
                    let menu=NightPreparationMenuSmoke.shared,clock=ContinuousClock()
                    let remountLimit=clock.now.advanced(by:.seconds(10))
                    while !Task.isCancelled && clock.now<remountLimit {
                        if menu.mounted(preset.id) {break}
                        do {try await Task.sleep(for:.milliseconds(100))} catch {return}
                    }
                    guard menu.mounted(preset.id),presetLibrary,sound.previewSleepControlStopped(),
                          store.session==before else {
                        Logger(subsystem:"com.focushaven.study",category:"SoundscapeSmoke")
                            .error("original silent soundscape library did not remount after actual night menu action")
                        return
                    }
                    let originalCollection=presets.saved
                    let updated=await verifyMountedFavoriteReplacement(preset,focusBefore:before,limit:remountLimit)
                    // The original screenshot still requires the genuinely
                    // restored library. No extra time for the new operation.
                    while !Task.isCancelled && clock.now<remountLimit && !menu.mounted(preset.id) {
                        do {try await Task.sleep(for:.milliseconds(100))} catch {return}
                    }
                    guard menu.mounted(preset.id),presetLibrary,store.session==before,
                          sound.previewSleepControlStopped(),presets.saved==originalCollection,
                          FavoriteReplacementNativeSmoke.shared.reviewAbsent else {return}
                    if updated {
                        Logger(subsystem:"com.focushaven.study",category:"SoundscapeSmoke")
                            .notice("actual native favorite old and current review cancelled and confirmed exact persisted identity; original sound and timer and library restored")
                    }
                    Logger(subsystem:"com.focushaven.study",category:"SoundscapeSmoke")
                        .notice("actual original soundscape library remounted with silent preparation after night menu verification")
                    #endif
                } else {presetLibrary=true}
            }
        }
        if ProcessInfo.processInfo.arguments.contains("--preview-snow-sill"), !flags.didPrepareSleepWorkspacePreview {
            flags.didPrepareSleepWorkspacePreview=true
            // The independent actual foreground sleep fixture needs a real
            // running focus interval, not another timer or a faked date.
            store.resetTimer();store.setMode(.countdown)
            store.configure(focus:25,rest:5,countdown:25);store.toggleTimer()
        }
        if ProcessInfo.processInfo.arguments.contains("--preview-sleep-running"), !flags.didPrepareSleepWorkspacePreview {
            flags.didPrepareSleepWorkspacePreview=true
            Task { @MainActor in
                try? await Task.sleep(for:.seconds(2))
                guard !Task.isCancelled else {return}
                #if targetEnvironment(simulator)
                if PureControlsCaptureBridge.requested {
                    // This fixture alone needs an independently real running
                    // focus interval and both actual players before the old
                    // sleep sanctuary image, not a substitute sleep clock.
                    if !store.session.isRunning {store.resetTimer();store.toggleTimer()}
                    guard store.session.isRunning,sound.prepareMixerPreview(scene:scene) else {
                        Logger(subsystem:"com.focushaven.study",category:"SleepWorkspaceSmoke").error("pure sleep real fixture setup failed")
                        if let bridge=PureControlsCaptureBridge() {
                            bridge.fail("actual independent focus or distinct audio setup unavailable",category:"SleepWorkspaceSmoke")
                        }
                        return
                    }
                }
                #endif
                let previous=store.session
                sound.startSleepTimer(minutes:30,scene:scene)
                let log=Logger(subsystem:"com.focushaven.study",category:"SleepWorkspaceSmoke")
                if sound.isPlaying && sound.sleepTimer.isActive && store.session==previous {
                    log.notice("sleep active focus untouched")
                    #if targetEnvironment(simulator)
                    if let bridge=PureControlsCaptureBridge(),let deadline=sound.sleepTimer.deadline,
                       previous.isRunning,let started=previous.startedAt {
                        // File evidence of precisely the already-successful
                        // actual production start and independent focus.
                        _=bridge.publish("sleep-active-\(deadline.timeIntervalSinceReferenceDate)-\(started.timeIntervalSinceReferenceDate)")
                    }
                    #endif
                } else {
                    log.error("actual sleep start or independent focus verification missing")
                    #if targetEnvironment(simulator)
                    if let bridge=PureControlsCaptureBridge() {
                        bridge.fail("actual sleep start did not preserve focus",category:"SleepWorkspaceSmoke")
                    }
                    #endif
                }
            }
        }
        if ProcessInfo.processInfo.arguments.contains("--preview-completion"), !flags.didPrepareCompletionPreview {
            flags.didPrepareCompletionPreview=true
            Task { @MainActor in
                try? await Task.sleep(for:.seconds(2))
                guard !Task.isCancelled else {return}
                if ProcessInfo.processInfo.arguments.contains("--preview-homeward") {
                    // Existing sleep session must survive the real completion
                    // and navigation unchanged; do not start it in the handoff.
                    sound.startSleepTimer(minutes:30,scene:scene)
                    if !sound.sleepTimer.isActive || !sound.hasPlaybackRequest {
                        Logger(subsystem:"com.focushaven.study",category:"HomewardSmoke")
                            .error("existing real sleep fixture failed to start")
                    }
                }
                // Debug-only countdown with a real deadline seven seconds away.
                let now=Date.now
                var demo=FocusSession()
                demo.changeMode(.countdown,at:now)
                demo.configure(focus:25,rest:5,countdown:1,at:now)
                demo.start(at:now.addingTimeInterval(-53))
                let originalPause=FocusPrimaryControlIntent(session:demo)
                if ProcessInfo.processInfo.arguments.contains("--completion-task-token") {
                    CompletionPrimaryControlEvidence.shared.begin(originalPause)
                }
                store.session=demo
                if !ProcessInfo.processInfo.arguments.contains("--preview-homeward"),
                   ProcessInfo.processInfo.arguments.contains("--completion-task-token"),
                   let originalDeadline=demo.deadline {
                    if await waitForTaskBoundaryCapture() {
                        guard await verifyTerminalDestinationNavigation(originalDeadline:originalDeadline) else {
                            Logger(subsystem:"com.focushaven.study",category:"TaskBoundarySmoke")
                                .error("actual terminal destination navigation or audio verification failed");return
                        }
                        await verifyTaskMutationsAtRealCutoff(originalDeadline:originalDeadline,originalPause:originalPause,
                                                               originalSettingsSession:demo)
                    } else {
                        Logger(subsystem:"com.focushaven.study",category:"TaskBoundarySmoke")
                            .error("actual original completion capture acknowledgment missing")
                    }
                }
            }
        }
        if ProcessInfo.processInfo.arguments.contains("--preview-running"), !store.session.isRunning {
            store.toggleTimer()
        }
        if ProcessInfo.processInfo.arguments.contains("--preview-timer-duration"), !flags.didPrepareTimerPreview {
            flags.didPrepareTimerPreview = true
            Task { @MainActor in
                // Present only once the host dashboard has rendered.
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled else { return }
                var demo = FocusSession()
                demo.changeMode(.countdown)
                demo.configure(focus: 25, rest: 5, countdown: 120)
                store.session = demo
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled else { return }
                customDurationPanel = true
            }
        }
        if ProcessInfo.processInfo.arguments.contains("--preview-planner"), store.tasks.isEmpty {
            // Only in the isolated Debug simulator. Release installs never seed tasks.
            var physics = StudyTask(title: "物理练习")
            physics.subject = .physics; physics.dueDate = .now
            physics.estimatedMinutes = 25; physics.important = true
            store.addTask(physics)
            var math = StudyTask(title: "数学作业")
            math.estimatedMinutes = 40; math.dueDate = .now; math.subject = .math
            store.addTask(math)
            let reading = StudyTask(title: "复习单词")
            store.addTask(reading)
            let finished = StudyTask(title: "整理课堂笔记")
            store.addTask(finished); store.toggle(finished.id)
            // Illustrative completed intervals, exclusively for the Debug preview.
            let now = Date.now
            var sample = FocusSession()
            sample.changeMode(.stopwatch, at: now.addingTimeInterval(-45*60))
            sample.selectTask(physics.id, at: now.addingTimeInterval(-45*60))
            sample.start(at: now.addingTimeInterval(-45*60))
            sample.pause(at: now.addingTimeInterval(-29*60))
            sample.selectTask(math.id, at: now.addingTimeInterval(-25*60))
            sample.start(at: now.addingTimeInterval(-25*60))
            sample.pause(at: now.addingTimeInterval(-5*60))
            sample.changeMode(.pomodoro, at: now)
            store.session = sample
        }
        if ProcessInfo.processInfo.arguments.contains("--preview-utility-plan"),!flags.didPrepareUtilityPlan {
            flags.didPrepareUtilityPlan=true
            let before=store.session
            let playback=sound.hasPlaybackRequest
            let sleepDeadline=sound.sleepTimer.deadline
            let tasks=store.tasks
            selectPlanner()
            @MainActor func unchanged()->Bool {
                plannerIsOpen() && store.session==before && sound.hasPlaybackRequest==playback &&
                    sound.sleepTimer.deadline==sleepDeadline && store.tasks==tasks &&
                    workspaceKey==FocusWorkspaceMode.focus.rawValue && !immersive
            }
            if unchanged() {
                Logger(subsystem:"com.focushaven.study",category:"FocusStageSmoke")
                    .notice("plan utility opened without changing timer or audio")
            }
            #if targetEnvironment(simulator)
            if let bridge=PureControlsCaptureBridge(argument:"--utility-plan-token",directoryPrefix:"utility-plan-") {
                let actual=UtilityPlanNativeSmoke.shared
                guard unchanged(),bridge.publish("utility-plan-opened") else {
                    bridge.fail("actual original utility plan changed timer, audio or tasks",category:"FocusStageSmoke");return
                }
                Task { @MainActor in
                    let clock=ContinuousClock(),limit=clock.now.advanced(by:.seconds(92))
                    guard await bridge.wait(seconds:35,condition:{unchanged() && actual.owner() != nil}),
                          let owner=actual.owner(),bridge.publish("utility-plan-mounted") else {
                        bridge.fail("actual plan utility native mount or unchanged original state rejected",category:"FocusStageSmoke");return
                    }
                    let delta=clock.now.duration(to:limit).components
                    let seconds=Double(delta.seconds)+Double(delta.attoseconds)/1e18
                    guard seconds>0,await bridge.wait(seconds:seconds,condition:{
                        clock.now<limit && bridge.received("utility-plan-captured")
                    }),unchanged(),actual.owner()==owner,bridge.publish("utility-plan-complete") else {
                        bridge.fail("actual utility plan screenshot or original mounted state did not survive",category:"FocusStageSmoke");return
                    }
                }
            }
            #endif
        }
    }
}
#endif
