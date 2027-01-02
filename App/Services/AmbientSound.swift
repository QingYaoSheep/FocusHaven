import SwiftUI
import Observation
import AVFoundation
import UIKit
#if DEBUG
import OSLog
#endif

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

// Localized display only. This projection carries no player control,
// system-route identity, media location, timer state or persisted preference.
extension AmbientSourcePresentation {
    var primary:AmbientScene? {primaryKey.flatMap(AmbientScene.init(rawValue:))}
    var secondary:AmbientScene? {secondaryKey.flatMap(AmbientScene.init(rawValue:))}
    var stageTitle:String {
        switch stage {
        case .idle:"下次播放"
        case .playing:"正在播放"
        case .awaitingResume:"等待系统恢复"
        }
    }
    var summary:String {
        guard let primary else {return stageTitle+" · 音源未确认"}
        return stageTitle+" · "+primary.title+(secondary.map {" + "+$0.title} ?? "")
    }
    var menuTitle:String {
        if stage == .awaitingResume {return "音景 · 待恢复"}
        if secondary != nil {return "音景 · 混合"}
        return "音景 · "+(primary?.title ?? "未确认")
    }
}

@MainActor @Observable final class AmbientSound {
    @ObservationIgnored private var player: AVAudioPlayer?
    private var retiringPlayer: AVAudioPlayer?
    @ObservationIgnored private var layerPlayer: AVAudioPlayer?
    private var retiringLayer: AVAudioPlayer?
    @ObservationIgnored private var layerFadeTask: Task<Void,Never>?
    // Actual recording identity is observed exclusively for truthful labels.
    private var playingLayerScene: AmbientScene?
    @ObservationIgnored private var batchingPreset=false
    private var auditionOwner:UUID?
    @ObservationIgnored private weak var auditionHost:UIView?
    private var auditionRevision:UInt64=0
    private var auditionWorkspace:FocusWorkspaceMode?
    private var auditionVisual:AmbientScene?
    private(set) var auditionChoice:AmbientAuditionChoice = .mixed
    // One explicitly authorized balance for the current playback only.
    // The UI authorizer is the original mixer; the playback owner is its
    // actual key window and the unchanged current pair. Never persist these.
    private(set) var stereoBalanceChoice:AmbientStereoBalanceChoice = .center
    private var stereoRevision:UInt64=0
    @ObservationIgnored private var stereoLease:StereoPlaybackProof?
    @ObservationIgnored private weak var stereoWindow:UIWindow?
    @ObservationIgnored private var stereoOutputObservation:NSKeyValueObservation?
    @ObservationIgnored private var stereoOutputObserverID:UUID?
    fileprivate struct StereoPlaybackProof:Equatable {
        let window:ObjectIdentifier
        let workspace:FocusWorkspaceMode
        let visual:AmbientScene
        let timer:SleepTimerState
        let scheduleRevision:UInt64
        let primary:ObjectIdentifier
        let secondary:ObjectIdentifier
        let primarySource:AmbientScene
        let secondarySource:AmbientScene
        let master:Double
        let blend:Double
        let output:AmbientOutputIdentity
    }
    struct MixerStereoBalanceRequest:Equatable {
        fileprivate let authorization:MixerAuditionRequest
        fileprivate let playback:StereoPlaybackProof
        fileprivate let revision:UInt64
        fileprivate let displayed:AmbientStereoBalanceChoice
    }
    struct MixerAuditionRequest:Equatable {
        fileprivate let owner:UUID
        fileprivate let revision:UInt64
        fileprivate let workspace:FocusWorkspaceMode
        fileprivate let visual:AmbientScene
        fileprivate let timer:SleepTimerState
        fileprivate let scheduleRevision:UInt64
        fileprivate let primary:ObjectIdentifier
        fileprivate let secondary:ObjectIdentifier
        fileprivate let master:Double
        fileprivate let blend:Double
    }
    fileprivate struct MixerQuickMuteProof:Equatable {
        let owner:UUID
        let window:ObjectIdentifier
        let workspace:FocusWorkspaceMode
        let visual:AmbientScene
        let timer:SleepTimerState
        let scheduleRevision:UInt64
        let playback:AmbientPlaybackControlIntent
        let primary:ObjectIdentifier
        let secondary:ObjectIdentifier
        let primarySource:AmbientScene
        let secondarySource:AmbientScene
        let overrideSource:AmbientScene?
        let configuredLayer:AmbientScene?
        let output:AmbientOutputIdentity
        let outputChannels:Int
        let blend:Double
        let fade:Int
        let nightLead:Int
    }
    struct MixerQuickMuteRequest:Equatable {
        fileprivate let proof:MixerQuickMuteProof
        fileprivate let revision:UInt64
        fileprivate let outputRevision:UInt64
        fileprivate let originalMaster:Double
    }
    struct MixerQuickRestoreRequest:Equatable {
        fileprivate let proof:MixerQuickMuteProof
        fileprivate let revision:UInt64
        fileprivate let outputRevision:UInt64
        let originalMaster:Double
    }
    private var currentWorkspace:FocusWorkspaceMode {
        FocusWorkspaceMode(rawValue:UserDefaults.standard.string(forKey:"workspace.mode") ?? "") ?? .focus
    }
    private var currentVisual:AmbientScene {
        AmbientScene(rawValue:UserDefaults.standard.string(forKey:"scene.v1") ?? "") ?? .rain
    }
    @discardableResult func openMixerAudition(owner:UUID,host:UIView,workspace:FocusWorkspaceMode,visual:AmbientScene,
                                             newSheet:Bool)->Bool {
        guard UIApplication.shared.applicationState == .active,
              host.window?.windowScene?.activationState == .foregroundActive,
              currentWorkspace==workspace,currentVisual==visual,
              auditionOwner==nil || auditionOwner==owner || newSheet else {return false}
        if auditionOwner==owner,auditionHost===host,auditionWorkspace==workspace,auditionVisual==visual {return true}
        // Opening another genuine mixer authorizer does not transport
        // balance to a different playback or automatically clear a valid
        // current lease on the same key window.
        invalidateMixerAudition(relinquish:true,preserveStereoLease:true)
        if let previous=stereoWindow,host.window !== previous {invalidateStereoBalance()}
        auditionOwner=owner;auditionHost=host;auditionWorkspace=workspace;auditionVisual=visual
        auditionRevision &+= 1
        reconcileStereoBalance()
        updateStereoOutputObserver()
        return true
    }
    private func steadyAudition(at now:Date)->Bool {
        guard auditionOwner != nil,auditionWorkspace==currentWorkspace,auditionVisual==currentVisual,
              auditionHost?.window?.windowScene?.activationState == .foregroundActive else {return false}
        return steadyDualPlayback(at:now)
    }
    private func steadyDualPlayback(at now:Date,referenceMaster:Double?=nil)->Bool {
        guard UIApplication.shared.applicationState == .active,isPlaying,!isAwaitingResume,
              !isSleepNightWindowVisible,sleepCompletedAt==nil,
              let requestedScene,let playingLayerScene,requestedScene != playingLayerScene,
              requestedScene==resolvedSource(visual:currentVisual),playingLayerScene==distinctLayer(visual:currentVisual),
              player?.isPlaying==true,layerPlayer?.isPlaying==true,retiringPlayer==nil,retiringLayer==nil else {return false}
        let original=AmbientMixGains.make(master:referenceMaster ?? volume,blend:blendFraction,sleepGain:1,hasDistinctSecondary:true)
        return AmbientAuditionChoice.permits(timer:sleepTimer,now:now,
            fadeSeconds:SleepRoutine.normalizedFade(sleepFadeSeconds),gentleOnset:gentleOnsetActive,base:original)
    }
    func mixerAuditionRequest(owner:UUID,at now:Date = .now)->MixerAuditionRequest? {
        guard auditionOwner==owner,steadyAudition(at:now),let workspace=auditionWorkspace,
              let visual=auditionVisual,let player,let layerPlayer else {return nil}
        return MixerAuditionRequest(owner:owner,revision:auditionRevision,workspace:workspace,visual:visual,
            timer:sleepTimer,scheduleRevision:sleepScheduleRevision,primary:ObjectIdentifier(player),
            secondary:ObjectIdentifier(layerPlayer),master:volume,blend:blendFraction)
    }
    /// Same original physical AV objects/output and still-mounted mixer
    /// authorization; the user can only set the existing master to zero
    /// or explicitly restore its exact previous positive value.
    private func quickMuteProof(owner:UUID,reference:Double,at now:Date)->MixerQuickMuteProof? {
        guard auditionOwner==owner,auditionWorkspace==currentWorkspace,auditionVisual==currentVisual,
              let window=auditionHost?.window,window.isKeyWindow,!window.isHidden,
              window.windowScene?.activationState == .foregroundActive,
              auditionChoice == .mixed,stereoBalanceChoice == .center,
              steadyDualPlayback(at:now,referenceMaster:reference),
              let player,let layerPlayer,let requestedScene,let playingLayerScene,
              abs(player.pan)<0.001,abs(layerPlayer.pan)<0.001,
              let output=currentOutputIdentity(),output==playbackOutput else {return nil}
        let quietKey=currentWorkspace == .focus ? "focus.quietWindow":"sleep.quietWindow"
        let channels=AVAudioSession.sharedInstance().outputNumberOfChannels
        guard channels>0,!UserDefaults.standard.bool(forKey:quietKey) else {return nil}
        return MixerQuickMuteProof(owner:owner,window:ObjectIdentifier(window),workspace:currentWorkspace,
            visual:currentVisual,timer:sleepTimer,scheduleRevision:sleepScheduleRevision,playback:playbackControlIntent,
            primary:ObjectIdentifier(player),secondary:ObjectIdentifier(layerPlayer),
            primarySource:requestedScene,secondarySource:playingLayerScene,overrideSource:overrideScene,
            configuredLayer:layerScene,output:output,outputChannels:channels,
            blend:blendFraction,fade:sleepFadeSeconds,nightLead:sleepNightWindowMinutes)
    }
    func mixerQuickMuteRequest(owner:UUID,at now:Date = .now)->MixerQuickMuteRequest? {
        guard AmbientQuickMuteAction.mute.target(current:volume,blend:blendFraction,timer:sleepTimer,at:now,
                  fadeSeconds:SleepRoutine.normalizedFade(sleepFadeSeconds),gentleOnset:gentleOnsetActive)==0,
              let proof=quickMuteProof(owner:owner,reference:volume,at:now) else {return nil}
        // The real pair must be playing and its configured steady gains
        // positive. Do not hide the control during a brief AV gain ramp:
        // raw player.volume is not observable SwiftUI state. The actual
        // native fixture separately proves both positive and zero gains.
        return MixerQuickMuteRequest(proof:proof,revision:auditionRevision,outputRevision:stereoRevision,originalMaster:volume)
    }
    func muteMixerQuickly(_ request:MixerQuickMuteRequest,at now:Date = .now)->MixerQuickRestoreRequest? {
        guard now.timeIntervalSinceReferenceDate.isFinite else {return nil}
        tickSleep(now:now)
        guard mixerQuickMuteRequest(owner:request.proof.owner,at:now)==request else {return nil}
        // Intentionally write the original master setting. Closing never
        // restores it; no new preference/lease or automatic sound action.
        volume=0
        guard volume==0,quickMuteProof(owner:request.proof.owner,reference:request.originalMaster,at:now)==request.proof else {return nil}
        return MixerQuickRestoreRequest(proof:request.proof,revision:auditionRevision,outputRevision:stereoRevision,
                                        originalMaster:request.originalMaster)
    }
    func canRestoreMixerQuickly(_ request:MixerQuickRestoreRequest,at now:Date = .now)->Bool {
        guard auditionRevision==request.revision,stereoRevision==request.outputRevision,
              AmbientQuickMuteAction.restore(request.originalMaster).target(
                current:volume,blend:blendFraction,timer:sleepTimer,at:now,
                fadeSeconds:SleepRoutine.normalizedFade(sleepFadeSeconds),gentleOnset:gentleOnsetActive)==request.originalMaster else {return false}
        return quickMuteProof(owner:request.proof.owner,reference:request.originalMaster,at:now)==request.proof
    }
    @discardableResult func restoreMixerQuickly(_ request:MixerQuickRestoreRequest,at now:Date = .now)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite else {return false}
        tickSleep(now:now)
        guard canRestoreMixerQuickly(request,at:now) else {return false}
        volume=request.originalMaster
        return volume==request.originalMaster
    }
    func mixerAuditionChoice(owner:UUID)->AmbientAuditionChoice {
        auditionOwner==owner ? auditionChoice:.mixed
    }
    @discardableResult func selectMixerAudition(_ choice:AmbientAuditionChoice,request:MixerAuditionRequest,at now:Date = .now)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite else {return false}
        tickSleep(now:now)
        guard mixerAuditionRequest(owner:request.owner,at:now)==request else {return false}
        if choice != .mixed {invalidateStereoBalance()}
        auditionChoice=choice;auditionRevision &+= 1
        applyGain(fade:0.12)
        return auditionOwner==request.owner && auditionChoice==choice
    }
    // Revocation invalidates old rendered intents even when the UI currently
    // displays the original mix. Restore only to the CURRENT real envelope.
    func invalidateMixerAudition(owner:UUID?=nil,relinquish:Bool=false,restore:Bool=true,
                                 preserveStereoLease:Bool=false) {
        // All existing ownerless new playback/schedule/configuration paths
        // revoke balance before a player can retire or a new intent attaches.
        // A particular UI sheet disappearing only revokes its authorization.
        if owner==nil && !preserveStereoLease {invalidateStereoBalance()}
        else {reconcileStereoBalance()}
        guard let current=auditionOwner,owner==nil || owner==current else {return}
        let wasSelected=auditionChoice != .mixed
        auditionChoice = .mixed
        auditionRevision &+= 1
        if relinquish {auditionOwner=nil;auditionHost=nil;auditionWorkspace=nil;auditionVisual=nil}
        updateStereoOutputObserver()
        if wasSelected && restore {applyGain(fade:0.12)}
    }

    private func currentStereoOutput(primary:AVAudioPlayer,secondary:AVAudioPlayer)->AmbientOutputIdentity? {
        let session=AVAudioSession.sharedInstance()
        let outputs=session.currentRoute.outputs
        guard outputs.count==1,let port=outputs.first,
              let actual=outputIdentity(outputs),actual==playbackOutput else {return nil}
        // Require a known actual stereo transport and the actual output
        // channel count; an unverified route, receiver or voice transport
        // cannot authorize an effect. Transport is not a headphone claim.
        switch port.portType {
        case .builtInSpeaker,.headphones,.bluetoothA2DP,.usbAudio,.lineOut,.HDMI,.displayPort:break
        default:return nil
        }
        guard AmbientStereoBalanceChoice.permits(primaryChannels:primary.numberOfChannels,
                secondaryChannels:secondary.numberOfChannels,outputChannels:session.outputNumberOfChannels,
                routeVerified:true,mono:UIAccessibility.isMonoAudioEnabled) else {return nil}
        return actual
    }
    private func currentStereoProof(window:UIWindow,at now:Date)->StereoPlaybackProof? {
        let workspace=currentWorkspace,visual=currentVisual
        let quietKey=workspace == .focus ? "focus.quietWindow":"sleep.quietWindow"
        guard window.isKeyWindow,!window.isHidden,window.windowScene?.activationState == .foregroundActive,
              !UserDefaults.standard.bool(forKey:quietKey),auditionChoice == .mixed,steadyDualPlayback(at:now),
              let player,let layerPlayer,let requestedScene,let playingLayerScene,
              let output=currentStereoOutput(primary:player,secondary:layerPlayer) else {return nil}
        let target=AmbientMixGains.make(master:volume,blend:blendFraction,sleepGain:1,hasDistinctSecondary:true)
        guard abs(Double(player.volume)-target.primary)<0.002,
              abs(Double(layerPlayer.volume)-target.secondary)<0.002 else {return nil}
        return StereoPlaybackProof(window:ObjectIdentifier(window),workspace:workspace,visual:visual,
            timer:sleepTimer,scheduleRevision:sleepScheduleRevision,primary:ObjectIdentifier(player),
            secondary:ObjectIdentifier(layerPlayer),primarySource:requestedScene,secondarySource:playingLayerScene,
            master:volume,blend:blendFraction,output:output)
    }
    func mixerStereoBalanceRequest(owner:UUID,at now:Date = .now)->MixerStereoBalanceRequest? {
        guard let authorization=mixerAuditionRequest(owner:owner,at:now),let window=auditionHost?.window,
              let proof=currentStereoProof(window:window,at:now),
              stereoLease==nil || stereoLease==proof else {return nil}
        return MixerStereoBalanceRequest(authorization:authorization,playback:proof,revision:stereoRevision,
                                         displayed:stereoBalanceChoice)
    }
    @discardableResult func selectMixerStereoBalance(_ choice:AmbientStereoBalanceChoice,request:MixerStereoBalanceRequest,at now:Date = .now)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite else {return false}
        if sleepTimer.isExpired(at:now) {tickSleep(now:now)}
        else if sleepTimer.isActive {refreshSleepNightWindow(at:now)}
        reconcileStereoBalance(at:now)
        guard mixerStereoBalanceRequest(owner:request.authorization.owner,at:now)==request,
              let window=auditionHost?.window,let player,let layerPlayer else {return false}
        if choice == .center {invalidateStereoBalance();return true}
        // The only two commands: the same modest pan on the original pair.
        // No volume ramp, setCategory, activation, source or deadline write.
        player.pan=choice.pan;layerPlayer.pan=choice.pan
        // Re-read actual route/Mono/window and original playback after both
        // synchronous AV commands; a concurrent output change is no consent.
        guard currentStereoProof(window:window,at:.now)==request.playback,
              abs(player.pan-choice.pan)<0.001,abs(layerPlayer.pan-choice.pan)<0.001 else {
            player.pan=0;layerPlayer.pan=0;invalidateStereoBalance();return false
        }
        stereoWindow=window;stereoLease=request.playback
        stereoBalanceChoice=choice;stereoRevision &+= 1
        updateStereoOutputObserver()
        return true
    }
    func invalidateStereoBalance() {
        // Invalidate a stale centered menu too (e.g. a changed mono/route
        // returning to its old value must not resurrect an earlier action).
        stereoRevision &+= 1
        if stereoLease != nil || stereoBalanceChoice != .center {
            player?.pan=0;layerPlayer?.pan=0
            retiringPlayer?.pan=0;retiringLayer?.pan=0
        }
        stereoLease=nil;stereoWindow=nil;stereoBalanceChoice = .center
        updateStereoOutputObserver()
    }
    func reconcileStereoBalance(at now:Date = .now) {
        guard let lease=stereoLease else {return}
        guard let window=stereoWindow,currentStereoProof(window:window,at:now)==lease,
              let player,let layerPlayer,
              abs(player.pan-stereoBalanceChoice.pan)<0.001,
              abs(layerPlayer.pan-stereoBalanceChoice.pan)<0.001 else {
            invalidateStereoBalance();return
        }
    }
    func stereoWindowLost(_ window:UIWindow?) {
        guard let window,window===stereoWindow || window===auditionHost?.window else {return}
        invalidateStereoBalance()
    }
    // Apple's current output-channel property is KVO-observable. Listen
    // only while a real mixer authorizer or current pan lease exists, and
    // reconcile on MainActor; no new timer/periodic route query.
    private func updateStereoOutputObserver() {
        if auditionOwner==nil && stereoLease==nil {
            stereoOutputObservation?.invalidate();stereoOutputObservation=nil;stereoOutputObserverID=nil
        } else if stereoOutputObservation==nil {
            let id=UUID()
            stereoOutputObserverID=id
            stereoOutputObservation=AVAudioSession.sharedInstance().observe(\.outputNumberOfChannels,options:[.new]) { [weak self] _,_ in
                Task { @MainActor [weak self] in
                    guard let self,self.stereoOutputObserverID==id else {return}
                    self.invalidateStereoBalance()
                }
            }
        }
    }
    private(set) var layerScene: AmbientScene?
    var blendFraction: Double = 0.35 {
        didSet {
            invalidateMixerAudition(restore:false)
            UserDefaults.standard.set(AmbientMixGains.unit(blendFraction),forKey:"ambient.blendFraction")
            if !batchingPreset {applyGain(fade:0.15)}
        }
    }
    @ObservationIgnored private var fadeTask: Task<Void, Never>?
    @ObservationIgnored private var sleepTask: Task<Void, Never>?
    // Captured only by a genuinely new idle timed start. The phase comes
    // from the existing timer's departure, never a second start Date.
    @ObservationIgnored private var gentleOnsetActive=false
    var gentleSleepOnsetEnabled=false {
        didSet {UserDefaults.standard.set(gentleSleepOnsetEnabled,forKey:"ambient.gentleSleepOnset")}
    }
    #if DEBUG
    private struct GentleOnsetTrace {
        let timer:SleepTimerState
        var primary:ObjectIdentifier?
        var secondary:ObjectIdentifier?
        var steps=0
        var positiveSubunit=false
        var invalid=false
        var completed=false
    }
    @ObservationIgnored private var gentleOnsetTrace:GentleOnsetTrace?
    /// Test-only, no player retention or persisted state. Observe the exact
    /// production commands sent to the actual original wind-down players.
    private struct WindDownGainTrace {
        let timer:SleepTimerState
        let primary:ObjectIdentifier
        let secondary:ObjectIdentifier
        let master:Double
        let blend:Double
        let fadeSeconds:Int
        var verifiedCount=0
        var verifiedPositiveCount=0
        var invalid=false
        var lastTarget:Double?=nil
        var reachedZeroTarget=false
    }
    @ObservationIgnored private var windDownGainTrace:WindDownGainTrace?
    // Original one-shot host-acknowledged timeline actions must not be
    // restarted when later safety fixtures mount a new real schedule.
    @ObservationIgnored var previewNightControlsOriginalCompleted=false
    #endif
    private(set) var sleepTimer = SleepTimerState()
    // Ephemeral editor conflict token, not another clock or persisted state.
    // Every real new schedule or explicit/natural clear invalidates old drafts.
    private(set) var sleepScheduleRevision:UInt64=0
    private(set) var sleepCompletedAt:Date?
    private(set) var dismissedSleepCurtainAt:Date?
    /// Existing natural completion, with the actual AV teardown checked.
    /// A new request, safety stop or timer invalidates this read-only snapshot.
    /// The combined explicit start-and-hide action is deliberately narrower
    /// than ordinary Start. Never take over an undated, held, retiring or
    /// safety-stopped request, or an undismissed natural completion.
    /// Read-only scope for the idle visual picker. Unlike start permission,
    /// it never accepts any previous natural completion, even if dismissed.
    var permitsIdleSleepGallery:Bool {
        sleepCompletedAt==nil && !sleepTimer.isActive && !hasPlaybackRequest && requestedScene==nil &&
            player==nil && layerPlayer==nil && retiringPlayer==nil && retiringLayer==nil &&
            safetyStopNotice==nil
    }

    var permitsDirectClosedSleepStart:Bool {
        let completionCleared=sleepCompletedAt==nil || dismissedSleepCurtainAt==sleepCompletedAt
        return completionCleared && !sleepTimer.isActive && !hasPlaybackRequest && requestedScene==nil &&
            player==nil && layerPlayer==nil && retiringPlayer==nil && retiringLayer==nil &&
            safetyStopNotice==nil
    }
    var currentSleepStopReceipt:SleepStopReceipt? {
        SleepStopReceipt.resolve(completedAt:sleepCompletedAt,dismissedAt:dismissedSleepCurtainAt,
            revision:sleepScheduleRevision,timer:sleepTimer,
            hasPlaybackRequest:hasPlaybackRequest || requestedScene != nil,
            playersReleased:player == nil && layerPlayer == nil && retiringPlayer == nil && retiringLayer == nil,
            safetyStopped:safetyStopNotice != nil)
    }
    private var sleepNightWindow = SleepNightWindowState()
    private(set) var sleepNightWindowMinutes = 0
    var isSleepNightWindowVisible: Bool { sleepNightWindow.visible }
    /// Read-only projection of a session-scoped restoration, not a preference.
    var hasRestoredCurrentSleepWindow:Bool {
        guard let deadline=sleepTimer.deadline else {return false}
        return sleepNightWindow.restoredDeadline == deadline
    }

    func setSleepNightWindowMinutes(_ minutes: Int) {
        let lead = SleepNightWindowState.normalizedLead(minutes)
        guard sleepNightWindowMinutes != lead else { return }
        invalidateMixerAudition()
        sleepNightWindowMinutes = lead
        UserDefaults.standard.set(lead, forKey: "sleep.nightWindowLead")
        refreshSleepNightWindow()
        rescheduleSleepWake()
    }

    /// Restore this session's scenery without changing audio or manual quiet mode.
    func restoreSleepNightWindow() {
        let deadline = sleepTimer.deadline ?? sleepCompletedAt
        var restored = sleepNightWindow
        restored.restore(deadline: deadline)
        if restored != sleepNightWindow { sleepNightWindow = restored }
    }

    func dismissSleepCurtain() {
        dismissedSleepCurtainAt = sleepCompletedAt
        restoreSleepNightWindow()
    }

    private func refreshSleepNightWindow(at now: Date = .now) {
        var updated = sleepNightWindow
        updated.reconcile(deadline: sleepTimer.deadline, completedAt: sleepCompletedAt,
                          leadMinutes: sleepNightWindowMinutes, now: now)
        if updated != sleepNightWindow { sleepNightWindow = updated }
    }
    private var interruption = AmbientInterruptionState()
    private var sourceSelection = AmbientSourceSelection()
    var overrideScene: AmbientScene? { sourceSelection.independentKey.flatMap(AmbientScene.init(rawValue:)) }
    private var requestedScene: AmbientScene?
    @ObservationIgnored private var playbackOutput:AmbientOutputIdentity?
    // Only this anonymous category is visible; identity checks remain private
    // and unchanged. No output name, UID or route history reaches the view.
    private var observedOutputCategory:AmbientOutputCategory = .unknown
    // One transient explanation, set only after the existing safety stop
    // actually released the sound. No stored route details or new audio intent.
    private var safetyStopNotice:AmbientSafetyStopNotice?
    var outputPresentation:AmbientOutputPresentation {
        .resolve(playing:isPlaying,awaitingResume:isAwaitingResume,output:observedOutputCategory,
                 safetyStop:safetyStopNotice)
    }
    var masterLevel:AmbientMasterLevel {AmbientMasterLevel(volume)}
    var outputReadout:AmbientOutputReadout {AmbientOutputReadout(status:outputPresentation,master:masterLevel)}
    @ObservationIgnored private var interruptedPrimary:AmbientLoopBookmark?
    @ObservationIgnored private var interruptedSecondary:AmbientLoopBookmark?
    private(set) var isPlaying = false
    var isAwaitingResume: Bool { interruption.isAwaitingResume }
    var hasPlaybackRequest: Bool { isPlaying || isAwaitingResume }
    /// Observe the revision alongside real playback/sleep state when rendering
    /// an action. Schedule changes are infrequent, not a new clock or polling.
    var playbackControlIntent: AmbientPlaybackControlIntent {
        AmbientPlaybackControlIntent(revision: sleepScheduleRevision, timer: sleepTimer,
                                     playing: isPlaying, awaitingResume: isAwaitingResume)
    }
    var playbackLabel: String { playbackControlIntent.action.label }
    var errorMessage: String?
    static let supportedSleepFades = SleepRoutine.supportedFades
    var sleepFadeSeconds: Int = 30 {
        didSet {
            invalidateMixerAudition(restore:false)
            UserDefaults.standard.set(sleepFadeSeconds, forKey: "ambient.sleepFadeSeconds")
            if !batchingPreset {applyGain(fade:0.3);rescheduleSleepWake()}
        }
    }
    var volume: Double = 0.36 {
        didSet {
            invalidateMixerAudition(restore:false)
            if !batchingPreset {applyGain()}
            UserDefaults.standard.set(volume, forKey: "ambient.volume")
        }
    }
    init() {
        gentleSleepOnsetEnabled=UserDefaults.standard.bool(forKey:"ambient.gentleSleepOnset")
        sleepNightWindowMinutes = SleepNightWindowState.normalizedLead(UserDefaults.standard.integer(forKey: "sleep.nightWindowLead"))
        if let saved = UserDefaults.standard.object(forKey: "ambient.volume") as? Double { volume = min(max(saved, 0), 1) }
        if let saved = UserDefaults.standard.object(forKey: "ambient.sleepFadeSeconds") as? Int,
           Self.supportedSleepFades.contains(saved) { sleepFadeSeconds = saved }
        if let raw=UserDefaults.standard.string(forKey:"ambient.independentSource"),let value=AmbientScene(rawValue:raw) {
            sourceSelection.choose(value.rawValue)
        }
        if let raw=UserDefaults.standard.string(forKey:"ambient.layerScene") {
            layerScene=AmbientScene(rawValue:raw)
        }
        if let saved=UserDefaults.standard.object(forKey:"ambient.blendFraction") as? Double {
            blendFraction=AmbientMixGains.unit(saved)
        }
    }
    func resolvedSource(visual scene:AmbientScene)->AmbientScene {
        AmbientScene(rawValue:sourceSelection.resolvedKey(visualKey:scene.rawValue)) ?? scene
    }
    func sourcePresentation(visual scene:AmbientScene)->AmbientSourcePresentation {
        AmbientSourcePresentation.resolve(visualKey:scene.rawValue,independentKey:overrideScene?.rawValue,
            configuredLayerKey:layerScene?.rawValue,requestedKey:requestedScene?.rawValue,
            playingLayerKey:playingLayerScene?.rawValue,playing:isPlaying,awaitingResume:isAwaitingResume)
    }
    func blendSetting(visual scene:AmbientScene)->AmbientBlendSetting {
        AmbientBlendSetting(primaryKey:resolvedSource(visual:scene).rawValue,
            configuredLayerKey:distinctLayer(visual:scene)?.rawValue,
            blend:blendFraction,actual:sourcePresentation(visual:scene))
    }
    /// Process-local player identities additionally prevent a stale visual
    /// action from pinning another pair of actual playback objects.
    struct VisualOnlyWindowRequest:Equatable {
        let intent:AmbientVisualOnlyIntent
        fileprivate let primary:ObjectIdentifier?
        fileprivate let secondary:ObjectIdentifier?
    }

    func visualOnlyWindowRequest(owner:FocusWorkspaceMode,visual:AmbientScene)->VisualOnlyWindowRequest? {
        let defaults=UserDefaults.standard
        let actualOwner=FocusWorkspaceMode(rawValue:defaults.string(forKey:"workspace.mode") ?? "") ?? .focus
        let actualVisual=AmbientScene(rawValue:defaults.string(forKey:"scene.v1") ?? "") ?? .rain
        // Verify the actual high-level owner, not just a retained view's
        // binding. A missing real player is not an actual playing request.
        guard actualOwner==owner,actualVisual==visual,
              !isPlaying || player?.isPlaying==true,
              let intent=AmbientVisualOnlyIntent(ownerKey:owner.rawValue,visualKey:visual.rawValue,
                independentKey:overrideScene?.rawValue,requestedKey:requestedScene?.rawValue,
                configuredLayerKey:layerScene?.rawValue,actualLayerKey:playingLayerScene?.rawValue,
                localSelected:defaults.bool(forKey:"rain.useVideo"),onlineSelected:defaults.bool(forKey:"rain.useBilibili"),
                timer:sleepTimer,revision:sleepScheduleRevision,playing:isPlaying,awaitingResume:isAwaitingResume) else {return nil}
        return VisualOnlyWindowRequest(intent:intent,primary:player.map{ObjectIdentifier($0)},
                                       secondary:layerPlayer.map{ObjectIdentifier($0)})
    }

    /// Called only for the explicitly chosen built-in visual and current
    /// displayed request. The caller then changes its existing scene binding
    /// synchronously. Do NOT call changeScene or activate any audio here.
    @discardableResult func preserveSoundForWindow(_ request:VisualOnlyWindowRequest,owner:FocusWorkspaceMode,
                                                   visual:AmbientScene,target:AmbientScene,at now:Date = .now)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite else {return false}
        tickSleep(now:now)
        guard let current=visualOnlyWindowRequest(owner:owner,visual:visual),current==request,
              request.intent.permits(current:current.intent,targetKey:target.rawValue,at:now),
              let source=AmbientScene(rawValue:request.intent.sourceKey) else {return false}
        // This is the user's explicit selection of the original source.
        // Use the existing persisted preference; no new request/revision,
        // interruption bookmark, layer, player or cutoff is changed.
        invalidateMixerAudition()
        sourceSelection.choose(source.rawValue)
        UserDefaults.standard.set(source.rawValue,forKey:"ambient.independentSource")
        return true
    }

    /// Actual current steady timed dual playback. This is a conservative
    /// preview authorization using the existing visual-only transaction.
    /// The scheduler, original route/players and configured mix stay intact.
    struct ActiveSleepWindowPreviewRequest:Equatable {
        let visual:VisualOnlyWindowRequest
        fileprivate let settings:SleepCutoffAdjustmentSettings
        fileprivate let output:AmbientOutputIdentity
        fileprivate let volume:Double
        fileprivate let blend:Double
    }
    func activeSleepWindowPreviewRequest(visual:AmbientScene,at now:Date = .now)->ActiveSleepWindowPreviewRequest? {
        let defaults=UserDefaults.standard,settings=adjustmentSettings()
        guard !defaults.bool(forKey:"rain.useVideo"),!defaults.bool(forKey:"rain.useBilibili"),
              !defaults.bool(forKey:"sleep.stillScene"),safetyStopNotice==nil,
              auditionChoice == .mixed,stereoBalanceChoice == .center,
              SleepActiveGalleryPolicy.permits(timer:sleepTimer,settings:settings,at:now),
              steadyDualPlayback(at:now),let output=currentOutputIdentity(),output==playbackOutput,
              let primary=player,let secondary=layerPlayer,
              let request=visualOnlyWindowRequest(owner:.sleep,visual:visual) else {return nil}
        let target=AmbientMixGains.make(master:volume,blend:blendFraction,sleepGain:1,hasDistinctSecondary:true)
        guard abs(Double(primary.volume)-target.primary)<0.002,
              abs(Double(secondary.volume)-target.secondary)<0.002 else {return nil}
        return ActiveSleepWindowPreviewRequest(visual:request,settings:settings,output:output,volume:volume,blend:blendFraction)
    }

    @discardableResult func applyActiveSleepWindowPreview(_ request:ActiveSleepWindowPreviewRequest,
                                                          visual:AmbientScene,target:AmbientScene,at now:Date = .now)->Bool {
        guard activeSleepWindowPreviewRequest(visual:visual,at:now)==request else {return false}
        // The original explicit choice keeps the same sound independent until
        // the user restores following. Never call changeScene or start here.
        return preserveSoundForWindow(request.visual,owner:.sleep,visual:visual,target:target,at:now)
    }

    /// The saved-window action is a precise, current audio snapshot, not
    /// a stored favorite's audio fields. It includes real player identities
    /// and the actual cutoff/intent/configuration before any visual write.
    struct SavedWindowSoundRequest:Equatable {
        fileprivate let owner:FocusWorkspaceMode
        fileprivate let visual:AmbientScene
        fileprivate let target:AmbientScene
        let plan:SavedWindowAudioPlan
        fileprivate let independent:AmbientScene?
        fileprivate let requested:AmbientScene?
        fileprivate let layer:AmbientScene?
        fileprivate let activeLayer:AmbientScene?
        fileprivate let playback:AmbientPlaybackControlIntent
        fileprivate let timer:SleepTimerState
        fileprivate let primary:ObjectIdentifier?
        fileprivate let secondary:ObjectIdentifier?
        fileprivate let volume:Double
        fileprivate let blend:Double
        fileprivate let fade:Int
        fileprivate let nightLead:Int
        fileprivate let local:Bool
        fileprivate let online:Bool
        fileprivate let activeFollow:VisualOnlyWindowRequest?
    }

    func savedWindowSoundRequest(owner:FocusWorkspaceMode,visual:AmbientScene,target:AmbientScene)->SavedWindowSoundRequest? {
        let defaults=UserDefaults.standard
        let actualOwner=FocusWorkspaceMode(rawValue:defaults.string(forKey:"workspace.mode") ?? "") ?? .focus
        let actualVisual=AmbientScene(rawValue:defaults.string(forKey:"scene.v1") ?? "") ?? .rain
        let local=defaults.bool(forKey:"rain.useVideo"),online=defaults.bool(forKey:"rain.useBilibili")
        guard owner==actualOwner,visual==actualVisual,
              !isPlaying || player?.isPlaying==true,
              !isAwaitingResume || (player==nil && layerPlayer==nil),
              hasPlaybackRequest || (player==nil && layerPlayer==nil),
              let plan=SavedWindowAudioPlan.resolve(visualKey:visual.rawValue,targetKey:target.rawValue,
                  independentKey:overrideScene?.rawValue,requestedKey:requestedScene?.rawValue,
                  playing:isPlaying,awaitingResume:isAwaitingResume,localSelected:local,onlineSelected:online) else {return nil}
        var activeFollow:VisualOnlyWindowRequest?
        if case .pinOriginal=plan,hasPlaybackRequest {
            guard let current=visualOnlyWindowRequest(owner:owner,visual:visual),
                  current.intent.allowsTarget(target.rawValue) else {return nil}
            activeFollow=current
        }
        return SavedWindowSoundRequest(owner:owner,visual:visual,target:target,plan:plan,independent:overrideScene,
            requested:requestedScene,layer:layerScene,activeLayer:playingLayerScene,playback:playbackControlIntent,
            timer:sleepTimer,primary:player.map {ObjectIdentifier($0)},secondary:layerPlayer.map {ObjectIdentifier($0)},
            volume:volume,blend:blendFraction,fade:sleepFadeSeconds,nightLead:sleepNightWindowMinutes,
            local:local,online:online,activeFollow:activeFollow)
    }

    @discardableResult func preserveSoundForSavedWindow(_ request:SavedWindowSoundRequest,at now:Date = .now)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite else {return false}
        tickSleep(now:now)
        guard let current=savedWindowSoundRequest(owner:request.owner,visual:request.visual,target:request.target),
              current==request,!sleepTimer.isExpired(at:now) else {return false}
        invalidateMixerAudition()
        switch request.plan {
        case .keepSelection:
            return true
        case .pinOriginal(let key):
            if let follow=request.activeFollow {
                // Exactly the existing explicit live/awaiting source pin;
                // no changeScene, player restart or interruption recovery.
                return preserveSoundForWindow(follow,owner:request.owner,visual:request.visual,target:request.target,at:now)
            }
            // An idle source is the user's next planned recording, not a
            // playing one. Pin it explicitly without any request or player.
            guard !hasPlaybackRequest,requestedScene==nil,player==nil,layerPlayer==nil,
                  let source=AmbientScene(rawValue:key) else {return false}
            sourceSelection.choose(source.rawValue)
            UserDefaults.standard.set(source.rawValue,forKey:"ambient.independentSource")
            return true
        }
    }

    /// Read-only ownership evidence for a terminal rest preparation.
    /// Only built-in, steady untimed playback or genuine silence qualifies.
    /// A pending recovery, completed night curtain, external movie, or
    /// in-flight crossfade stays on its original ordinary navigation path.
    struct ArrivalRestAudioSnapshot:Equatable {
        fileprivate let visual:AmbientScene
        fileprivate let selection:AmbientSourceSelection
        fileprivate let requested:AmbientScene?
        fileprivate let configuredLayer:AmbientScene?
        fileprivate let actualLayer:AmbientScene?
        fileprivate let primary:ObjectIdentifier?
        fileprivate let secondary:ObjectIdentifier?
        fileprivate let output:AmbientOutputIdentity?
        fileprivate let interruption:AmbientInterruptionState
        fileprivate let volume:Double
        fileprivate let blend:Double
        fileprivate let fade:Int
        fileprivate let nightLead:Int
        fileprivate let gentle:Bool
        fileprivate let control:AmbientPlaybackControlIntent
    }

    #if DEBUG && targetEnvironment(simulator)
    /// A new built-in visual is the sole expected snapshot difference in
    /// the actual silent departure inspection fixture.
    func previewDepartureWindowAudioUnchanged(_ original:ArrivalRestAudioSnapshot,visual:AmbientScene)->Bool {
        guard let current=arrivalRestAudioSnapshot(visual:visual) else {return false}
        return current==ArrivalRestAudioSnapshot(visual:visual,selection:original.selection,requested:original.requested,
            configuredLayer:original.configuredLayer,actualLayer:original.actualLayer,primary:original.primary,
            secondary:original.secondary,output:original.output,interruption:original.interruption,
            volume:original.volume,blend:original.blend,fade:original.fade,nightLead:original.nightLead,
            gentle:original.gentle,control:original.control)
    }
    #endif
    func arrivalRestAudioSnapshot(visual:AmbientScene)->ArrivalRestAudioSnapshot? {
        let defaults=UserDefaults.standard
        let actualVisual=AmbientScene(rawValue:defaults.string(forKey:"scene.v1") ?? "") ?? .rain
        guard actualVisual==visual,!defaults.bool(forKey:"rain.useVideo"),!defaults.bool(forKey:"rain.useBilibili"),
              !sleepTimer.isActive,!isAwaitingResume,sleepCompletedAt==nil,!isSleepNightWindowVisible,
              safetyStopNotice==nil,retiringPlayer==nil,retiringLayer==nil,
              volume.isFinite,blendFraction.isFinite else {return nil}
        if isPlaying {
            guard player?.isPlaying==true,requestedScene==resolvedSource(visual:visual),
                  playingLayerScene==distinctLayer(visual:visual),
                  (playingLayerScene==nil ? layerPlayer==nil:layerPlayer?.isPlaying==true) else {return nil}
        } else {
            guard !hasPlaybackRequest,requestedScene==nil,player==nil,layerPlayer==nil else {return nil}
        }
        return captureArrivalRestAudio(visual:visual)
    }

    private func captureArrivalRestAudio(visual:AmbientScene)->ArrivalRestAudioSnapshot {
        ArrivalRestAudioSnapshot(visual:visual,selection:sourceSelection,requested:requestedScene,
            configuredLayer:layerScene,actualLayer:playingLayerScene,primary:player.map{ObjectIdentifier($0)},
            secondary:layerPlayer.map{ObjectIdentifier($0)},output:playbackOutput,interruption:interruption,
            volume:volume,blend:blendFraction,fade:sleepFadeSeconds,nightLead:sleepNightWindowMinutes,
            gentle:gentleSleepOnsetEnabled,control:playbackControlIntent)
    }

    struct TimedSittingRequest:Equatable {
        let timer:SleepTimerState
        let revision:UInt64
        fileprivate let audio:ArrivalRestAudioSnapshot
        fileprivate let settings:SleepCutoffAdjustmentSettings
    }

    /// Capture the currently playing pair, original output and full cutoff.
    /// Read-only; a held, muted, fading or retiring request cannot offer it.
    func timedSittingRequest(visual:AmbientScene,at now:Date = .now)->TimedSittingRequest? {
        let defaults=UserDefaults.standard,settings=adjustmentSettings(),control=playbackControlIntent
        guard currentWorkspace == .sleep,currentVisual==visual,
              !defaults.bool(forKey:"rain.useVideo"),!defaults.bool(forKey:"rain.useBilibili"),
              !defaults.bool(forKey:"sleep.stillScene"),safetyStopNotice==nil,
              auditionChoice == .mixed,stereoBalanceChoice == .center,!gentleOnsetActive,
              SleepTimedSittingPolicy.permits(timer:sleepTimer,settings:settings,control:control,
                  revision:sleepScheduleRevision,steady:steadyDualPlayback(at:now),at:now),
              let output=currentOutputIdentity(),output==playbackOutput,
              let primary=player,let secondary=layerPlayer else {return nil}
        let target=AmbientMixGains.make(master:volume,blend:blendFraction,sleepGain:1,hasDistinctSecondary:true)
        guard target.primary>0,target.secondary>0,abs(Double(primary.volume)-target.primary)<0.002,
              abs(Double(secondary.volume)-target.secondary)<0.002 else {return nil}
        return TimedSittingRequest(timer:sleepTimer,revision:sleepScheduleRevision,
            audio:captureArrivalRestAudio(visual:visual),settings:settings)
    }

    /// The explicit confirmation removes only the exact original cutoff.
    /// The original cancellation never creates audio; due completion wins.
    @discardableResult func cancelTimedSleepForSitting(_ request:TimedSittingRequest,
                                                      visual:AmbientScene,at now:Date = .now)->Bool {
        guard timedSittingRequest(visual:visual,at:now)==request,
              let deadline=request.timer.deadline else {return false}
        return cancelSleepTimerKeepingSound(expectedDeadline:deadline,expectedRevision:request.revision,at:now)
    }

    /// The workspace handoff would relinquish an active audition or
    /// stereo balance. Do not offer a mid-study rest in those states.
    func pausedStudyRestAudioSnapshot(visual:AmbientScene)->ArrivalRestAudioSnapshot? {
        guard auditionChoice == .mixed,stereoBalanceChoice == .center,!gentleOnsetActive else {return nil}
        if isPlaying {
            guard let output=currentOutputIdentity(),output==playbackOutput else {return nil}
        }
        return arrivalRestAudioSnapshot(visual:visual)
    }

    /// Existing steady playback only; the actual output, recording IDs,
    /// gain configuration and current unmasked mix are captured together.
    func untimedAppointmentAudioSnapshot(visual:AmbientScene,minutes:Int)->ArrivalRestAudioSnapshot? {
        guard UserDefaults.standard.string(forKey:"workspace.mode")==FocusWorkspaceMode.sleep.rawValue,
              let output=currentOutputIdentity(),output==playbackOutput,
              auditionChoice == .mixed,stereoBalanceChoice == .center,!gentleOnsetActive,
              let snapshot=arrivalRestAudioSnapshot(visual:visual),
              SleepUntimedAppointmentPolicy.permits(timer:sleepTimer,minutes:minutes,
                fadeSeconds:SleepRoutine.normalizedFade(sleepFadeSeconds),quietLead:sleepNightWindowMinutes,
                playing:isPlaying,awaitingResume:isAwaitingResume,positiveMaster:masterLevel.value.map{$0>0} == true,
                stable:true,ownerActive:true,blocked:false) else {return nil}
        return snapshot
    }

    /// Unlike the ordinary Start action, this path is forbidden to create
    /// playback if the previously rendered untimed sound is now gone.
    @discardableResult func appointPlayingUntimedSleep(_ draft:SleepRelativeStartDraft,visual:AmbientScene,
                                                        expected:ArrivalRestAudioSnapshot)->Bool {
        let now=Date.now
        guard untimedAppointmentAudioSnapshot(visual:visual,minutes:draft.minutes)==expected,
              let primary=player,primary.isPlaying,let cutoff=draft.resolvedDeadline(
                currentRevision:sleepScheduleRevision,timer:sleepTimer,now:now) else {return false}
        let target=AmbientMixGains.make(master:volume,blend:blendFraction,sleepGain:1,hasDistinctSecondary:layerPlayer?.isPlaying == true)
        guard abs(Double(primary.volume)-target.primary)<0.002,
              layerPlayer.map({abs(Double($0.volume)-target.secondary)<0.002}) ?? (target.secondary==0) else {return false}
        return installSleepSchedule(cutoff:cutoff,at:now,scene:visual,existingPlaybackOnly:true)
    }

    /// Review-only local favorite capture. A current built-in scene and
    /// truly idle environment are required in either original workspace.
    /// This never creates, restores or starts any audio or changes a timer.
    func favoriteReplacementSnapshot(owner:FocusWorkspaceMode,visual:AmbientScene)->ArrivalRestAudioSnapshot? {
        guard currentWorkspace==owner,currentVisual==visual,!hasPlaybackRequest,!isAwaitingResume,
              requestedScene==nil,playingLayerScene==nil,
              player==nil,layerPlayer==nil,retiringPlayer==nil,retiringLayer==nil,
              sleepTimer.deadline==nil,sleepCompletedAt==nil else {return nil}
        return arrivalRestAudioSnapshot(visual:visual)
    }

    /// Only truly silent preparation. A retained request, pending system
    /// recovery, completed curtain, or any player (including retiring) vetoes it.
    func savedNightPreparationSnapshot(visual:AmbientScene)->ArrivalRestAudioSnapshot? {
        guard UserDefaults.standard.string(forKey:"workspace.mode")==FocusWorkspaceMode.sleep.rawValue,
              !hasPlaybackRequest,requestedScene==nil,playingLayerScene==nil,
              player==nil,layerPlayer==nil,retiringPlayer==nil,retiringLayer==nil,
              sleepTimer.deadline==nil,sleepCompletedAt==nil else {return nil}
        return arrivalRestAudioSnapshot(visual:visual)
    }

    /// One synchronous MainActor transaction. Invalidate existing relative,
    /// exact and bare playback actions even when a chosen field is identical.
    /// No real cutoff, audio request or base brightness is written.
    @discardableResult func applySavedNightPreparation(_ plan:SavedNightPreparation,
            expected:ArrivalRestAudioSnapshot,visual:AmbientScene)->Bool {
        guard savedNightPreparationSnapshot(visual:visual)==expected else {return false}
        sleepScheduleRevision &+= 1
        let defaults=UserDefaults.standard
        defaults.set(plan.minutes,forKey:"sleep.durationMinutes")
        if sleepFadeSeconds != plan.fadeSeconds {sleepFadeSeconds=plan.fadeSeconds}
        if let enabled=plan.autoDim {defaults.set(enabled,forKey:"sleep.autoDim")}
        if let final=plan.finalDim {defaults.set(final,forKey:"sleep.dimFinal")}
        if let lead=plan.dimLead {defaults.set(lead,forKey:"sleep.dimLead")}
        return true
    }

    /// A local-only command, capturing source/route/cutoff identities and
    /// the actual terminal receipt, never a new audio request.
    struct SavedNatureSoundRequest:Equatable {
        fileprivate let owner:FocusWorkspaceMode
        fileprivate let visual:AmbientScene
        let plan:SavedNatureAudioPlan
        fileprivate let playback:AmbientPlaybackControlIntent
        fileprivate let timer:SleepTimerState
        fileprivate let completed:Date?
        fileprivate let dismissed:Date?
        fileprivate let selection:AmbientSourceSelection
        fileprivate let requested:AmbientScene?
        fileprivate let configuredLayer:AmbientScene?
        fileprivate let activeLayer:AmbientScene?
        fileprivate let primary:ObjectIdentifier?
        fileprivate let secondary:ObjectIdentifier?
        fileprivate let output:AmbientOutputIdentity?
        fileprivate let interruption:AmbientInterruptionState
        fileprivate let volume:Double
        fileprivate let blend:Double
        fileprivate let fade:Int
        fileprivate let nightLead:Int
    }

    func savedNatureSoundRequest(_ preset:ScenePreset,owner:FocusWorkspaceMode,visual:AmbientScene)->SavedNatureSoundRequest? {
        let defaults=UserDefaults.standard
        let actualOwner=FocusWorkspaceMode(rawValue:defaults.string(forKey:"workspace.mode") ?? "") ?? .focus
        let actualVisual=AmbientScene(rawValue:defaults.string(forKey:"scene.v1") ?? "") ?? .rain
        guard actualOwner==owner,actualVisual==visual,preset.workspace==owner,
              !isPlaying || (player?.isPlaying==true && (layerPlayer==nil || layerPlayer?.isPlaying==true)),
              hasPlaybackRequest || (player==nil && layerPlayer==nil),
              !isAwaitingResume || (player==nil && layerPlayer==nil),
              let plan=SavedNatureAudioPlan.resolve(preset,playing:isPlaying,awaiting:isAwaitingResume,
                                                     requestedKey:requestedScene?.rawValue) else {return nil}
        return SavedNatureSoundRequest(owner:owner,visual:visual,plan:plan,playback:playbackControlIntent,
            timer:sleepTimer,completed:sleepCompletedAt,dismissed:dismissedSleepCurtainAt,
            selection:sourceSelection,requested:requestedScene,configuredLayer:layerScene,activeLayer:playingLayerScene,
            primary:player.map{ObjectIdentifier($0)},secondary:layerPlayer.map{ObjectIdentifier($0)},
            output:playbackOutput,interruption:interruption,volume:volume,blend:blendFraction,
            fade:sleepFadeSeconds,nightLead:sleepNightWindowMinutes)
    }

    /// Only an explicitly chosen existing mix. Pending/idle never call play;
    /// the active branch may crossfade on the original verified output.
    @discardableResult func applySavedNatureSound(_ request:SavedNatureSoundRequest,preset:ScenePreset,at now:Date = .now)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite else {return false}
        tickSleep(now:now)
        guard savedNatureSoundRequest(preset,owner:request.owner,visual:request.visual)==request,
              !sleepTimer.isExpired(at:now),
              let source=AmbientScene(rawValue:request.plan.primaryKey) else {return false}
        let secondary=request.plan.layerKey.flatMap(AmbientScene.init(rawValue:))
        // The explicit selection configures the original ambient mixer.
        // Never activate a new route, even if the system changed between menu
        // presentation and the user's action.
        if request.plan.stage == .playing {
            guard let output=request.output,output.permitsPlayback(on:currentOutputIdentity()) else {return false}
        }
        invalidateMixerAudition()
        batchingPreset=true
        sourceSelection.choose(source.rawValue)
        UserDefaults.standard.set(source.rawValue,forKey:"ambient.independentSource")
        layerScene=secondary
        UserDefaults.standard.set(secondary?.rawValue,forKey:"ambient.layerScene")
        blendFraction=request.plan.blend
        batchingPreset=false
        switch request.plan.stage {
        case .idle:
            // A prospective recording only. No call to AVAudioSession.
            break
        case .held:
            // The existing system recommendation remains the only resume path.
            requestedScene=source
            if request.requested != source {interruptedPrimary=nil}
            if request.configuredLayer != secondary {interruptedSecondary=nil}
        case .playing:
            if requestedScene != source {
                play(source,respectingSleepDeadline:true,expectedOutput:request.output)
            } else {
                syncLayer(for:source,expectedOutput:request.output)
            }
        }
        // Startup may naturally expire or encounter route safety. Do not
        // claim an actual player succeeded; existing output status reports it.
        return true
    }

    func setSoundSource(_ source:AmbientScene?,visual scene:AmbientScene) {
        invalidateMixerAudition()
        sourceSelection.choose(source?.rawValue)
        UserDefaults.standard.set(source?.rawValue,forKey:"ambient.independentSource")
        changeScene(scene)
    }
    /// Apply a complete soundscape as one operation. This updates preferences
    /// and, only for an existing playback request, crossfades without replacing
    /// the sleep deadline. It never creates a playback request.
    func applySoundscape(_ preset:ScenePreset,visual scene:AmbientScene) {
        guard let safe=preset.normalized() else {return}
        tickSleep()
        invalidateMixerAudition()
        batchingPreset=true
        sourceSelection.choose(safe.independentKey)
        UserDefaults.standard.set(safe.independentKey,forKey:"ambient.independentSource")
        layerScene=safe.layerKey.flatMap(AmbientScene.init(rawValue:))
        UserDefaults.standard.set(layerScene?.rawValue,forKey:"ambient.layerScene")
        blendFraction=safe.blend
        volume=safe.master
        sleepFadeSeconds=safe.fadeSeconds
        batchingPreset=false
        rescheduleSleepWake()

        let source=resolvedSource(visual:scene)
        if isAwaitingResume {
            requestedScene=source
        } else if isPlaying {
            if requestedScene != source {play(source,respectingSleepDeadline:true)}
            else {syncLayer(for:source)}
        }
    }
    func distinctLayer(visual scene:AmbientScene)->AmbientScene? {
        guard let layerScene, layerScene != resolvedSource(visual:scene) else {return nil}
        return layerScene
    }
    func setLayer(_ layer:AmbientScene?) {
        tickSleep()
        invalidateMixerAudition()
        layerScene=layer
        UserDefaults.standard.set(layer?.rawValue,forKey:"ambient.layerScene")
        // Changing a mix while muted or interrupted never starts audio.
        guard isPlaying, let source=requestedScene else {return}
        syncLayer(for:source)
    }
    #if DEBUG
    /// DEBUG simulator only: both real players and the full one-minute
    /// production timer start after the capture harness is ready.
    func previewWindDown(scene:AmbientScene)->Date? {
        windDownGainTrace=nil
        stop()
        let oldPlay=playbackControlIntent
        guard oldPlay.action == .start else {return nil}
        let primary=resolvedSource(visual:scene)
        layerScene=primary == .creek ? .rain:.creek
        startSleepTimer(minutes:1,scene:scene)
        guard let deadline=sleepTimer.deadline,let player,let layerPlayer,
              volume>0,blendFraction>0,blendFraction<1,
              previewWindDownActive(deadline:deadline) else {return nil}
        let originalTimer=sleepTimer
        // Invoke the same production action handler with the value that was
        // actually offered while idle. No fabricated audio-session event.
        guard !performPlaybackControl(oldPlay,scene:scene),
              sleepTimer==originalTimer,self.player === player,self.layerPlayer === layerPlayer,
              previewWindDownActive(deadline:deadline) else {return nil}
        windDownGainTrace=WindDownGainTrace(timer:sleepTimer,primary:ObjectIdentifier(player),
            secondary:ObjectIdentifier(layerPlayer),master:volume,blend:blendFraction,
            fadeSeconds:SleepRoutine.normalizedFade(sleepFadeSeconds))
        let log=Logger(subsystem:"com.focushaven.study",category:"WindDownSmoke")
        log.notice("old Play rejected without stopping either original player or changing active deadline")
        log.notice("precise sleep deadline started")
        #if targetEnvironment(simulator)
        guard let events=PureControlsCaptureBridge(argument:"--wind-down-token",directoryPrefix:"wind-down-"),
              events.publish("event-old-play-rejected"),events.publish("event-deadline-started") else {return nil}
        #endif
        return deadline
    }
    private func observeWindDownGainRamp(_ ramp:SleepGainRampPlan,at now:Date,primaryTarget:Float,secondaryTarget:Float) {
        guard var trace=windDownGainTrace,let deadline=trace.timer.deadline else {return}
        let remaining=deadline.timeIntervalSince(now)
        guard trace.fadeSeconds>0,remaining>0,remaining<=Double(trace.fadeSeconds) else {return}
        let expectedDuration=min(1,remaining)
        let end=remaining<=1 ? deadline:now.addingTimeInterval(expectedDuration)
        let expectedGain=trace.timer.gain(at:end,fadeSeconds:Double(trace.fadeSeconds))
        let originalGain=trace.timer.gain(at:now,fadeSeconds:Double(trace.fadeSeconds))
        let expectedTargets=AmbientMixGains.make(master:trace.master,blend:trace.blend,
                                                  sleepGain:expectedGain,hasDistinctSecondary:true)
        // The actual calls below already went to these two real AVAudioPlayers.
        // Inspect command arguments, not a volume getter's instantaneous PCM.
        let actualPlayers=player?.isPlaying == true && layerPlayer?.isPlaying == true &&
            player.map {ObjectIdentifier($0)} == trace.primary &&
            layerPlayer.map {ObjectIdentifier($0)} == trace.secondary
        let timing=abs(ramp.duration-expectedDuration)<0.000001 && ramp.duration>0 &&
            ramp.duration<=remaining && abs(ramp.targetGain-expectedGain)<0.000001 &&
            ramp.targetGain<=originalGain+0.000001
        let targets=primaryTarget==Float(expectedTargets.primary) && secondaryTarget==Float(expectedTargets.secondary)
        let stateMatches=sleepTimer==trace.timer && hasPlaybackRequest &&
            trace.master==volume && trace.blend==blendFraction &&
            trace.fadeSeconds==SleepRoutine.normalizedFade(sleepFadeSeconds)
        if actualPlayers && timing && targets && stateMatches &&
            (trace.lastTarget==nil || ramp.targetGain <= (trace.lastTarget ?? 1)+0.000001) {
            trace.verifiedCount+=1
            if primaryTarget>0 && secondaryTarget>0 {trace.verifiedPositiveCount+=1}
            trace.lastTarget=ramp.targetGain
            if ramp.targetGain==0 && remaining<=1 {trace.reachedZeroTarget=true}
        } else {trace.invalid=true}
        windDownGainTrace=trace
    }
    func previewWindDownActive(deadline:Date)->Bool {
        sleepTimer.deadline == deadline && sleepTimer.isActive && Date.now < deadline &&
        hasPlaybackRequest && player?.isPlaying == true && layerPlayer?.isPlaying == true
    }
    func previewWindDownCompleted(deadline:Date)->Bool {
        sleepCompletedAt == deadline && !sleepTimer.isActive && !hasPlaybackRequest &&
        player == nil && layerPlayer == nil && retiringPlayer == nil && retiringLayer == nil && safetyStopNotice==nil
    }
    /// Simulator preview: cross the actual 2-minute boundary after five seconds.
    /// Nothing here is persisted, and the sleep loop follows the normal path.
    func previewSleepNightWindow(scene:AmbientScene) {
        // Only the two-phase iPhone fixture needs time for real host capture
        // acknowledgments. Both choices remain inside their actual lead.
        let handshake=ProcessInfo.processInfo.arguments.contains("--night-window-token") ||
            ProcessInfo.processInfo.arguments.contains("--night-window-home-token")
        sleepNightWindowMinutes = handshake ? 5:2
        startSleepTimer(minutes: 6, scene: scene)
        guard hasPlaybackRequest else { return }
        let now = Date.now
        sleepTimer.start(minutes: 6, at: now.addingTimeInterval(handshake ? -75:-235))
        tickSleep(now: now)
        rescheduleSleepWake()
    }

    /// Real player identities for the simulator control-choice check only.
    /// Nothing private is printed or persisted, and obtaining this evidence
    /// has no playback side effect.
    struct SleepControlAudioEvidence:Equatable {
        let primary:ObjectIdentifier
        let secondary:ObjectIdentifier
        let source:AmbientScene?
        let layer:AmbientScene?
        let overrideSource:AmbientScene?
        let configuredLayer:AmbientScene?
        let volume:Double
        let blend:Double
        let fade:Int
        let nightLead:Int
    }
    func previewActiveGalleryAudioRetained(_ request:ActiveSleepWindowPreviewRequest)->Bool {
        guard currentOutputIdentity()==request.output,playbackOutput==request.output,
              adjustmentSettings()==request.settings,volume==request.volume,blendFraction==request.blend,
              let primary=player,let secondary=layerPlayer,
              request.visual.primary==ObjectIdentifier(primary),request.visual.secondary==ObjectIdentifier(secondary),
              primary.isPlaying,secondary.isPlaying,retiringPlayer==nil,retiringLayer==nil,
              !isAwaitingResume,safetyStopNotice==nil else {return false}
        let target=AmbientMixGains.make(master:volume,blend:blendFraction,sleepGain:1,hasDistinctSecondary:true)
        return abs(Double(primary.volume)-target.primary)<0.002 && abs(Double(secondary.volume)-target.secondary)<0.002
    }
    /// Compare the actual post-cancel untimed pair and output with the
    /// pre-confirmation snapshot. Only the original timer/control differs.
    func previewTimedSittingRetainsSound(_ request:TimedSittingRequest,visual:AmbientScene)->Bool {
        let old=request.audio
        guard let current=arrivalRestAudioSnapshot(visual:visual),
              let output=currentOutputIdentity(),output==old.output,playbackOutput==output,
              current.visual==old.visual,current.selection==old.selection,current.requested==old.requested,
              current.configuredLayer==old.configuredLayer,current.actualLayer==old.actualLayer,
              current.primary==old.primary,current.secondary==old.secondary,
              current.interruption==old.interruption,current.volume==old.volume,current.blend==old.blend,
              current.fade==old.fade,current.nightLead==old.nightLead,current.gentle==old.gentle,
              previewSleepControlAudio() != nil,previewUntimedAppointmentGainsMatch else {return false}
        return true
    }
    func previewSleepControlAudio()->SleepControlAudioEvidence? {
        guard let player,let layerPlayer,player.isPlaying,layerPlayer.isPlaying,
              hasPlaybackRequest,(player.volume>0),(layerPlayer.volume>0) else {return nil}
        return SleepControlAudioEvidence(primary:ObjectIdentifier(player),secondary:ObjectIdentifier(layerPlayer),
                  source:requestedScene,layer:playingLayerScene,overrideSource:overrideScene,configuredLayer:layerScene,
                  volume:volume,blend:blendFraction,
                  fade:sleepFadeSeconds,nightLead:sleepNightWindowMinutes)
    }
    var previewUntimedAppointmentGainsMatch:Bool {
        guard let player,player.isPlaying else {return false}
        let target=AmbientMixGains.make(master:volume,blend:blendFraction,sleepGain:1,hasDistinctSecondary:layerPlayer?.isPlaying == true)
        return abs(Double(player.volume)-target.primary)<0.002 &&
            (layerPlayer.map{abs(Double($0.volume)-target.secondary)<0.002} ?? (target.secondary==0))
    }
    /// Actual two zero-gain AVAudioPlayers, not a meter or playback
    /// approximation. Used by the real full-screen master-level fixture.
    func previewSleepControlZeroGain(retaining original:SleepControlAudioEvidence)->Bool {
        guard let player,let layerPlayer,player.isPlaying,layerPlayer.isPlaying,
              ObjectIdentifier(player)==original.primary,ObjectIdentifier(layerPlayer)==original.secondary,
              hasPlaybackRequest,masterLevel.isZero,player.volume==0,layerPlayer.volume==0 else {return false}
        return requestedScene==original.source && playingLayerScene==original.layer &&
            overrideScene==original.overrideSource && layerScene==original.configuredLayer &&
            blendFraction==original.blend && sleepFadeSeconds==original.fade && sleepNightWindowMinutes==original.nightLead
    }
    func previewSleepControlStopped()->Bool {
        !sleepTimer.isActive && sleepCompletedAt == nil && !hasPlaybackRequest &&
        player == nil && layerPlayer == nil && retiringPlayer == nil && retiringLayer == nil
    }

    /// Run only after the existing night-timeline image/cancel/stop gates.
    /// The causes are explicitly fixture inputs to the real stop operation.
    /// No synthetic AVAudioSession notification, fake route or headphone
    /// hardware claim. Both real natural-sound players and the actual new
    /// timer must be running before invoking the common safety stop.
    func validateSafetyStopPreview(scene:AmbientScene) async -> Bool {
        let log=Logger(subsystem:"com.focushaven.study",category:"SleepTimelineSmoke")
        let probe=AmbientSafetyStopPreviewEvidence.shared
        guard previewNightControlsOriginalCompleted,previewSleepControlStopped(),outputPresentation == .silent,
              distinctLayer(visual:scene) != nil else {return false}
        defer {stop()}
        func waitForActualPlayers() async -> Bool {
            for _ in 0..<25 {
                guard !Task.isCancelled else {return false}
                if previewSleepControlAudio() != nil {return true}
                do {try await Task.sleep(for:.milliseconds(100))} catch {return false}
            }
            return false
        }
        func verifyMounted(_ notice:AmbientSafetyStopNotice) async -> Bool {
            for _ in 0..<40 {
                guard !Task.isCancelled,previewSleepControlStopped(),
                      outputPresentation == .safetyStopped(notice) else {return false}
                if probe.observed==notice {return true}
                do {try await Task.sleep(for:.milliseconds(150))} catch {return false}
            }
            return false
        }

        startSleepTimer(minutes:30,scene:scene)
        guard sleepTimer.isActive,await waitForActualPlayers(),sleepTimer.isActive,
              let initialAudio=previewSleepControlAudio() else {
            log.error("safety-stop fixture did not start real timed dual audio");return false
        }
        let oldTimedStop=playbackControlIntent
        guard oldTimedStop.includesSchedule,oldTimedStop.action == .stop else {return false}

        // Exercise the exact existing master-level setting while the
        // actual independent deadline and both original players are live.
        // AVAudioPlayer.volume is a gain property, not sampled room audio.
        let originalTimer=sleepTimer,originalOutput=outputPresentation
        let originalMaster=initialAudio.volume
        let zeroReadout=AmbientOutputReadout(status:originalOutput,master:AmbientMasterLevel(0))
        probe.beginLevel()
        defer {if volume != originalMaster {volume=originalMaster}}
        volume=0
        var zeroObserved=false
        for _ in 0..<35 {
            guard !Task.isCancelled,sleepTimer==originalTimer,playbackControlIntent==oldTimedStop,
                  outputPresentation==originalOutput,let player,let layerPlayer,
                  ObjectIdentifier(player)==initialAudio.primary,ObjectIdentifier(layerPlayer)==initialAudio.secondary,
                  player.isPlaying,layerPlayer.isPlaying else {
                log.error("zero master changed live player identity or cutoff");return false
            }
            if masterLevel.isZero,player.volume==0,layerPlayer.volume==0,
               probe.observedLevel==zeroReadout {
                zeroObserved=true;break
            }
            do {try await Task.sleep(for:.milliseconds(100))} catch {return false}
        }
        guard zeroObserved else {
            log.error("actual two zero-gain players or mounted playing-at-zero status missing");return false
        }
        volume=originalMaster
        let restoredReadout=AmbientOutputReadout(status:originalOutput,master:AmbientMasterLevel(originalMaster))
        var restored=false
        for _ in 0..<35 {
            guard !Task.isCancelled,sleepTimer==originalTimer,playbackControlIntent==oldTimedStop,
                  outputPresentation==originalOutput else {
                log.error("restoring original master changed timed playback request");return false
            }
            if previewSleepControlAudio()==initialAudio,probe.observedLevel==restoredReadout {
                restored=true;break
            }
            do {try await Task.sleep(for:.milliseconds(100))} catch {return false}
        }
        guard restored else {log.error("actual original positive master or mounted status did not return");return false}
        log.notice("actual zero master kept both real players and exact cutoff, mounted playing-at-zero status, and restored original gain setting without new request")

        let scheduled=AmbientSafetyStopNotice(cause:.outputUnavailable,cancelledSleepSchedule:true)
        probe.begin()
        stopForSafety(.outputUnavailable)
        guard previewSleepControlStopped(),outputPresentation == .safetyStopped(scheduled),
              await verifyMounted(scheduled) else {
            log.error("fixture safety stop did not release real timed audio or mount truthful explanation");return false
        }
        log.notice("fixture-injected safety cause stopped two actual players and cleared the real cutoff; explanation mounted")
        stopForSafety(.systemResumeNotPermitted)
        guard outputPresentation == .safetyStopped(scheduled) else {
            log.error("second safety reason replaced a completed stop without a playback request");return false
        }

        // Explicit new playback clears the earlier reason and starts no new
        // sleep timer. The chosen recordings and settings remain the same.
        toggle(scene:scene)
        guard await waitForActualPlayers(),!sleepTimer.isActive,safetyStopNotice==nil,
              let restarted=previewSleepControlAudio(),
              restarted.source==initialAudio.source,restarted.layer==initialAudio.layer,
              restarted.overrideSource==initialAudio.overrideSource,
              restarted.configuredLayer==initialAudio.configuredLayer,
              restarted.volume==initialAudio.volume,restarted.blend==initialAudio.blend,
              restarted.fade==initialAudio.fade,restarted.nightLead==initialAudio.nightLead else {
            log.error("explicit playback failed to clear explanation or preserved settings");return false
        }
        log.notice("explicit playback cleared old safety explanation with same chosen sound and no new timer")
        // The old pair was actually released; explicit new playback is now
        // real. The obsolete scheduled Stop must not affect the new pair.
        guard !performPlaybackControl(oldTimedStop),!sleepTimer.isActive,
              safetyStopNotice==nil,previewSleepControlAudio()==restarted else {
            log.error("old scheduled Stop affected a newer actual audio request");return false
        }
        log.notice("actual old timed Stop rejected after a new explicit dual audio request")

        let untimed=AmbientSafetyStopNotice(cause:.systemResumeNotPermitted,cancelledSleepSchedule:false)
        probe.begin()
        stopForSafety(.systemResumeNotPermitted)
        guard previewSleepControlStopped(),outputPresentation == .safetyStopped(untimed),
              await verifyMounted(untimed) else {
            log.error("untimed safety-stop fixture claimed a cutoff or missed the mounted explanation");return false
        }
        log.notice("fixture-injected untimed safety cause mounted explanation without inventing a cancelled timer")
        stop()
        return previewSleepControlStopped() && outputPresentation == .silent
    }

    /// Observe actual AVAudioPlayer gain properties only. No audio sample,
    /// additional decoder or player request is created by this proof.
    func previewMixerAuditionMatches(_ choice:AmbientAuditionChoice,
                                    original:SleepControlAudioEvidence)->Bool {
        guard let player,let layerPlayer,player.isPlaying,layerPlayer.isPlaying,
              ObjectIdentifier(player)==original.primary,ObjectIdentifier(layerPlayer)==original.secondary,
              requestedScene==original.source,playingLayerScene==original.layer,
              overrideScene==original.overrideSource,layerScene==original.configuredLayer,
              volume==original.volume,blendFraction==original.blend,sleepFadeSeconds==original.fade,
              sleepNightWindowMinutes==original.nightLead,hasPlaybackRequest,!isAwaitingResume,
              retiringPlayer==nil,retiringLayer==nil,auditionChoice==choice else {return false}
        let gains=choice.gains(AmbientMixGains.make(master:volume,blend:blendFraction,sleepGain:1,hasDistinctSecondary:true))
        return abs(Double(player.volume)-gains.primary)<0.002 &&
            abs(Double(layerPlayer.volume)-gains.secondary)<0.002
    }

    #if targetEnvironment(simulator)
    /// Actual AV properties, not acoustic samples, route fabrication or a
    /// second playback. Never print output names/UIDs or channel metadata.
    var previewStereoPansCentered:Bool {
        guard let player,let layerPlayer,player.isPlaying,layerPlayer.isPlaying else {return false}
        return stereoLease==nil && stereoBalanceChoice == .center &&
            abs(player.pan)<0.001 && abs(layerPlayer.pan)<0.001
    }
    func previewStereoBalanceMatches(_ choice:AmbientStereoBalanceChoice,
                                     original:SleepControlAudioEvidence)->Bool {
        guard previewMixerAuditionMatches(.mixed,original:original),
              let player,let layerPlayer,stereoBalanceChoice==choice,
              abs(player.pan-choice.pan)<0.001,abs(layerPlayer.pan-choice.pan)<0.001 else {return false}
        if choice == .center {return previewStereoPansCentered}
        guard let window=stereoWindow,let lease=stereoLease else {return false}
        return currentStereoProof(window:window,at:.now)==lease
    }
    /// The real later fade has begun on these two original players, and
    /// the pan has already returned to zero. Only AV properties are observed.
    func previewStereoFadeCentered(original:SleepControlAudioEvidence)->Bool {
        guard previewStereoPansCentered,previewSleepControlAudio()==original,
              let player,let layerPlayer else {return false}
        let gains=AmbientMixGains.make(master:volume,blend:blendFraction,sleepGain:1,hasDistinctSecondary:true)
        return Double(player.volume)>0 && Double(player.volume)<gains.primary-0.0001 &&
            Double(layerPlayer.volume)>0 && Double(layerPlayer.volume)<gains.secondary-0.0001
    }
    func previewStereoCapabilityDiagnostics(owner:UUID)->String {
        let session=AVAudioSession.sharedInstance()
        let ports=session.currentRoute.outputs
        let route=outputIdentity(ports)==playbackOutput && playbackOutput != nil
        let outputVerified:Bool
        if let player,let layerPlayer {outputVerified=currentStereoOutput(primary:player,secondary:layerPlayer) != nil}
        else {outputVerified=false}
        return "primaryChannels=\(player?.numberOfChannels ?? 0) secondaryChannels=\(layerPlayer?.numberOfChannels ?? 0) outputChannels=\(session.outputNumberOfChannels) outputCount=\(ports.count) sameVerifiedIdentity=\(route) outputEligible=\(outputVerified) mono=\(UIAccessibility.isMonoAudioEnabled) authorizer=\(auditionOwner==owner) stereoRequest=\(mixerStereoBalanceRequest(owner:owner) != nil) centered=\(previewStereoPansCentered)"
    }
    #endif

    /// CI-only setup: explicit quiet start and distinct offline sources.
    /// Do not persist these fixture-only source/mix changes.
    func prepareMixerPreview(scene:AmbientScene)->Bool {
        stop()
        sourceSelection.choose(nil)
        layerScene=scene == .fireplace ? .rain:.fireplace
        return !hasPlaybackRequest && !sleepTimer.isActive && distinctLayer(visual:scene) != nil
    }
    /// CI-only playback check; perform the same user toggle and stop against
    /// real players after the actual mixer sheet has mounted.
    func validateMixerPreview(scene:AmbientScene) async -> Bool {
        let log=Logger(subsystem:"com.focushaven.study",category:"MixerSmoke")
        guard !hasPlaybackRequest,!sleepTimer.isActive,player == nil,layerPlayer == nil,
              let secondary=distinctLayer(visual:scene),volume>0,blendFraction>0,blendFraction<1 else {
            log.error("mixer initial silent and distinct-source precondition failed")
            return false
        }
        let primary=resolvedSource(visual:scene)
        toggle(scene:scene)
        do {try await Task.sleep(for:.milliseconds(1500))} catch {
            stop();log.error("mixer playback test cancelled before verification");return false
        }
        let playing=player?.isPlaying == true && layerPlayer?.isPlaying == true &&
            requestedScene == primary && playingLayerScene == secondary &&
            (player?.volume ?? 0)>0 && (layerPlayer?.volume ?? 0)>0 && hasPlaybackRequest
        if playing {log.notice("both layers playing")}
        else {log.error("mixed playback did not start with both expected nonzero-gain players")}
        // This runs only in the existing actual playback fixture. Unknown is
        // truthful when a simulator cannot report an output; never log IDs.
        let actualCategory=anonymousOutputCategory(AVAudioSession.sharedInstance().currentRoute.outputs)
        let displayMatches=playing && outputPresentation == .playing(actualCategory)
        if displayMatches {log.notice("generic output presentation matches actual route during playback")}
        else {log.error("generic output presentation did not match actual playing route")}
        // Read the real source projection through a different *hypothetical*
        // visual argument. This proves source truth without changing the
        // actual view, invoking changeScene or restarting either player.
        let otherVisual=AmbientScene.allCases.first {$0 != primary && $0 != secondary} ?? .snow
        let originalEvidence=previewSleepControlAudio(),originalSleep=sleepTimer
        let actual=sourcePresentation(visual:scene)
        let other=sourcePresentation(visual:otherVisual)
        let currentSourcesMatch=playing && originalEvidence != nil &&
            actual == AmbientSourcePresentation(stage:.playing,primaryKey:primary.rawValue,secondaryKey:secondary.rawValue) &&
            other == actual && previewSleepControlAudio()==originalEvidence && sleepTimer==originalSleep
        if currentSourcesMatch {log.notice("actual source presentation did not infer playback from an alternate visual argument")}
        else {log.error("actual source presentation lost genuine playback identities")}
        stop()
        let stopped=player == nil && layerPlayer == nil && retiringPlayer == nil && retiringLayer == nil &&
            !hasPlaybackRequest && !sleepTimer.isActive
        if stopped {log.notice("both layers stopped")}
        else {log.error("mixed playback retained a player or playback intent")}
        let displayCleared=stopped && outputPresentation == .silent && observedOutputCategory == .unknown
        if displayCleared {log.notice("generic output presentation cleared after playback stopped")}
        else {log.error("generic output presentation retained stale route after stop")}
        let next=sourcePresentation(visual:otherVisual)
        let futureSourcesMatch=stopped &&
            next == AmbientSourcePresentation(stage:.idle,primaryKey:otherVisual.rawValue,secondaryKey:secondary.rawValue)
        if futureSourcesMatch {log.notice("stopped source presentation identifies next selection without playback")}
        else {log.error("stopped source presentation retained a stale current source")}
        return playing && stopped && displayMatches && displayCleared && currentSourcesMatch && futureSourcesMatch
    }

    /// Follow the original completed real mixer fixture with a separate
    /// genuine dual request and an explicit real recovery hold. The only
    /// differing visual argument is read-only input to the mounted labels;
    /// never changes shared scene settings or plays a different recording.
    func validateMixerSettingPreview(scene:AmbientScene,
           verify:@MainActor (AmbientScene,AmbientSourcePresentation.Stage) async ->Bool) async ->Bool {
        let log=Logger(subsystem:"com.focushaven.study",category:"MixerSmoke")
        guard ProcessInfo.processInfo.arguments.contains("--preview-mixer"),
              !hasPlaybackRequest,!sleepTimer.isActive,
              player==nil,layerPlayer==nil,overrideScene==nil,
              let secondary=distinctLayer(visual:scene) else {return false}
        let primary=resolvedSource(visual:scene)
        guard let alternate=AmbientScene.allCases.first(where:{$0 != primary && $0 != secondary}) else {return false}
        let master=volume,blend=blendFraction,fade=sleepFadeSeconds,lead=sleepNightWindowMinutes
        let selection=sourceSelection,configuredLayer=layerScene
        startSleepTimer(minutes:30,scene:scene)
        defer {if hasPlaybackRequest || sleepTimer.isActive {stop()}}
        var evidence=previewSleepControlAudio()
        for _ in 0..<25 {
            if evidence != nil {break}
            do {try await Task.sleep(for:.milliseconds(100))} catch {return false}
            evidence=previewSleepControlAudio()
        }
        let cutoff=sleepTimer,originalPlayback=playbackControlIntent
        guard cutoff.isActive,let evidence,evidence.source==primary,evidence.layer==secondary,
              blendSetting(visual:alternate).relation == .playingDifferent,
              sourcePresentation(visual:alternate)==sourcePresentation(visual:scene) else {
            log.error("actual mixer setting fixture requires genuine distinct original live sources");return false
        }
        @MainActor func configurationUnchanged()->Bool {
            volume==master && blendFraction==blend && sleepFadeSeconds==fade && sleepNightWindowMinutes==lead &&
            sourceSelection==selection && layerScene==configuredLayer
        }
        guard await verify(alternate,.playing),previewSleepControlAudio()==evidence,
              sleepTimer==cutoff,playbackControlIntent==originalPlayback,
              sourcePresentation(visual:alternate)==sourcePresentation(visual:scene),
              configurationUnchanged() else {
            log.error("mounted configured mixer row did not retain real alternate-argument and live player distinction");return false
        }
        log.notice("actual mixer configured balance distinct from real playing sources with both original players unchanged")

        // A fixture invocation of the existing real deactivation hold, not
        // a fake system notification or a hardware resumption claim.
        holdForSystemRecovery()
        let pendingPlayback=playbackControlIntent
        guard previewVisualOnlyAwaitingWithoutPlayers,sleepTimer==cutoff,
              sourcePresentation(visual:alternate).primaryKey==primary.rawValue,
              blendSetting(visual:alternate).relation == .pending,
              configurationUnchanged(),
              await verify(alternate,.awaitingResume),
              previewVisualOnlyAwaitingWithoutPlayers,sleepTimer==cutoff,playbackControlIntent==pendingPlayback,
              configurationUnchanged() else {
            log.error("mounted mixer pending settings lost original hold or actual cutoff");return false
        }
        log.notice("actual mixer pending mix settings remain prospective without resuming either player or changing cutoff")
        stop()
        guard !hasPlaybackRequest,!sleepTimer.isActive,player==nil,layerPlayer==nil,
              configurationUnchanged(),await verify(scene,.idle),
              !hasPlaybackRequest,!sleepTimer.isActive,player==nil,layerPlayer==nil,
              configurationUnchanged() else {
            log.error("original silent configured mixer row not restored");return false
        }
        log.notice("actual mixer original configuration restored after read-only alternate presentation")
        return true
    }
    #endif
    @discardableResult func performPlaybackControl(_ intent: AmbientPlaybackControlIntent,
                                                    scene: AmbientScene? = nil, at now: Date = .now) -> Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite else { return false }
        // Reconcile a natural cutoff before examining the original displayed
        // command. An expired stop is never reinterpreted as a fresh start.
        tickSleep(now: now)
        guard intent.permits(currentRevision: sleepScheduleRevision, timer: sleepTimer,
                             playing: isPlaying, awaitingResume: isAwaitingResume, at: now) else { return false }
        switch intent.action {
        case .stop, .cancelResume:
            guard let stopIntent = pureStopIntent else { return false }
            return performPureStop(stopIntent, at: now)
        case .start:
            guard let scene else {return false}
            // The intent was explicitly Play and still observes an idle state.
            // Advancing the existing conflict revision also invalidates old
            // idle actions if playback preparation subsequently fails.
            sleepScheduleRevision &+= 1
            safetyStopNotice=nil
            if sleepCompletedAt != nil { sleepNightWindow.reset() }
            sleepCompletedAt=nil
            play(resolvedSource(visual:scene))
            return hasPlaybackRequest
        }
    }

    /// A caller explicitly choosing sound with a new focus departure may
    /// start only if idle. Never use a state-dependent toggle for that intent.
    @discardableResult func startPlaybackIfIdle(scene: AmbientScene) -> Bool {
        let now = Date.now
        tickSleep(now: now)
        let intent = playbackControlIntent
        guard intent.action == .start else { return false }
        return performPlaybackControl(intent, scene: scene, at: now)
    }

    func toggle(scene: AmbientScene) {
        // Existing direct/preview callers capture the command before tick.
        _ = performPlaybackControl(playbackControlIntent, scene: scene)
    }
    func changeScene(_ scene: AmbientScene) {
        invalidateMixerAudition()
        // A scene change is never a new playback request. If the sleep deadline
        // passed while suspended, don't let switching scenes wake the audio.
        tickSleep()
        let source=resolvedSource(visual:scene)
        if isAwaitingResume { requestedScene = source }
        else if isPlaying && requestedScene != source {
            play(source, respectingSleepDeadline: true)
        }
    }
    /// A deadline can pass inside synchronous AVAudioPlayer preparation.
    /// Reconcile it as a natural completion rather than as a manual stop.
    private func allowContinuation(deadline: Date?) -> Bool {
        let now = Date.now
        guard !SleepTimerState.permitsAutomaticPlayback(deadline: deadline, at: now) else { return true }
        tickSleep(now: now)
        if sleepCompletedAt == nil { stop() }
        return false
    }
    private func outputIdentity(_ outputs:[AVAudioSessionPortDescription])->AmbientOutputIdentity? {
        guard outputs.allSatisfy({!$0.uid.isEmpty}) else {return nil}
        return AmbientOutputIdentity(ports:outputs.map {"\($0.portType.rawValue)|\($0.uid)"})
    }
    private func currentOutputIdentity()->AmbientOutputIdentity? {
        outputIdentity(AVAudioSession.sharedInstance().currentRoute.outputs)
    }
    private func anonymousOutputCategory(_ outputs:[AVAudioSessionPortDescription])->AmbientOutputCategory {
        // AVAudioSession.Port reports transport; it does not establish whether
        // a Bluetooth/AirPlay/USB device is headphones or an external speaker.
        .resolve(outputs.map { port -> AmbientOutputCategory in
            switch port.portType {
            case .headphones:return .wiredHeadphones
            case .builtInSpeaker:return .builtInSpeaker
            case .builtInReceiver:return .builtInReceiver
            case .airPlay,.bluetoothA2DP,.bluetoothLE,.bluetoothHFP,.HDMI,.lineOut,.usbAudio,.carAudio,.displayPort:
                return .externalDevice
            default:return .unknown
            }
        })
    }
    /// Read once at actual player startup, route-change or foreground refresh.
    /// Never set the system route, activate the session or broaden authorization.
    private func observePlayingOutput(replacePlaybackIdentity:Bool) {
        let outputs=AVAudioSession.sharedInstance().currentRoute.outputs
        if replacePlaybackIdentity {playbackOutput=outputIdentity(outputs)}
        let category=anonymousOutputCategory(outputs)
        if observedOutputCategory != category {observedOutputCategory=category}
    }

    private func allowPlaybackContinuation(deadline:Date?,expectedOutput:AmbientOutputIdentity?)->Bool {
        guard allowContinuation(deadline:deadline),!interruption.isAwaitingResume else {return false}
        if let expectedOutput,!expectedOutput.permitsPlayback(on:currentOutputIdentity()) {
            // The user never authorised automatic playback on a different route.
            stopForSafety(.originalOutputUnverified)
            return false
        }
        return true
    }

    private func play(_ scene: AmbientScene, respectingSleepDeadline: Bool = false,
                      expectedOutput:AmbientOutputIdentity? = nil,
                      primaryBookmark:AmbientLoopBookmark? = nil,
                      secondaryBookmark:AmbientLoopBookmark? = nil) {
        invalidateMixerAudition()
        let continuationDeadline = respectingSleepDeadline ? sleepTimer.deadline : nil
        do {
            guard allowContinuation(deadline: continuationDeadline) else { return }
            tickSleep()
            interruption.cancel()
            interruptedPrimary=nil;interruptedSecondary=nil
            guard let url = Bundle.main.url(forResource: scene.soundResource, withExtension: "m4a") else {
                if player?.isPlaying != true { stop() }
                errorMessage = "环境音资源缺失"
                return
            }
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            // Activation alone isn't consent; verify the actual route after it.
            guard allowPlaybackContinuation(deadline:continuationDeadline,expectedOutput:expectedOutput) else {return}
            let newPlayer = try AVAudioPlayer(contentsOf: url)
            newPlayer.numberOfLoops = -1
            newPlayer.volume = 0
            newPlayer.prepareToPlay()
            if let position=primaryBookmark?.position(for:scene.rawValue,duration:newPlayer.duration) {
                newPlayer.currentTime=position
            }
            guard allowPlaybackContinuation(deadline:continuationDeadline,expectedOutput:expectedOutput) else {return}
            guard newPlayer.play() else {
                guard allowContinuation(deadline: continuationDeadline) else { return }
                if player?.isPlaying != true { stop() }
                errorMessage = "暂时无法播放环境音"
                return
            }
            // Still muted: reject an output change or a deadline reached during setup.
            guard allowPlaybackContinuation(deadline:continuationDeadline,expectedOutput:expectedOutput) else {
                newPlayer.stop();return
            }
            fadeTask?.cancel()
            retiringPlayer?.stop()
            retiringPlayer = player
            player = newPlayer
            requestedScene = scene
            observePlayingOutput(replacePlaybackIdentity:true)
            isPlaying = true
            errorMessage = nil
            // Explicit source crossfade keeps the original length except
            // when a genuine positive-fade deadline ends sooner.
            retiringPlayer?.setVolume(0,fadeDuration:gainRamp(fade:0.8).duration)
            syncLayer(for:scene,expectedOutput:expectedOutput,bookmark:secondaryBookmark)
            guard isPlaying else {return}
            applyGain(fade: 0.8)
            fadeTask = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(850))
                guard !Task.isCancelled else { return }
                self?.retiringPlayer?.stop()
                self?.retiringPlayer = nil
            }
        } catch {
            guard allowContinuation(deadline: continuationDeadline) else { return }
            if player?.isPlaying != true { stop() }
            errorMessage = "环境音播放失败：\(error.localizedDescription)"
        }
    }
    /// The secondary layer never changes the shared audio session or restarts
    /// the primary recording. Both players share the sleep deadline and master gain.
    private func syncLayer(for primary:AmbientScene,expectedOutput:AmbientOutputIdentity? = nil,
                           bookmark:AmbientLoopBookmark? = nil) {
        invalidateMixerAudition()
        let wanted=(layerScene == primary ? nil:layerScene)
        let deadline=sleepTimer.deadline
        guard allowPlaybackContinuation(deadline:deadline,expectedOutput:expectedOutput) else {return}
        if wanted == playingLayerScene, wanted == nil || layerPlayer?.isPlaying == true {
            applyGain(fade:0.8);return
        }
        var replacement:AVAudioPlayer?
        if let wanted {
            do {
                if let url=Bundle.main.url(forResource:wanted.soundResource,withExtension:"m4a") {
                    let new=try AVAudioPlayer(contentsOf:url)
                    new.numberOfLoops = -1;new.volume=0
                    new.prepareToPlay()
                    if let position=bookmark?.position(for:wanted.rawValue,duration:new.duration) {
                        new.currentTime=position
                    }
                    guard allowPlaybackContinuation(deadline:deadline,expectedOutput:expectedOutput) else {return}
                    if new.play() {replacement=new}
                    else {errorMessage="暂时无法播放混合音景"}
                } else {errorMessage="混合音景资源缺失"}
            } catch {
                errorMessage="混合音景播放失败：\(error.localizedDescription)"
            }
        }
        guard allowPlaybackContinuation(deadline:deadline,expectedOutput:expectedOutput) else {replacement?.stop();return}
        layerFadeTask?.cancel()
        retiringLayer?.stop()
        retiringLayer=layerPlayer
        layerPlayer=replacement
        playingLayerScene=replacement == nil ? nil:wanted
        retiringLayer?.setVolume(0,fadeDuration:gainRamp(fade:0.8).duration)
        applyGain(fade:0.8)
        layerFadeTask=Task { @MainActor [weak self] in
            try? await Task.sleep(for:.milliseconds(850))
            guard !Task.isCancelled else {return}
            self?.retiringLayer?.stop(); self?.retiringLayer=nil
        }
    }
    private func releasePlayers() {
        invalidateMixerAudition(restore:false)
        fadeTask?.cancel(); fadeTask = nil
        layerFadeTask?.cancel(); layerFadeTask=nil
        retiringPlayer?.stop(); retiringPlayer = nil
        retiringLayer?.stop(); retiringLayer=nil
        player?.stop(); player = nil
        layerPlayer?.stop();layerPlayer=nil;playingLayerScene=nil
        playbackOutput=nil
        if observedOutputCategory != .unknown {observedOutputCategory = .unknown}
        isPlaying = false
    }
    var pureStopIntent:SleepPureStopIntent? {
        SleepPureStopIntent(revision:sleepScheduleRevision,timer:sleepTimer,hasPlaybackRequest:hasPlaybackRequest)
    }
    @discardableResult func performPureStop(_ intent:SleepPureStopIntent,at now:Date = .now)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite else {return false}
        // Do not erase an already-due natural completion or its black curtain.
        if sleepTimer.isExpired(at:now) {tickSleep(now:now)}
        guard intent.permits(currentRevision:sleepScheduleRevision,timer:sleepTimer,
                             hasPlaybackRequest:hasPlaybackRequest,at:now) else {return false}
        stop()
        return true
    }
    func stop() {
        safetyStopNotice=nil
        sleepCompletedAt=nil;dismissedSleepCurtainAt=nil
        interruption.cancel()
        interruptedPrimary=nil;interruptedSecondary=nil
        requestedScene = nil
        releasePlayers()
        clearSleepSchedule()
    }

    private func stopForSafety(_ cause:AmbientSafetyStopNotice.Cause) {
        // A just-due natural cutoff takes priority. Do not turn a real
        // completed night into a safety cancellation or erase its curtain.
        let now=Date.now
        if sleepTimer.isExpired(at:now) {tickSleep(now:now)}
        guard requestedScene != nil || hasPlaybackRequest else {return}
        let hadSchedule=sleepTimer.isActive
        stop()
        guard !hasPlaybackRequest,!sleepTimer.isActive,player==nil,layerPlayer==nil,
              retiringPlayer==nil,retiringLayer==nil else {return}
        safetyStopNotice=AmbientSafetyStopNotice(cause:cause,cancelledSleepSchedule:hadSchedule)
    }
    /// iOS 27 lifecycle events replace the legacy begin/end notifications.
    /// The system may recommend resumption; activation alone grants nothing.
    func handleAudioDeactivation(_ notification:Notification) {
        invalidateStereoBalance()
        guard let context=notification.userInfo?[AVAudioSession.deactivationContextKey]
                as? AVAudioSession.DeactivationContext else {return}
        switch context.source {
        case .app: return
        case .system:holdForSystemRecovery()
        @unknown default:return
        }
    }

    private func holdForSystemRecovery() {
        // The original deadline wins even if this event reaches us late.
        tickSleep()
        guard let requestedScene else {return}
        if !interruption.isAwaitingResume {
            if let player {
                interruptedPrimary=AmbientLoopBookmark(sceneKey:requestedScene.rawValue,seconds:player.currentTime)
            }
            if let playingLayerScene,let layerPlayer {
                interruptedSecondary=AmbientLoopBookmark(sceneKey:playingLayerScene.rawValue,seconds:layerPlayer.currentTime)
            }
        }
        interruption.begin(wasRequested:true,output:playbackOutput)
        if interruption.isAwaitingResume {releasePlayers()}
    }

    #if DEBUG
    /// Explicit isolated fixture input to the real production pause path.
    /// No AVAudioSession notification, route or hardware recommendation is
    /// manufactured. Never attempt a resumption in this test.
    func previewHoldVisualOnlyRecovery()->Bool {
        guard ProcessInfo.processInfo.arguments.contains("--preview-soundscapes"),
              sleepTimer.isActive,isPlaying,player?.isPlaying==true,layerPlayer?.isPlaying==true else {return false}
        holdForSystemRecovery()
        return previewVisualOnlyAwaitingWithoutPlayers
    }
    var previewVisualOnlyAwaitingWithoutPlayers:Bool {
        isAwaitingResume && hasPlaybackRequest && !isPlaying && player==nil && layerPlayer==nil &&
            retiringPlayer==nil && retiringLayer==nil
    }
    #if targetEnvironment(simulator)
    /// Isolated fixture inputs only: exercise the real recovery pause and
    /// safety-stop paths. Never manufacture an AVAudioSession notification or
    /// claim a hardware interruption; never request a real resumption.
    func previewClosedEyesHold()->Bool {
        let args=ProcessInfo.processInfo.arguments
        guard args.contains("--preview-sleep-running"),args.contains("--pure-controls-token"),
              sleepTimer.isActive,previewSleepControlAudio() != nil else {return false}
        let original=sleepTimer
        holdForSystemRecovery()
        return sleepTimer==original && previewVisualOnlyAwaitingWithoutPlayers
    }
    func previewClosedEyesRejectRecovery()->Bool {
        let args=ProcessInfo.processInfo.arguments
        guard args.contains("--preview-sleep-running"),args.contains("--pure-controls-token"),
              previewVisualOnlyAwaitingWithoutPlayers,sleepTimer.isActive else {return false}
        stopForSafety(.systemResumeNotPermitted)
        return previewSleepControlStopped() &&
            outputPresentation == .safetyStopped(.init(cause:.systemResumeNotPermitted,cancelledSleepSchedule:true))
    }
    #endif
    #endif

    func handleAudioResumption(_ notification:Notification) {
        guard let context=notification.userInfo?[AVAudioSession.resumptionContextKey]
                as? AVAudioSession.ResumptionContext else {return}
        let now=Date.now
        tickSleep(now:now)
        // Ignore unsolicited or late recommendations without inspecting/activating
        // the route. Expiry already cleared the pending intent naturally.
        guard interruption.isAwaitingResume else {return}
        let expectedOutput=interruption.interruptedOutput
        let shouldResume:Bool
        switch context.recommendation {
        case .shouldResume: shouldResume=true
        case .shouldNotResume: shouldResume=false
        @unknown default: shouldResume=false
        }
        switch interruption.end(shouldResume:shouldResume,sleepExpired:sleepTimer.isExpired(at:now),
                                observedOutput:currentOutputIdentity()) {
        case .ignore: return
        case .stop:
            // A declined recommendation differs from an allowed recommendation
            // whose original output could not be verified.
            stopForSafety(shouldResume ? .originalOutputUnverified:.systemResumeNotPermitted)
        case .resume:
            guard let scene=requestedScene,let expectedOutput else {stop();return}
            let primary=interruptedPrimary,secondary=interruptedSecondary
            play(scene,respectingSleepDeadline:true,expectedOutput:expectedOutput,
                 primaryBookmark:primary,secondaryBookmark:secondary)
            if !isPlaying && sleepCompletedAt == nil {
                // Keep the original cleanup, without losing an explanation
                // already established by the post-activation route check.
                let notice=safetyStopNotice
                stop()
                safetyStopNotice=notice
            }
        }
    }

    /// An unplugged or disconnected output must not unexpectedly continue on speakers.
    func handleRouteChange(_ notification: Notification) {
        invalidateStereoBalance()
        guard let raw=notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
              let reason=AVAudioSession.RouteChangeReason(rawValue:raw) else {return}
        if reason != .oldDeviceUnavailable {invalidateMixerAudition()}
        if reason == .oldDeviceUnavailable {
            tickSleep()
            if requestedScene != nil || isAwaitingResume {stopForSafety(.outputUnavailable)}
        } else if isPlaying,player?.isPlaying == true,!isAwaitingResume {
            // Existing safety policy remembers a new output only for the original
            // new-device event. Other reasons refresh the anonymous display only.
            observePlayingOutput(replacePlaybackIdentity:reason == .newDeviceAvailable)
        }
    }
    /// Media services may have recreated their audio objects; next explicit play makes a new player.
    func handleMediaServicesReset() {
        tickSleep()
        if requestedScene != nil || hasPlaybackRequest {stopForSafety(.mediaServicesReset)}
        else {releasePlayers()}
    }
    func refresh() {
        tickSleep()
        reconcileStereoBalance()
        if isPlaying {
            if player?.isPlaying != true {stop()}
            else if !isAwaitingResume {observePlayingOutput(replacePlaybackIdentity:false)}
        }
    }
    private func gainRamp(fade:TimeInterval,at now:Date = .now,scheduledTick:Bool=false)->SleepGainRampPlan {
        // Once the original beginning ends or becomes invalid, later clock
        // changes, source changes or resumption cannot resurrect it.
        if gentleOnsetActive,SleepGentleOnsetPolicy.remaining(timer:sleepTimer,now:now)==nil {
            gentleOnsetActive=false
        }
        return SleepGainRampPlan.resolve(timer:sleepTimer,now:now,
            fadeSeconds:Double(SleepRoutine.normalizedFade(sleepFadeSeconds)),
            requestedDuration:fade,scheduledTick:scheduledTick,gentleOnset:gentleOnsetActive)
    }
    private func applyGain(fade: TimeInterval = 0.12,scheduledTick:Bool=false) {
        // Sample the real dispatch instant exactly once. A preceding caller's
        // reconciliation snapshot can be older after synchronous audio work.
        let now=Date.now
        reconcileStereoBalance(at:now)
        let ramp=gainRamp(fade:fade,at:now,scheduledTick:scheduledTick)
        let gains=AmbientMixGains.make(master:volume,blend:blendFraction,
                                      sleepGain:ramp.targetGain,
                                      hasDistinctSecondary:layerPlayer?.isPlaying == true)
        if auditionChoice != .mixed && !steadyAudition(at:now) {
            invalidateMixerAudition(restore:false)
        }
        let masked=auditionChoice.gains(gains)
        let primaryTarget=Float(masked.primary),secondaryTarget=Float(masked.secondary)
        player?.setVolume(primaryTarget,fadeDuration:ramp.duration)
        layerPlayer?.setVolume(secondaryTarget,fadeDuration:ramp.duration)
        #if DEBUG
        if scheduledTick,gentleOnsetTrace != nil {
            observeGentleOnset(ramp,now:now,fade:fade,primaryTarget:primaryTarget,secondaryTarget:secondaryTarget)
        }
        if scheduledTick && ProcessInfo.processInfo.arguments.contains("--preview-wind-down") {
            observeWindDownGainRamp(ramp,at:now,primaryTarget:primaryTarget,secondaryTarget:secondaryTarget)
        }
        #endif
    }
    #if DEBUG
    private func observeGentleOnset(_ ramp:SleepGainRampPlan,now:Date,fade:TimeInterval,
                                     primaryTarget:Float,secondaryTarget:Float) {
        guard var trace=gentleOnsetTrace,let primary=player,let secondary=layerPlayer,
              primary.isPlaying,secondary.isPlaying else {return}
        let first=ObjectIdentifier(primary),second=ObjectIdentifier(secondary)
        if trace.primary==nil {trace.primary=first;trace.secondary=second}
        let inEntry=SleepGentleOnsetPolicy.remaining(timer:sleepTimer,now:now) != nil
        let expected=SleepGainRampPlan.resolve(timer:sleepTimer,now:now,
            fadeSeconds:Double(SleepRoutine.normalizedFade(sleepFadeSeconds)),requestedDuration:fade,
            scheduledTick:true,gentleOnset:inEntry)
        let expectedGains=AmbientMixGains.make(master:volume,blend:blendFraction,
                                                sleepGain:expected.targetGain,hasDistinctSecondary:true)
        trace.invalid=trace.invalid || trace.timer != sleepTimer || trace.primary != first || trace.secondary != second ||
            expected != ramp || abs(primaryTarget-Float(expectedGains.primary))>0.0001 ||
            abs(secondaryTarget-Float(expectedGains.secondary))>0.0001
        if inEntry {
            trace.steps+=1
            trace.positiveSubunit = trace.positiveSubunit || (ramp.targetGain>0 && ramp.targetGain<1)
        } else if trace.steps>=2 && trace.positiveSubunit && ramp.targetGain==1 {
            trace.completed=true
        }
        gentleOnsetTrace=trace
    }
    var previewGentleOnsetInProgress:Bool {gentleOnsetActive}
    var previewGentleOnsetDiagnostics:String {
        guard let trace=gentleOnsetTrace else {return "trace-missing"}
        return "active=\(gentleOnsetActive) steps=\(trace.steps) subunit=\(trace.positiveSubunit) invalid=\(trace.invalid) complete=\(trace.completed) timerSame=\(trace.timer==sleepTimer)"
    }
    var previewGentleOnsetVerified:Bool {
        guard let trace=gentleOnsetTrace,trace.completed,!trace.invalid,
              trace.timer==sleepTimer,let primary=player,let secondary=layerPlayer else {return false}
        return trace.primary==ObjectIdentifier(primary) && trace.secondary==ObjectIdentifier(secondary) &&
            primary.isPlaying && secondary.isPlaying && !gentleOnsetActive
    }
    #endif

    func startSleepTimer(minutes: Int, scene: AmbientScene) {
        // Legacy direct entry/DEBUG scenarios still use the same protected start.
        if sleepTimer.isExpired() {tickSleep()}
        let draft=SleepRelativeStartDraft(revision:sleepScheduleRevision,minutes:SleepRoutine.clampedMinutes(minutes))
        _=startSleepTimer(relative:draft,scene:scene)
    }
    @discardableResult func startSleepTimer(relative draft:SleepRelativeStartDraft,scene:AmbientScene)->Bool {
        let now=Date.now
        // Natural expiry takes priority; an old menu cannot restart audio
        // after the previously observed deadline expired or was replaced.
        if sleepTimer.isExpired(at:now) {tickSleep(now:now)}
        guard let cutoff=draft.resolvedDeadline(currentRevision:sleepScheduleRevision,timer:sleepTimer,now:now) else {return false}
        return installSleepSchedule(cutoff:cutoff,at:now,scene:scene)
    }
    /// An explicit start from a concrete local-time editor, never a recurring
    /// alarm. The original exact date wins during potentially slow player
    /// preparation, and an old draft cannot replace an intervening schedule.
    @discardableResult func startSleepTimer(exact draft:SleepExactCutoffDraft,scene:AmbientScene)->Bool {
        let now=Date.now
        guard let cutoff=draft.resolvedDeadline(currentRevision:sleepScheduleRevision,timer:sleepTimer,now:now) else {return false}
        return installSleepSchedule(cutoff:cutoff,at:now,scene:scene)
    }
    private func installSleepSchedule(cutoff:Date,at now:Date,scene:AmbientScene,existingPlaybackOnly:Bool=false)->Bool {
        if existingPlaybackOnly,(!isPlaying || isAwaitingResume || player?.isPlaying != true) {return false}
        var next=SleepTimerState()
        guard next.start(until:cutoff,at:now) else {return false}
        invalidateMixerAudition()
        safetyStopNotice=nil
        sleepCompletedAt=nil
        sleepNightWindow.reset()
        gentleOnsetActive=gentleSleepOnsetEnabled && !hasPlaybackRequest &&
            player==nil && layerPlayer==nil && retiringPlayer==nil && retiringLayer==nil
        sleepTimer=next
        sleepScheduleRevision &+= 1
        #if DEBUG
        gentleOnsetTrace=gentleOnsetActive && ProcessInfo.processInfo.arguments.contains("--preview-sleep-running")
            ? GentleOnsetTrace(timer:next):nil
        #endif
        // Only this explicit user action can create an environment playback
        // request. Existing interrupted playback stays waiting as before.
        if !hasPlaybackRequest {
            if existingPlaybackOnly {clearSleepSchedule();return false}
            play(resolvedSource(visual:scene),respectingSleepDeadline:true)
        }
        // If synchronous preparation crossed the deadline, the ordinary
        // natural completion path has already released players. Never extend it.
        tickSleep()
        guard sleepTimer.deadline == cutoff else {return false}
        guard hasPlaybackRequest else {clearSleepSchedule();return false}
        refreshSleepNightWindow()
        applyGain()
        rescheduleSleepWake()
        return true
    }

    /// Capture the actual active request and output identities. This initial
    /// adjustment affordance is only for steady, currently playing nights;
    /// never extend a held/resuming request or a crossfade in flight.
    struct SleepCutoffAdjustmentRequest:Equatable {
        let draft:SleepCutoffAdjustmentDraft
        let control:AmbientPlaybackControlIntent
        let sceneKey:String
        let requested:AmbientScene
        let configuredSource:AmbientScene?
        let configuredLayer:AmbientScene?
        let actualLayer:AmbientScene?
        let primary:ObjectIdentifier
        let secondary:ObjectIdentifier?
        let output:AmbientOutputIdentity?
        let volume:Double
        let blend:Double
    }
    private func adjustmentSettings()->SleepCutoffAdjustmentSettings {
        let defaults=UserDefaults.standard
        return SleepCutoffAdjustmentSettings(fadeSeconds:sleepFadeSeconds,
            dimEnabled:(defaults.object(forKey:"sleep.autoDim") as? Bool) ?? true,
            dimLead:(defaults.object(forKey:"sleep.dimLead") as? Int) ?? 10,
            baseDim:(defaults.object(forKey:"appearance.sleepDim") as? Double) ?? 0.24,
            finalDim:(defaults.object(forKey:"sleep.dimFinal") as? Double) ?? 0.78,
            quietLead:sleepNightWindowMinutes,manualQuiet:defaults.bool(forKey:"sleep.quietWindow"),
            automaticQuiet:isSleepNightWindowVisible,restoredAutomaticQuiet:hasRestoredCurrentSleepWindow)
    }
    private func cutoffAdjustmentRequest(delta:Int,at now:Date)->SleepCutoffAdjustmentRequest? {
        let defaults=UserDefaults.standard
        guard defaults.string(forKey:"workspace.mode")==FocusWorkspaceMode.sleep.rawValue,
              sleepCompletedAt==nil,isPlaying,!isAwaitingResume,let requestedScene,
              !gentleOnsetActive || SleepGentleOnsetPolicy.remaining(timer:sleepTimer,now:now)==nil,
              let player,player.isPlaying,retiringPlayer==nil,retiringLayer==nil,
              let draft=SleepCutoffAdjustmentDraft(timer:sleepTimer,revision:sleepScheduleRevision,
                    settings:adjustmentSettings(),delta:delta,at:now) else {return nil}
        return SleepCutoffAdjustmentRequest(draft:draft,control:playbackControlIntent,
            sceneKey:defaults.string(forKey:"scene.v1") ?? AmbientScene.rain.rawValue,
            requested:requestedScene,configuredSource:overrideScene,configuredLayer:layerScene,
            actualLayer:playingLayerScene,primary:ObjectIdentifier(player),secondary:layerPlayer.map{ObjectIdentifier($0)},
            output:playbackOutput,volume:volume,blend:blendFraction)
    }
    func sleepCutoffAdjustmentRequests(at now:Date = .now)->[SleepCutoffAdjustmentRequest] {
        SleepCutoffAdjustmentDraft.deltas.compactMap {cutoffAdjustmentRequest(delta:$0,at:now)}
    }
    @discardableResult func adjustSleepCutoff(_ request:SleepCutoffAdjustmentRequest,at now:Date = .now)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite else {return false}
        // The real natural cutoff wins even against a stale request.
        if sleepTimer.isExpired(at:now) {tickSleep(now:now)}
        guard let current=cutoffAdjustmentRequest(delta:request.draft.delta,at:now),current==request,
              let adjusted=request.draft.resolvedTimer(current:sleepTimer,currentRevision:sleepScheduleRevision,
                                                       currentSettings:adjustmentSettings(),at:now) else {return false}
        // No play/stop, gain command, resetting night state or separate clock.
        // Both deadlines are strictly before all current wind-down boundaries.
        invalidateMixerAudition()
        sleepTimer=adjusted
        sleepScheduleRevision &+= 1
        refreshSleepNightWindow(at:now)
        rescheduleSleepWake()
        return true
    }

    /// A long, steady sleep session needs only occasional reconciliation until
    /// the fading interval; the final second still follows the absolute deadline.
    private func nextSleepDelay() -> TimeInterval? {
        let now = Date.now
        guard let audioDelay = DeadlineWakePolicy.sleepDelay(deadline:sleepTimer.deadline,now:now,fadeSeconds:sleepFadeSeconds) else { return nil }
        let visualDelay = sleepNightWindow.nextBoundaryDelay(deadline: sleepTimer.deadline,
                                                            leadMinutes: sleepNightWindowMinutes, now: now)
        let ordinary=min(audioDelay,visualDelay ?? audioDelay)
        if gentleOnsetActive {
            if let early=SleepGentleOnsetPolicy.wakeDelay(timer:sleepTimer,now:now) {return min(ordinary,early)}
            // If the scheduler itself crossed the entry boundary, give
            // the original worker one final actual tick. That tick clears
            // the flag in gainRamp; no extra worker or repeated fast wake.
            return 0.01
        }
        return ordinary
    }
    private func rescheduleSleepWake() {
        sleepTask?.cancel()
        sleepTask=nil
        guard sleepTimer.isActive else { return }
        sleepTask = Task { @MainActor [weak self] in
            while !Task.isCancelled, let delay=self?.nextSleepDelay() {
                do { try await Task.sleep(for:.seconds(delay)) } catch { return }
                guard !Task.isCancelled, let self else { return }
                self.tickSleep()
                if !self.sleepTimer.isActive { return }
            }
        }
    }
    func reconcileClockChange() {
        tickSleep()
        invalidateMixerAudition()
        rescheduleSleepWake()
    }
    /// Cancel only this still-current, not-yet-due schedule. Preserve the
    /// original playback/route/interruption intent; never start audio here.
    /// At the real deadline, natural completion must take precedence.
    @discardableResult func cancelSleepTimerKeepingSound(expectedDeadline:Date,expectedRevision:UInt64,
                                                         at now:Date = .now)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite else {return false}
        if sleepTimer.isExpired(at:now) {tickSleep(now:now);return false}
        switch SleepScheduleChoice.cancel(timer:sleepTimer,expectedDeadline:expectedDeadline,now:now,
                                         currentRevision:sleepScheduleRevision,expectedRevision:expectedRevision) {
        case .unavailable:return false
        case .completeDue:
            tickSleep(now:now)
            return false
        case .cancelKeepingPlayback:
            clearSleepSchedule()
            return true
        }
    }

    /// Preserve the existing entry point for callers without a rendered
    /// deadline; semantics still reconcile a due cutoff before cancellation.
    func cancelSleepTimer() {
        if let deadline=sleepTimer.deadline {
            cancelSleepTimerKeepingSound(expectedDeadline:deadline,expectedRevision:sleepScheduleRevision)
        }
    }

    private func clearSleepSchedule() {
        invalidateMixerAudition(restore:false)
        sleepTask?.cancel(); sleepTask = nil
        sleepTimer.cancel()
        sleepScheduleRevision &+= 1
        gentleOnsetActive=false
        #if DEBUG
        gentleOnsetTrace=nil
        #endif
        sleepNightWindow.reset()
        applyGain(fade: 0.3)
    }
    func tickSleep(now: Date = .now) {
        guard sleepTimer.isActive else { return }
        refreshSleepNightWindow(at: now)
        if let completedDeadline = sleepTimer.completionDeadline(at: now) {
            let nightWindowAtCutoff = sleepNightWindow
            #if DEBUG
            let trace=windDownGainTrace
            let sameWindDownPlayers=trace.map {value in
                value.timer==sleepTimer && player.map {ObjectIdentifier($0)}==value.primary &&
                layerPlayer.map {ObjectIdentifier($0)}==value.secondary
            } ?? false
            #endif
            stop()
            sleepCompletedAt=completedDeadline
            sleepNightWindow = nightWindowAtCutoff
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--preview-wind-down"),!hasPlaybackRequest,
               player == nil,layerPlayer == nil {
                let log=Logger(subsystem:"com.focushaven.study",category:"WindDownSmoke")
                log.notice("sleep expired and both players stopped")
                // Only the original explicitly instrumented wind-down
                // owns the original gain-ramp assertion. The separate real
                // closed-eye night still proves both actual players stopped,
                // but cannot be judged against the first night's trace.
                if let trace {
                    #if targetEnvironment(simulator)
                    if sameWindDownPlayers,trace.timer.deadline==completedDeadline,retiringPlayer==nil,retiringLayer==nil {
                        _=PureControlsCaptureBridge(argument:"--wind-down-token",directoryPrefix:"wind-down-")?.publish("event-expired-players-stopped")
                    }
                    #endif
                    if sameWindDownPlayers,!trace.invalid,trace.verifiedCount>0,
                       trace.verifiedPositiveCount>0,
                       trace.timer.deadline==completedDeadline && retiringPlayer==nil && retiringLayer==nil {
                        log.notice("actual deadline-aligned gain ramps issued to both original players before natural cutoff")
                        #if targetEnvironment(simulator)
                        _=PureControlsCaptureBridge(argument:"--wind-down-token",directoryPrefix:"wind-down-")?.publish("event-real-gain-ramps")
                        #endif
                        if trace.reachedZeroTarget {
                            // An actual terminal positive-time wake is observed
                            // when scheduling permits. A late suspension never
                            // fakes one: the core tests and hard cutoff still hold.
                            log.notice("actual final scheduled gain ramp targeted zero at original cutoff")
                        }
                    } else {
                        log.error("real wind-down gain ramp identity, arguments or cutoff proof failed")
                    }
                    windDownGainTrace=nil
                }
            }
            #endif
        } else {applyGain(fade:0.95,scheduledTick:true)}
    }
}
