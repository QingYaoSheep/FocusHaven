import SwiftUI
import UIKit
import Combine
#if DEBUG
import OSLog
#endif

/// One ephemeral request bound to the real full-screen owner and the
/// existing shared duration/revision, never a second preparation clock.
struct SleepDirectClosedStartRequest:Equatable {
    let owner:UUID
    let cover:ObjectIdentifier
    let preparation:SleepDisplayedPreparation
    let playback:AmbientPlaybackControlIntent
    let scene:AmbientScene
}
/// Explicit local appointment for one already playing untimed request.
private struct UntimedSleepAppointmentRequest:Equatable {
    let owner:UUID
    let cover:ObjectIdentifier
    let preparation:SleepDisplayedPreparation
    let scene:AmbientScene
    let audio:AmbientSound.ArrivalRestAudioSnapshot
    let playback:AmbientPlaybackControlIntent
    let sourceSummary:String
}

/// One explicit local confirmation; its identity dies with the current
/// mounted details, exact schedule or owner, not with a new stored mode.
private struct SleepTimedSittingOffer:Equatable {
    let generation:UUID
    let owner:UUID
    let cover:ObjectIdentifier
    let scene:AmbientScene
    let audio:AmbientSound.TimedSittingRequest
}

private struct SleepFinalDimPreviewOffer:Equatable {
    let owner:UUID
    let cover:ObjectIdentifier
    let scene:AmbientScene
    let audio:AmbientSound.ArrivalRestAudioSnapshot
    let base:Double
    let final:Double
    let lead:Int
    let visual:SleepWindDownVisual
}

#if DEBUG && targetEnvironment(simulator)
/// Current production-rendered authorization, observed independently from
/// the shade and control mounts. The async fixture must not reuse an older
/// SwiftUI View value's environment to decide current eligibility.
@MainActor private final class SleepFinalDimAuthorizationSmoke {
    static let shared=SleepFinalDimAuthorizationSmoke()
    struct Snapshot:Equatable {
        let candidate:SleepFinalDimPreviewOffer?
        let request:SleepFinalDimPreviewOffer?
        let disclosure:UUID?
        let generation:UUID
    }
    private struct Mount {
        weak var view:UIView?
        let snapshot:Snapshot
    }
    private var mounts:[UUID:Mount]=[:]
    func observe(id:UUID,view:UIView?,snapshot:Snapshot) {
        if let view {mounts[id]=Mount(view:view,snapshot:snapshot)}
        else {mounts[id]=nil}
    }
    func actual(window:UIWindow,cover:UIViewController)->Snapshot? {
        guard window.isKeyWindow,!window.isHidden,
              window.windowScene?.activationState == .foregroundActive,
              UIApplication.shared.applicationState == .active,
              let root=cover.viewIfLoaded,root.window===window,
              window.rootViewController?.presentedViewController===cover,
              cover.presentedViewController==nil,!cover.isBeingPresented,!cover.isBeingDismissed else {return nil}
        let actual=mounts.values.filter {mount in
            guard let view=mount.view else {return false}
            return view.window===window && view.isDescendant(of:root) &&
                view.bounds.width>0 && view.bounds.height>0
        }
        guard actual.count==1 else {return nil}
        return actual.first?.snapshot
    }
}
#endif

private struct SleepNightSleeperOffer:Equatable {
    let generation:UUID
    let owner:UUID
    let cover:ObjectIdentifier
    let timer:SleepTimerState
    let revision:UInt64
    let playback:AmbientPlaybackControlIntent
    let displayed:Bool
}

@MainActor private final class SleepDirectStartOwner:ObservableObject {
    @Published private(set) var token:UUID?
    // The real owner token may be published before UIKit has completed
    // its presentation. Keep a separate readiness publication, leaving
    // the original identity untouched when the same cover settles.
    @Published private(set) var stableToken:UUID?
    private weak var view:UIView?
    func attach(_ candidate:UIView) {
        guard candidate.window != nil else {return}
        if view !== candidate || token==nil {view=candidate;stableToken=nil;token=UUID()}
    }
    func detach(_ candidate:UIView) {
        if view===candidate {view=nil;stableToken=nil;token=nil}
    }
    func reportStable(_ candidate:UIView) {
        guard view===candidate,stableWindow() != nil,let token,stableToken != token else {return}
        stableToken=token
    }
    func current(requiresStablePresentation:Bool=false)->(UUID,ObjectIdentifier)? {
        guard let token,let view,let window=view.window,window.isKeyWindow,!window.isHidden,
              UIApplication.shared.applicationState == .active,
              window.windowScene?.activationState == .foregroundActive,
              let cover=window.rootViewController?.presentedViewController,
              let coverView=cover.viewIfLoaded,coverView.window===window,view.isDescendant(of:coverView),
              !cover.isBeingDismissed,!requiresStablePresentation || !cover.isBeingPresented else {return nil}
        return (token,ObjectIdentifier(cover))
    }
    func liveWindow()->UIWindow? {current() != nil ? view?.window:nil}
    func stableWindow()->UIWindow? {
        guard current(requiresStablePresentation:true) != nil,let window=view?.window,
              let cover=window.rootViewController?.presentedViewController,
              cover.presentedViewController==nil,cover.transitionCoordinator==nil else {return nil}
        return window
    }
    func currentOrdinaryPortrait()->(UUID,ObjectIdentifier)? {
        guard let owner=current(requiresStablePresentation:true),let window=view?.window,
              window.bounds.height>window.bounds.width,
              window.windowScene?.effectiveGeometry.interfaceOrientation.isPortrait==true,
              let cover=window.rootViewController?.presentedViewController,
              cover.presentedViewController==nil,cover.transitionCoordinator==nil else {return nil}
        return owner
    }
}
@MainActor private struct SleepDirectStartOwnerProbe:UIViewRepresentable {
    let owner:SleepDirectStartOwner
    final class Probe:UIView {
        weak var owner:SleepDirectStartOwner?
        private var awaitingTransition=false
        func refreshStableOwner() {
            guard window != nil,!awaitingTransition,let owner else {return}
            if let token=owner.token,owner.stableToken==token {return}
            awaitingTransition=true
            DispatchQueue.main.async { [weak self] in
                guard let self else {return}
                self.awaitingTransition=false
                guard let window=self.window,let owner=self.owner else {return}
                if owner.stableWindow()===window {
                    owner.reportStable(self)
                } else if let cover=window.rootViewController?.presentedViewController,
                          let root=cover.viewIfLoaded,self.isDescendant(of:root),
                          let coordinator=cover.transitionCoordinator {
                    self.awaitingTransition=true
                    if !coordinator.animate(alongsideTransition:nil,completion:{ [weak self] _ in
                        DispatchQueue.main.async {
                            guard let self else {return}
                            self.awaitingTransition=false
                            self.owner?.reportStable(self)
                        }
                    }) {self.awaitingTransition=false}
                }
            }
        }
        override func didMoveToWindow() {
            super.didMoveToWindow()
            // The actual mount and stable transition are separate events.
            // Never mutate SwiftUI synchronously from a UIKit view update.
            Task { @MainActor [weak self] in
                guard let self else {return}
                if self.window != nil {
                    self.owner?.attach(self)
                    self.refreshStableOwner()
                } else {self.owner?.detach(self)}
            }
        }
    }
    func makeUIView(context:Context)->Probe {
        let view=Probe();view.owner=owner;view.isUserInteractionEnabled=false;view.backgroundColor = .clear
        return view
    }
    func updateUIView(_ view:Probe,context:Context) {
        view.owner=owner
        if view.window != nil {view.refreshStableOwner()}
    }
    static func dismantleUIView(_ view:Probe,coordinator:()) {
        let owner=view.owner
        Task { @MainActor [weak view] in
            if let view {owner?.detach(view)}
        }
    }
}

#if DEBUG && targetEnvironment(simulator)
/// Native receipts for the new real visible appointment and the existing
/// closed-eye Restore and Stop. No separate fixture view or audio source.
@MainActor private final class UntimedSleepAppointmentNativeSmoke {
    static let shared=UntimedSleepAppointmentNativeSmoke()
    static var requested:Bool {
        PureControlsCaptureBridge.requested && ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom")
    }
    enum Part:Equatable {case entry,restore,stop}
    private struct Mount {
        weak var view:UIView?
        let part:Part
        let request:UntimedSleepAppointmentRequest?
        let stop:SleepPureStopIntent?
        let action:@MainActor ()->Bool
    }
    private var mounts:[UUID:Mount]=[:]
    func observe(id:UUID,view:UIView?,part:Part,request:UntimedSleepAppointmentRequest?=nil,
                 stop:SleepPureStopIntent?=nil,action:@escaping @MainActor ()->Bool) {
        if let view {mounts[id]=Mount(view:view,part:part,request:request,stop:stop,action:action)}
        else {mounts[id]=nil}
    }
    private func mounted(_ part:Part,window:UIWindow)->Mount? {
        let matching=mounts.values.filter{$0.part==part}
        guard matching.count==1,let value=matching.first,let view=value.view,view.window===window,
              window.isKeyWindow,!window.isHidden,let cover=window.rootViewController?.presentedViewController,
              let coverView=cover.viewIfLoaded,view.isDescendant(of:coverView),cover.presentedViewController==nil,
              !cover.isBeingDismissed,!cover.isBeingPresented,NativeSmokeScrollVisibility.visible(view) else {return nil}
        return value
    }
    typealias Action = @MainActor ()->Bool
    func entry(window:UIWindow)->(UntimedSleepAppointmentRequest,Action)? {
        guard let mount=mounted(.entry,window:window),let request=mount.request else {return nil}
        return (request,mount.action)
    }
    func control(_ part:Part,window:UIWindow,stop:SleepPureStopIntent)->(@MainActor ()->Bool)? {
        guard let value=mounted(part,window:window),value.stop==stop else {return nil}
        return value.action
    }
    var entryAbsent:Bool {!mounts.values.contains(where:{$0.part == .entry})}
    var diagnostic:String {"entry=\(mounts.values.filter{$0.part == .entry}.count) restore=\(mounts.values.filter{$0.part == .restore}.count) stop=\(mounts.values.filter{$0.part == .stop}.count)"}
}

/// Genuine mounted controls from the same ordinary cover, including the
/// explicit warning. A clipped details target must really scroll into view.
@MainActor private final class TimedSittingNativeSmoke {
    static let shared=TimedSittingNativeSmoke()
    static var requested:Bool {UntimedSleepAppointmentNativeSmoke.requested}
    enum Part:Hashable {case ask,keep,confirm,warning,restore,stop}
    private struct Mount {
        weak var view:UIView?
        let offer:SleepTimedSittingOffer?
        let playback:AmbientPlaybackControlIntent?
        let action:@MainActor ()->Bool
    }
    private var mounts:[Part:[UUID:Mount]]=[:]
    func observe(_ part:Part,id:UUID,view:UIView?,offer:SleepTimedSittingOffer?=nil,
                 playback:AmbientPlaybackControlIntent?=nil,action:@escaping @MainActor ()->Bool) {
        if let view {mounts[part,default:[:]][id]=Mount(view:view,offer:offer,playback:playback,action:action)}
        else {mounts[part]?[id]=nil}
    }
    private func owned(_ part:Part,window:UIWindow)->Mount? {
        guard let entries=mounts[part],entries.count==1,let mount=entries.values.first,
              let view=mount.view,view.window===window,window.isKeyWindow,!window.isHidden,
              window.windowScene?.activationState == .foregroundActive,
              let cover=window.rootViewController?.presentedViewController,
              let root=cover.viewIfLoaded,view.isDescendant(of:root),
              !cover.isBeingDismissed,!cover.isBeingPresented,cover.presentedViewController==nil else {return nil}
        return mount
    }
    typealias Action = @MainActor ()->Bool
    func offer(_ part:Part,window:UIWindow)->(SleepTimedSittingOffer,Action)? {
        guard let mount=owned(part,window:window),let offer=mount.offer,let view=mount.view,
              NativeSmokeScrollVisibility.reveal(view),NativeSmokeScrollVisibility.visible(view) else {return nil}
        return (offer,mount.action)
    }
    func visibleOffer(_ part:Part,window:UIWindow,offer:SleepTimedSittingOffer)->Bool {
        guard let mount=owned(part,window:window),mount.offer==offer,let view=mount.view else {return false}
        return NativeSmokeScrollVisibility.visible(view)
    }
    func warningVisible(window:UIWindow,offer:SleepTimedSittingOffer)->Bool {
        guard let mount=owned(.warning,window:window),mount.offer==offer,let view=mount.view,
              view.bounds.width>=100,view.bounds.height>=15,!view.isHidden,view.alpha>0.01 else {return false}
        let frame=view.convert(view.bounds,to:window)
        guard window.bounds.contains(frame) else {return false}
        var parent=view.superview
        while let ancestor=parent {
            guard !ancestor.isHidden,ancestor.alpha>0.01 else {return false}
            if ancestor.clipsToBounds && !ancestor.convert(ancestor.bounds,to:window).contains(frame) {return false}
            parent=ancestor.superview
        }
        return true
    }
    func warningGroupVisible(window:UIWindow,offer:SleepTimedSittingOffer)->Bool {
        warningVisible(window:window,offer:offer) &&
            visibleOffer(.keep,window:window,offer:offer) &&
            visibleOffer(.confirm,window:window,offer:offer)
    }
    // Register the actual attached static text even while offscreen.
    // Its final required size and clipping contract remain unchanged.
    func revealWarningGroup(window:UIWindow,offer:SleepTimedSittingOffer)->Bool {
        if warningGroupVisible(window:window,offer:offer) {return true}
        guard let warning=owned(.warning,window:window),warning.offer==offer,
              let text=warning.view,text.bounds.width>=100,text.bounds.height>=15,
              let keep=owned(.keep,window:window),keep.offer==offer,let keepView=keep.view,
              let confirm=owned(.confirm,window:window),confirm.offer==offer,let confirmView=confirm.view else {return false}
        let views=[text,keepView,confirmView]
        var parent=text.superview
        while let ancestor=parent {
            guard ancestor.window===window,!ancestor.isHidden,ancestor.alpha>0.01 else {return false}
            if let scroll=ancestor as? UIScrollView,scroll.isScrollEnabled,
               views.allSatisfy({$0.isDescendant(of:scroll) && !$0.isHidden && $0.alpha>0.01}) {
                let target=views.map{$0.convert($0.bounds,to:scroll)}.reduce(CGRect.null){$0.union($1)}
                guard !target.isNull,!target.isEmpty,target.width<=scroll.bounds.width,
                      target.height<=scroll.bounds.height else {return false}
                scroll.scrollRectToVisible(target,animated:false)
                scroll.layoutIfNeeded()
                return warningGroupVisible(window:window,offer:offer)
            }
            parent=ancestor.superview
        }
        return false
    }
    func control(_ part:Part,window:UIWindow,playback:AmbientPlaybackControlIntent)->Action? {
        guard let mount=owned(part,window:window),mount.playback==playback,
              let view=mount.view,NativeSmokeScrollVisibility.visible(view) else {return nil}
        return mount.action
    }
    var confirmationAbsent:Bool {
        [Part.ask,.keep,.confirm,.warning].allSatisfy{mounts[$0]?.isEmpty != false}
    }
    var diagnostic:String {
        [Part.ask,.keep,.confirm,.warning,.restore,.stop].map {part in
            "\(part):\(mounts[part]?.count ?? 0) "+NativeSmokeScrollVisibility.describe(mounts[part]?.values.first?.view)
        }.joined(separator:"; ")
    }
}

/// The actual visible duration-menu closure and existing restore/Stop
/// actions, with the real mounted static photo (not a fixture renderer).
@MainActor final class SleepDirectClosedStartSmoke {
    static let shared=SleepDirectClosedStartSmoke()
    static var requested:Bool {ProcessInfo.processInfo.arguments.contains("--preview-wind-down")}
    enum Part:Equatable {case restore,pureStop,stop}
    private struct Start {
        weak var view:UIView?
        let request:SleepDirectClosedStartRequest
        let action:@MainActor ()->Bool
    }
    private struct Control {
        weak var view:UIView?
        let part:Part
        let action:@MainActor ()->Bool
    }
    private struct Photo {
        weak var view:UIView?
        let source:String
        let image:ObjectIdentifier
    }
    struct PhotoReceipt:Equatable {
        let id:UUID
        let source:String
        let image:ObjectIdentifier
    }
    private var starts:[UUID:Start]=[:]
    private var controls:[UUID:Control]=[:]
    private var photos:[UUID:Photo]=[:]
    func start(id:UUID,view:UIView?,request:SleepDirectClosedStartRequest,action:@escaping @MainActor ()->Bool) {
        if let view {starts[id]=Start(view:view,request:request,action:action)} else {starts[id]=nil}
    }
    func control(id:UUID,view:UIView?,part:Part,action:@escaping @MainActor ()->Bool) {
        if let view {controls[id]=Control(view:view,part:part,action:action)} else {controls[id]=nil}
    }
    func photo(id:UUID,view:UIView?,source:String,image:ObjectIdentifier) {
        if let view {photos[id]=Photo(view:view,source:source,image:image)} else {photos[id]=nil}
    }
    typealias StartAction = @MainActor ()->Bool
    func currentStart(window:UIWindow,minutes:Int)->(SleepDirectClosedStartRequest,StartAction)? {
        guard starts.count==1,let start=starts.values.first,
              start.request.preparation.minutes==minutes,let view=start.view,view.window===window,
              window.isKeyWindow,NativeSmokeScrollVisibility.reveal(view),NativeSmokeScrollVisibility.visible(view) else {return nil}
        return (start.request,start.action)
    }
    func action(_ part:Part,window:UIWindow)->(@MainActor ()->Bool)? {
        let matching=controls.values.filter{$0.part==part}
        guard matching.count==1,let entry=matching.first,let view=entry.view,view.window===window,
              window.isKeyWindow else {return nil}
        // The former closed layout has now remounted the genuine normal
        // dock. Reveal only the actual attached scroll child, as for the
        // real duration menu; no invisible Stop invocation is accepted.
        if part == .stop,!NativeSmokeScrollVisibility.reveal(view) {return nil}
        guard NativeSmokeScrollVisibility.visible(view) else {return nil}
        return entry.action
    }
    func controlDiagnostic(_ part:Part,window:UIWindow)->String {
        let matches=controls.values.filter{$0.part==part}
        let descriptions=matches.map {item in
            let same=item.view?.window===window
            let visible=item.view.map{NativeSmokeScrollVisibility.visible($0)} ?? false
            return "sameWindow=\(same) visible=\(visible) "+NativeSmokeScrollVisibility.describe(item.view)
        }
        return "mounts=\(matches.count) [\(descriptions.joined(separator:" | "))]"
    }
    func photograph(window:UIWindow,scene:AmbientScene)->PhotoReceipt? {
        guard photos.count==1,let item=photos.first,let view=item.value.view,view.window===window,
              window.isKeyWindow,NativeSmokeScrollVisibility.visible(view),
              item.value.source.hasPrefix("photo-\(scene.rawValue)-") ||
              item.value.source.hasPrefix("photo-hd-\(scene.rawValue)-") else {return nil}
        return PhotoReceipt(id:item.key,source:item.value.source,image:item.value.image)
    }
    var startAbsent:Bool {starts.isEmpty}
}

/// Read actual mounted values from the real menu label and clock Text,
/// never manufacture a preview counterpart or infer a screenshot from policy.
@MainActor private final class SleepPreparationSmoke {
    static let shared=SleepPreparationSmoke()
    private var clocks:[UUID:Int]=[:]
    private var menus:[UUID:Int]=[:]
    func clock(id:UUID,seconds:Int?) {clocks[id]=seconds}
    func menu(id:UUID,minutes:Int?) {menus[id]=minutes}
    func matches(minutes:Int)->Bool {
        clocks.values.contains(minutes*60) && menus.values.contains(minutes)
    }
}
/// Actual mounted label, animation subtree, controls and real clock Text.
@MainActor private final class SleepBreathingNativeSmoke {
    static let shared=SleepBreathingNativeSmoke()
    enum Part:Hashable {case details,toggle}
    private struct Control {
        let displayed:Bool
        weak var view:UIView?
        let action:@MainActor (Bool)->Bool
    }
    private struct Cue {
        let value:SleepBreathingCuePolicy.Sample
        weak var view:UIView?
    }
    private struct Clock {
        let seconds:Int
        weak var view:UIView?
    }
    private struct Stage {
        let breathing:Bool
        let economy:Bool
        weak var view:UIView?
    }
    private var stages:[UUID:Stage]=[:]
    private var controls:[Part:[UUID:Control]]=[:]
    private var cues:[UUID:Cue]=[:]
    private var clocks:[UUID:Clock]=[:]
    private var timelines:Set<UUID>=[]
    func stage(id:UUID,breathing:Bool,economy:Bool,view:UIView?) {
        if let view {stages[id]=Stage(breathing:breathing,economy:economy,view:view)}
        else {stages[id]=nil}
    }
    /// Compare the *current mounted parent render*, not the AppStorage
    /// getter retained by the original asynchronous full-screen View.
    func stageOwner(breathing:Bool,economy:Bool)->UUID? {
        guard stages.count==1,let entry=stages.first,
              entry.value.breathing==breathing,entry.value.economy==economy,
              let view=entry.value.view,let window=view.window,window.isKeyWindow,!window.isHidden,
              NativeSmokeScrollVisibility.visible(view) else {return nil}
        return entry.key
    }
    var stageDiagnostic:String {
        "stages=\(stages.count) renderedBreathing=\(stages.values.first?.breathing.description ?? "none") renderedEconomy=\(stages.values.first?.economy.description ?? "none") "+NativeSmokeScrollVisibility.describe(stages.values.first?.view)
    }
    func control(part:Part,id:UUID,displayed:Bool,view:UIView?,action:@escaping @MainActor (Bool)->Bool) {
        if let view {controls[part,default:[:]][id]=Control(displayed:displayed,view:view,action:action)}
        else {controls[part]?[id]=nil}
    }
    func cue(id:UUID,value:SleepBreathingCuePolicy.Sample,view:UIView?) {
        if let view {cues[id]=Cue(value:value,view:view)} else {cues[id]=nil}
    }
    func clock(id:UUID,seconds:Int,view:UIView?) {
        if let view {clocks[id]=Clock(seconds:seconds,view:view)} else {clocks[id]=nil}
    }
    func timeline(id:UUID,mounted:Bool) {
        if mounted {timelines.insert(id)} else {timelines.remove(id)}
    }
    var absent:Bool {timelines.isEmpty && cues.isEmpty}
    private func rect(_ view:UIView,minimum:CGFloat)->CGRect? {
        guard let window=view.window,window.windowScene?.activationState == .foregroundActive,
              view.bounds.width>=minimum,view.bounds.height>=minimum else {return nil}
        let actual=view.convert(view.bounds,to:window)
        guard window.bounds.insetBy(dx:-1,dy:-1).contains(actual) else {return nil}
        // A mounted but clipped scroll child is not a visible control.
        var parent=view.superview
        while let ancestor=parent {
            if ancestor.clipsToBounds {
                let available=ancestor.convert(ancestor.bounds,to:window).insetBy(dx:-1,dy:-1)
                guard available.contains(actual) else {return nil}
            }
            parent=ancestor.superview
        }
        return actual
    }
    func ready(part:Part,displayed:Bool)->Bool {
        guard let mounted=controls[part],mounted.count==1,let control=mounted.values.first,
              control.displayed==displayed,let view=control.view else {return false}
        return rect(view,minimum:44) != nil && NativeSmokeScrollVisibility.visible(view)
    }
    func visibleView(part:Part,displayed:Bool)->UIView? {
        guard ready(part:part,displayed:displayed) else {return nil}
        return controls[part]?.values.first?.view
    }
    func reveal(part:Part,displayed:Bool)->Bool {
        guard let mounted=controls[part],mounted.count==1,let control=mounted.values.first,
              control.displayed==displayed,let view=control.view else {return false}
        return NativeSmokeScrollVisibility.reveal(view)
    }
    func attachedID(part:Part,displayed:Bool)->UUID? {
        guard let mounted=controls[part],mounted.count==1,let item=mounted.first,
              item.value.displayed==displayed,let view=item.value.view,let window=view.window,
              window.windowScene?.activationState == .foregroundActive,
              view.bounds.width>=44,view.bounds.height>=44 else {return nil}
        return item.key
    }
    func diagnostic(part:Part,displayed:Bool)->String {
        let mounted=controls[part] ?? [:]
        let item=mounted.values.first
        return "entries=\(mounted.count) displayedMatches=\(item?.displayed==displayed) "+NativeSmokeScrollVisibility.describe(item?.view)
    }
    var phaseDiagnostic:String {"timelines=\(timelines.count) cues=\(cues.count) clocks=\(clocks.count)"}
    func choose(part:Part,displayed:Bool)->Bool {
        guard ready(part:part,displayed:displayed),let action=controls[part]?.values.first?.action else {return false}
        return action(displayed)
    }
    func phase(expectedSeconds:Int)->(id:UUID,sample:SleepBreathingCuePolicy.Sample)? {
        guard timelines.count==1,cues.count==1,clocks.count==1,
              let entry=cues.first,let text=entry.value.view,let clock=clocks.values.first,
              let clockView=clock.view,let textFrame=rect(text,minimum:1),
              let clockFrame=rect(clockView,minimum:1),text.window===clockView.window,
              textFrame.maxY<=clockFrame.minY,!textFrame.intersects(clockFrame),
              abs(clock.seconds-expectedSeconds)<=2,
              entry.value.value.expansion.isFinite,(0...1).contains(entry.value.value.expansion) else {return nil}
        return (entry.key,entry.value.value)
    }
}
#endif

/// Independent sleep workspace: an absolute audio cutoff plus a visual rest
/// space. It never modifies the study timer or Apple Music playback.
struct SleepStudioView:View {
    @Bindable var sound:AmbientSound
    let scene:AmbientScene
    let elaborate:Bool
    let compact:Bool
    let quiet:Bool
    let onPresets:()->Void
    var short=false
    var arrivalRest:ArrivalRestPreparation?=nil
    var onStartArrivalRest:((ArrivalRestPreparation)->Void)?=nil
    var onCancelArrivalRest:((ArrivalRestPreparation)->Void)?=nil
    var pausedStudyRest:PausedStudyRestPreparation?=nil
    var onStartPausedStudyRest:(@MainActor (PausedStudyRestPreparation)->Bool)?=nil
    var onCancelPausedStudyRest:(@MainActor (PausedStudyRestPreparation)->Bool)?=nil
    @AppStorage("sleep.durationMinutes") private var minutes=30
    @AppStorage("sleep.breathing") private var breathing=false
    @AppStorage("appearance.sleepDim") private var sleepDim=0.24
    @AppStorage("sleep.quietWindow") private var manualQuiet=false
    var body:some View {
        VStack(spacing:short ? 5:(compact ? 15:20)) {
            Text(sound.sleepTimer.isActive ? "静夜旅程":(sound.sleepCompletedAt != nil ? "下一次夜旅":"准备入夜"))
                .font(short ? .caption.weight(.semibold):.system(.title2,design:.rounded).weight(.medium))
                .foregroundStyle(scene.accent).accessibilityAddTraits(.isHeader)
            SleepClockFace(sound:sound,minutes:arrivalRest?.minutes ?? pausedStudyRest?.minutes ?? SleepRoutine.clampedMinutes(minutes),scene:scene,
                           breathing:breathing && sound.sleepCompletedAt == nil,elaborate:elaborate,
                           quiet:quiet,diameter:short ? 152:(compact ? 226:338),windowline:true,
                           allowsUntimedStatus:arrivalRest==nil && pausedStudyRest==nil)
                .frame(maxWidth:.infinity)
            if sound.isSleepNightWindowVisible && !manualQuiet {
                Button("本次恢复背景",systemImage:"photo") {sound.restoreSleepNightWindow()}
                    .font(.caption.weight(.medium)).buttonStyle(.glass).tint(scene.accent)
            }
            SleepSessionControls(sound:sound,scene:scene,compact:compact,elaborate:elaborate,
                                 showsOptions:false,showsDurationGlance:true,arrivalRest:arrivalRest,
                                 onStartArrivalRest:onStartArrivalRest,onCancelArrivalRest:onCancelArrivalRest,
                                 pausedStudyRest:pausedStudyRest,onStartPausedStudyRest:onStartPausedStudyRest,
                                 onCancelPausedStudyRest:onCancelPausedStudyRest)
                .frame(maxWidth:340)
        }.padding(.vertical,short ? 2:16).frame(maxWidth:700)
    }
}

/// The expanded night preparation lane is intentionally separate from the clock.
#if DEBUG && targetEnvironment(simulator)
/// Evidence from the one real fixed Stop, the actual options viewport,
/// and the existing deep cancel-only control. No fixture writes the timer.
@MainActor private final class SnowBedroomDetailsNativeSmoke {
    static let shared=SnowBedroomDetailsNativeSmoke()
    static var requested:Bool {
        PureControlsCaptureBridge.requested &&
            ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom")
    }
    private struct StopMount {
        weak var view:UIView?
        let intent:AmbientPlaybackControlIntent
        let fixed:Bool
    }
    private struct CancelMount {
        weak var view:UIView?
        let deadline:Date
        let revision:UInt64
    }
    private struct ViewportMount {
        weak var view:UIView?
    }
    private struct ClockMount {
        weak var view:UIView?
        let seconds:Int
        let text:String
        let fontPoints:Double
    }
    private struct CutoffMount {
        weak var view:UIView?
        let date:Date?
        let text:String
    }
    struct Proof:Equatable {
        let stopID:UUID
        let cancelID:UUID
        let viewportID:UUID
        let clockID:UUID
        let cutoffID:UUID
        let detailsOwner:ObjectIdentifier
        let volumeID:UUID
        let scrollOwner:ObjectIdentifier
        let stopRect:CGRect
        let viewportRect:CGRect
        let clockRect:CGRect
        let cutoffRect:CGRect
        let detailsRect:CGRect
        let volumeRect:CGRect
        let offset:CGFloat
        let cancelVisible:Bool
        func sameControls(as other:Proof)->Bool {
            stopID==other.stopID && cancelID==other.cancelID && viewportID==other.viewportID &&
                clockID==other.clockID && cutoffID==other.cutoffID &&
                detailsOwner==other.detailsOwner && volumeID==other.volumeID &&
                detailsRect==other.detailsRect && volumeRect==other.volumeRect &&
                scrollOwner==other.scrollOwner && stopRect==other.stopRect && viewportRect==other.viewportRect
        }
    }
    private var stops:[UUID:StopMount]=[:]
    private var cancels:[UUID:CancelMount]=[:]
    private var viewports:[UUID:ViewportMount]=[:]
    private var clocks:[UUID:ClockMount]=[:]
    private var cutoffs:[UUID:CutoffMount]=[:]
    private var volumes:[UUID:ViewportMount]=[:]
    var absent:Bool {!stops.values.contains(where:{$0.fixed}) && cancels.isEmpty && viewports.isEmpty && clocks.isEmpty && cutoffs.isEmpty && volumes.isEmpty}
    func volume(id:UUID,view:UIView?) {
        if let view {volumes[id]=ViewportMount(view:view)} else {volumes[id]=nil}
    }
    func clock(id:UUID,view:UIView?,seconds:Int,text:String,fontPoints:Double) {
        if let view {clocks[id]=ClockMount(view:view,seconds:seconds,text:text,fontPoints:fontPoints)}
        else {clocks[id]=nil}
    }
    func cutoff(id:UUID,view:UIView?,date:Date?,text:String) {
        if let view {cutoffs[id]=CutoffMount(view:view,date:date,text:text)}
        else {cutoffs[id]=nil}
    }
    func stop(id:UUID,view:UIView?,intent:AmbientPlaybackControlIntent,fixed:Bool) {
        if let view {stops[id]=StopMount(view:view,intent:intent,fixed:fixed)} else {stops[id]=nil}
    }
    func originalStopRect(window:UIWindow,intent:AmbientPlaybackControlIntent)->CGRect? {
        guard stops.count==1,let stop=stops.values.first,!stop.fixed,stop.intent==intent,
              let view=stop.view,view.window===window,view.bounds.width>=44,view.bounds.height>=44,
              NativeSmokeScrollVisibility.visible(view) else {return nil}
        return view.convert(view.bounds,to:window)
    }
    func cancel(id:UUID,view:UIView?,deadline:Date,revision:UInt64) {
        if let view {cancels[id]=CancelMount(view:view,deadline:deadline,revision:revision)} else {cancels[id]=nil}
    }
    func viewport(id:UUID,view:UIView?) {
        if let view {viewports[id]=ViewportMount(view:view)} else {viewports[id]=nil}
    }
    private func scrollAncestor(_ view:UIView)->UIScrollView? {
        var parent=view.superview
        while let current=parent {
            if let scroll=current as? UIScrollView {return scroll}
            parent=current.superview
        }
        return nil
    }
    // Unlike a button, a real rendered clock/cutoff Text is not required
    // to be a 44pt hit target. Check the same actual window/clipping/alpha
    // predicates without treating its smaller textual height as a control.
    private func visibleText(_ view:UIView,window:UIWindow)->Bool {
        guard view.window===window,window.isKeyWindow,!window.isHidden,!view.isHidden,view.alpha>0.01,
              view.bounds.width>0,view.bounds.height>0 else {return false}
        let rect=view.convert(view.bounds,to:window)
        guard window.bounds.insetBy(dx:-1,dy:-1).contains(rect) else {return false}
        var parent=view.superview
        while let ancestor=parent {
            guard !ancestor.isHidden,ancestor.alpha>0.01 else {return false}
            if ancestor.clipsToBounds &&
                !ancestor.convert(ancestor.bounds,to:window).insetBy(dx:-1,dy:-1).contains(rect) {return false}
            parent=ancestor.superview
        }
        return true
    }
    func proof(window:UIWindow,intent:AmbientPlaybackControlIntent,timer:SleepTimerState,
               revision:UInt64,detailsView:UIView)->Proof? {
        proofFailure="timer or endpoint"
        guard let deadline=timer.deadline,let endpoint=JourneyEndpoint.sleep(timer) else {return nil}
        proofFailure="foreground owner, unique live mounts"
        guard window.isKeyWindow,!window.isHidden,window.windowScene?.activationState == .foregroundActive,
              let cover=window.rootViewController?.presentedViewController,let coverView=cover.viewIfLoaded,
              coverView.window===window,!cover.isBeingDismissed,!cover.isBeingPresented,cover.presentedViewController==nil,
              stops.count==1,cancels.count==1,viewports.count==1,clocks.count==1,cutoffs.count==1,volumes.count==1,
              let stop=stops.first,let cancel=cancels.first,let viewport=viewports.first,
              let clock=clocks.first,let cutoff=cutoffs.first,let volume=volumes.first,
              let stopView=stop.value.view,let cancelView=cancel.value.view,let viewportView=viewport.value.view,
              let clockView=clock.value.view,let cutoffView=cutoff.value.view,let volumeView=volume.value.view else {return nil}
        proofFailure="clock seconds=\(clock.value.seconds) expected=\(SleepRoutine.displaySeconds(timer.remaining(at:.now))) font=\(clock.value.fontPoints) labelMatch=\(clock.value.text==SleepRoutine.label(seconds:Double(clock.value.seconds))) cutoffDate=\(cutoff.value.date==deadline) cutoffText=\(cutoff.value.text==endpoint.label(relativeTo:.now))"
        guard clock.value.fontPoints>=38,clock.value.seconds>0,
              clock.value.text==SleepRoutine.label(seconds:Double(clock.value.seconds)),
              abs(clock.value.seconds-SleepRoutine.displaySeconds(timer.remaining(at:.now)))<=2,
              cutoff.value.date==deadline,cutoff.value.text==endpoint.label(relativeTo:.now),
              stop.value.fixed,stop.value.intent==intent,intent.includesSchedule,intent.action == .stop,
              cancel.value.deadline==deadline,cancel.value.revision==revision else {return nil}
        proofFailure="same cover/window, visible controls and clock/cutoff geometry; clockBounds=\(clockView.bounds) cutoffBounds=\(cutoffView.bounds) detail=\(NativeSmokeScrollVisibility.describe(detailsView))"
        guard [stopView,cancelView,viewportView,clockView,cutoffView,detailsView,volumeView].allSatisfy({$0.window===window && $0.isDescendant(of:coverView)}),
              NativeSmokeScrollVisibility.visible(stopView),NativeSmokeScrollVisibility.visible(viewportView),
              NativeSmokeScrollVisibility.visible(detailsView),NativeSmokeScrollVisibility.visible(volumeView),
              visibleText(clockView,window:window),visibleText(cutoffView,window:window),
              clockView.bounds.width>=98,clockView.bounds.height>=38,
              cutoffView.bounds.width>0,cutoffView.bounds.height>0,
              stopView.bounds.width>=44,stopView.bounds.height>=44,
              cancelView.bounds.width>=44,cancelView.bounds.height>=44,
              let scroll=scrollAncestor(cancelView),!stopView.isDescendant(of:scroll) else {return nil}
        let stopRect=stopView.convert(stopView.bounds,to:window)
        let viewportRect=viewportView.convert(viewportView.bounds,to:window)
        let scrollRect=scroll.convert(scroll.bounds,to:window)
        let clockRect=clockView.convert(clockView.bounds,to:window)
        let cutoffRect=cutoffView.convert(cutoffView.bounds,to:window)
        let detailsRect=detailsView.convert(detailsView.bounds,to:window)
        let volumeRect=volumeView.convert(volumeView.bounds,to:window)
        proofFailure="fixed controls/scroll geometry clock=\(clockRect) cutoff=\(cutoffRect) stop=\(stopRect) details=\(detailsRect) volume=\(volumeRect) nativeScroll=\(scrollRect) viewport=\(viewportRect)"
        guard !clockView.isDescendant(of:scroll),!cutoffView.isDescendant(of:scroll),
              !detailsView.isDescendant(of:scroll),!volumeView.isDescendant(of:scroll),
              detailsRect.minY>=stopRect.maxY-1,volumeRect.minY>=stopRect.maxY-1,
              detailsRect.maxY<=viewportRect.minY+1,volumeRect.maxY<=viewportRect.minY+1,
              !detailsRect.insetBy(dx:0.5,dy:0.5).intersects(volumeRect.insetBy(dx:0.5,dy:0.5)),
              cutoffRect.minY>=clockRect.maxY-1,stopRect.minY>=cutoffRect.maxY-1,
              window.bounds.insetBy(dx:-1,dy:-1).contains(clockRect),
              window.bounds.insetBy(dx:-1,dy:-1).contains(cutoffRect),
              scrollRect.insetBy(dx:-2,dy:-2).contains(viewportRect),
              viewportRect.insetBy(dx:-2,dy:-2).contains(scrollRect),
              viewportRect.height>=CGFloat(SnowBedroomPolicy.detailsMinimumScrollHeight)-1,
              viewportRect.minY>=stopRect.maxY,
              window.bounds.insetBy(dx:-1,dy:-1).contains(stopRect),
              window.bounds.insetBy(dx:-1,dy:-1).contains(viewportRect) else {return nil}
        let visible=NativeSmokeScrollVisibility.visible(cancelView) &&
            viewportRect.insetBy(dx:-1,dy:-1).contains(cancelView.convert(cancelView.bounds,to:window))
        proofFailure="actual measured proof ready; cancelVisible=\(visible)"
        return Proof(stopID:stop.key,cancelID:cancel.key,viewportID:viewport.key,clockID:clock.key,cutoffID:cutoff.key,
                     detailsOwner:ObjectIdentifier(detailsView),volumeID:volume.key,
                     scrollOwner:ObjectIdentifier(scroll),stopRect:stopRect,viewportRect:viewportRect,
                     clockRect:clockRect,cutoffRect:cutoffRect,detailsRect:detailsRect,volumeRect:volumeRect,
                     offset:scroll.contentOffset.y,cancelVisible:visible)
    }
    func revealCancel(_ expected:Proof)->Bool {
        guard let view=cancels[expected.cancelID]?.view,let scroll=scrollAncestor(view),
              ObjectIdentifier(scroll)==expected.scrollOwner,!expected.cancelVisible else {return false}
        return NativeSmokeScrollVisibility.reveal(view)
    }
    private(set) var proofFailure="not evaluated"
    private func describeText(_ view:UIView?)->String {
        guard let view,let window=view.window else {return "no-text-window"}
        let rect=view.convert(view.bounds,to:window)
        var parent=view.superview,blockedBy="none"
        while let ancestor=parent {
            if ancestor.isHidden || ancestor.alpha<=0.01 {blockedBy="hidden-or-transparent-ancestor";break}
            if ancestor.clipsToBounds &&
                !ancestor.convert(ancestor.bounds,to:window).insetBy(dx:-1,dy:-1).contains(rect) {
                blockedBy="clipping-ancestor";break
            }
            parent=ancestor.superview
        }
        return "bounds=\(view.bounds) frame=\(rect) window=\(window.bounds) textVisible=\(visibleText(view,window:window)) blockedBy=\(blockedBy)"
    }
    var diagnostic:String {
        "fixedStop=\(stops.count) clock=\(clocks.count) cutoff=\(cutoffs.count) volume=\(volumes.count) detailsViewport=\(viewports.count) deepCancel=\(cancels.count); stage=\(proofFailure); "
            + "clock=\(describeText(clocks.values.first?.view)); cutoff=\(describeText(cutoffs.values.first?.view)); volume=\(NativeSmokeScrollVisibility.describe(volumes.values.first?.view)); "
            + "stop=\(NativeSmokeScrollVisibility.describe(stops.values.first?.view)); viewport=\(NativeSmokeScrollVisibility.describe(viewports.values.first?.view)); cancel=\(NativeSmokeScrollVisibility.describe(cancels.values.first?.view))"
    }
}
#endif

struct SleepSetupPanel:View {
    @Bindable var sound:AmbientSound
    let scene:AmbientScene
    let compact:Bool
    let elaborate:Bool
    var nativeBreathingEvidence=false
    var nativeBedroomDetailsEvidence=false
    var finalDimPreviewDisclosure:UUID?=nil
    var finalDimPreviewAction:(@MainActor (UUID)->Bool)?=nil
    var onFinalDimPreviewDismiss:((UUID)->Void)?=nil
    @AppStorage("appearance.sleepDim") private var sleepDim=0.24
    var body:some View {
        VStack(spacing:14) {
            SleepSessionControls(sound:sound,scene:scene,compact:compact,elaborate:elaborate,showsPrimary:false,
                                 nativeBreathingEvidence:nativeBreathingEvidence)
            HStack {
                Image(systemName:"sun.min").foregroundStyle(.secondary)
                Slider(value:$sleepDim,in:0...0.65).tint(scene.accent).accessibilityLabel("助眠背景暗度")
                Image(systemName:"moon.fill").foregroundStyle(.secondary)
            }
            SleepWindDownSettings(sound:sound,accent:scene.accent,finalDimPreviewDisclosure:finalDimPreviewDisclosure,
                finalDimPreviewAction:finalDimPreviewAction,onFinalDimPreviewDismiss:onFinalDimPreviewDismiss)
            AmbientOutputStatusLine(readout:sound.outputReadout)
            if let deadline=sound.sleepTimer.deadline {
                SleepCancellationControl(sound:sound,deadline:deadline,accent:scene.accent,
                                         nativeBedroomDetailsEvidence:nativeBedroomDetailsEvidence)
            }
            Text("仅调暗应用内背景，到时停止环境音，不影响 Apple Music 或专注计时。")
                .font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
    }
}

/// One-second deadline display; animated orbit is a separate lightweight layer.
struct SleepClockFace:View {
    @Bindable var sound:AmbientSound
    let minutes:Int
    let scene:AmbientScene
    let breathing:Bool
    let elaborate:Bool
    var quiet=false
    let diameter:CGFloat
    var windowline=false
    var pure=false
    var closedEyesEvidence=false
    var breathingVisible=true
    var allowsUntimedStatus=true
    var expandedBedroomDetails=false
    var nativeBedroomDetailsEvidence=false
    var nativeFixedPreparationEvidence=false
    @AppStorage("appearance.sleepDim") private var baseDim=0.24
    @AppStorage("sleep.dimFinal") private var finalDim=0.78
    @AppStorage("sleep.autoDim") private var autoDim=true
    @AppStorage("sleep.dimLead") private var lead=10
    @Environment(\.scenePhase) private var phase
    @Environment(\.workspaceReadoutVisible) private var readoutVisible
    @Environment(\.dynamicTypeSize) private var dynamicType
    #if DEBUG
    @State private var dimStatusSmokeID=UUID()
    #if targetEnvironment(simulator)
    @State private var preparationClockID=UUID()
    #endif
    #endif
    private var digitMotion:Bool {
        ReadoutRefreshPolicy.animatesReadout(elaborate:elaborate,quiet:quiet,pure:pure)
    }
    // The existing compact clock keeps its 160pt vertical diameter.
    // Give the expanded-only five-digit text and actual cutoff the same
    // horizontal space as the ordinary 208pt bedroom clock; no smaller font.
    private var readoutWidth:CGFloat {expandedBedroomDetails ? max(diameter,208):diameter}
    private var ordinaryReadout:SleepOrdinaryReadout {
        .resolve(active:sound.sleepTimer.isActive,completed:sound.sleepCompletedAt != nil,
                 allowsStatus:allowsUntimedStatus,playing:sound.isPlaying,awaitingResume:sound.isAwaitingResume)
    }
    var body:some View {
        ZStack {
            if ordinaryReadout == .numeric && !quiet && !pure && readoutVisible && phase == .active && breathingVisible &&
                (!windowline || breathing) {
                RestOrbit(accent:scene.accent,enabled:breathing,elaborate:elaborate,
                          diameter:diameter,quiet:quiet,pure:pure,nativeEvidence:closedEyesEvidence)
                    .frame(width:diameter,height:diameter)
                    .transition(.identity)
            }
            if ReadoutRefreshPolicy.allowsPeriodicUpdates(visible:readoutVisible,foreground:phase == .active,
                                                           needsTime:sound.sleepTimer.isActive) {
                TimelineView(.periodic(from:.now,by:1)) {time in
                    face(seconds:sound.sleepTimer.remaining(at:time.date),
                         remaining:sound.sleepTimer.remainingFraction(at:time.date))
                }
                #if DEBUG && targetEnvironment(simulator)
                .modifier(ClosedEyesVisualMount(part:.periodic,enabled:closedEyesEvidence))
                #endif
            } else if sound.sleepTimer.isActive {
                face(seconds:sound.sleepTimer.remaining(at:.now),
                     remaining:sound.sleepTimer.remainingFraction(at:.now))
            } else {
                face(seconds:sound.sleepCompletedAt != nil ? 0:Double(minutes*60),
                     remaining:sound.sleepCompletedAt != nil ? 0:1)
            }
        }.frame(width:readoutWidth,height:dynamicType.isAccessibilitySize ? nil:diameter)
            .frame(minHeight:diameter)
            #if DEBUG && targetEnvironment(simulator)
            .modifier(ClosedEyesVisualMount(part:.clock,enabled:closedEyesEvidence))
            #endif
            #if DEBUG
            .onChange(of:pure && !digitMotion && ReadoutRefreshPolicy.allowsPeriodicUpdates(
                visible:readoutVisible,foreground:phase == .active,needsTime:sound.sleepTimer.isActive),initial:true) {_,calmActive in
                if calmActive,ProcessInfo.processInfo.arguments.contains("--pure-controls-token") {
                    Logger(subsystem:"com.focushaven.study",category:"SleepWorkspaceSmoke")
                        .notice("actual pure active sleep readout requests one second with continuous motion disabled")
                    #if targetEnvironment(simulator)
                    Task { @MainActor in
                        if let bridge=PureControlsCaptureBridge() {_=bridge.publish("calm-sleep-readout")}
                    }
                    #endif
                }
            }
            #endif
    }
    private func face(seconds:Double,remaining:Double)->some View {
        let stage = SleepNightJourneyStage.resolve(active:sound.sleepTimer.isActive,
                                                   completed:sound.sleepCompletedAt != nil,
                                                   remaining:seconds,quiet:quiet,
                                                   dimming:SleepWindDownPolicy.isDimming(base:baseDim,final:finalDim,
                                                        enabled:autoDim,fadeMinutes:lead,remaining:seconds),
                                                   fadeSeconds:SleepRoutine.normalizedFade(sound.sleepFadeSeconds))
        let level=sound.masterLevel,output=sound.outputPresentation
        let status=stage.readoutStatus(quiet:quiet,output:output,master:level,remaining:seconds)
        // Reuse the existing clock's tick. No separate gain/readout polling
        // or measured acoustic output is implied. In short layouts a real
        // silent/awaiting/zero/due exception takes the single status line.
        let criticalAudio=sound.isAwaitingResume || (sound.sleepTimer.isActive &&
            (!sound.isPlaying || level.isZero || level.value==nil || seconds<=0))
        let endpoint=JourneyEndpoint.sleep(sound.sleepTimer)
        return ZStack {
            if !quiet && !windowline {
            Circle().stroke(.white.opacity(0.09),lineWidth:1.5)
            Circle().trim(from:0,to:remaining).stroke(
                AngularGradient(colors:[scene.accent.opacity(0.22),scene.accent.opacity(0.85),.white.opacity(0.72)],
                                center:.center,startAngle:.degrees(-90),endAngle:.degrees(270)),
                style:StrokeStyle(lineWidth:3,lineCap:.round))
                .rotationEffect(.degrees(-90))
                .animation(elaborate ? .easeInOut(duration:0.26):nil,value:remaining)
            }
            VStack(spacing:expandedBedroomDetails ? 4:7) {
                Image(systemName:"moon.stars.fill").font(.system(size:25,weight:.light))
                    .foregroundStyle(scene.accent)
                if let title=ordinaryReadout.title {
                    Text(title)
                        .font(.system(size:diameter*0.20,weight:.medium,design:.rounded))
                        .lineLimit(2).minimumScaleFactor(0.75).multilineTextAlignment(.center)
                        #if DEBUG && targetEnvironment(simulator)
                        .background {
                            if closedEyesEvidence,ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") {
                                NativeControlMountProbe(minimum:1) {id,view in
                                    OrdinarySleepReadoutSmoke.shared.observe(id:id,view:view,mode:ordinaryReadout)
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        #endif
                } else {
                Text(SleepRoutine.label(seconds:seconds))
                    #if DEBUG && targetEnvironment(simulator)
                    .onChange(of:!sound.sleepTimer.isActive && sound.sleepCompletedAt == nil && readoutVisible
                              ? SleepRoutine.displaySeconds(seconds):nil,initial:true) {_,value in
                        if ProcessInfo.processInfo.arguments.contains("--sleep-preparation-token") {
                            SleepPreparationSmoke.shared.clock(id:preparationClockID,seconds:value)
                        }
                    }
                    .onDisappear {
                        SleepPreparationSmoke.shared.clock(id:preparationClockID,seconds:nil)
                    }
                    .background {
                        if SleepNightSleeperSmoke.requested,closedEyesEvidence,readoutVisible {
                            NativeControlMountProbe(minimum:1) {id,view in
                                SleepNightSleeperSmoke.shared.control(.clock,id:id,view:view,
                                    seconds:SleepRoutine.displaySeconds(seconds),action:{false})
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    .background {
                        if ArrivalRestNativeSmoke.requested,readoutVisible,
                           !sound.sleepTimer.isActive,sound.sleepCompletedAt==nil {
                            NativeControlMountProbe(minimum:1) {id,view in
                                ArrivalRestNativeSmoke.shared.clock(id:id,seconds:view != nil ? SleepRoutine.displaySeconds(seconds):nil)
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
                    .font(JourneyClockStyle.font(size:diameter*(windowline ? 0.33:0.22),compact:!windowline))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                    .layoutPriority(expandedBedroomDetails ? 1:0)
                    #if DEBUG && targetEnvironment(simulator)
                    .background {
                        if nativeFixedPreparationEvidence,SleepFinalDimPreviewSmoke.requested {
                            NativeControlMountProbe(minimum:1) {id,view in
                                SleepFinalDimPreviewSmoke.shared.layout(.clock,id:id,view:view,
                                    seconds:SleepRoutine.displaySeconds(seconds),text:SleepRoutine.label(seconds:seconds))
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    .background {
                        if nativeBedroomDetailsEvidence,SnowBedroomDetailsNativeSmoke.requested {
                            NativeControlMountProbe(minimum:1) {id,view in
                                SnowBedroomDetailsNativeSmoke.shared.clock(id:id,view:view,
                                    seconds:SleepRoutine.displaySeconds(seconds),text:SleepRoutine.label(seconds:seconds),
                                    fontPoints:Double(diameter*(windowline ? 0.33:0.22)))
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
                    // A complete, atomic time string; surrounding breathing,
                    // dimming and completion transitions remain independent.
                    .contentTransition(.identity)
                    .transaction { transaction in
                        transaction.animation=nil
                        transaction.disablesAnimations=true
                    }
                    #if DEBUG && targetEnvironment(simulator)
                    .background {
                        if closedEyesEvidence,ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") {
                            NativeControlMountProbe(minimum:1) {id,view in
                                SleepBreathingNativeSmoke.shared.clock(id:id,seconds:SleepRoutine.displaySeconds(seconds),view:view)
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
                    #if DEBUG && targetEnvironment(simulator)
                    .background {
                        if closedEyesEvidence,ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") {
                            NativeControlMountProbe(minimum:1) {id,view in
                                OrdinarySleepReadoutSmoke.shared.observe(id:id,view:view,mode:.numeric)
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
                }
                // Very short landscape windows have room for one secondary
                // line. Keep interruption status there; the spoken value still
                // includes both status and the absolute cutoff.
                let roomForBoth=diameter>=160 || dynamicType.isAccessibilitySize
                if roomForBoth || endpoint == nil || criticalAudio {
                    Text(status)
                        .font(.caption).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
                        #if DEBUG
                        .onChange(of:SleepEffectiveDimmingSmoke.ClockMount(deadline:sound.sleepTimer.deadline,stage:stage,status:status),initial:true) {_,value in
                            if ProcessInfo.processInfo.arguments.contains("--preview-night-timeline") {
                                SleepEffectiveDimmingSmoke.shared.observeClock(id:dimStatusSmokeID,value:value)
                            }
                        }
                        .onDisappear {SleepEffectiveDimmingSmoke.shared.removeClock(id:dimStatusSmokeID)}
                        #endif
                }
                if let endpoint,roomForBoth || !criticalAudio {
                    JourneyDeadlineLabel(endpoint:endpoint,accent:scene.accent)
                        #if DEBUG && targetEnvironment(simulator)
                        .background {
                            if nativeBedroomDetailsEvidence,SnowBedroomDetailsNativeSmoke.requested {
                                NativeControlMountProbe(minimum:1) {id,view in
                                    SnowBedroomDetailsNativeSmoke.shared.cutoff(id:id,view:view,date:sound.sleepTimer.deadline,
                                        text:endpoint.label(relativeTo:.now))
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        #endif
                }
            }.padding(.horizontal,18).padding(.vertical,expandedBedroomDetails ? 5:18)
        }.frame(width:readoutWidth-24,height:dynamicType.isAccessibilitySize ? nil:diameter-24)
            .frame(minHeight:diameter-24)
            .accessibilityElement(children:.ignore)
            .accessibilityLabel("助眠计时器")
            .accessibilityValue([ordinaryReadout.title ?? TimerAccessibilityText.duration(seconds:SleepRoutine.displaySeconds(seconds)),
                                 status,endpoint?.label(relativeTo:.now)].compactMap{$0}.joined(separator:"，"))
    }
}

/// A still, softly lit ornament when motion is not eligible. When the
/// user opts in, reuse the original single animation Timeline at a lower
/// requested cadence. No rotation, audio cue, haptic or second timer.
private struct RestOrbit:View {
    let accent:Color
    let enabled:Bool
    let elaborate:Bool
    let diameter:CGFloat
    let quiet:Bool
    let pure:Bool
    let nativeEvidence:Bool
    @Environment(\.scenePhase) private var phase
    @Environment(\.workspaceReadoutVisible) private var readoutVisible
    @Environment(\.dynamicTypeSize) private var dynamicType
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var thermalState=ProcessInfo.processInfo.thermalState
    private var cueAllowed:Bool {
        SleepBreathingCuePolicy.permitsAnimation(enabled:enabled,elaborate:elaborate && !reduceMotion,
            visible:readoutVisible,foreground:phase == .active,quiet:quiet,pure:pure,
            accessibility:dynamicType.isAccessibilitySize,
            thermalPressure:thermalState == .serious || thermalState == .critical,diameter:Double(diameter))
    }
    var body:some View {
        ZStack {
            Circle().fill(RadialGradient(colors:[accent.opacity(0.15),accent.opacity(0.03),.clear],
                                         center:.center,startRadius:4,endRadius:132))
            if cueAllowed {
                TimelineView(.animation(minimumInterval:1/SleepBreathingCuePolicy.framesPerSecond)) {time in
                    if let sample=SleepBreathingCuePolicy.sample(referenceSeconds:time.date.timeIntervalSinceReferenceDate) {
                        cueFrame(sample)
                    }
                }
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if nativeEvidence,ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") {
                        NativeControlMountProbe(minimum:1) {id,view in
                            SleepBreathingNativeSmoke.shared.timeline(id:id,mounted:view != nil)
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
            } else {
                Circle().stroke(accent.opacity(0.13),lineWidth:1)
                Circle().stroke(accent.opacity(0.055),lineWidth:1).scaleEffect(1.06)
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
            .transaction {$0.animation=nil}
            .onReceive(NotificationCenter.default.publisher(for:ProcessInfo.thermalStateDidChangeNotification)) { _ in
                thermalState=ProcessInfo.processInfo.thermalState
            }
    }
    private func cueFrame(_ sample:SleepBreathingCuePolicy.Sample)->some View {
        let expansion=sample.expansion
        return ZStack(alignment:.top) {
            Circle().stroke(accent.opacity(0.11+expansion*0.10),lineWidth:1.4)
                .scaleEffect(0.82+expansion*0.14)
            Circle().stroke(accent.opacity(0.05+expansion*0.07),lineWidth:1)
                .scaleEffect(0.92+expansion*0.11)
            Text(sample.phase.title)
                .font(.caption2.weight(.medium)).foregroundStyle(.white.opacity(0.74))
                .lineLimit(1).padding(.top,6)
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if nativeEvidence,ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") {
                        NativeControlMountProbe(minimum:1) {id,view in
                            SleepBreathingNativeSmoke.shared.cue(id:id,value:sample,view:view)
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
        }
    }
}

/// Both menu and studio use the same two explicit actions. The immediate
/// stop is always available without a confirmation or new playback request.
@MainActor enum SleepControlActions {
    // Read the actual existing shared preference at the moment of action,
    // not the stale binding captured by an older window or menu.
    static var actualPreparedMinutes:Int {
        SleepRoutine.clampedMinutes(UserDefaults.standard.object(forKey:"sleep.durationMinutes") as? Int ?? 30)
    }
    static func permitsPreparation(_ displayed:SleepDisplayedPreparation,sound:AmbientSound)->Bool {
        displayed.permits(currentRevision:sound.sleepScheduleRevision,currentMinutes:actualPreparedMinutes,
                          timer:sound.sleepTimer)
    }
    @discardableResult static func startPrepared(_ sound:AmbientSound,displayed:SleepDisplayedPreparation,scene:AmbientScene)->Bool {
        guard let draft=displayed.relativeDraft(currentRevision:sound.sleepScheduleRevision,
                                               currentMinutes:actualPreparedMinutes,timer:sound.sleepTimer) else {return false}
        return sound.startSleepTimer(relative:draft,scene:scene)
    }
    @discardableResult static func stopNow(_ sound:AmbientSound,intent:AmbientPlaybackControlIntent)->Bool {
        // A Stop/Cancel Recovery is always bound to the previous rendered
        // request; no fresh snapshot, no unconditional clear and no Play.
        guard intent.action != .start else {return false}
        return sound.performPlaybackControl(intent)
    }
    @discardableResult static func cancelOnly(_ sound:AmbientSound,deadline:Date,revision:UInt64)->Bool {
        sound.cancelSleepTimerKeepingSound(expectedDeadline:deadline,expectedRevision:revision)
    }
}

/// A secondary control in the already expanded night settings, not another
/// persistent control on the main stage. Explain the existing gain and quiet
/// behavior before the user chooses to remove the cutoff.
private struct SleepCancellationControl:View {
    let sound:AmbientSound
    let deadline:Date
    let accent:Color
    var nativeBedroomDetailsEvidence=false
    #if DEBUG && targetEnvironment(simulator)
    @State private var didRunControlPreview=false
    @State private var adjustmentMenuID=UUID()
    #endif
    @State private var adjustmentRejected=false
    @Environment(\.scenePhase) private var scenePhase

    @discardableResult private func applyAdjustment(_ request:AmbientSound.SleepCutoffAdjustmentRequest)->Bool {
        guard scenePhase == .active,sound.adjustSleepCutoff(request) else {
            adjustmentRejected=true;return false
        }
        adjustmentRejected=false
        return true
    }

    private var explanation:String {
        if sound.isAwaitingResume {
            return "保留原恢复意图，不会立即播放；自动静听结束，手动静听不变。"
        }
        if sound.isPlaying {
            return "环境音继续，回到设定音量；自动静听结束，手动静听不变。"
        }
        return "不启动环境音；自动静听结束，手动静听不变。"
    }
    var body:some View {
        let reference=Date.now
        let observedRevision=sound.sleepScheduleRevision
        let requests=sound.sleepCutoffAdjustmentRequests(at:reference)
        VStack(alignment:.leading,spacing:4) {
            if !requests.isEmpty {
                Menu {
                    ForEach(requests,id:\.draft.delta) {request in
                        let delta=request.draft.delta
                        let shift=delta<0 ? "提前 \(-delta) 分钟":"延后 \(delta) 分钟"
                        Button { _=applyAdjustment(request) } label: {
                            Text(shift+" · "+JourneyEndpoint.timeLabel(request.draft.target,relativeTo:reference))
                        }
                    }
                } label: {
                    Label("调整本次停声",systemImage:"clock.arrow.circlepath")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth:.infinity,minHeight:44,alignment:.leading)
                }
                .buttonStyle(.plain).foregroundStyle(accent)
                .accessibilityHint("仅调整当前定时的实际截止，不重新播放或改变下次默认时长")
                #if DEBUG && targetEnvironment(simulator)
                .onChange(of:requests.map { $0.draft.target },initial:true) {_,targets in
                    if ProcessInfo.processInfo.arguments.contains("--preview-night-timeline") {
                        SleepEffectiveDimmingSmoke.shared.observeAdjustmentMenu(id:adjustmentMenuID,targets:targets)
                    }
                }
                .onDisappear {SleepEffectiveDimmingSmoke.shared.observeAdjustmentMenu(id:adjustmentMenuID,targets:[])}
                #endif
            }
            if adjustmentRejected {
                Text("停声安排或当前状态已变化。请重新选择；进入渐弱、渐暗或静听后不可调整。")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            Button {SleepControlActions.cancelOnly(sound,deadline:deadline,revision:observedRevision)} label: {
                Label("仅取消定时",systemImage:"timer")
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth:.infinity,minHeight:44,alignment:.leading)
            }.buttonStyle(.plain).foregroundStyle(accent)
                .accessibilityHint(explanation)
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if nativeBedroomDetailsEvidence,SnowBedroomDetailsNativeSmoke.requested {
                        NativeScrollableControlProbe {id,view in
                            SnowBedroomDetailsNativeSmoke.shared.cancel(id:id,view:view,deadline:deadline,revision:observedRevision)
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
            Text(explanation).font(.caption2).foregroundStyle(.secondary)
        }
        #if DEBUG && targetEnvironment(simulator)
        .task {
            guard ProcessInfo.processInfo.arguments.contains("--preview-night-timeline"),!didRunControlPreview,
                  !sound.previewNightControlsOriginalCompleted else {return}
            didRunControlPreview=true
            await verifyControlsAfterCapture()
        }
        #endif
    }

    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func verifyControlsAfterCapture() async {
        let args=ProcessInfo.processInfo.arguments
        guard let i=args.firstIndex(of:"--night-controls-token"),args.indices.contains(i+1),
              let uuid=UUID(uuidString:args[i+1]),uuid.uuidString.lowercased()==args[i+1] else {return}
        let token=args[i+1],pid=ProcessInfo.processInfo.processIdentifier
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent("night-controls-"+token,isDirectory:true)
        let ack=folder.appendingPathComponent("captured")
        let log=Logger(subsystem:"com.focushaven.study",category:"SleepTimelineSmoke")
        do {try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)}
        catch {log.error("night controls capture directory unavailable");return}
        // Existing active timeline screenshot is captured and checked first.
        // Use the same PID/token, then invoke both visible action handlers.
        for _ in 0..<720 {
            guard !Task.isCancelled,sound.sleepTimer.deadline == deadline else {return}
            if (try? String(contentsOf:ack,encoding:.utf8)) == "\(pid) \(token) captured\n" {
                let oldTimedStop=sound.playbackControlIntent
                let oldScheduleRevision=sound.sleepScheduleRevision
                guard oldTimedStop.includesSchedule,oldTimedStop.action == .stop,
                      let before=sound.previewSleepControlAudio(),
                      let bridge=PureControlsCaptureBridge(argument:"--night-controls-token",directoryPrefix:"night-controls-"),
                      await verifyEffectiveDimmingAfterCapture(bridge:bridge,audio:before),
                      sound.previewSleepControlAudio()==before,
                      SleepControlActions.cancelOnly(sound,deadline:deadline,revision:oldScheduleRevision),
                      !sound.sleepTimer.isActive,sound.sleepCompletedAt == nil,!sound.isSleepNightWindowVisible,
                      sound.previewSleepControlAudio() == before else {
                    log.error("cancel-only changed real sound or fabricated completion");return
                }
                log.notice("night controls cancel-only removed cutoff and retained both original playing sources")
                let oldUntimedStop=sound.playbackControlIntent
                guard !oldUntimedStop.includesSchedule,oldUntimedStop.action == .stop,
                      !SleepControlActions.stopNow(sound,intent:oldTimedStop),
                      !sound.sleepTimer.isActive,sound.previewSleepControlAudio()==before,
                      let source=before.source else {
                    log.error("old scheduled Stop changed original now-undated audio");return
                }
                let next=SleepRelativeStartDraft(revision:sound.sleepScheduleRevision,minutes:30)
                guard sound.startSleepTimer(relative:next,scene:source),
                      let newDeadline=sound.sleepTimer.deadline,newDeadline != deadline,
                      sound.previewSleepControlAudio()==before else {
                    log.error("fresh real cutoff failed to attach to original players");return
                }
                let newTimer=sound.sleepTimer
                guard !SleepControlActions.stopNow(sound,intent:oldTimedStop),
                      !SleepControlActions.stopNow(sound,intent:oldUntimedStop),
                      sound.sleepTimer==newTimer,sound.previewSleepControlAudio()==before,
                      await verifyCutoffAdjustment(bridge:bridge,audio:before),
                      sound.sleepTimer==newTimer,sound.previewSleepControlAudio()==before,
                      SleepControlActions.cancelOnly(sound,deadline:newDeadline,revision:sound.sleepScheduleRevision),
                      !sound.sleepTimer.isActive,sound.previewSleepControlAudio()==before else {
                    log.error("old scheduled or untimed stop changed newly attached cutoff or original players");return
                }
                log.notice("actual old timed and untimed Stops rejected without disturbing a newer attached cutoff or either original player")
                let freshUntimedStop=sound.playbackControlIntent
                guard !freshUntimedStop.includesSchedule,
                      SleepControlActions.stopNow(sound,intent:freshUntimedStop),
                      sound.previewSleepControlStopped() else {
                    log.error("immediate stop retained sound, intent or timer");return
                }
                sound.previewNightControlsOriginalCompleted=true
                log.notice("night controls immediate stop released both players without false completion")
                return
            }
            try? await Task.sleep(for:.milliseconds(250))
        }
        log.error("night controls host capture was not acknowledged")
    }

    @MainActor private func verifyCutoffAdjustment(bridge:PureControlsCaptureBridge,
                                                    audio:AmbientSound.SleepControlAudioEvidence) async -> Bool {
        let category="SleepTimelineSmoke"
        let log=Logger(subsystem:"com.focushaven.study",category:category)
        let defaults=UserDefaults.standard,probe=SleepEffectiveDimmingSmoke.shared
        let timer=sound.sleepTimer,revision=sound.sleepScheduleRevision,stop=sound.playbackControlIntent
        let scene=defaults.string(forKey:"scene.v1"),defaultMinutes=defaults.integer(forKey:"sleep.durationMinutes")
        let base=defaults.double(forKey:"appearance.sleepDim"),final=defaults.double(forKey:"sleep.dimFinal")
        let lead=defaults.integer(forKey:"sleep.dimLead"),enabled=defaults.bool(forKey:"sleep.autoDim")
        @MainActor func unchangedAudio()->Bool {
            sound.previewSleepControlAudio()==audio && sound.sleepCompletedAt==nil &&
                !sound.isSleepNightWindowVisible && !sound.hasRestoredCurrentSleepWindow &&
                defaults.string(forKey:"scene.v1")==scene && defaults.integer(forKey:"sleep.durationMinutes")==defaultMinutes
        }
        @MainActor func renderedTimer()->Bool {
            let projection=SleepTimelineProjection(timer:sound.sleepTimer,completedAt:sound.sleepCompletedAt,
                draftMinutes:defaultMinutes,autoDim:enabled,dimLead:lead,quietLead:sound.sleepNightWindowMinutes,
                fadeSeconds:sound.sleepFadeSeconds,manualQuiet:defaults.bool(forKey:"sleep.quietWindow"),
                restored:sound.hasRestoredCurrentSleepWindow,baseDim:base,finalDim:final)
            return probe.adjustmentTimelineMatches(projection:projection,
                periodicBranch:SleepWindDownPolicy.hasEffectiveDimming(base:base,final:final,enabled:enabled))
        }
        guard let originalDeadline=timer.deadline,
              let extend=sound.sleepCutoffAdjustmentRequests().first(where:{$0.draft.delta==5}),
              await bridge.wait(seconds:20,condition:{renderedTimer() && probe.adjustmentMenuContains(extend.draft.target)}),
              unchangedAudio(),sound.sleepTimer==timer,bridge.publish("cutoff-adjustment-mounted") else {
            bridge.fail("actual steady cutoff adjustment menu or original timeline missing",category:category);return false
        }
        guard applyAdjustment(extend),sound.sleepScheduleRevision != revision,
              sound.sleepTimer.deadline==originalDeadline.addingTimeInterval(300),
              sound.sleepTimer.duration==timer.duration+300,unchangedAudio(),
              !sound.adjustSleepCutoff(extend),!SleepControlActions.stopNow(sound,intent:stop),
              !SleepControlActions.cancelOnly(sound,deadline:originalDeadline,revision:revision),
              await bridge.wait(seconds:20,condition:{renderedTimer() && unchangedAudio()}),
              bridge.publish("cutoff-adjustment-extended") else {
            bridge.fail("actual cutoff extension changed original audio or stale intent remained usable",category:category);return false
        }
        guard let reverse=sound.sleepCutoffAdjustmentRequests().first(where:{$0.draft.delta == -5}),
              await bridge.wait(seconds:15,condition:{probe.adjustmentMenuContains(reverse.draft.target)}),
              applyAdjustment(reverse),sound.sleepTimer==timer,!sound.adjustSleepCutoff(extend),
              !SleepControlActions.stopNow(sound,intent:stop),
              !SleepControlActions.cancelOnly(sound,deadline:originalDeadline,revision:revision),
              sound.sleepTimer==timer,unchangedAudio(),
              await bridge.wait(seconds:20,condition:{renderedTimer() && unchangedAudio()}),
              bridge.publish("cutoff-adjustment-restored") else {
            bridge.fail("actual explicit earlier cutoff did not restore original schedule or reject old revision",category:category);return false
        }
        log.notice("actual previous cancel-only refused the restored equal cutoff at a newer revision")
        log.notice("actual active cutoff changed and restored same original departure and dual audio; old requests rejected")
        return true
    }

    @MainActor private func verifyEffectiveDimmingAfterCapture(bridge:PureControlsCaptureBridge,
                                                                audio:AmbientSound.SleepControlAudioEvidence) async -> Bool {
        let category="SleepTimelineSmoke"
        let log=Logger(subsystem:"com.focushaven.study",category:category)
        let defaults=UserDefaults.standard
        let timer=sound.sleepTimer,revision=sound.sleepScheduleRevision
        let base=defaults.double(forKey:"appearance.sleepDim"),final=defaults.double(forKey:"sleep.dimFinal")
        let lead=defaults.integer(forKey:"sleep.dimLead")
        let enabled=defaults.bool(forKey:"sleep.autoDim")
        let otherKeys=["sleep.quietWindow","focus.quietWindow","focus.stillScene","sleep.stillScene",
                       "scene.v1","rain.useVideo","rain.useBilibili","rain.videoFilename","sleep.blankOnComplete"]
        let otherValues:[NSObject?]=otherKeys.map {defaults.object(forKey:$0) as? NSObject}
        let probe=SleepEffectiveDimmingSmoke.shared
        func currentProjection(base:Double,final:Double,lead:Int)->SleepTimelineProjection {
            SleepTimelineProjection(timer:sound.sleepTimer,completedAt:sound.sleepCompletedAt,
                draftMinutes:defaults.integer(forKey:"sleep.durationMinutes"),autoDim:enabled,dimLead:lead,
                quietLead:sound.sleepNightWindowMinutes,fadeSeconds:sound.sleepFadeSeconds,
                manualQuiet:defaults.bool(forKey:"sleep.quietWindow"),restored:sound.hasRestoredCurrentSleepWindow,
                baseDim:base,finalDim:final)
        }
        func unchanged()->Bool {
            let actualOther:[NSObject?]=otherKeys.map {defaults.object(forKey:$0) as? NSObject}
            return sound.sleepTimer==timer && sound.sleepScheduleRevision==revision &&
                sound.previewSleepControlAudio()==audio && sound.sleepCompletedAt==nil &&
                !sound.isSleepNightWindowVisible && defaults.bool(forKey:"sleep.autoDim")==enabled &&
                actualOther==otherValues
        }
        let normal=currentProjection(base:base,final:final,lead:lead)
        guard enabled,base==0.24,final==0.78,lead==10,unchanged(),
              normal.boundaries.flatMap(\.events)==[.start,.dim,.quiet,.fade,.stop],
              await bridge.wait(seconds:20,condition:{probe.matches(projection:normal,stage:.listening,periodicBranch:true,phase:.original)}) else {
            log.error("original utility dim evidence: \(probe.diagnostics(deadline:timer.deadline,stage:.listening),privacy:.public)")
            bridge.fail("original actual five-boundary dim schedule missing",category:category);return false
        }
        defer {
            // Only the test's explicitly chosen visual values are restored.
            // Never write the real audio state, timer or autoDim choice.
            defaults.set(base,forKey:"appearance.sleepDim")
            defaults.set(final,forKey:"sleep.dimFinal")
            defaults.set(lead,forKey:"sleep.dimLead")
        }
        // Same existing preference bindings as the user controls. No clock
        // injection: the real ~15-minute countdown is now within a 20-minute
        // visual dim interval. Verify the actual visible stage before changing
        // the range, not a policy result or a test-only rendering surrogate.
        defaults.set(20,forKey:"sleep.dimLead")
        let active=currentProjection(base:base,final:final,lead:20)
        guard await bridge.wait(seconds:25,condition:{probe.matches(projection:active,stage:.dimming,periodicBranch:true,phase:.positive)}),
              unchanged() else {
            log.error("positive utility dim evidence: \(probe.diagnostics(deadline:timer.deadline,stage:.dimming),privacy:.public)")
            bridge.fail("real positive dim interval did not mount correct stage",category:category);return false
        }
        log.notice("actual positive dim range entered the mounted dimming state without changing cutoff or audio")

        defaults.set(0.60,forKey:"appearance.sleepDim")
        defaults.set(0.50,forKey:"sleep.dimFinal")
        let steady=currentProjection(base:0.60,final:0.50,lead:20)
        func steadyReady()->Bool {
            probe.matches(projection:steady,stage:.listening,periodicBranch:false,phase:.constant) &&
                unchanged() && defaults.double(forKey:"appearance.sleepDim")==0.60 &&
                defaults.double(forKey:"sleep.dimFinal")==0.50 && defaults.integer(forKey:"sleep.dimLead")==20
        }
        guard steady.boundaries.flatMap(\.events)==[.start,.quiet,.fade,.stop],
              await bridge.wait(seconds:25,condition:{steadyReady()}),
              bridge.publish("dim-steady-ready"),
              await bridge.wait(seconds:90,condition:{bridge.received("dim-steady-captured")}),
              steadyReady() else {
            bridge.fail("constant dim range retained fake transition or captured wrong actual timeline",category:category);return false
        }
        log.notice("actual constant dim range removed periodic dimmer and false time axis event while user enabled choice and dual audio remained")

        defaults.set(base,forKey:"appearance.sleepDim")
        defaults.set(final,forKey:"sleep.dimFinal")
        defaults.set(lead,forKey:"sleep.dimLead")
        guard await bridge.wait(seconds:25,condition:{probe.matches(projection:normal,stage:.listening,periodicBranch:true,phase:.restored)}),
              unchanged(),defaults.double(forKey:"appearance.sleepDim")==base,
              defaults.double(forKey:"sleep.dimFinal")==final,defaults.integer(forKey:"sleep.dimLead")==lead else {
            bridge.fail("original actual dim schedule or settings failed to restore",category:category);return false
        }
        log.notice("actual original five-boundary dim timeline restored with exact deadline and original dual audio")
        return bridge.publish("dim-restored")
    }
    #endif
}

/// The existing relative duration becomes directly actionable on a quiet
/// preparation screen. Editing chooses a draft only, never starts a timer or
/// sound. Both surfaces use the same actual preset/custom/exact editor entry.
private struct SleepDurationPreparationControl:View {
    @Bindable var sound:AmbientSound
    let scene:AmbientScene
    @Binding var minutes:Int
    let expanded:Bool
    var directClosedStart:SleepDirectClosedStartRequest?=nil
    var onDirectClosedStart:(@MainActor (SleepDirectClosedStartRequest)->Bool)?=nil
    @State private var custom=false
    @State private var exactPanel=false
    @State private var customDraft=30
    @State private var customPreparation:SleepDisplayedPreparation?
    @State private var exactRevision:UInt64?
    @State private var rejected=false
    @State private var exampleReference=Date.now
    @Environment(\.scenePhase) private var scenePhase
    #if DEBUG && targetEnvironment(simulator)
    @State private var preparationMenuID=UUID()
    #endif

    private func closedStartAction(displayed:SleepDisplayedPreparation)->(@MainActor ()->Bool)? {
        guard !expanded,let request=directClosedStart,request.preparation==displayed,
              let onDirectClosedStart else {return nil}
        return {onDirectClosedStart(request)}
    }

    private var customPreparationCurrent:Bool {
        guard let customPreparation else {return false}
        return SleepControlActions.permitsPreparation(customPreparation,sound:sound)
    }
    @discardableResult private func choose(_ value:Int,displayed:SleepDisplayedPreparation)->Bool {
        guard SleepControlActions.permitsPreparation(displayed,sound:sound),
              let next=SleepPreparedDurationChoice(revision:displayed.revision,minutes:value)
                .resolvedMinutes(currentRevision:sound.sleepScheduleRevision,timer:sound.sleepTimer) else {
            rejected=true;return false
        }
        minutes=next
        rejected=false
        return true
    }

    var body:some View {
        let observedRevision=sound.sleepScheduleRevision
        let prepared=SleepRoutine.clampedMinutes(minutes)
        let displayed=SleepDisplayedPreparation(revision:observedRevision,minutes:prepared)
        let command=closedStartAction(displayed:displayed)
        VStack(alignment:expanded ? .leading:.center,spacing:6) {
            Menu {
                Picker("助眠时长",selection:Binding(get:{prepared},set:{value in
                    _=choose(value,displayed:displayed)
                })) {
                    ForEach(SleepRoutine.presets,id:\.self) {value in
                        Text("\(value) 分钟").tag(value)
                    }
                    if !SleepRoutine.presets.contains(prepared) {Text("自定义 \(prepared) 分钟").tag(prepared)}
                }
                if let command {
                    Section {
                        Button("开始 \(prepared) 分钟 · 暂时闭眼",systemImage:"moon.zzz") {_=command()}
                            .accessibilityHint("明确开始本次助眠，然后隐藏倒计时；仍可立即停止或恢复显示")
                    }
                }
                Button("自定义助眠时长…",systemImage:"slider.horizontal.3") {
                    guard SleepControlActions.permitsPreparation(displayed,sound:sound) else {rejected=true;return}
                    customDraft=prepared;customPreparation=displayed;rejected=false;custom=true
                }
                Button("按具体时刻停止…",systemImage:"clock") {
                    guard SleepControlActions.permitsPreparation(displayed,sound:sound) else {rejected=true;return}
                    exactRevision=observedRevision;exactPanel=true
                }
            } label: {
                HStack(spacing:8) {
                    Label("\(prepared) 分钟后停声",systemImage:"timer")
                        .font(.subheadline.weight(.medium))
                    if expanded {Spacer(minLength:0)}
                    Image(systemName:"chevron.down").font(.caption2)
                }.frame(maxWidth:expanded ? .infinity:nil,minHeight:44)
                #if DEBUG && targetEnvironment(simulator)
                .onAppear {
                    if !expanded,ProcessInfo.processInfo.arguments.contains("--sleep-preparation-token") {
                        SleepPreparationSmoke.shared.menu(id:preparationMenuID,minutes:prepared)
                    }
                }
                .onChange(of:prepared) {_,value in
                    if !expanded,ProcessInfo.processInfo.arguments.contains("--sleep-preparation-token") {
                        SleepPreparationSmoke.shared.menu(id:preparationMenuID,minutes:value)
                    }
                }
                .onDisappear {SleepPreparationSmoke.shared.menu(id:preparationMenuID,minutes:nil)}
                #endif
            }.buttonStyle(.glass)
                .accessibilityLabel("准备助眠时长或具体停止时刻")
                .accessibilityValue("\(prepared) 分钟，尚未开始定时")
                .accessibilityHint(command == nil ? "选择时长不会开始；按具体时刻需明确开始助眠。":"选择时长不会开始；菜单内可明确开始并暂时闭眼。")
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if SleepDirectClosedStartSmoke.requested,let command,let request=directClosedStart {
                        NativeScrollableControlProbe {id,view in
                            SleepDirectClosedStartSmoke.shared.start(id:id,view:view,request:request,action:command)
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
            if expanded,let example=SleepRelativePreparation(minutes:prepared,reference:exampleReference) {
                Text(example.label()).font(.caption2).foregroundStyle(.secondary)
                    .frame(maxWidth:.infinity,alignment:.leading)
                    .fixedSize(horizontal:false,vertical:true)
            }
            if rejected {
                Text("当前准备、声音或定时已变化，请重新选择。").font(.caption2).foregroundStyle(.secondary)
            }
        }
        #if DEBUG && targetEnvironment(simulator)
        .task {await verifyPreparation()}
        #endif
        .onAppear {exampleReference = .now}
        .onChange(of:minutes) {_,_ in exampleReference = .now}
        .onChange(of:scenePhase) {_,phase in if phase == .active {exampleReference = .now}}
        .sheet(isPresented:$exactPanel) {
            SleepExactCutoffSheet(sound:sound,scene:scene,revision:exactRevision)
        }
        .sheet(isPresented:$custom) {
            NavigationStack {
                Form {
                    Section("时长预览") {
                        Text("\(customDraft) 分钟").font(.largeTitle).monospacedDigit()
                        Slider(value:Binding(get:{Double(customDraft)},set:{customDraft=Int($0.rounded())}),
                               in:1...180,step:1).tint(scene.accent)
                        Stepper("精确调整",value:$customDraft,in:1...180)
                        Text("仅准备时长，不开始计时或播放。").font(.caption).foregroundStyle(.secondary)
                        if rejected || !customPreparationCurrent {
                            Text("当前准备或定时已变化，未修改时长。请关闭后重新打开。").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }.navigationTitle("自定义助眠时长").navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement:.cancellationAction) {Button("取消") {custom=false}}
                        ToolbarItem(placement:.confirmationAction) {
                            Button("完成") {
                                guard let customPreparation,choose(customDraft,displayed:customPreparation) else {return}
                                custom=false
                            }.disabled(!customPreparationCurrent)
                        }
                    }
            }.presentationDetents([.medium,.large])
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func verifyPreparation() async {
        guard !expanded,let bridge=PureControlsCaptureBridge(argument:"--sleep-preparation-token",directoryPrefix:"sleep-preparation-") else {return}
        let category="SleepPreparationSmoke"
        // A later real sleeper cover uses the same launch token. Its newly
        // mounted duration menu must not start the already accepted original
        // preparation transaction again or mutate the new timer/playback.
        if bridge.received("preparation-complete") {
            let originalPhases=["preparation-baseline","preparation-ready","preparation-captured",
                                "preparation-stale-values-rejected","preparation-restored","preparation-complete"]
            guard originalPhases.allSatisfy({bridge.received($0)}),!bridge.received("failure") else {
                bridge.fail("original preparation completion lacked its exact native receipt group",category:category)
                return
            }
            return
        }
        let log=Logger(subsystem:"com.focushaven.study",category:category)
        guard await bridge.wait(seconds:40,condition:{bridge.received("preparation-baseline")}),
              !sound.sleepTimer.isActive,sound.sleepCompletedAt==nil,(1...180).contains(minutes) else {
            bridge.fail("actual idle sleep preparation baseline unavailable",category:category);return
        }
        let original=minutes,revision=sound.sleepScheduleRevision,timer=sound.sleepTimer
        let playback=sound.playbackControlIntent,originalAudio=sound.previewSleepControlAudio()
        let probe=SleepPreparationSmoke.shared
        @MainActor func unchanged()->Bool {
            sound.sleepTimer==timer && sound.sleepScheduleRevision==revision &&
                sound.playbackControlIntent==playback && sound.previewSleepControlAudio()==originalAudio &&
                sound.sleepCompletedAt==nil
        }
        guard await bridge.wait(seconds:30,condition:{probe.matches(minutes:original) && unchanged()}),
              bridge.publish("preparation-ready"),
              await bridge.wait(seconds:120,condition:{bridge.received("preparation-captured")}),
              probe.matches(minutes:original),unchanged() else {
            bridge.fail("original actual ready menu and clock screenshot missing",category:category);return
        }
        let next=original == 45 ? 30:45
        let oldChoice=SleepDisplayedPreparation(revision:revision,minutes:original)
        let nextChoice=SleepDisplayedPreparation(revision:revision,minutes:next)
        // Exactly the real selection callback used by the menu, not an
        // assignment to the clock Text or a fake system audio notification.
        // The revision deliberately remains unchanged: obsolete minutes,
        // not a newer timer, must now veto both old displayed actions.
        guard choose(next,displayed:oldChoice),unchanged(),
              await bridge.wait(seconds:25,condition:{probe.matches(minutes:next) && unchanged()}),
              !choose(original,displayed:SleepDisplayedPreparation(revision:revision &+ 1,minutes:next)),
              !choose(original,displayed:oldChoice),
              !SleepControlActions.startPrepared(sound,displayed:oldChoice,scene:scene),
              minutes==next,SleepControlActions.actualPreparedMinutes==next,unchanged(),
              bridge.publish("preparation-stale-values-rejected"),
              choose(original,displayed:nextChoice),
              await bridge.wait(seconds:25,condition:{probe.matches(minutes:original) && unchanged()}) else {
            bridge.fail("draft choice failed to update actual menu/clock or changed playback/timer",category:category);return
        }
        log.notice("actual preparation choice updated real ready menu and clock then restored without creating a cutoff or changing sound")
        guard bridge.publish("preparation-restored") else {
            bridge.fail("could not preserve actual restored preparation evidence",category:category);return
        }
    }
    #endif
}

/// Used by both the home sleep space and the full-screen sleep sanctuary.
/// Preferences are local; changing the duration does not start or reset audio.
struct SleepSessionControls:View {
    @Bindable var sound:AmbientSound
    let scene:AmbientScene
    let compact:Bool
    let elaborate:Bool
    var showsOptions=true
    var showsPrimary=true
    var showsDurationGlance=false
    var arrivalRest:ArrivalRestPreparation?=nil
    var onStartArrivalRest:((ArrivalRestPreparation)->Void)?=nil
    var onCancelArrivalRest:((ArrivalRestPreparation)->Void)?=nil
    var pausedStudyRest:PausedStudyRestPreparation?=nil
    var onStartPausedStudyRest:(@MainActor (PausedStudyRestPreparation)->Bool)?=nil
    var onCancelPausedStudyRest:(@MainActor (PausedStudyRestPreparation)->Bool)?=nil
    var nativeBreathingEvidence=false
    var nativeOrdinaryEvidence=false
    var nativeBedroomDetailsEvidence=false
    var directClosedStart:SleepDirectClosedStartRequest?=nil
    var onDirectClosedStart:(@MainActor (SleepDirectClosedStartRequest)->Bool)?=nil
    var lowLightPreparationPreview=false
    var nativeFixedPreparationEvidence=false
    @AppStorage("sleep.durationMinutes") private var minutes=30
    @AppStorage("sleep.breathing") private var breathing=false
    @Environment(\.dynamicTypeSize) private var dynamicType
    @discardableResult private func chooseBreathingCue(displayed:Bool)->Bool {
        guard breathing==displayed else {return false}
        breathing.toggle()
        return true
    }
    private var breathingControl:some View {
        let displayed=breathing
        return Button {
            _=chooseBreathingCue(displayed:displayed)
        } label: {
            Label(displayed ? "缓缓呼吸 · 开启":"缓缓呼吸",systemImage:"wind")
                .font(.caption).foregroundStyle(displayed ? scene.accent:.white.opacity(0.8))
                .padding(.horizontal,9).frame(minHeight:44)
        }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Capsule())
            .accessibilityLabel("缓缓呼吸，视觉提示")
            .accessibilityValue(displayed ? "开启":"关闭")
            .accessibilityHint("可自由呼吸，不必跟随节奏；不改变声音或停声时间，低动态时只保留静态光环")
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if nativeBreathingEvidence,ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") {
                    NativeScrollableControlProbe {id,view in
                        SleepBreathingNativeSmoke.shared.control(part:.toggle,id:id,displayed:displayed,view:view,action:chooseBreathingCue)
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
    }
    private func pausedStudyRestPreparation(_ preparation:PausedStudyRestPreparation,
                                             cancel:@escaping @MainActor (PausedStudyRestPreparation)->Bool)->some View {
        let layout=dynamicType.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing:4)):AnyLayout(HStackLayout(spacing:7))
        return layout {
            VStack(alignment:.leading,spacing:3) {
                Label("中途短休 \(preparation.minutes) 分钟",systemImage:"moon.stars")
                    .font(.subheadline.weight(.medium))
                Text("专注保持暂停 · 尚未开始").font(.caption2).foregroundStyle(.secondary)
            }.fixedSize(horizontal:false,vertical:true)
            Button {_=cancel(preparation)} label: {
                Label("返回专注",systemImage:"arrow.uturn.backward")
                    .font(.caption.weight(.medium)).frame(minWidth:44,minHeight:44)
            }.buttonStyle(.glass)
                .accessibilityHint("取消本次短休准备，原专注仍暂停，声音及时长设置不变")
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if PausedStudyRestNativeSmoke.requested {
                        NativeScrollableControlProbe {id,view in
                            PausedStudyRestNativeSmoke.shared.observe(id:id,view:view,part:.cancel) {
                                cancel(preparation)
                            }
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
        }
    }
    var body:some View {
        // The visible action is fixed for this render. A stale Start cannot
        // change into Stop if a different window starts a schedule meanwhile.
        let displayedStop=sound.playbackControlIntent
        let presentation=SleepControlPresentation(intent:displayedStop,completed:sound.sleepCompletedAt != nil)
        let wasActive=displayedStop.includesSchedule
        // Only the real idle Start in an explicitly active darkness
        // preview adopts a quiet low-light treatment. Stop and all normal
        // preparation actions retain the original prominent convention.
        let lowLightStart=lowLightPreparationPreview && !wasActive &&
            displayedStop.action == .start && arrivalRest==nil && pausedStudyRest==nil
        let displayedPreparation=SleepDisplayedPreparation(revision:sound.sleepScheduleRevision,minutes:SleepRoutine.clampedMinutes(minutes))
        VStack(spacing:11) {
            if !wasActive && (showsOptions || showsDurationGlance) {
                if let arrivalRest,let onCancelArrivalRest {
                    let arrangement=dynamicType.isAccessibilitySize
                        ? AnyLayout(VStackLayout(spacing:4)):AnyLayout(HStackLayout(spacing:7))
                    arrangement {
                        VStack(alignment:.leading,spacing:3) {
                            Label("本次短休 \(arrivalRest.minutes) 分钟",systemImage:"moon.stars")
                                .font(.subheadline.weight(.medium))
                            Text("不修改默认时长 · 尚未开始").font(.caption2).foregroundStyle(.secondary)
                        }.fixedSize(horizontal:false,vertical:true)
                        Button {onCancelArrivalRest(arrivalRest)} label: {
                            Image(systemName:"xmark").frame(width:44,height:44).contentShape(Rectangle())
                        }.buttonStyle(.glass).accessibilityLabel("取消本次短休准备")
                            #if DEBUG && targetEnvironment(simulator)
                            .background {
                                if ArrivalRestNativeSmoke.requested {
                                    NativeControlMountProbe {id,view in
                                        ArrivalRestNativeSmoke.shared.cancelControl(id:id,preparation:arrivalRest,
                                            mounted:view != nil,action:{onCancelArrivalRest(arrivalRest)})
                                    }.allowsHitTesting(false).accessibilityHidden(true)
                                }
                            }
                            #endif
                    }
                } else if let pausedStudyRest,let onCancelPausedStudyRest {
                    pausedStudyRestPreparation(pausedStudyRest,cancel:onCancelPausedStudyRest)
                } else {
                    SleepDurationPreparationControl(sound:sound,scene:scene,minutes:$minutes,expanded:showsOptions,
                        directClosedStart:directClosedStart,onDirectClosedStart:onDirectClosedStart)
                }
            }
            if showsOptions {
            let arrangement = dynamicType.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing:8)):AnyLayout(HStackLayout(spacing:3))
            arrangement {
                Menu {
                    Toggle("柔和起声 · 8 秒（下次新助眠）",isOn:$sound.gentleSleepOnsetEnabled)
                    Picker("结束渐弱",selection:$sound.sleepFadeSeconds) {
                        ForEach(AmbientSound.supportedSleepFades,id:\.self) {v in
                            Text(v==0 ? "立即停止":"\(v) 秒").tag(v)
                        }
                    }
                } label: {
                    Label(sound.sleepFadeSeconds==0 ? "立即停止":"渐弱 \(sound.sleepFadeSeconds)s",systemImage:"waveform.path")
                        .font(.caption).padding(.horizontal,9).frame(minHeight:44)
                }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Capsule())
                if !dynamicType.isAccessibilitySize {Spacer(minLength:3)}
                breathingControl
            }
            }
            if showsPrimary {
                let layout=dynamicType.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing:7)):AnyLayout(HStackLayout(spacing:7))
                layout {
                    Button {
                        if wasActive {SleepControlActions.stopNow(sound,intent:displayedStop)}
                        else if let arrivalRest {onStartArrivalRest?(arrivalRest)}
                        else if let pausedStudyRest {_=onStartPausedStudyRest?(pausedStudyRest)}
                        else {_=SleepControlActions.startPrepared(sound,displayed:displayedPreparation,scene:scene)}
                    } label: {
                        FocusMomentLabel(title:presentation.primaryTitle,
                            symbol:wasActive ? "stop.fill":"moon.stars.fill",elaborate:elaborate)
                            .font(.headline).frame(maxWidth:.infinity,minHeight:44).padding(.vertical,8)
                    }.buttonStyle(.glassProminent)
                        .tint(lowLightStart ? Color(red:0.16,green:0.21,blue:0.25):scene.accent)
                        .foregroundStyle(lowLightStart ? Color.white:Color.black)
                        .accessibilityHint(presentation.primaryHint)
                        #if DEBUG && targetEnvironment(simulator)
                        .background {
                            if nativeFixedPreparationEvidence,SleepFinalDimPreviewSmoke.requested {
                                NativeControlMountProbe {id,view in
                                    SleepFinalDimPreviewSmoke.shared.layout(.start,id:id,view:view,
                                        preparation:displayedPreparation,intent:displayedStop,lowLight:lowLightStart)
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        .background {
                            if SleepNightSleeperSmoke.requested,nativeOrdinaryEvidence,arrivalRest==nil,pausedStudyRest==nil {
                                NativeControlMountProbe {id,view in
                                    SleepNightSleeperSmoke.shared.control(wasActive ? .stop:.start,id:id,view:view) {
                                        if wasActive {return SleepControlActions.stopNow(sound,intent:displayedStop)}
                                        return SleepControlActions.startPrepared(sound,displayed:displayedPreparation,scene:scene)
                                    }
                                }.id(wasActive).allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        .background {
                            if wasActive,nativeOrdinaryEvidence,SnowBedroomDetailsNativeSmoke.requested {
                                NativeScrollableControlProbe {id,view in
                                    SnowBedroomDetailsNativeSmoke.shared.stop(id:id,view:view,intent:displayedStop,
                                        fixed:nativeBedroomDetailsEvidence)
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        .background {
                            // The covered home may still render its own
                            // ordinary Stop in this same UIWindow. Only the
                            // actual immersive dock owns this native receipt.
                            if wasActive,nativeOrdinaryEvidence,SleepDirectClosedStartSmoke.requested {
                                NativeScrollableControlProbe {id,view in
                                    SleepDirectClosedStartSmoke.shared.control(id:id,view:view,part:.stop) {
                                        SleepControlActions.stopNow(sound,intent:displayedStop)
                                    }
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        .background {
                            if !wasActive,arrivalRest==nil,pausedStudyRest==nil,nativeOrdinaryEvidence,
                               ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") {
                                NativeControlMountProbe {id,view in
                                    OrdinarySleepReadoutSmoke.shared.start(id:id,view:view,displayed:displayedPreparation,
                                        action:{SleepControlActions.startPrepared(sound,displayed:displayedPreparation,scene:scene)})
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        .background {
                            if !wasActive,let pausedStudyRest,let onStartPausedStudyRest,PausedStudyRestNativeSmoke.requested {
                                NativeScrollableControlProbe {id,view in
                                    PausedStudyRestNativeSmoke.shared.observe(id:id,view:view,part:.start) {
                                        onStartPausedStudyRest(pausedStudyRest)
                                    }
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        .background {
                            if !wasActive,let arrivalRest,let onStartArrivalRest,ArrivalRestNativeSmoke.requested {
                                NativeControlMountProbe {id,view in
                                    ArrivalRestNativeSmoke.shared.startControl(id:id,preparation:arrivalRest,
                                        mounted:view != nil,action:{onStartArrivalRest(arrivalRest)})
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        #endif
                    // Undated ambient audio must remain immediately stoppable,
                    // even after the user deliberately removes its cutoff.
                    if !wasActive && displayedStop.action != .start {
                        Button {_=SleepControlActions.stopNow(sound,intent:displayedStop)} label: {
                            Label(presentation.shortStopTitle,systemImage:"stop.fill")
                                .font(.caption.weight(.medium)).frame(minHeight:44)
                                .padding(.horizontal,6)
                        }.buttonStyle(.glass)
                            .accessibilityLabel(presentation.stopTitle)
                            .accessibilityHint("停止静屿环境音，不影响 Apple Music 或专注计时")
                            #if DEBUG && targetEnvironment(simulator)
                            .background {
                                if nativeOrdinaryEvidence,ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") {
                                    NativeControlMountProbe {id,view in
                                        OrdinarySleepReadoutSmoke.shared.stop(id:id,view:view,intent:displayedStop,
                                            action:{SleepControlActions.stopNow(sound,intent:displayedStop)})
                                    }.allowsHitTesting(false).accessibilityHidden(true)
                                }
                            }
                            #endif
                    }
                }
            }
        }

    }
}

#if DEBUG && targetEnvironment(simulator)
/// A per-launch token and actual process ID bind host acknowledgements to the
/// real simulator UI session. These files never exist in a Release build.
@MainActor private struct WindDownCaptureBridge {
    let token:String
    let directory:URL
    let pid:Int32
    init?() {
        let args=ProcessInfo.processInfo.arguments
        guard let i=args.firstIndex(of:"--wind-down-token"),args.indices.contains(i+1),
              let uuid=UUID(uuidString:args[i+1]),uuid.uuidString.lowercased()==args[i+1] else {return nil}
        token=args[i+1]
        pid=ProcessInfo.processInfo.processIdentifier
        directory=FileManager.default.temporaryDirectory.appendingPathComponent("wind-down-\(token)",isDirectory:true)
        do {try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)}
        catch {return nil}
    }
    private func payload(_ phase:String)->String {"\(pid) \(token) \(phase)\n"}
    func publish(_ phase:String)->Bool {
        do {
            try Data(payload(phase).utf8).write(to:directory.appendingPathComponent(phase),options:.atomic)
            return true
        } catch {return false}
    }
    func received(_ phase:String)->Bool {
        (try? String(contentsOf:directory.appendingPathComponent(phase),encoding:.utf8)) == payload(phase)
    }
    func wait(seconds:TimeInterval,condition:()->Bool) async -> Bool {
        let end=Date.now.addingTimeInterval(seconds)
        while !Task.isCancelled && Date.now < end {
            if condition() {return true}
            do {try await Task.sleep(for:.milliseconds(200))} catch {return false}
        }
        return false
    }
    func fail(_ message:String) {
        Logger(subsystem:"com.focushaven.study",category:"WindDownSmoke").error("capture handshake failed: \(message,privacy:.public)")
        _ = publish("failure")
    }
}
#endif

#if DEBUG
private struct SnowBedroomConditionalEvidence:ViewModifier {
    let enabled:Bool
    let part:SnowBedroomSmoke.Part
    @ViewBuilder func body(content:Content)->some View {
        if enabled,(ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") ||
                    ProcessInfo.processInfo.arguments.contains("--sleep-preparation-token")) {
            content.modifier(SnowBedroomPartEvidence(part:part))
        } else {content}
    }
}
#endif

/// The full-screen sleep sanctuary shows only sleep state and optional controls.
/// No changes to system brightness, device settings or the focus timer.
#if DEBUG && targetEnvironment(simulator)
/// Debug-only mounting evidence of the actual full-screen clock branch,
/// its TimelineView, original backdrop and stable music presenter. A hidden
/// preference by itself cannot satisfy the native test.
/// Observes the actual mounted scene Menu label. The action is the same
/// production closure passed to its half-curtain menu item.
@MainActor private final class SnowHalfCurtainMenuSmoke {
    static let shared=SnowHalfCurtainMenuSmoke()
    private struct Entry {
        weak var view:UIView?
        let displayed:Bool
        let action:@MainActor ()->Bool
    }
    private var entries:[UUID:Entry]=[:]
    func observe(id:UUID,view:UIView?,displayed:Bool,action:@escaping @MainActor ()->Bool) {
        if let view {entries[id]=Entry(view:view,displayed:displayed,action:action)}
        else {entries[id]=nil}
    }
    func ready(displayed:Bool)->Bool {
        guard entries.count==1,let entry=entries.values.first,entry.displayed==displayed,
              let view=entry.view,let window=view.window,
              window.windowScene?.activationState == .foregroundActive,
              view.bounds.width>=44,view.bounds.height>=44 else {return false}
        return window.bounds.insetBy(dx:-1,dy:-1).contains(view.convert(view.bounds,to:window))
    }
    func choose(displayed:Bool)->Bool {
        guard ready(displayed:displayed),let action=entries.values.first?.action else {return false}
        return action()
    }
    var absent:Bool {entries.isEmpty}
}
/// Native evidence attaches to the actual numeric or textual Text, not
/// the outer stage's intended policy. Weak entries cannot retain old UI.
@MainActor private final class OrdinarySleepReadoutSmoke {
    static let shared=OrdinarySleepReadoutSmoke()
    private struct Entry {weak var view:UIView?;let mode:SleepOrdinaryReadout}
    private var entries:[UUID:Entry]=[:]
    private struct StopEntry {
        weak var view:UIView?
        let intent:AmbientPlaybackControlIntent
        let action:@MainActor ()->Bool
    }
    private var stops:[UUID:StopEntry]=[:]
    private struct StartEntry {
        weak var view:UIView?
        let displayed:SleepDisplayedPreparation
        let action:@MainActor ()->Bool
    }
    private var starts:[UUID:StartEntry]=[:]
    func start(id:UUID,view:UIView?,displayed:SleepDisplayedPreparation,action:@escaping @MainActor ()->Bool) {
        if let view {starts[id]=StartEntry(view:view,displayed:displayed,action:action)} else {starts[id]=nil}
    }
    private func startEntry(_ displayed:SleepDisplayedPreparation)->StartEntry? {
        let live=starts.values.filter {item in
            guard let view=item.view,let window=view.window else {return false}
            return window.isKeyWindow && !window.isHidden &&
                window.windowScene?.activationState == .foregroundActive &&
                view.bounds.width>=44 && view.bounds.height>=44
        }
        guard live.count==1,let first=live.first,first.displayed==displayed else {return nil}
        return first
    }
    func hasStart(_ displayed:SleepDisplayedPreparation)->Bool {startEntry(displayed) != nil}
    func chooseStart(_ displayed:SleepDisplayedPreparation)->Bool {startEntry(displayed)?.action() ?? false}
    func stop(id:UUID,view:UIView?,intent:AmbientPlaybackControlIntent,action:@escaping @MainActor ()->Bool) {
        if let view {stops[id]=StopEntry(view:view,intent:intent,action:action)} else {stops[id]=nil}
    }
    private func stopEntry(_ intent:AmbientPlaybackControlIntent)->StopEntry? {
        let live=stops.values.filter {item in
            guard let view=item.view,let window=view.window else {return false}
            return window.isKeyWindow && !window.isHidden &&
                window.windowScene?.activationState == .foregroundActive &&
                view.bounds.width>=44 && view.bounds.height>=44
        }
        guard live.count==1,let first=live.first,first.intent==intent else {return nil}
        return first
    }
    func hasStop(_ intent:AmbientPlaybackControlIntent)->Bool {stopEntry(intent) != nil}
    func chooseStop(_ intent:AmbientPlaybackControlIntent)->Bool {stopEntry(intent)?.action() ?? false}
    func observe(id:UUID,view:UIView?,mode:SleepOrdinaryReadout) {
        if let view {entries[id]=Entry(view:view,mode:mode)} else {entries[id]=nil}
    }
    func shows(_ mode:SleepOrdinaryReadout)->Bool {
        let live=entries.values.filter {item in
            guard let view=item.view,let window=view.window else {return false}
            return window.isKeyWindow && !window.isHidden &&
                window.windowScene?.activationState == .foregroundActive &&
                view.bounds.width>0 && view.bounds.height>0
        }
        return live.count==1 && live.first?.mode==mode
    }
}
@MainActor private final class ClosedEyesVisualSmoke {
    enum Part:Hashable {case clock,periodic,scene,musicOwner,restore,stop,lightsOut,exit,untimedEntry,untimedRestore,untimedExit,untimedBlack}
    static let shared=ClosedEyesVisualSmoke()
    private var mounted:[Part:Set<UUID>]=[:]
    private var notices:[UUID:SleepClosedEyesAudioNotice]=[:]
    private var untimedActions:[UUID:AmbientPlaybackControlIntent.Action]=[:]
    func observeUntimedAction(id:UUID,action:AmbientPlaybackControlIntent.Action?) {untimedActions[id]=action}
    func hasUntimedAction(_ action:AmbientPlaybackControlIntent.Action)->Bool {
        untimedActions.count==1 && untimedActions.values.first==action
    }
    var untimedActionAbsent:Bool {untimedActions.isEmpty}
    func observeNotice(id:UUID,value:SleepClosedEyesAudioNotice?) {notices[id]=value}
    func hasNotice(_ value:SleepClosedEyesAudioNotice)->Bool {notices.count==1 && notices.values.first==value}
    var noticeAbsent:Bool {notices.isEmpty}
    func observe(_ part:Part,id:UUID,visible:Bool) {
        if visible {mounted[part,default:[]].insert(id)}
        else {mounted[part]?.remove(id)}
    }
    func single(_ part:Part)->UUID? {
        guard let ids=mounted[part],ids.count==1 else {return nil}
        return ids.first
    }
    func absent(_ part:Part)->Bool {mounted[part]?.isEmpty != false}
}
private struct ClosedEyesVisualMount:ViewModifier {
    let part:ClosedEyesVisualSmoke.Part
    var enabled=true
    @State private var id=UUID()
    func body(content:Content)->some View {
        content.onAppear {
            let args=ProcessInfo.processInfo.arguments
            if enabled && (args.contains("--preview-wind-down") || args.contains("--preview-sleep-running") || args.contains("--preview-snow-sill") ||
                           SleepNightSleeperSmoke.requested) {
                ClosedEyesVisualSmoke.shared.observe(part,id:id,visible:true)
            }
        }.onDisappear {ClosedEyesVisualSmoke.shared.observe(part,id:id,visible:false)}
    }
}

/// Receipts of the actual static appointment Text and original native
/// Restore / Stop controls. No view receipt creates or advances a timer.
@MainActor private final class SleepBlackoutAppointmentSmoke {
    static let shared=SleepBlackoutAppointmentSmoke()
    static var requested:Bool {
        let args=ProcessInfo.processInfo.arguments
        return (PureControlsCaptureBridge.requested && args.contains("--preview-snow-bedroom")) ||
            args.contains("--preview-wind-down")
    }
    private struct Caption {
        weak var view:UIView?
        let value:SleepBlackoutAppointment
        let text:String
    }
    private struct Action {
        weak var view:UIView?
        let intent:SleepPureStopIntent
        let perform:@MainActor ()->Bool
    }
    private var captions:[UUID:Caption]=[:]
    private var restores:[UUID:Action]=[:]
    private var stops:[UUID:Action]=[:]
    func caption(id:UUID,view:UIView?,value:SleepBlackoutAppointment,text:String) {
        if let view {captions[id]=Caption(view:view,value:value,text:text)}
        else {captions[id]=nil}
    }
    func mounted(_ value:SleepBlackoutAppointment,text:String,window:UIWindow)->Bool {
        guard captions.count==1,let item=captions.values.first,item.value==value,item.text==text,
              let view=item.view,view.window===window else {return false}
        return view.bounds.width>1 && view.bounds.height>1 &&
            window.bounds.contains(view.convert(view.bounds,to:window)) && !view.isHidden
    }
    var captionAbsent:Bool {captions.isEmpty}
    func control(id:UUID,view:UIView?,restore:Bool,intent:SleepPureStopIntent,perform:@escaping @MainActor ()->Bool) {
        let action=view.map {Action(view:$0,intent:intent,perform:perform)}
        if restore {restores[id]=action} else {stops[id]=action}
    }
    func action(_ intent:SleepPureStopIntent,restore:Bool,window:UIWindow)->(@MainActor ()->Bool)? {
        let entries=restore ? restores:stops
        guard entries.count==1,let item=entries.values.first,item.intent==intent,
              let view=item.view,view.window===window,NativeSmokeScrollVisibility.visible(view) else {return nil}
        return item.perform
    }
}

/// Actual 44pt black/restore control on the existing untimed toolbar.
@MainActor private final class UntimedBlackControlSmoke {
    static let shared=UntimedBlackControlSmoke()
    private struct Mount {
        let black:Bool
        let playback:AmbientPlaybackControlIntent
        weak var view:UIView?
        let action:@MainActor ()->Bool
    }
    private var mounts:[UUID:Mount]=[:]
    private var playbackMounts:[UUID:Mount]=[:]
    func observe(id:UUID,view:UIView?,black:Bool,playback:AmbientPlaybackControlIntent,
                 action:@escaping @MainActor ()->Bool) {
        if let view {mounts[id]=Mount(black:black,playback:playback,view:view,action:action)}
        else {mounts[id]=nil}
    }
    func action(black:Bool,playback:AmbientPlaybackControlIntent)->(@MainActor ()->Bool)? {
        guard mounts.count==1,let item=mounts.values.first,item.black==black,item.playback==playback,
              let view=item.view,NativeSmokeScrollVisibility.visible(view) else {return nil}
        return item.action
    }
    func observePlayback(id:UUID,view:UIView?,playback:AmbientPlaybackControlIntent,
                         action:@escaping @MainActor ()->Bool) {
        if let view {playbackMounts[id]=Mount(black:true,playback:playback,view:view,action:action)}
        else {playbackMounts[id]=nil}
    }
    func playbackAction(_ playback:AmbientPlaybackControlIntent)->(@MainActor ()->Bool)? {
        guard playbackMounts.count==1,let item=playbackMounts.values.first,item.playback==playback,
              let view=item.view,NativeSmokeScrollVisibility.visible(view) else {return nil}
        return item.action
    }
    var diagnostic:String {
        let toggles=mounts.values.map{"black=\($0.black) action=\($0.playback.action) "+NativeSmokeScrollVisibility.describe($0.view)}
        let playback=playbackMounts.values.map{"action=\($0.playback.action) "+NativeSmokeScrollVisibility.describe($0.view)}
        return "toggles=\(mounts.count) playbackMounts=\(playbackMounts.count) [\(toggles.joined(separator:" | "))] [\(playback.joined(separator:" | "))]"
    }
    var absent:Bool {mounts.isEmpty && playbackMounts.isEmpty}
}

/// Observe the actual mounted sound button, including changes of explicit
/// action without replacing its SwiftUI identity.
private struct UntimedPlaybackSmokeMount:ViewModifier {
    let action:AmbientPlaybackControlIntent.Action
    @State private var id=UUID()
    func body(content:Content)->some View {
        content.onAppear {
            if PureControlsCaptureBridge.requested {ClosedEyesVisualSmoke.shared.observeUntimedAction(id:id,action:action)}
        }.onChange(of:action) {_,value in
            if PureControlsCaptureBridge.requested {ClosedEyesVisualSmoke.shared.observeUntimedAction(id:id,action:value)}
        }.onDisappear {ClosedEyesVisualSmoke.shared.observeUntimedAction(id:id,action:nil)}
    }
}

/// Native mounting evidence from the actual ordinary views, not a Boolean
/// projected from the intended blackout. IDs tolerate adaptive reparenting.
@MainActor final class WindDownVisualSmoke {
    enum Part:Hashable {case scene,readout,music,musicOwner}
    static let shared=WindDownVisualSmoke()
    private var mounted:[Part:Set<UUID>]=[:]
    func observe(_ part:Part,id:UUID,mounted visible:Bool) {
        if visible {mounted[part,default:[]].insert(id)}
        else {mounted[part]?.remove(id)}
    }
    private var visualParts:[Part] {[.scene,.readout,.music]}
    var ordinaryMounted:Bool {visualParts.allSatisfy {mounted[$0]?.count==1}}
    var ordinaryRemoved:Bool {visualParts.allSatisfy {mounted[$0]?.isEmpty != false}}
    var musicOwner:UUID? {
        guard let owners=mounted[.musicOwner],owners.count==1 else {return nil}
        return owners.first
    }
}
struct WindDownVisualMount:ViewModifier {
    let part:WindDownVisualSmoke.Part
    @State private var id=UUID()
    func body(content:Content)->some View {
        content
            .onAppear {
                if ProcessInfo.processInfo.arguments.contains("--preview-wind-down") {
                    WindDownVisualSmoke.shared.observe(part,id:id,mounted:true)
                }
            }
            .onDisappear {
                if ProcessInfo.processInfo.arguments.contains("--preview-wind-down") {
                    WindDownVisualSmoke.shared.observe(part,id:id,mounted:false)
                }
            }
    }
}
#endif

#if DEBUG && targetEnvironment(simulator)
enum SleepMasterVolumeSmokeMode:String {case active,idle}
#endif

/// One immutable native presentation item. The optional simulator action
/// belongs to the request itself, never a separate mutable sheet flag.
private struct SleepMasterVolumeRequest:Identifiable {
    let id=UUID()
    #if DEBUG && targetEnvironment(simulator)
    var previewMode:SleepMasterVolumeSmokeMode?
    #endif
}

/// One direct master-level control. The setting belongs to AmbientSound,
/// not system output volume, Apple Music, a timer or a second player.
private struct SleepMasterVolumeSheet:View {
    @Bindable var sound:AmbientSound
    let accent:Color
    let request:SleepMasterVolumeRequest
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicType
    #if DEBUG && targetEnvironment(simulator)
    @Environment(\.isPresented) private var isPresented
    @Environment(\.scenePhase) private var scenePhase
    @State private var renderedLevel:AmbientMasterLevel?
    @State private var didVerify=false
    #endif
    init(sound:AmbientSound,accent:Color,request:SleepMasterVolumeRequest) {
        self.sound=sound;self.accent=accent;self.request=request
    }
    private var sliderValue:Binding<Double> {
        Binding(get:{sound.masterLevel.value ?? 0},set:{sound.volume=AmbientMixGains.unit($0)})
    }
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    HStack {
                        Image(systemName:"speaker.wave.2.fill").foregroundStyle(accent).accessibilityHidden(true)
                        Spacer(minLength:8)
                        Text(sound.masterLevel.percentageLabel)
                            .font(.system(.title2,design:.rounded).weight(.semibold)).monospacedDigit()
                            #if DEBUG && targetEnvironment(simulator)
                            .onChange(of:sound.masterLevel,initial:true) {_,value in renderedLevel=value}
                            .onDisappear {renderedLevel=nil}
                            #endif
                    }
                    Slider(value:sliderValue,in:0...1)
                        .tint(accent).frame(minHeight:44)
                        .accessibilityLabel("助眠环境音设定音量")
                        .accessibilityValue(sound.masterLevel.percentageLabel)
                    Text("0% 代表设定静音；不启动或结束播放，不改变停声定时，也不影响 Apple Music 音量。")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                }.padding(20).frame(maxWidth:480).frame(maxWidth:.infinity,alignment:.center)
            }.scrollIndicators(.hidden).navigationTitle("环境音量").navigationBarTitleDisplayMode(.inline)
                .toolbar {ToolbarItem(placement:.confirmationAction) {Button("完成") {dismiss()}}}
        }.presentationDetents(dynamicType.isAccessibilitySize ? [.large]:[.height(260),.large])
            #if DEBUG && targetEnvironment(simulator)
            .task(id:request.id) {await verifyActualLevel()}
            #endif
    }
    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func actualNativeSheet()->Bool {
        guard UIApplication.shared.applicationState == .active,
              let scene=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                  .first(where:{$0.activationState == .foregroundActive}),
              let window=scene.windows.first(where:{$0.isKeyWindow}),
              var top=window.rootViewController else {return false}
        var depth=0
        while let next=top.presentedViewController {top=next;depth+=1}
        // A real sheet above the native fullscreen sleep cover, not the
        // cover itself nor a logical presentation flag.
        return depth>=2 && top.viewIfLoaded?.window===window &&
            top.presentingViewController != nil && top.presentationController != nil && !top.isBeingDismissed
    }
    @MainActor private func verifyActualLevel() async {
        guard let bridge=PureControlsCaptureBridge(),!didVerify else {return}
        let category="SleepWorkspaceSmoke"
        guard let mode=request.previewMode else {
            if (bridge.received("bedside-volume-active-requested") && !bridge.received("bedside-volume-active-accepted")) ||
                (bridge.received("bedside-volume-idle-requested") && !bridge.received("bedside-volume-idle-accepted")) {
                bridge.fail("native bedside editor request lost its exact fixture mode",category:category)
            }
            return
        }
        didVerify=true
        let prefix="bedside-volume-"+mode.rawValue
        guard bridge.received(prefix+"-requested"),bridge.publish(prefix+"-editor-task") else {
            bridge.fail("actual bedside request and native editor task did not match",category:category);return
        }
        let originalMaster=sound.volume,originalTimer=sound.sleepTimer,originalIntent=sound.playbackControlIntent
        let originalSource=sound.overrideScene,originalLayer=sound.layerScene,originalBlend=sound.blendFraction
        let originalFade=sound.sleepFadeSeconds,originalLead=sound.sleepNightWindowMinutes
        let originalAudio=sound.previewSleepControlAudio()
        @MainActor func unchanged()->Bool {
            actualNativeSheet() && scenePhase == .active && sound.sleepTimer==originalTimer &&
                sound.playbackControlIntent==originalIntent && sound.overrideScene==originalSource &&
                sound.layerScene==originalLayer && sound.blendFraction==originalBlend &&
                sound.sleepFadeSeconds==originalFade && sound.sleepNightWindowMinutes==originalLead
        }
        guard originalMaster>0,
              (mode == .active ? (originalTimer.isActive && originalAudio != nil):sound.previewSleepControlStopped()),
              await bridge.wait(seconds:12,condition:{
                  unchanged() && renderedLevel==AmbientMasterLevel(originalMaster)
              }),bridge.publish(prefix+"-mounted") else {
            let details="nativeSheet=\(actualNativeSheet()) environmentPresented=\(isPresented) active=\(scenePhase == .active) level=\(renderedLevel==AmbientMasterLevel(originalMaster)) positive=\(originalMaster>0) timerSame=\(sound.sleepTimer==originalTimer) controlSame=\(sound.playbackControlIntent==originalIntent) dual=\(originalAudio != nil) stopped=\(sound.previewSleepControlStopped()) unchanged=\(unchanged())"
            bridge.fail("actual bedside volume sheet or original level missing: "+details,category:category);return
        }
        defer {if sound.volume != originalMaster {sliderValue.wrappedValue=originalMaster}}
        // The identical binding owned by the native Slider. Wait for its
        // real rendered level and (while playing) the two AV gain properties.
        sliderValue.wrappedValue=0
        guard await bridge.wait(seconds:12,condition:{
            guard unchanged(),renderedLevel==AmbientMasterLevel(0),sound.masterLevel.isZero else {return false}
            if let originalAudio {return sound.previewSleepControlZeroGain(retaining:originalAudio)}
            return mode == .idle && sound.previewSleepControlStopped()
        }),bridge.publish(prefix+"-zero") else {
            let details="native=\(actualNativeSheet()) level=\(renderedLevel==AmbientMasterLevel(0)) zero=\(sound.masterLevel.isZero) unchanged=\(unchanged()) dualZero=\(originalAudio.map{sound.previewSleepControlZeroGain(retaining:$0)} ?? false)"
            bridge.fail("actual bedside volume zero changed timer or player state: "+details,category:category);return
        }
        sliderValue.wrappedValue=originalMaster
        guard await bridge.wait(seconds:12,condition:{
            guard unchanged(),renderedLevel==AmbientMasterLevel(originalMaster) else {return false}
            if let originalAudio {return sound.previewSleepControlAudio()==originalAudio}
            return mode == .idle && sound.previewSleepControlStopped()
        }),bridge.publish(prefix+"-restored") else {
            let details="native=\(actualNativeSheet()) level=\(renderedLevel==AmbientMasterLevel(originalMaster)) unchanged=\(unchanged()) dualRestored=\(originalAudio != nil && sound.previewSleepControlAudio()==originalAudio) stopped=\(sound.previewSleepControlStopped())"
            bridge.fail("actual bedside volume restore changed timer or player state: "+details,category:category);return
        }
        dismiss()
    }
    #endif
}

/// No new action or periodic work. The restore button owns its only
/// exceptional caption; VoiceOver receives the reason through that button.
private struct ClosedEyesNoticeCaption:View {
    let notice:SleepClosedEyesAudioNotice
    var body:some View {
        Text(notice.title).font(.caption2.weight(.regular))
            .foregroundStyle(.white.opacity(0.72)).multilineTextAlignment(.center)
            .fixedSize(horizontal:false,vertical:true).accessibilityHidden(true)
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if ProcessInfo.processInfo.arguments.contains("--preview-sleep-running") {
                    LocalMovieRenderMount {id,mounted in
                        ClosedEyesVisualSmoke.shared.observeNotice(id:id,value:mounted ? notice:nil)
                    }
                }
            }
            #endif
    }
}

/// A per-presentation request, never a stored preference or media record.
private struct SleepIdleGalleryRequest:Identifiable,Equatable {
    let id:UUID
    let owner:UUID
    let cover:ObjectIdentifier
    let scene:AmbientScene
    let focus:FocusSession
    let timer:SleepTimerState
    let playback:AmbientPlaybackControlIntent
    let source:AmbientScene?
    let layer:AmbientScene?
    let volume:Double
    let blend:Double
    let minutes:Int
    var activeSound:AmbientSound.ActiveSleepWindowPreviewRequest?=nil
}

private struct SleepIdleGalleryInvalidation:Equatable {
    let available:Bool
    let scene:String
    let playback:AmbientPlaybackControlIntent
    let source:AmbientScene?
    let layer:AmbientScene?
    let volume:Double
    let blend:Double
    let minutes:Int
    let focus:FocusSession
}

@MainActor private final class SleepIdleGalleryOwner:ObservableObject {
    private weak var view:UIView?
    private var id:UUID?
    func attach(_ candidate:UIView,id:UUID) {view=candidate;self.id=id}
    func detach(_ candidate:UIView) {if view===candidate {view=nil;id=nil}}
    func matches(_ request:SleepIdleGalleryRequest)->Bool {
        guard id==request.id,let view,let window=view.window,window.isKeyWindow,!window.isHidden,
              window.windowScene?.activationState == .foregroundActive,
              UIApplication.shared.applicationState == .active,
              let cover=window.rootViewController?.presentedViewController,
              ObjectIdentifier(cover)==request.cover,
              let sheet=cover.presentedViewController,let sheetView=sheet.viewIfLoaded,
              sheetView.window===window,view.isDescendant(of:sheetView),
              !sheet.isBeingDismissed,!sheet.isBeingPresented,sheet.presentedViewController==nil,
              !cover.isBeingDismissed else {return false}
        return true
    }
}

@MainActor private struct SleepIdleGalleryOwnerProbe:UIViewRepresentable {
    let owner:SleepIdleGalleryOwner
    let id:UUID
    func makeUIView(context:Context)->UIView {
        let view=UIView();view.isUserInteractionEnabled=false;owner.attach(view,id:id);return view
    }
    func updateUIView(_ view:UIView,context:Context) {owner.attach(view,id:id)}
    static func dismantleUIView(_ view:UIView,coordinator:SleepIdleGalleryOwner) {coordinator.detach(view)}
    func makeCoordinator()->SleepIdleGalleryOwner {owner}
}

struct SleepImmersiveView:View {
    @Bindable var sound:AmbientSound
    let presets:ScenePresetStore
    @Binding var coverIsPresented:Bool
    // Read-only independent focus evidence for the simulator, never an
    // action dependency of the sleep workspace.
    let focusSnapshot:@MainActor ()->FocusSession
    @State private var presetLibrary=false
    // These native presenters belong to the full-screen owner, not the
    // ordinary dock that the natural completion curtain removes.
    @State private var mixerLibrary=false
    @State private var masterVolumeRequest:SleepMasterVolumeRequest?
    @StateObject private var directStartOwner=SleepDirectStartOwner()
    @StateObject private var idleGalleryOwner=SleepIdleGalleryOwner()
    @State private var idleGalleryRequest:SleepIdleGalleryRequest?
    @State private var idleGalleryLease=UUID()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicType
    @AppStorage("scene.v1") private var sceneKey=AmbientScene.rain.rawValue
    @AppStorage("sleep.durationMinutes") private var minutes=30
    @AppStorage("sleep.breathing") private var breathing=false
    @AppStorage("appearance.sleepDim") private var dim=0.24
    @AppStorage("sleep.blankOnComplete") private var blankOnComplete=false
    @AppStorage("sleep.quietWindow") private var manualQuiet=false
    @AppStorage("sleep.stillScene") private var still=false
    @AppStorage("appearance.sleepSnowBedroom") private var snowBedroom=false
    private var automaticNightWindow:Bool {sound.isSleepNightWindowVisible}
    private var quiet:Bool {manualQuiet || automaticNightWindow}
    private var curtainVisible:Bool {
        SleepWindDownPolicy.curtainVisible(enabled:blankOnComplete,completedAt:sound.sleepCompletedAt,dismissedAt:sound.dismissedSleepCurtainAt)
    }
    @AppStorage("appearance.economyRendering") private var economy=false
    @AppStorage("appearance.cinematicMotion") private var cinematic=true
    @State private var lowPower=ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var chrome=true
    // Only this open full-screen presentation remembers the user's choice.
    // The original quiet/still/chrome settings and both clocks are untouched.
    @State private var closedEyes=false
    @State private var lightsOut=false
    @State private var halfCurtainRequested=false
    // A temporary visual choice of this native cover only, never a stored
    // sound, timer, or a new scene selection.
    @State private var nightSleeperRequested=false
    @State private var nightSleeperGeneration=UUID()
    @AppStorage("appearance.photoScenes") private var sleeperPhotos=true
    @AppStorage("rain.bundledVideo") private var sleeperBundled=true
    @AppStorage("rain.useVideo") private var sleeperLocal=false
    @AppStorage("rain.useBilibili") private var sleeperOnline=false
    private var nightSleeperAvailable:Bool {
        guard scene == .rain,sleeperPhotos,sleeperBundled,!sleeperLocal,!sleeperOnline,
              chrome,!quiet,!still,!closedEyes,!lightsOut,!untimedRestRequested,!untimedRestActive,
              !nightDetails,!curtainVisible,sound.sleepCompletedAt==nil,!sound.isAwaitingResume,
              !presetLibrary,!mixerLibrary,masterVolumeRequest==nil,idleGalleryRequest==nil,
              coverIsPresented,sleepCoverPresented,untimedRestWorkspace==FocusWorkspaceMode.sleep.rawValue,
              untimedRestPhase != .background,lightsOutOwnerActive,
              [DynamicTypeSize.xSmall,.small,.medium,.large].contains(dynamicType),
              let window=directStartOwner.liveWindow() else {return false}
        let i=window.safeAreaInsets
        return SleepNightSleeperPolicy.layout(width:Double(window.bounds.width),height:Double(window.bounds.height),
            top:Double(i.top),bottom:Double(i.bottom),leading:Double(i.left),trailing:Double(i.right)) != nil
    }
    private var nightSleeperOffer:SleepNightSleeperOffer? {
        guard nightSleeperAvailable,directStartOwner.stableWindow() != nil,
              let owner=directStartOwner.current(requiresStablePresentation:true),
              directStartOwner.stableToken==owner.0 else {return nil}
        return SleepNightSleeperOffer(generation:nightSleeperGeneration,owner:owner.0,cover:owner.1,
            timer:sound.sleepTimer,revision:sound.sleepScheduleRevision,playback:sound.playbackControlIntent,
            displayed:nightSleeperRequested)
    }
    @discardableResult private func toggleNightSleeper(_ displayed:SleepNightSleeperOffer)->Bool {
        let defaults=UserDefaults.standard
        guard nightSleeperOffer==displayed,directStartOwner.stableWindow() != nil,
              AmbientScene(rawValue:defaults.string(forKey:"scene.v1") ?? "rain") == .rain,
              (defaults.object(forKey:"appearance.photoScenes") as? Bool ?? true),
              (defaults.object(forKey:"rain.bundledVideo") as? Bool ?? true),
              !defaults.bool(forKey:"rain.useVideo"),!defaults.bool(forKey:"rain.useBilibili"),
              !defaults.bool(forKey:"sleep.quietWindow"),!defaults.bool(forKey:"sleep.stillScene") else {return false}
        nightSleeperRequested.toggle();nightSleeperGeneration=UUID()
        return true
    }
    private func revokeNightSleeper() {
        nightSleeperRequested=false;nightSleeperGeneration=UUID()
    }
    private var halfCurtainAvailable:Bool {
        SnowHalfCurtainPolicy.eligible(sceneKey:sceneKey,bedroom:snowBedroom,quiet:quiet,
            normal:chrome && !dynamicType.isAccessibilitySize && !nightDetails && !closedEyes && !lightsOut && !untimedRestRequested &&
                !curtainVisible && sound.sleepCompletedAt==nil && !presetLibrary && !mixerLibrary && masterVolumeRequest==nil,
            owner:coverIsPresented && untimedRestWorkspace==FocusWorkspaceMode.sleep.rawValue &&
                lightsOutOwnerActive && untimedRestPhase != .background)
    }
    private var halfCurtainActive:Bool {halfCurtainRequested && halfCurtainAvailable}
    private var halfCurtainMenuAction:(@MainActor ()->Bool)? {
        guard halfCurtainAvailable else {return nil}
        let displayed=halfCurtainRequested,displayedScene=scene
        return {changeHalfCurtain(displayed:displayed,scene:displayedScene)}
    }
    @discardableResult private func changeHalfCurtain(displayed:Bool,scene displayedScene:AmbientScene)->Bool {
        guard halfCurtainAvailable,scene==displayedScene,halfCurtainRequested==displayed else {return false}
        halfCurtainRequested.toggle()
        return true
    }
    // This is a temporary presentation, not a schedule or a saved mode.
    @State private var untimedRestRequested=false
    @State private var untimedBlackRequested=false
    @State private var timedSittingGeneration=UUID()
    @State private var timedSittingConfirmation:SleepTimedSittingOffer?
    @Environment(\.scenePhase) private var untimedRestPhase
    @AppStorage("workspace.mode") private var untimedRestWorkspace=FocusWorkspaceMode.focus.rawValue
    @Environment(\.isPresented) private var sleepCoverPresented
    @State private var nightDetails=false
    @State private var finalDimPreviewRequest:SleepFinalDimPreviewOffer?
    @State private var finalDimPreviewDisclosure:UUID?
    @State private var finalDimPreviewGeneration=UUID()
    @AppStorage("sleep.autoDim") private var previewAutoDim=true
    @AppStorage("sleep.dimFinal") private var previewFinalDim=0.78
    @AppStorage("sleep.dimLead") private var previewDimLead=10
    #if DEBUG && targetEnvironment(simulator)
    @State private var previewMasterVolumeDismissed=false
    @State private var previewMasterButtons=Set<UUID>()
    @State private var windDownCurtainMounted=false
    @State private var windDownOriginalDeadline:Date?
    @State private var windDownActiveReadoutMounted=false
    @State private var pureSleepMounted=false
    @State private var previewSleepDockIDs=Set<UUID>()
    private var previewSleepDockMounted:Bool {!previewSleepDockIDs.isEmpty}
    @State private var previewToolbarStress=false
    #endif
    private var scene:AmbientScene {AmbientScene(rawValue:sceneKey) ?? .rain}
    private var elaborate:Bool {!quiet && MotionPolicy.allowsElaborate(enabled:cinematic,reduceMotion:reduceMotion,economy:economy,lowPower:lowPower)}
    private var finalDimPreviewCandidate:SleepFinalDimPreviewOffer? {
        let defaults=UserDefaults.standard
        guard chrome,nightDetails,!quiet,!still,!curtainVisible,!closedEyes,!lightsOut,
              !untimedRestRequested,!untimedRestActive,!nightSleeperRequested,
              !presetLibrary,!mixerLibrary,masterVolumeRequest==nil,idleGalleryRequest==nil,
              coverIsPresented,sleepCoverPresented,lightsOutOwnerActive,untimedRestPhase == .active,
              untimedRestWorkspace==FocusWorkspaceMode.sleep.rawValue,sleeperPhotos,
              !sleeperLocal,!sleeperOnline,
              let owner=directStartOwner.currentOrdinaryPortrait(),
              let audio=sound.savedNightPreparationSnapshot(visual:scene),
              (defaults.object(forKey:"appearance.sleepDim") as? Double ?? 0.24)==dim,
              (defaults.object(forKey:"sleep.dimFinal") as? Double ?? 0.78)==previewFinalDim,
              (defaults.object(forKey:"sleep.dimLead") as? Int ?? 10)==previewDimLead,
              (defaults.object(forKey:"sleep.autoDim") as? Bool ?? true)==previewAutoDim,
              let visual=SleepWindDownPolicy.finalPreview(base:dim,final:previewFinalDim,enabled:previewAutoDim,
                    fadeMinutes:previewDimLead,idle:true,owner:true) else {return nil}
        return SleepFinalDimPreviewOffer(owner:owner.0,cover:owner.1,scene:scene,audio:audio,
            base:dim,final:previewFinalDim,lead:previewDimLead,visual:visual)
    }
    #if DEBUG && targetEnvironment(simulator)
    private var finalDimAuthorizationEvidence:SleepFinalDimAuthorizationSmoke.Snapshot {
        SleepFinalDimAuthorizationSmoke.Snapshot(candidate:finalDimPreviewCandidate,
            request:finalDimPreviewRequest,disclosure:finalDimPreviewDisclosure,generation:finalDimPreviewGeneration)
    }
    @ViewBuilder private var finalDimAuthorizationProbe:some View {
        if SleepFinalDimPreviewSmoke.requested {
            let snapshot=finalDimAuthorizationEvidence
            NativeControlMountProbe(minimum:1) {id,view in
                SleepFinalDimAuthorizationSmoke.shared.observe(id:id,view:view,snapshot:snapshot)
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
    }
    #endif
    private var finalDimPreviewVisual:SleepWindDownVisual? {
        guard finalDimPreviewDisclosure != nil,let request=finalDimPreviewRequest,
              request==finalDimPreviewCandidate else {return nil}
        return request.visual
    }
    private var finalDimPreviewAction:(@MainActor (UUID)->Bool)? {
        guard let candidate=finalDimPreviewCandidate else {return nil}
        let generation=finalDimPreviewGeneration,displayed=finalDimPreviewVisual != nil
        return {disclosure in
            guard finalDimPreviewGeneration==generation,finalDimPreviewCandidate==candidate,
                  (finalDimPreviewVisual != nil)==displayed,
                  (displayed ? finalDimPreviewDisclosure==disclosure : finalDimPreviewDisclosure==nil) else {return false}
            finalDimPreviewGeneration=UUID()
            finalDimPreviewRequest=displayed ? nil:candidate
            finalDimPreviewDisclosure=displayed ? nil:disclosure
            return true
        }
    }
    private func revokeFinalDimPreview() {
        finalDimPreviewRequest=nil;finalDimPreviewDisclosure=nil;finalDimPreviewGeneration=UUID()
    }
    private func revokeFinalDimPreview(disclosure:UUID) {
        // A measured, discarded ViewThatFits alternative may disappear
        // while the actual settings disclosure still owns the preview.
        // Only its actual originating disclosure may revoke on dismissal.
        guard finalDimPreviewDisclosure==disclosure else {return}
        revokeFinalDimPreview()
    }
    private var directClosedStartRequest:SleepDirectClosedStartRequest? {
        guard chrome,!quiet,!curtainVisible,!closedEyes,!lightsOut,!untimedRestRequested,!untimedRestActive,
              !nightDetails,!presetLibrary,!mixerLibrary,masterVolumeRequest==nil,
              coverIsPresented,lightsOutOwnerActive,sound.permitsDirectClosedSleepStart,
              let owner=directStartOwner.current() else {return nil}
        let playback=sound.playbackControlIntent
        guard playback.action == .start,!playback.includesSchedule else {return nil}
        let displayedMinutes=SleepRoutine.clampedMinutes(minutes)
        guard displayedMinutes==SleepControlActions.actualPreparedMinutes else {return nil}
        let preparation=SleepDisplayedPreparation(revision:sound.sleepScheduleRevision,minutes:displayedMinutes)
        return SleepDirectClosedStartRequest(owner:owner.0,cover:owner.1,preparation:preparation,
                                            playback:playback,scene:scene)
    }
    @discardableResult private func startAndCloseEyes(_ displayed:SleepDirectClosedStartRequest)->Bool {
        let defaults=UserDefaults.standard
        let actualScene=AmbientScene(rawValue:defaults.string(forKey:"scene.v1") ?? AmbientScene.rain.rawValue) ?? .rain
        guard let owner=directStartOwner.current(requiresStablePresentation:true),
              owner.0==displayed.owner,owner.1==displayed.cover,actualScene==displayed.scene,
              !defaults.bool(forKey:"sleep.quietWindow"),!sound.isSleepNightWindowVisible,
              directClosedStartRequest==displayed,
              SleepControlActions.startPrepared(sound,displayed:displayed.preparation,scene:displayed.scene) else {return false}
        // No second timer, await, forced visual state or rollback. If the
        // existing safe close-eye action refuses, the explicit Start stays
        // visible as the ordinary night with its original safe Stop.
        return requestClosedEyes()
    }
    private var canCloseEyes:Bool {
        !lightsOut && !curtainVisible && !presetLibrary && !mixerLibrary && masterVolumeRequest==nil &&
            SleepClosedEyesPolicy.canEnter(timer:sound.sleepTimer,at:.now,hasStopAction:sound.pureStopIntent != nil)
    }
    @discardableResult private func requestClosedEyes()->Bool {
        guard !closedEyes,canCloseEyes else {return false}
        closedEyes=true
        return true
    }
    private func restoreClosedEyes() {
        guard !curtainVisible else {return}
        closedEyes=false
    }
    private var lightsOutOwnerActive:Bool {
        guard sleepCoverPresented,UIApplication.shared.applicationState == .active,
              (FocusWorkspaceMode(rawValue:UserDefaults.standard.string(forKey:"workspace.mode") ?? "") ?? .focus) == .sleep else {return false}
        let windows=UIApplication.shared.connectedScenes.compactMap{$0 as? UIWindowScene}
            .filter{$0.activationState == .foregroundActive}
            .compactMap{$0.windows.first(where:{$0.isKeyWindow})}
        guard windows.count==1,let window=windows.first,
              let cover=window.rootViewController?.presentedViewController else {return false}
        return cover.viewIfLoaded?.window===window && !cover.isBeingDismissed
    }
    private var untimedRestBlocked:Bool {
        !coverIsPresented || untimedRestWorkspace != FocusWorkspaceMode.sleep.rawValue ||
            untimedRestPhase == .background || quiet || curtainVisible || closedEyes || lightsOut ||
            presetLibrary || mixerLibrary || masterVolumeRequest != nil
    }
    private var untimedRestAvailable:Bool {
        SleepUntimedRestPolicy.mayDisplay(timer:sound.sleepTimer,blocked:untimedRestBlocked)
    }
    private var untimedRestActive:Bool {untimedRestRequested && untimedRestAvailable}
    private var untimedRestEntry:AmbientPlaybackControlIntent? {
        guard chrome,!untimedRestRequested,
              SleepUntimedRestPolicy.mayEnter(timer:sound.sleepTimer,awaitingResume:sound.isAwaitingResume,
                ownerActive:lightsOutOwnerActive && coverIsPresented,blocked:untimedRestBlocked) else {return nil}
        return sound.playbackControlIntent
    }
    @discardableResult private func requestUntimedRest(_ displayed:AmbientPlaybackControlIntent,scene displayedScene:AmbientScene)->Bool {
        guard untimedRestEntry==displayed,scene==displayedScene else {return false}
        untimedRestRequested=true
        return true
    }
    private func restoreUntimedRest() {
        untimedBlackRequested=false
        untimedRestRequested=false
    }
    private var timedSittingOffer:SleepTimedSittingOffer? {
        guard chrome,nightDetails,!untimedRestRequested,!untimedRestActive,!quiet,!still,
              !curtainVisible,!closedEyes,!lightsOut,!presetLibrary,!mixerLibrary,
              masterVolumeRequest==nil,idleGalleryRequest==nil,coverIsPresented,lightsOutOwnerActive,
              untimedRestPhase == .active,let owner=directStartOwner.currentOrdinaryPortrait(),
              let audio=sound.timedSittingRequest(visual:scene) else {return nil}
        return SleepTimedSittingOffer(generation:timedSittingGeneration,owner:owner.0,
                                     cover:owner.1,scene:scene,audio:audio)
    }

    private func revokeTimedSittingConfirmation() {
        timedSittingConfirmation=nil
        timedSittingGeneration=UUID()
    }

    @discardableResult private func askTimedSitting(_ offer:SleepTimedSittingOffer)->Bool {
        guard timedSittingConfirmation==nil,timedSittingOffer==offer else {return false}
        timedSittingConfirmation=offer
        return true
    }

    @discardableResult private func keepTimedSittingSchedule(_ offer:SleepTimedSittingOffer)->Bool {
        guard timedSittingConfirmation==offer,timedSittingOffer==offer else {return false}
        revokeTimedSittingConfirmation()
        return true
    }

    @discardableResult private func confirmTimedSitting(_ offer:SleepTimedSittingOffer)->Bool {
        guard timedSittingConfirmation==offer,timedSittingOffer==offer,
              let owner=directStartOwner.currentOrdinaryPortrait(),
              owner.0==offer.owner,owner.1==offer.cover,
              (UserDefaults.standard.string(forKey:"scene.v1") ?? AmbientScene.rain.rawValue)==offer.scene.rawValue,
              sound.cancelTimedSleepForSitting(offer.audio,visual:offer.scene) else {return false}
        revokeTimedSittingConfirmation()
        nightDetails=false
        // Never reinstall a real cutoff to undo a presentation failure.
        // The existing untimed control now truthfully reflects the actual
        // still-playing request. Normal layout remains if it cannot enter.
        if let entry=untimedRestEntry {_=requestUntimedRest(entry,scene:offer.scene)}
        return true
    }

    @ViewBuilder private var timedSittingControl:some View {
        let offered=timedSittingOffer
        Group {
            if let offered {
                if timedSittingConfirmation==offered {
                    VStack(alignment:.leading,spacing:5) {
                        Text("取消本次停声安排？环境音将继续播放，不会自动停止。")
                            .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                            #if DEBUG && targetEnvironment(simulator)
                            .background {
                                if TimedSittingNativeSmoke.requested {
                                    NativeScrollableControlProbe(minimum:1) {id,view in
                                        TimedSittingNativeSmoke.shared.observe(.warning,id:id,view:view,offer:offered,action:{false})
                                    }.allowsHitTesting(false).accessibilityHidden(true)
                                }
                            }
                            #endif
                        Button {_=keepTimedSittingSchedule(offered)} label: {
                            Label("保留定时",systemImage:"checkmark")
                                .frame(maxWidth:.infinity,minHeight:44,alignment:.leading)
                        }.buttonStyle(.plain).foregroundStyle(scene.accent)
                            #if DEBUG && targetEnvironment(simulator)
                            .background {
                                if TimedSittingNativeSmoke.requested {
                                    NativeScrollableControlProbe {id,view in
                                        TimedSittingNativeSmoke.shared.observe(.keep,id:id,view:view,offer:offered) {
                                            keepTimedSittingSchedule(offered)
                                        }
                                    }.allowsHitTesting(false).accessibilityHidden(true)
                                }
                            }
                            #endif
                        Button(role:.destructive) {_=confirmTimedSitting(offered)} label: {
                            Label("确认取消定时 · 窗边散坐",systemImage:"timer")
                                .frame(maxWidth:.infinity,minHeight:44,alignment:.leading)
                        }.buttonStyle(.glass)
                            #if DEBUG && targetEnvironment(simulator)
                            .background {
                                if TimedSittingNativeSmoke.requested {
                                    NativeScrollableControlProbe {id,view in
                                        TimedSittingNativeSmoke.shared.observe(.confirm,id:id,view:view,offer:offered) {
                                            confirmTimedSitting(offered)
                                        }
                                    }.allowsHitTesting(false).accessibilityHidden(true)
                                }
                            }
                            #endif
                    }.font(.subheadline.weight(.medium))
                } else {
                    Button {_=askTimedSitting(offered)} label: {
                        Label("继续听声 · 不定时散坐",systemImage:"window.vertical.closed")
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth:.infinity,minHeight:44,alignment:.leading)
                    }.buttonStyle(.plain).foregroundStyle(scene.accent)
                        .accessibilityHint("先确认是否取消本次停声安排，不会自动停止环境音")
                        #if DEBUG && targetEnvironment(simulator)
                        .background {
                            if TimedSittingNativeSmoke.requested {
                                NativeScrollableControlProbe {id,view in
                                    TimedSittingNativeSmoke.shared.observe(.ask,id:id,view:view,offer:offered) {
                                        askTimedSitting(offered)
                                    }
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        #endif
                }
            }
        }
        .onChange(of:offered) {_,current in
            if let confirmation=timedSittingConfirmation,confirmation != current {revokeTimedSittingConfirmation()}
        }
        .onDisappear {
            if timedSittingConfirmation != nil {revokeTimedSittingConfirmation()}
        }
    }

    private var untimedAppointmentRequest:UntimedSleepAppointmentRequest? {
        guard untimedRestActive,!untimedBlackRequested,!untimedBlackActive,chrome,!nightDetails,
              !quiet,!still,!curtainVisible,!closedEyes,!lightsOut,!presetLibrary,!mixerLibrary,
              masterVolumeRequest==nil,coverIsPresented,lightsOutOwnerActive,untimedRestPhase == .active,
              let owner=directStartOwner.currentOrdinaryPortrait() else {return nil}
        let displayed=SleepRoutine.clampedMinutes(minutes),playback=sound.playbackControlIntent
        guard displayed==SleepControlActions.actualPreparedMinutes,playback.action == .stop,!playback.includesSchedule,
              let audio=sound.untimedAppointmentAudioSnapshot(visual:scene,minutes:displayed) else {return nil}
        return UntimedSleepAppointmentRequest(owner:owner.0,cover:owner.1,
            preparation:SleepDisplayedPreparation(revision:sound.sleepScheduleRevision,minutes:displayed),
            scene:scene,audio:audio,playback:playback,sourceSummary:sound.sourcePresentation(visual:scene).summary)
    }

    @discardableResult private func appointUntimedSleep(_ displayed:UntimedSleepAppointmentRequest)->Bool {
        let defaults=UserDefaults.standard
        let actualScene=AmbientScene(rawValue:defaults.string(forKey:"scene.v1") ?? AmbientScene.rain.rawValue) ?? .rain
        guard let owner=directStartOwner.currentOrdinaryPortrait(),owner.0==displayed.owner,owner.1==displayed.cover,
              actualScene==displayed.scene,!defaults.bool(forKey:"sleep.quietWindow"),
              untimedAppointmentRequest==displayed,sound.playbackControlIntent==displayed.playback,
              let draft=displayed.preparation.relativeDraft(currentRevision:sound.sleepScheduleRevision,
                  currentMinutes:SleepControlActions.actualPreparedMinutes,timer:sound.sleepTimer),
              sound.appointPlayingUntimedSleep(draft,visual:displayed.scene,expected:displayed.audio) else {return false}
        // This one explicit action starts only the existing sound's real
        // stop schedule. Keep the window and suppress its numeric readout
        // through the original close-eye action; fallback is the real normal
        // timed screen and its safe Stop, never an attempted rollback.
        restoreUntimedRest()
        _=requestClosedEyes()
        return true
    }

    private func untimedAppointmentButton(_ displayed:UntimedSleepAppointmentRequest)->some View {
        Button {_=appointUntimedSleep(displayed)} label: {
            VStack(spacing:3) {
                Label("\(displayed.preparation.minutes) 分钟后停声 · 留在窗边",systemImage:"moon.zzz")
                    .font(.subheadline.weight(.medium))
                Text(displayed.sourceSummary).font(.caption2).foregroundStyle(.secondary)
            }.multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
                .padding(.horizontal,12).frame(minWidth:44,minHeight:44)
        }.buttonStyle(.glass).tint(scene.accent)
            .accessibilityHint("只为正在播放的环境音预约停声，保留窗景，不启动新的声音；不影响专注和 Apple Music")
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if UntimedSleepAppointmentNativeSmoke.requested {
                    NativeControlMountProbe {id,view in
                        UntimedSleepAppointmentNativeSmoke.shared.observe(id:id,view:view,part:.entry,request:displayed) {
                            appointUntimedSleep(displayed)
                        }
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
    }

    private var untimedBlackAvailable:Bool {
        SleepUntimedRestPolicy.mayDarken(timer:sound.sleepTimer,awaitingResume:sound.isAwaitingResume,
            ownerActive:coverIsPresented && lightsOutOwnerActive && untimedRestPhase == .active,
            sitting:untimedRestActive,completed:sound.sleepCompletedAt != nil)
    }
    private var untimedBlackActive:Bool {untimedBlackRequested && untimedBlackAvailable}

    @discardableResult private func changeUntimedBlack(displayed:Bool,playback:AmbientPlaybackControlIntent,
                                                       scene displayedScene:AmbientScene)->Bool {
        guard untimedBlackAvailable,scene==displayedScene,untimedBlackRequested==displayed,
              !playback.includesSchedule,playback==sound.playbackControlIntent else {return false}
        untimedBlackRequested.toggle()
        return true
    }
    @discardableResult private func performUntimedPlayback(_ intent:AmbientPlaybackControlIntent,scene displayedScene:AmbientScene)->Bool {
        guard untimedRestActive,lightsOutOwnerActive,scene==displayedScene,!intent.includesSchedule else {return false}
        return sound.performPlaybackControl(intent,scene:displayedScene)
    }
    private var lightsOutIntent:SleepPureStopIntent? {
        guard !lightsOut,let intent=sound.pureStopIntent,
              SleepLightsOutPolicy.canEnter(timer:sound.sleepTimer,at:.now,hasStopAction:true,
                ownerActive:lightsOutOwnerActive,
                blocked:curtainVisible || presetLibrary || mixerLibrary || masterVolumeRequest != nil) else {return nil}
        return intent
    }
    @discardableResult private func requestLightsOut(_ displayed:SleepPureStopIntent)->Bool {
        guard lightsOutIntent==displayed else {return false}
        sound.invalidateStereoBalance()
        lightsOut=true
        return true
    }
    private func restoreLightsOut() {
        guard lightsOut,!curtainVisible,lightsOutOwnerActive else {return}
        // Preserve the prior ordinary/pure/closed-eye layout and every
        // manual/automatic window preference. Never request playback.
        lightsOut=false
    }
    @ViewBuilder private var lightsOutMenuAction:some View {
        if let intent=lightsOutIntent {
            Button("今夜熄灯 · 暂时黑屏",systemImage:"moon.fill") {_=requestLightsOut(intent)}
                .accessibilityHint("隐藏背景与倒计时，保留声音、真实停声时刻和音乐摘要")
        }
    }
    private var blackoutAppointment:SleepBlackoutAppointment? {
        // Only the ordinary, explicitly selected timed blackout. The actual
        // held/safety notice, closed-eye choice and natural curtain take priority.
        guard case .playing = sound.outputPresentation,
              sound.sleepCompletedAt==nil,!untimedRestRequested,!untimedBlackRequested,
              !presetLibrary,!mixerLibrary,masterVolumeRequest==nil,
              let stop=sound.pureStopIntent else {return nil}
        return SleepBlackoutAppointment(timer:sound.sleepTimer,revision:sound.sleepScheduleRevision,
            at:.now,lightsOut:lightsOut,closedEyes:closedEyes,curtainVisible:curtainVisible,
            ownerActive:coverIsPresented && lightsOutOwnerActive,playing:sound.isPlaying,
            hasScheduledStop:stop.includesSchedule)
    }

    private var closedEyesAudioNotice:SleepClosedEyesAudioNotice? {
        SleepClosedEyesAudioNotice.resolve(closedEyes:closedEyes || lightsOut,curtainVisible:curtainVisible,
                                          output:sound.outputPresentation)
    }
    private func dismissCompletionCurtain() {
        // This is the user's explicit restoration after a real completion.
        closedEyes=false;lightsOut=false;untimedRestRequested=false;untimedBlackRequested=false
        sound.dismissSleepCurtain()
    }
    var body:some View {
        GeometryReader {geometry in
            let size=geometry.size
            let short=size.height<510
            let horizontal=size.width>size.height*1.15
            let snowRoom=SnowBedroomPolicy.composition(width:Double(size.width),height:Double(size.height),
                accessibility:dynamicType.isAccessibilitySize,
                enabled:SnowBedroomPolicy.enabled(sceneKey:scene.rawValue,sleep:true,selected:snowBedroom,quiet:quiet))
            let i=geometry.safeAreaInsets
            let full=CGSize(width:size.width+i.leading+i.trailing,height:size.height+i.top+i.bottom)
            let sleeper=nightSleeperRequested && nightSleeperAvailable ?
                SleepNightSleeperPolicy.layout(width:Double(full.width),height:Double(full.height),
                    top:Double(i.top),bottom:Double(i.bottom),leading:Double(i.leading),trailing:Double(i.trailing)):nil
            let room=sleeper?.composition ?? snowRoom
            let roomOpening=sleeper?.opening ?? SnowBedroomPolicy.aperture(width:Double(full.width),height:Double(full.height),composition:room)
            let roomBottom=roomOpening.map {
                geometry.frame(in:.global).minY-geometry.safeAreaInsets.top+CGFloat($0.y+$0.height)+min(18,CGFloat($0.width)*0.05)
            }
            // Short landscape uses the same absolute opening plus safe
            // insets as the actual bedroom surface. A fixed percentage of
            // the inner content cannot ensure separation on asymmetric
            // safe-area/window geometry.
            let roomRight=roomOpening.map {
                geometry.frame(in:.global).minX-geometry.safeAreaInsets.leading+CGFloat($0.x+$0.width)
            }
            ZStack {
                if !untimedBlackActive && SleepLightsOutPolicy.showsScene(lightsOut:lightsOut,curtainVisible:curtainVisible) {
                    SleepBedroomBackdrop(scene:scene,animate:sound.sleepCompletedAt == nil,quiet:quiet,still:still,
                                         composition:room,halfCurtain:halfCurtainActive,nightSleeper:sleeper)
                        .transition(.identity)
                        #if DEBUG && targetEnvironment(simulator)
                        .modifier(ClosedEyesVisualMount(part:.scene))
                        #endif
                    if !quiet {
                        WindowlineSceneScrim(sleeping:true)
                        SleepDimmingLayer(sound:sound,bedroomSillComposition:
                            SnowBedroomPolicy.enabled(sceneKey:scene.rawValue,sleep:true,selected:snowBedroom,quiet:quiet)
                                && !still ? room:nil,finalDimPreview:finalDimPreviewVisual)
                    }
                } else if untimedBlackActive && !curtainVisible {
                    Color.black.ignoresSafeArea().transition(.identity).accessibilityHidden(true)
                        #if DEBUG && targetEnvironment(simulator)
                        .modifier(ClosedEyesVisualMount(part:.untimedBlack))
                        #endif
                } else if lightsOut && !curtainVisible {
                    Color.black.ignoresSafeArea().transition(.identity).accessibilityHidden(true)
                        #if DEBUG && targetEnvironment(simulator)
                        .modifier(ClosedEyesVisualMount(part:.lightsOut))
                        #endif
                }
                // Keep the presenter owner alive, rather than dismiss an
                // explicitly opened MusicKit panel or pending authorization.
                // Its ordinary visible content is independently unmounted.
                VStack(spacing:short ? 5:10) {
                    if !curtainVisible {
                        sleepToolbar
                        if !untimedRestActive && SleepLightsOutPolicy.showsReadout(lightsOut:lightsOut,closedEyes:closedEyes,curtainVisible:curtainVisible) {
                            sleepContent(size:size,wideAndShort:horizontal && short,room:room,roomBottom:roomBottom,roomRight:roomRight)
                                .frame(maxWidth:.infinity,maxHeight:.infinity)
                                .transition(.identity)
                                #if DEBUG && targetEnvironment(simulator)
                                .modifier(WindDownVisualMount(part:.readout))
                                .background {
                                    if ProcessInfo.processInfo.arguments.contains("--preview-wind-down"),sound.sleepTimer.isActive {
                                        Color.clear.allowsHitTesting(false).accessibilityHidden(true)
                                            .onAppear {windDownActiveReadoutMounted=true}
                                            .onDisappear {windDownActiveReadoutMounted=false}
                                    }
                                }
                                #endif
                        } else {
                            // No clock, orbit, TimelineView or dock behind this
                            // empty surface. The actual scene has its own policy.
                            Spacer(minLength:0).accessibilityHidden(true)
                            if !horizontal,let appointment=untimedAppointmentRequest {
                                untimedAppointmentButton(appointment).frame(maxWidth:500)
                            }
                        }
                    }
                    NowPlayingBar(immersive:true,quiet:quiet || lightsOut || untimedBlackActive,summaryOnly:!chrome || closedEyes || lightsOut || untimedRestActive,showsBar:!curtainVisible)
                        .frame(maxWidth:curtainVisible ? 0:500)
                        #if DEBUG && targetEnvironment(simulator)
                        .modifier(ClosedEyesVisualMount(part:.musicOwner))
                        #endif
                }.padding(.horizontal,curtainVisible ? 0:(short ? 12:18))
                    .padding(.vertical,curtainVisible ? 0:(short ? 4:11))
                    .frame(maxWidth:curtainVisible ? 0:1100,maxHeight:curtainVisible ? 0:.infinity)
                if curtainVisible {
                    // No ordinary renderer/readout/artwork sits under this
                    // button. The original full-screen owner and any native
                    // sheet that the user already opened retain their state.
                    SleepCompletionCurtain(receipt:sound.currentSleepStopReceipt,currentReceipt:{
                        guard curtainVisible,coverIsPresented,lightsOutOwnerActive,untimedRestPhase == .active,
                              !presetLibrary,!mixerLibrary,masterVolumeRequest==nil else {return nil}
                        return sound.currentSleepStopReceipt
                    },dismiss:{dismissCompletionCurtain()})
                        .transition(.identity)
                        .onAppear {
                            #if DEBUG && targetEnvironment(simulator)
                            if ProcessInfo.processInfo.arguments.contains("--preview-wind-down") {
                                windDownCurtainMounted=true
                                Logger(subsystem:"com.focushaven.study",category:"WindDownSmoke").notice("sleep curtain appeared")
                                if let original=windDownOriginalDeadline,sound.sleepCompletedAt==original,
                                   sound.previewWindDownCompleted(deadline:original) {
                                    _=WindDownCaptureBridge()?.publish("event-curtain-appeared")
                                }
                            }
                            #endif
                        }
                        .onDisappear {
                            #if DEBUG && targetEnvironment(simulator)
                            windDownCurtainMounted=false
                            #endif
                        }
                }
            }
        }
            .background {
                SleepDirectStartOwnerProbe(owner:directStartOwner).allowsHitTesting(false).accessibilityHidden(true)
            }
            #if DEBUG && targetEnvironment(simulator)
            .background {finalDimAuthorizationProbe}
            .background {
                if ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") {
                    NativeControlMountProbe(minimum:1) {id,view in
                        SleepBreathingNativeSmoke.shared.stage(id:id,breathing:breathing,economy:economy,view:view)
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
            .statusBarHidden(true)
            // Do not retain the removed media trees through an animated
            // transition. Other ordinary controls keep existing animations.
            .animation(nil,value:curtainVisible)
            .animation(nil,value:closedEyes)
            .animation(nil,value:lightsOut)
            .animation(nil,value:untimedRestActive)
            .animation(nil,value:untimedBlackActive)
            .animation(nil,value:halfCurtainRequested)
            .animation(nil,value:nightSleeperRequested)
            .onChange(of:nightSleeperAvailable) {_,available in
                // Temporary rotations/expanded controls may fall back to
                // ordinary layout. No stale menu survives the change.
                if !available {nightSleeperGeneration=UUID()}
            }
            .onChange(of:sceneKey) {_,_ in revokeNightSleeper()}
            .onChange(of:quiet || still || closedEyes || lightsOut || curtainVisible || untimedRestRequested) {_,blocked in
                if blocked {revokeNightSleeper()}
            }
            .onChange(of:directStartOwner.token) {_,_ in revokeNightSleeper()}
            .onChange(of:finalDimPreviewCandidate) {_,_ in
                // Even if no preview is active, previously displayed actions
                // must never revive after an ABA change to the preparation.
                revokeFinalDimPreview()
            }
            .onReceive(NotificationCenter.default.publisher(for:UIApplication.willResignActiveNotification)) {_ in
                revokeNightSleeper();revokeFinalDimPreview()
            }
            .onDisappear {revokeNightSleeper();revokeFinalDimPreview()}
            .onChange(of:halfCurtainAvailable) {_,available in
                if !available {halfCurtainRequested=false}
            }
            .onChange(of:untimedRestPhase) {_,phase in
                if phase != .active {halfCurtainRequested=false;untimedBlackRequested=false}
            }
            .onChange(of:untimedRestWorkspace) {_,workspace in
                if workspace != FocusWorkspaceMode.sleep.rawValue {halfCurtainRequested=false;untimedBlackRequested=false}
            }
            .onDisappear {halfCurtainRequested=false;untimedBlackRequested=false}
            .onReceive(NotificationCenter.default.publisher(for:UIWindow.didBecomeHiddenNotification)) {note in
                if (halfCurtainRequested || untimedBlackRequested),let window=note.object as? UIWindow,
                   window.rootViewController?.presentedViewController?.viewIfLoaded?.window===window {
                    halfCurtainRequested=false;untimedBlackRequested=false
                }
            }
            .onReceive(NotificationCenter.default.publisher(for:UIWindow.didResignKeyNotification)) {note in
                if (halfCurtainRequested || untimedBlackRequested),let window=note.object as? UIWindow,
                   window.rootViewController?.presentedViewController?.viewIfLoaded?.window===window {
                    halfCurtainRequested=false;untimedBlackRequested=false
                }
            }
            .onChange(of:untimedRestAvailable) {_,available in
                if !available {untimedRestRequested=false;untimedBlackRequested=false}
            }
            .onChange(of:untimedBlackAvailable) {_,available in
                if !available {untimedBlackRequested=false}
            }
            .onChange(of:sceneKey) {_,_ in untimedBlackRequested=false}
            .onChange(of:coverIsPresented) {_,presented in
                if !presented {untimedRestRequested=false;halfCurtainRequested=false;untimedBlackRequested=false}
            }
            #if DEBUG && targetEnvironment(simulator)
            .task {await runWindDownCapture()}
            .task {await runPureSleepCapture()}
            .task {await runSnowSillCapture()}
            .task {await runNightSleeperCapture()}
            #endif
            .sheet(item:$idleGalleryRequest) {request in
                SceneGalleryPicker(selected:request.scene,online:false,hasLocal:false,hasBilibili:false,
                    motion:false,quiet:.constant(false),still:.constant(false),select:{_ in},
                    offlineRain:{},highQualityRain:{},localRain:{},bilibiliRain:{},
                    sleepIdleUse:{wanted in useIdleGallery(request,scene:wanted)},
                    sleepPreservedSource:request.activeSound.flatMap{AmbientScene(rawValue:$0.visual.intent.sourceKey)?.title})
                    .background {
                        SleepIdleGalleryOwnerProbe(owner:idleGalleryOwner,id:request.id)
                            .frame(width:0,height:0).allowsHitTesting(false).accessibilityHidden(true)
                    }.presentationDetents([.large])
            }
            .onChange(of:idleGalleryInvalidation) {_,_ in revokeIdleGallery()}
            .onChange(of:activeGallerySound) {_,current in
                if let request=idleGalleryRequest,let active=request.activeSound,active != current {revokeIdleGallery()}
            }
            .onReceive(NotificationCenter.default.publisher(for:UIApplication.willResignActiveNotification)) {_ in revokeIdleGallery()}
            .onDisappear {revokeIdleGallery()}
            .sheet(isPresented:$presetLibrary) {
                ScenePresetSheet(presets:presets,sound:sound,scene:scene,workspace:.sleep)
            }
            .sheet(isPresented:$mixerLibrary) {AmbientMixSheet(sound:sound,scene:scene)}
            .sheet(item:$masterVolumeRequest,onDismiss:{
                #if DEBUG && targetEnvironment(simulator)
                previewMasterVolumeDismissed=true
                #endif
            }) {request in
                SleepMasterVolumeSheet(sound:sound,accent:scene.accent,request:request).id(request.id)
            }
            .onReceive(NotificationCenter.default.publisher(for:.NSProcessInfoPowerStateDidChange)) {_ in
                lowPower=ProcessInfo.processInfo.isLowPowerModeEnabled
            }
            .alert("环境音",isPresented:Binding(get:{sound.errorMessage != nil},set:{if !$0 {sound.errorMessage=nil}})) {
                Button("好",role:.cancel) {sound.errorMessage=nil}
            } message: {Text(sound.errorMessage ?? "")}
    }
    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func runNightSleeperCapture() async {
        let native=SleepNightSleeperSmoke.shared,visual=ClosedEyesVisualSmoke.shared,room=SnowBedroomSmoke.shared
        guard SleepNightSleeperSmoke.requested,let limit=native.limit,
              let bridge=PureControlsCaptureBridge(argument:"--sleep-preparation-token",directoryPrefix:"sleep-preparation-") else {return}
        let clock=ContinuousClock()
        @MainActor func within(_ predicate:()->Bool,line: Int = #line) async->Bool {
            let d=clock.now.duration(to:limit).components
            let seconds=Double(d.seconds)+Double(d.attoseconds)/1e18
            guard seconds>0 else {return false}
            var firstPending:ContinuousClock.Instant?
            var refreshed=false
            return await bridge.wait(seconds:seconds,condition:{
                guard clock.now<limit else {return false}
                if predicate() {return true}
                if firstPending==nil || (!refreshed && firstPending.map{clock.now >= $0.advanced(by:.seconds(3))}==true) {
                    bridge.diagnostic("sleeper-cover-pending","pending at source line \(line) requested=\(nightSleeperRequested) available=\(nightSleeperAvailable) offer=\(nightSleeperOffer != nil) stable=\(directStartOwner.stableWindow() != nil) published=\(directStartOwner.stableToken != nil) active=\(sound.sleepTimer.isActive) "+native.diagnostic+" "+room.captureDiagnostic(landscape:false))
                    if firstPending==nil {firstPending=clock.now} else {refreshed=true}
                }
                return false
            })
        }
        @MainActor func reject(_ stage:String) {
            bridge.diagnostic("sleeper-rejected","cover "+stage+" requested=\(nightSleeperRequested) available=\(nightSleeperAvailable) "+native.diagnostic+" "+room.captureDiagnostic(landscape:false))
        }
        let focus=focusSnapshot(),prepared=SleepControlActions.actualPreparedMinutes
        let before=sound.sleepTimer,beforeRevision=sound.sleepScheduleRevision,beforePlayback=sound.playbackControlIntent
        guard scene == .rain,!before.isActive,sound.previewSleepControlStopped(),focus.isRunning,
              let windowScene=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                    .first(where:{$0.activationState == .foregroundActive}),
              let window=windowScene.windows.first(where:{$0.isKeyWindow}),
              let cover=window.rootViewController?.presentedViewController,
              await within({nightSleeperAvailable && visual.single(.scene) != nil && visual.single(.musicOwner) != nil}),
              let sceneOwner=visual.single(.scene),let music=visual.single(.musicOwner) else {reject("original idle cover unavailable");return}
        @MainActor func unchangedVisual()->Bool {
            coverIsPresented && lightsOutOwnerActive && window.isKeyWindow &&
                window.rootViewController?.presentedViewController===cover &&
                focusSnapshot()==focus && SleepControlActions.actualPreparedMinutes==prepared &&
                scene == .rain && !quiet && !still && !closedEyes && !lightsOut && !nightDetails &&
                visual.single(.scene)==sceneOwner && visual.single(.musicOwner)==music
        }
        @MainActor func idle()->Bool {
            unchangedVisual() && sound.sleepTimer==before && sound.sleepScheduleRevision==beforeRevision &&
                sound.playbackControlIntent==beforePlayback && sound.previewSleepControlStopped() && visual.absent(.periodic)
        }
        @MainActor func mount(_ part:SleepNightSleeperSmoke.Part,displayed:Bool?=nil)->SleepNightSleeperSmoke.Mount? {
            native.mount(part,window:window,owner:cover,displayed:displayed)
        }
        @MainActor func aperture(landscape:Bool)->CGRect? {
            let i=window.safeAreaInsets
            guard let actual=SleepNightSleeperPolicy.layout(width:Double(window.bounds.width),height:Double(window.bounds.height),
                    top:Double(i.top),bottom:Double(i.bottom),leading:Double(i.left),trailing:Double(i.right)),
                  room.mountedOpening==actual.opening,room.mountedComposition==actual.composition,
                  room.layoutReady(landscape:landscape),nightSleeperRequested else {return nil}
            let a=actual.opening
            return CGRect(x:CGFloat(a.x),y:CGFloat(a.y),width:CGFloat(a.width),height:CGFloat(a.height))
        }
        @MainActor func portrait()->ObjectIdentifier? {
            guard windowScene.effectiveGeometry.interfaceOrientation.isPortrait,let a=aperture(landscape:false),
                  let clockUI=mount(.clock),clockUI.frame.minY>=a.maxY,
                  clockUI.frame.width>=80,clockUI.frame.height>=30 else {return nil}
            return native.portrait(window:window,owner:cover,opening:a)
        }
        guard await within({idle() && mount(.menu,displayed:false) != nil}),
              let menu=mount(.menu,displayed:false),menu.action(),
              await within({idle() && portrait() != nil && mount(.start) != nil}),
              !menu.action(),bridge.publish("sleeper-idle-selected"),
              let start=mount(.start),start.action(),
              await within({unchangedVisual() && sound.sleepTimer.isActive &&
                  sound.previewSleepControlAudio() != nil && visual.single(.periodic) != nil}),
              let cutoff=sound.sleepTimer.deadline,
              let audio=sound.previewSleepControlAudio(),
              sound.sleepTimer.duration==Double(prepared*60),!start.action() else {reject("actual idle selection or explicit original Start");return}
        let timer=sound.sleepTimer,revision=sound.sleepScheduleRevision,playback=sound.playbackControlIntent
        @MainActor func active()->Bool {
            unchangedVisual() && sound.sleepTimer==timer && sound.sleepScheduleRevision==revision &&
                sound.playbackControlIntent==playback && sound.previewSleepControlAudio()==audio &&
                cutoff>Date.now && visual.single(.periodic) != nil
        }
        @MainActor func controlsOutside(_ a:CGRect,landscape:Bool)->Bool {
            guard let stop=mount(.stop),let clockUI=mount(.clock),let seconds=clockUI.seconds,
                  abs(SleepRoutine.displaySeconds(timer.remaining(at:.now))-seconds)<=1 else {return false}
            return landscape ? (stop.frame.minX>=a.maxX && clockUI.frame.minX>=a.maxX):
                (stop.frame.minY>=a.maxY && clockUI.frame.minY>=a.maxY)
        }
        guard await within({active() && portrait() != nil && aperture(landscape:false).map{controlsOutside($0,landscape:false)}==true}),
              let photo=portrait(),bridge.publish("sleeper-portrait-ready"),
              await within({bridge.received("sleeper-portrait-captured")}),
              active(),portrait()==photo,aperture(landscape:false).map({controlsOutside($0,landscape:false)})==true,
              bridge.publish("sleeper-portrait-accepted") else {reject("actual active portrait capture");return}
        @MainActor func rotate(_ landscape:Bool) {
            for w in windowScene.windows {
                w.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
                w.rootViewController?.presentedViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            }
            windowScene.requestGeometryUpdate(.iOS(interfaceOrientations:landscape ? .landscape:.portrait)) {_ in}
        }
        @MainActor func landscape()->ObjectIdentifier? {
            guard active(),windowScene.effectiveGeometry.interfaceOrientation.isLandscape,
                  let a=aperture(landscape:true),controlsOutside(a,landscape:true) else {return nil}
            return native.landscape(window:window,owner:cover,opening:a)
        }
        rotate(true)
        guard await within({landscape() != nil}),let player=landscape(),let position=native.videoPosition,
              await within({landscape()==player && native.videoPosition.map{abs($0-position)>0.06}==true}),
              bridge.publish("sleeper-landscape-verified") else {reject("actual source-shaped landscape decoder");return}
        rotate(false)
        guard await within({active() && portrait() != nil && native.videoReleased}),
              bridge.publish("sleeper-portrait-returned"),
              await within({active() && mount(.menu,displayed:true) != nil}),
              let restore=mount(.menu,displayed:true),restore.action(),
              await within({active() && !nightSleeperRequested && room.mountedOpening==nil && native.videoReleased}),
              !restore.action(),let stop=mount(.stop),stop.action(),
              await within({unchangedVisual() && sound.previewSleepControlStopped() &&
                  !sound.sleepTimer.isActive && visual.absent(.periodic)}),!stop.action(),
              bridge.publish("sleeper-restored") else {reject("actual visual restoration and explicit original Stop");return}
    }

    /// The fixture changes only when the host confirms a verified capture.
    /// Time and audio still finish naturally on the existing SleepTimer.
    @MainActor private func runSnowSillCapture() async {
        guard SnowSillDimSmoke.requested,
              let bridge=PureControlsCaptureBridge(argument:"--snow-sill-token",directoryPrefix:"snow-sill-") else {return}
        let category="SnowSillSmoke",media=SnowBedroomSmoke.shared,shade=SnowSillDimSmoke.shared
        let defaults=UserDefaults.standard,keys=["sleep.autoDim","sleep.dimFinal","sleep.dimLead"]
        let saved=keys.map{defaults.object(forKey:$0)}
        let bedroomBefore=snowBedroom,stillBefore=still,quietBefore=manualQuiet
        defer {
            for (key,value) in zip(keys,saved) {
                if let value {defaults.set(value,forKey:key)} else {defaults.removeObject(forKey:key)}
            }
            snowBedroom=bedroomBefore;still=stillBefore;manualQuiet=quietBefore
        }
        defaults.set(false,forKey:"sleep.autoDim")
        defaults.set(0.78,forKey:"sleep.dimFinal");defaults.set(5,forKey:"sleep.dimLead")
        snowBedroom=false;still=false;manualQuiet=false
        guard await bridge.wait(seconds:35,condition:{
                  focusSnapshot().isRunning && media.plainReady && lightsOutOwnerActive && coverIsPresented
              }),scene == .snow,!economy,!reduceMotion,!curtainVisible,!closedEyes,!lightsOut,
              !sound.sleepTimer.isActive,sound.previewSleepControlStopped(),
              media.rememberOriginal(),sound.prepareMixerPreview(scene:.snow) else {
            bridge.fail("actual independent snow source or original focus missing",category:category);return
        }
        let originalFocus=focusSnapshot()
        sound.volume=0.36;sound.blendFraction=0.35
        snowBedroom=true
        guard sound.startSleepTimer(relative:SleepRelativeStartDraft(revision:sound.sleepScheduleRevision,minutes:3),scene:scene),
              let cutoff=sound.sleepTimer.deadline,
              await bridge.wait(seconds:20,condition:{media.framedReady && sound.previewSleepControlAudio() != nil}),
              let audio=sound.previewSleepControlAudio(),
              let music=ClosedEyesVisualSmoke.shared.single(.musicOwner) else {
            bridge.fail("actual new framed snow or real 3-minute dual playback missing",category:category);return
        }
        let timer=sound.sleepTimer,revision=sound.sleepScheduleRevision,playback=sound.playbackControlIntent
        let configuredBase=dim,originalVolume=sound.volume,originalBlend=sound.blendFraction
        let originalScene=sceneKey,originalPrimary=sound.overrideScene,originalLayer=sound.layerScene
        @MainActor func unchanged()->Bool {
            focusSnapshot()==originalFocus && sound.sleepTimer==timer && sound.sleepTimer.deadline==cutoff &&
                sound.sleepScheduleRevision==revision && sound.playbackControlIntent==playback && sound.previewSleepControlAudio()==audio &&
                sound.volume==originalVolume && sound.blendFraction==originalBlend && sound.overrideScene==originalPrimary &&
                sound.layerScene==originalLayer && sceneKey==originalScene && dim==configuredBase &&
                snowBedroom && !manualQuiet && !still && !curtainVisible && !closedEyes && !lightsOut &&
                lightsOutOwnerActive && coverIsPresented && media.framedReady &&
                ClosedEyesVisualSmoke.shared.single(.musicOwner)==music
        }
        @MainActor func matches(_ enabled:Bool)->Bool {
            guard unchanged(),defaults.bool(forKey:"sleep.autoDim")==enabled,
                  let viewport=media.mountedViewportFrame,let opening=media.mountedOpening,
                  let composition=media.mountedComposition,composition == .windowAbove else {return false}
            return shade.sample(viewport:viewport,opening:opening,composition:composition,enabled:enabled,base:configuredBase,final:0.78)
        }
        guard await bridge.wait(seconds:20,condition:{matches(false)}),
              bridge.publish("sill-clear-ready"),
              await bridge.wait(seconds:60,condition:{bridge.received("sill-clear-captured")}),
              matches(false),bridge.publish("sill-clear-accepted") else {
            bridge.fail("actual original steady global dim or clear sill rejected: "+shade.diagnostic,category:category);return
        }
        // Use the actual existing auto-dim configuration. Same absolute
        // timer and current source; no advancing clock or replacement video.
        defaults.set(true,forKey:"sleep.autoDim")
        guard await bridge.wait(seconds:20,condition:{matches(true)}),
              bridge.publish("sill-dim-ready"),
              await bridge.wait(seconds:60,condition:{bridge.received("sill-dim-captured")}),
              matches(true),bridge.publish("sill-dim-accepted") else {
            bridge.fail("actual existing dim sample, same source or exact sill region rejected: "+shade.diagnostic,category:category);return
        }
        defaults.set(false,forKey:"sleep.autoDim")
        guard await bridge.wait(seconds:20,condition:{matches(false)}),
              bridge.publish("sill-restored"),
              let stop=sound.pureStopIntent,stop.includesSchedule,sound.performPureStop(stop),
              await bridge.wait(seconds:20,condition:{sound.previewSleepControlStopped() && !sound.sleepTimer.isActive}),
              focusSnapshot()==originalFocus,sceneKey==originalScene,
              ClosedEyesVisualSmoke.shared.single(.musicOwner)==music,
              bridge.publish("sill-complete") else {
            bridge.fail("actual original global dim restoration or explicit real stop rejected: "+shade.diagnostic,category:category);return
        }
    }

    @MainActor private func runWindDownCapture() async {
        guard ProcessInfo.processInfo.arguments.contains("--preview-wind-down"),
              let bridge=WindDownCaptureBridge() else {return}
        let log=Logger(subsystem:"com.focushaven.study",category:"WindDownSmoke")
        guard bridge.publish("ready"),
              await bridge.wait(seconds:90,condition:{bridge.received("start")}) else {
            bridge.fail("harness start missing");return
        }
        blankOnComplete=true
        guard let deadline=sound.previewWindDown(scene:scene) else {
            bridge.fail("real start or original Play rejection missing");return
        }
        windDownOriginalDeadline=deadline
        let oldStop=sound.playbackControlIntent
        let visualProbe=WindDownVisualSmoke.shared
        let originalFocus=focusSnapshot(),originalScene=sceneKey,originalManualQuiet=manualQuiet,originalStill=still,originalBedroom=snowBedroom
        let originalChrome=chrome,originalNightDetails=nightDetails,originalVolume=sound.volume,originalBlend=sound.blendFraction
        let originalPrimary=sound.overrideScene,originalLayer=sound.layerScene,originalFade=sound.sleepFadeSeconds
        @MainActor func unchangedPresentation()->Bool {
            focusSnapshot()==originalFocus && sceneKey==originalScene && manualQuiet==originalManualQuiet &&
                still==originalStill && snowBedroom==originalBedroom && chrome==originalChrome && nightDetails==originalNightDetails &&
                sound.volume==originalVolume && sound.blendFraction==originalBlend && sound.overrideScene==originalPrimary &&
                sound.layerScene==originalLayer && sound.sleepFadeSeconds==originalFade && blankOnComplete
        }
        guard oldStop.action == .stop,
              await bridge.wait(seconds:15,condition:{
                  windDownActiveReadoutMounted && visualProbe.ordinaryMounted && visualProbe.musicOwner != nil &&
                      unchangedPresentation() && sound.previewWindDownActive(deadline:deadline)
              }),let originalMusicOwner=visualProbe.musicOwner,bridge.publish("ordinary-mounted"),
              bridge.publish("active-ready"),
              await bridge.wait(seconds:65,condition:{bridge.received("active-ack")}),
              windDownActiveReadoutMounted,visualProbe.ordinaryMounted,visualProbe.musicOwner==originalMusicOwner,unchangedPresentation(),
              sound.previewWindDownActive(deadline:deadline),!curtainVisible else {
            bridge.fail("active capture not acknowledged before real deadline");return
        }
        log.notice("active screenshot acknowledged while both players and original deadline active")
        guard bridge.publish("event-active-acknowledged"),bridge.publish("active-accepted"),
              await bridge.wait(seconds:90,condition:{
                  curtainVisible && windDownCurtainMounted && !windDownActiveReadoutMounted &&
                      visualProbe.ordinaryRemoved && visualProbe.musicOwner==originalMusicOwner &&
                      unchangedPresentation() && sound.previewWindDownCompleted(deadline:deadline)
              }),bridge.publish("ordinary-unmounted") else {
            bridge.fail("real deadline, curtain or ordinary render subtree removal missing");return
        }
        let oldDismissedAt=sound.dismissedSleepCurtainAt
        let oldNightWindow=sound.isSleepNightWindowVisible
        // The previously offered Stop now runs through the production handler
        // against the naturally completed night. It must not restart playback
        // or erase either the cutoff receipt or the mounted completion curtain.
        guard !SleepControlActions.stopNow(sound,intent:oldStop),
              sound.previewWindDownCompleted(deadline:deadline),
              sound.dismissedSleepCurtainAt==oldDismissedAt,
              sound.isSleepNightWindowVisible==oldNightWindow,
              curtainVisible,windDownCurtainMounted,visualProbe.ordinaryRemoved,visualProbe.musicOwner==originalMusicOwner,
              unchangedPresentation(),bridge.publish("curtain-ready") else {
            bridge.fail("old Stop changed completed night or curtain");return
        }
        log.notice("old Stop rejected after actual cutoff without restarting audio or clearing curtain")
        guard bridge.publish("event-old-stop-rejected"),
              await bridge.wait(seconds:120,condition:{bridge.received("curtain-ack")}),
              curtainVisible,windDownCurtainMounted,visualProbe.ordinaryRemoved,visualProbe.musicOwner==originalMusicOwner,
              unchangedPresentation(),sound.previewWindDownCompleted(deadline:deadline) else {
            // A bounded failed fixture can still be dismissed, never accepted.
            bridge.fail("curtain capture not acknowledged in real completed state")
            if curtainVisible {sound.dismissSleepCurtain()}
            return
        }
        log.notice("curtain screenshot acknowledged while original deadline completed")
        guard bridge.publish("event-curtain-acknowledged") else {bridge.fail("curtain event receipt missing");return}
        sound.dismissSleepCurtain()
        guard await bridge.wait(seconds:30,condition:{
            !curtainVisible && !windDownCurtainMounted && visualProbe.ordinaryMounted &&
                visualProbe.musicOwner==originalMusicOwner && unchangedPresentation() &&
                sound.dismissedSleepCurtainAt == deadline && sound.previewWindDownCompleted(deadline:deadline)
        }),bridge.publish("ordinary-restored"),bridge.publish("dismissed-ready") else {
            bridge.fail("real curtain dismissal missing");return
        }
        log.notice("sleep curtain dismissed")
        guard bridge.publish("event-curtain-dismissed"),
              await bridge.wait(seconds:120,condition:{bridge.received("dismissed-ack")}),
              !curtainVisible,visualProbe.ordinaryMounted,visualProbe.musicOwner==originalMusicOwner,
              unchangedPresentation(),sound.dismissedSleepCurtainAt == deadline,
              sound.previewWindDownCompleted(deadline:deadline) else {
            bridge.fail("restored screen capture not acknowledged");return
        }
        log.notice("dismissed screenshot acknowledged with completed timer and stopped players")
        guard bridge.publish("event-dismissed-acknowledged") else {bridge.fail("dismissed event receipt missing");return}
        // AFTER all original real three-phase captures and assertions, a
        // separate real one-minute night checks the closed-eye expiry.
        guard await verifyClosedEyesNaturalExpiry(bridge:bridge,previousDeadline:deadline,
                                                  originalFocus:originalFocus,originalMusicOwner:originalMusicOwner) else {return}
        guard await verifyLightsOutNaturalExpiry(bridge:bridge,originalFocus:originalFocus,originalMusicOwner:originalMusicOwner) else {return}
        guard bridge.publish("complete"),
              await bridge.wait(seconds:120,condition:{bridge.received("stop-receipt-start")}) else {
            bridge.fail("old complete archive or new receipt start missing");return
        }
        await verifyQuietStopReceipt(bridge:bridge,originalFocus:originalFocus,originalMusicOwner:originalMusicOwner)
        guard bridge.received("stop-receipt-complete"),
              await bridge.wait(seconds:120,condition:{bridge.received("direct-closed-start")}) else {return}
        await verifyDirectClosedStart(bridge:bridge,originalFocus:originalFocus,originalMusicOwner:originalMusicOwner)
    }

    /// Separate, actual user command after all old wind-down and quiet
    /// receipt evidence is archived. Its own photo and clocks stay genuine.
    @MainActor private func verifyDirectClosedStart(bridge:WindDownCaptureBridge,originalFocus:FocusSession,
                                                     originalMusicOwner:UUID) async {
        let native=SleepDirectClosedStartSmoke.shared,visual=ClosedEyesVisualSmoke.shared
        var finalDimLimit:ContinuousClock.Instant?
        let oldStill=still,oldMinutes=SleepControlActions.actualPreparedMinutes
        let oldScene=sceneKey,oldQuiet=manualQuiet,oldBedroom=snowBedroom,oldChrome=chrome,oldDetails=nightDetails
        let oldVolume=sound.volume,oldBlend=sound.blendFraction,oldSource=sound.overrideScene,oldLayer=sound.layerScene
        let oldFade=sound.sleepFadeSeconds,oldLead=sound.sleepNightWindowMinutes,oldDim=dim,oldBreathing=breathing
        let oldTimer=sound.sleepTimer,oldRevision=sound.sleepScheduleRevision,oldPlayback=sound.playbackControlIntent
        guard let completion=sound.sleepCompletedAt,sound.dismissedSleepCurtainAt==completion,
              sound.previewWindDownCompleted(deadline:completion),sound.permitsDirectClosedSleepStart,
              sound.currentSleepStopReceipt==nil,!quiet,!closedEyes,!lightsOut,!untimedRestRequested,!curtainVisible,
              chrome,!nightDetails,coverIsPresented,lightsOutOwnerActive,
              let window=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                .filter({$0.activationState == .foregroundActive}).flatMap({$0.windows})
                .first(where:{$0.isKeyWindow && !$0.isHidden}),
              let cover=window.rootViewController?.presentedViewController else {
            bridge.fail("actual direct night initial idle owner or archived receipt unavailable");return
        }
        // Actual isolated simulator inputs, only after the original archive.
        // Keep one existing static licensed photo and a long real duration
        // so screenshot transfer never requires changing its actual cutoff.
        still=true;minutes=30
        defer {still=oldStill;minutes=oldMinutes}
        @MainActor func unchanged(_ prepared:Int)->Bool {
            focusSnapshot()==originalFocus && sceneKey==oldScene && manualQuiet==oldQuiet &&
                still && snowBedroom==oldBedroom && chrome==oldChrome && nightDetails==oldDetails &&
                SleepControlActions.actualPreparedMinutes==prepared && dim==oldDim && breathing==oldBreathing &&
                sound.volume==oldVolume && sound.blendFraction==oldBlend && sound.overrideScene==oldSource &&
                sound.layerScene==oldLayer && sound.sleepFadeSeconds==oldFade && sound.sleepNightWindowMinutes==oldLead &&
                blankOnComplete && WindDownVisualSmoke.shared.musicOwner==originalMusicOwner &&
                coverIsPresented && lightsOutOwnerActive && window.rootViewController?.presentedViewController===cover &&
                cover.viewIfLoaded?.window===window
        }
        @MainActor func idle(_ prepared:Int)->Bool {
            unchanged(prepared) && sound.sleepTimer==oldTimer && sound.sleepScheduleRevision==oldRevision &&
                sound.playbackControlIntent==oldPlayback && sound.previewWindDownCompleted(deadline:completion) &&
                sound.permitsDirectClosedSleepStart && !closedEyes && !lightsOut && !curtainVisible &&
                visual.single(.clock) != nil && visual.absent(.periodic) && previewSleepDockMounted
        }
        guard await bridge.wait(seconds:30,condition:{
                  idle(30) && native.currentStart(window:window,minutes:30) != nil &&
                      native.photograph(window:window,scene:scene) != nil && visual.single(.scene) != nil
              }),let obsolete=native.currentStart(window:window,minutes:30) else {
            bridge.fail("actual native idle duration menu or existing static photo unavailable");return
        }
        minutes=45
        guard await bridge.wait(seconds:20,condition:{idle(45) && native.currentStart(window:window,minutes:45) != nil}),
              !obsolete.1(),idle(45),bridge.publish("direct-closed-old-duration-rejected") else {
            bridge.fail("actual obsolete displayed preparation started a night or changed original state");return
        }
        minutes=30
        guard await bridge.wait(seconds:20,condition:{idle(30) && native.currentStart(window:window,minutes:30) != nil}),
              let selected=native.currentStart(window:window,minutes:30),
              let photo=native.photograph(window:window,scene:scene),let sceneOwner=visual.single(.scene),
              let musicOwner=visual.single(.musicOwner),selected.0.preparation.revision==oldRevision,
              selected.0.cover==ObjectIdentifier(cover),selected.0.playback==oldPlayback,
              selected.0.scene==scene,bridge.publish("direct-closed-idle") else {
            bridge.fail("actual current command, original photo or prepared owner unavailable");return
        }
        let before=Date.now
        guard selected.1(),let cutoff=sound.sleepTimer.deadline,sound.sleepTimer.duration==1800,
              cutoff>=before.addingTimeInterval(1800),cutoff<=Date.now.addingTimeInterval(1800),
              let stop=sound.pureStopIntent else {
            bridge.fail("actual mounted start-and-close command did not create its real displayed cutoff");return
        }
        let timer=sound.sleepTimer,revision=sound.sleepScheduleRevision
        guard await bridge.wait(seconds:25,condition:{
                  closedEyes && !curtainVisible && visual.absent(.clock) && visual.absent(.periodic) &&
                      !previewSleepDockMounted && native.startAbsent && visual.single(.restore) != nil &&
                      visual.single(.stop) != nil && native.action(.restore,window:window) != nil &&
                      native.action(.pureStop,window:window) != nil && sound.previewSleepControlAudio() != nil
              }),let audio=sound.previewSleepControlAudio(),let pureStop=native.action(.pureStop,window:window) else {
            bridge.fail("actual closed-eye photo stage, safe actions, dual players or removed readout missing");return
        }
        @MainActor func active()->Bool {
            unchanged(30) && sound.sleepTimer==timer && sound.sleepScheduleRevision==revision &&
                sound.pureStopIntent==stop && sound.previewSleepControlAudio()==audio && Date.now<cutoff &&
                native.photograph(window:window,scene:scene)==photo && visual.single(.scene)==sceneOwner &&
                visual.single(.musicOwner)==musicOwner && !curtainVisible
        }
        guard !selected.1(),active(),closedEyes,visual.absent(.clock),visual.absent(.periodic),
              !previewSleepDockMounted,native.startAbsent,bridge.publish("direct-closed-ready"),
              await bridge.wait(seconds:75,condition:{
                  guard bridge.received("direct-closed-captured") else {return false}
                  if finalDimLimit==nil {finalDimLimit=ContinuousClock().now.advanced(by:.seconds(70))}
                  return true
              }),
              active(),closedEyes,visual.absent(.clock),visual.absent(.periodic),!previewSleepDockMounted,
              native.action(.restore,window:window) != nil,native.action(.pureStop,window:window) != nil,
              bridge.publish("direct-closed-accepted"),let restore=native.action(.restore,window:window),restore() else {
            bridge.fail("actual unchanged closed-eyes capture, stale request refusal or restoration failed");return
        }
        @MainActor func restoredReady()->Bool {
            !closedEyes && visual.single(.clock) != nil && visual.single(.periodic) != nil &&
                visual.absent(.restore) && previewSleepDockMounted &&
                native.action(.stop,window:window) != nil && native.startAbsent && active()
        }
        @MainActor func directDetail()->String {
            let timing="stopped=\(sound.previewSleepControlStopped()) timerSame=\(sound.sleepTimer==timer) revisionSame=\(sound.sleepScheduleRevision==revision) stopIntentSame=\(sound.pureStopIntent==stop) audioSame=\(sound.previewSleepControlAudio()==audio) beforeCutoff=\(Date.now<cutoff)"
            let state="unchanged=\(unchanged(30)) focusSame=\(focusSnapshot()==originalFocus) photoSame=\(native.photograph(window:window,scene:scene)==photo) sceneOwnerSame=\(visual.single(.scene)==sceneOwner) musicOwnerSame=\(visual.single(.musicOwner)==musicOwner) curtain=\(curtainVisible)"
            let mount="closed=\(closedEyes) clock=\(visual.single(.clock) != nil) periodic=\(visual.single(.periodic) != nil) periodicAbsent=\(visual.absent(.periodic)) restoreAbsent=\(visual.absent(.restore)) dock=\(previewSleepDockMounted) startAbsent=\(native.startAbsent)"
            return timing+"; "+state+"; "+mount+" stop "+native.controlDiagnostic(.stop,window:window)
        }
        guard await bridge.wait(seconds:25,condition:{restoredReady()}) else {
            bridge.fail("actual direct night ordinary restoration did not satisfy all original predicates: "+directDetail());return
        }
        let staleRestoreRejected = !restore()
        guard staleRestoreRejected,active(),bridge.publish("direct-closed-restored") else {
            bridge.fail("actual direct night restored but stale Restore or original active state failed: staleRejected=\(staleRestoreRejected); "+directDetail());return
        }
        guard let stopNormally=native.action(.stop,window:window),stopNormally() else {
            bridge.fail("actual restored visible native Stop could not execute its original intent: "+directDetail());return
        }
        guard await bridge.wait(seconds:25,condition:{
                  sound.previewSleepControlStopped() && visual.absent(.periodic) &&
                      visual.single(.clock) != nil && unchanged(30)
              }) else {
            bridge.fail("actual direct night Stop executed but original stopped state or idle mount did not settle: "+directDetail());return
        }
        let stalePureRejected = !pureStop()
        let staleStartRejected = !selected.1()
        guard stalePureRejected,staleStartRejected,sound.previewSleepControlStopped(),
              bridge.publish("direct-closed-stopped") else {
            bridge.fail("actual direct night stale requests after Stop rejected pure=\(stalePureRejected) start=\(staleStartRejected); "+directDetail());return
        }
        still=oldStill;minutes=oldMinutes
        guard SleepControlActions.actualPreparedMinutes==oldMinutes,still==oldStill,
              focusSnapshot()==originalFocus,sound.previewSleepControlStopped(),
              WindDownVisualSmoke.shared.musicOwner==originalMusicOwner,
              bridge.publish("direct-closed-complete") else {
            bridge.fail("actual preparation preferences or original Music/focus not restored");return
        }
        if let limit=finalDimLimit {
            await verifyFinalDimPreview(bridge:bridge,focus:originalFocus,music:originalMusicOwner,limit:limit)
        }
    }

    /// The original direct-start, restore and real Stop are already accepted.
    /// This distinct visual proof uses only their original post-ACK remainder.
    @MainActor private func verifyFinalDimPreview(bridge:WindDownCaptureBridge,focus:FocusSession,music:UUID,
                                                  limit:ContinuousClock.Instant) async {
        let clock=ContinuousClock(),native=SleepFinalDimPreviewSmoke.shared,visual=ClosedEyesVisualSmoke.shared
        let authorization=SleepFinalDimAuthorizationSmoke.shared
        let evidence=PureControlsCaptureBridge(argument:"--wind-down-token",directoryPrefix:"wind-down-")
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
                    let mountedAuthorization=directStartOwner.liveWindow().flatMap {window in
                        window.rootViewController?.presentedViewController.flatMap {cover in
                            authorization.actual(window:window,cover:cover)
                        }
                    }
                    let authorizationDetail=" actualAuthorization=\(mountedAuthorization != nil) actualCandidate=\(mountedAuthorization?.candidate != nil) actualRequest=\(mountedAuthorization?.request != nil) actualDisclosure=\(mountedAuthorization?.disclosure != nil) actualCandidateMatchesRequest=\(mountedAuthorization?.candidate != nil && mountedAuthorization?.candidate==mountedAuthorization?.request)"
                    evidence?.diagnostic("final-dim-pending","pending at source line \(line) preview=\(finalDimPreviewVisual != nil) request=\(finalDimPreviewRequest != nil) disclosure=\(finalDimPreviewDisclosure != nil) candidate=\(finalDimPreviewCandidate != nil) details=\(nightDetails) stopped=\(sound.previewSleepControlStopped()) scene=\(scene.rawValue) clock=\(visual.single(.clock) != nil) periodic=\(!visual.absent(.periodic)) "+native.diagnostic+authorizationDetail)
                    if firstPending==nil {firstPending=clock.now} else {refreshed=true}
                }
                return false
            })
        }
        @MainActor func rejected(_ stage:String) {
            evidence?.diagnostic("final-dim-rejected","stage=\(stage) preview=\(finalDimPreviewVisual != nil) details=\(nightDetails) stopped=\(sound.previewSleepControlStopped())")
        }
        guard await within({bridge.received("final-dim-preview-start")}),
              !nightDetails,!quiet,!still,!closedEyes,!lightsOut,!curtainVisible,
              let audio=sound.savedNightPreparationSnapshot(visual:scene),
              sound.previewSleepControlStopped(),focusSnapshot()==focus,
              WindDownVisualSmoke.shared.musicOwner==music,
              let window=directStartOwner.stableWindow(),let cover=window.rootViewController?.presentedViewController,
              let owner=directStartOwner.currentOrdinaryPortrait(),
              let expected=SleepWindDownPolicy.finalPreview(base:dim,final:previewFinalDim,enabled:previewAutoDim,
                  fadeMinutes:previewDimLead,idle:true,owner:true) else {rejected("actual idle owner or enabled final darkness");return}
        let original=SleepWindDownPolicy.visual(base:dim,final:previewFinalDim,enabled:previewAutoDim,
            fadeMinutes:previewDimLead,remaining:nil,completed:false)
        let timer=sound.sleepTimer,revision=sound.sleepScheduleRevision,playback=sound.playbackControlIntent
        let initialScene=scene,base=dim,final=previewFinalDim,auto=previewAutoDim,lead=previewDimLead
        let initialMinutes=SleepControlActions.actualPreparedMinutes,initialBedroom=snowBedroom
        let actualPreparation=SleepDisplayedPreparation(revision:revision,minutes:initialMinutes)
        @MainActor func fixedLayout(preview:Bool)->SleepFinalDimPreviewSmoke.LayoutProof? {
            native.actualLayout(preparation:actualPreparation,intent:playback,preview:preview,window:window,cover:cover)
        }
        let expectedOffer=SleepFinalDimPreviewOffer(owner:owner.0,cover:owner.1,scene:initialScene,audio:audio,
            base:base,final:final,lead:lead,visual:expected)
        @MainActor func authorized(preview:Bool,details:Bool)->SleepFinalDimAuthorizationSmoke.Snapshot? {
            guard let current=authorization.actual(window:window,cover:cover),
                  current.candidate==(details ? expectedOffer:nil),
                  current.request==(preview ? expectedOffer:nil),
                  (current.disclosure != nil)==preview,
                  directStartOwner.currentOrdinaryPortrait()?.0==owner.0,
                  directStartOwner.currentOrdinaryPortrait()?.1==owner.1 else {return nil}
            return current
        }
        native.fixtureOpening=true
        defer {native.fixtureOpening=false}
        @MainActor func same()->Bool {
            coverIsPresented && lightsOutOwnerActive && window.isKeyWindow &&
                window.rootViewController?.presentedViewController===cover && cover.viewIfLoaded?.window===window &&
                focusSnapshot()==focus && scene==initialScene && dim==base && previewFinalDim==final &&
                previewAutoDim==auto && previewDimLead==lead && SleepControlActions.actualPreparedMinutes==initialMinutes &&
                snowBedroom==initialBedroom && !quiet && !still && !closedEyes && !lightsOut && !curtainVisible &&
                sound.sleepTimer==timer && sound.sleepScheduleRevision==revision && sound.playbackControlIntent==playback &&
                sound.savedNightPreparationSnapshot(visual:scene)==audio && sound.previewSleepControlStopped() &&
                WindDownVisualSmoke.shared.musicOwner==music && visual.single(.musicOwner) != nil &&
                visual.single(.clock) != nil && visual.absent(.periodic)
        }
        guard await within({same() && native.source(scene:scene,window:window,cover:cover) != nil &&
                  native.action(.details,displayed:false,window:window,cover:cover) != nil}),
              let source=native.source(scene:scene,window:window,cover:cover),
              let sceneOwner=visual.single(.scene),let musicOwner=visual.single(.musicOwner),
              let details=native.action(.details,displayed:false,window:window,cover:cover),details() else {rejected("actual source or details entry");return}
        @MainActor func originalSource()->Bool {
            same() && native.source(scene:scene,window:window,cover:cover)==source &&
                visual.single(.scene)==sceneOwner && visual.single(.musicOwner)==musicOwner
        }
        guard await within({nightDetails && originalSource() && authorized(preview:false,details:true) != nil &&
                   native.actualShade(original,preview:false,window:window,cover:cover) != nil &&
                   native.action(.preview,displayed:false,window:window,cover:cover) != nil &&
                   fixedLayout(preview:false) != nil}),
              let initialLayout=fixedLayout(preview:false),
              let initialAuthorization=authorized(preview:false,details:true),
              let shade=native.actualShade(original,preview:false,window:window,cover:cover),
              let preview=native.action(.preview,displayed:false,window:window,cover:cover),
              bridge.publish("final-dim-preview-original"),preview() else {rejected("actual mounted original shade or explicit preview");return}
        guard await within({nightDetails && originalSource() &&
                   authorized(preview:true,details:true).map{$0.generation != initialAuthorization.generation}==true &&
                   native.actualShade(expected,preview:true,window:window,cover:cover)==shade &&
                   native.action(.preview,displayed:true,window:window,cover:cover) != nil &&
                   fixedLayout(preview:true).map{$0.sameFixed(as:initialLayout)}==true}),
              let activeAuthorization=authorized(preview:true,details:true),
              activeAuthorization.generation != initialAuthorization.generation,
              !preview(),bridge.publish("final-dim-preview-ready"),
              await within({bridge.received("final-dim-preview-captured")}),
              originalSource(),authorized(preview:true,details:true)==activeAuthorization,
              fixedLayout(preview:true).map{$0.sameFixed(as:initialLayout)}==true,
              native.actualShade(expected,preview:true,window:window,cover:cover)==shade,
              let restore=native.action(.preview,displayed:true,window:window,cover:cover,reveal:false),
              bridge.publish("final-dim-preview-accepted"),restore() else {rejected("actual final opacity, stale action or capture");return}
        guard await within({originalSource() &&
                   authorized(preview:false,details:true).map{$0.generation != activeAuthorization.generation}==true &&
                   native.actualShade(original,preview:false,window:window,cover:cover)==shade &&
                   native.action(.preview,displayed:false,window:window,cover:cover) != nil &&
                   fixedLayout(preview:false).map{$0.sameFixed(as:initialLayout)}==true}),
              !restore(),bridge.publish("final-dim-preview-restored"),
              await within({native.action(.details,displayed:true,window:window,cover:cover) != nil}),
              let close=native.action(.details,displayed:true,window:window,cover:cover),close(),
              await within({originalSource() && !nightDetails && authorized(preview:false,details:false) != nil &&
                   native.fixedLayoutAbsent(window:window,cover:cover) &&
                   native.actualShade(original,preview:false,window:window,cover:cover)==shade}),
              !close(),bridge.publish("final-dim-preview-complete") else {rejected("actual original brightness, details or stale return");return}
    }

    /// Separate actual one-minute natural sleep, only after the host archived
    /// every original wind-down screenshot and original event receipt.
    @MainActor private func verifyQuietStopReceipt(bridge:WindDownCaptureBridge,originalFocus:FocusSession,
                                                   originalMusicOwner:UUID) async {
        let controls=SleepStopReceiptSmoke.shared,visual=WindDownVisualSmoke.shared
        let ordinary=ClosedEyesVisualSmoke.shared
        let sceneBefore=sceneKey,quietBefore=manualQuiet,stillBefore=still,bedroomBefore=snowBedroom
        let chromeBefore=chrome,detailsBefore=nightDetails,volumeBefore=sound.volume,blendBefore=sound.blendFraction
        let sourceBefore=sound.overrideScene,layerBefore=sound.layerScene,fadeBefore=sound.sleepFadeSeconds
        let leadBefore=sound.sleepNightWindowMinutes
        @MainActor func unchanged()->Bool {
            focusSnapshot()==originalFocus && sceneKey==sceneBefore && manualQuiet==quietBefore &&
                still==stillBefore && snowBedroom==bedroomBefore && chrome==chromeBefore && nightDetails==detailsBefore &&
                sound.volume==volumeBefore && sound.blendFraction==blendBefore && sound.overrideScene==sourceBefore &&
                sound.layerScene==layerBefore && sound.sleepFadeSeconds==fadeBefore && sound.sleepNightWindowMinutes==leadBefore &&
                blankOnComplete && visual.musicOwner==originalMusicOwner && lightsOutOwnerActive && coverIsPresented
        }
        guard !curtainVisible,!lightsOut,!closedEyes,controls.absent,unchanged(),
              let previous=sound.sleepCompletedAt,sound.dismissedSleepCurtainAt==previous,
              sound.currentSleepStopReceipt==nil,sound.previewWindDownCompleted(deadline:previous),
              sound.startSleepTimer(relative:SleepRelativeStartDraft(revision:sound.sleepScheduleRevision,minutes:1),scene:scene),
              let cutoff=sound.sleepTimer.deadline,cutoff>previous,
              await bridge.wait(seconds:15,condition:{
                  visual.ordinaryMounted && ordinary.single(.clock) != nil && ordinary.single(.periodic) != nil &&
                      sound.previewSleepControlAudio() != nil
              }),sound.previewSleepControlAudio() != nil,sound.currentSleepStopReceipt==nil,
              unchanged(),bridge.publish("stop-receipt-active") else {
            bridge.fail("actual receipt fixture could not start original dual-player night");return
        }
        guard await bridge.wait(seconds:80,condition:{
                  curtainVisible && windDownCurtainMounted && visual.ordinaryRemoved &&
                      ordinary.absent(.clock) && ordinary.absent(.periodic) && ordinary.absent(.scene) &&
                      sound.previewWindDownCompleted(deadline:cutoff) && sound.currentSleepStopReceipt?.scheduledCutoff==cutoff
              }),let receipt=sound.currentSleepStopReceipt,receipt.scheduledCutoff==cutoff,
              receipt.revision==sound.sleepScheduleRevision,unchanged(),
              await bridge.wait(seconds:15,condition:{controls.action(.inspect,receipt:receipt) != nil}),
              let inspect=controls.action(.inspect,receipt:receipt),
              controls.action(.close,receipt:receipt)==nil,controls.action(.restore,receipt:receipt)==nil,controls.fieldsAbsent,
              bridge.publish("stop-receipt-default-black"),inspect() else {
            bridge.fail("actual natural cutoff, released players or explicit black curtain control missing");return
        }
        @MainActor func inspecting()->Bool {
            curtainVisible && windDownCurtainMounted && visual.ordinaryRemoved &&
                ordinary.absent(.clock) && ordinary.absent(.periodic) && ordinary.absent(.scene) &&
                sound.currentSleepStopReceipt==receipt && sound.previewWindDownCompleted(deadline:cutoff) &&
                unchanged() && controls.fieldsVisible(receipt:receipt) && controls.action(.inspect,receipt:receipt)==nil &&
                controls.action(.close,receipt:receipt) != nil && controls.action(.restore,receipt:receipt) != nil
        }
        guard await bridge.wait(seconds:15,condition:{inspecting()}),
              !inspect(),bridge.publish("stop-receipt-ready"),
              await bridge.wait(seconds:75,condition:{bridge.received("stop-receipt-captured")}),
              inspecting(),let close=controls.action(.close,receipt:receipt),
              let oldRestore=controls.action(.restore,receipt:receipt),
              bridge.publish("stop-receipt-accepted"),close() else {
            bridge.fail("actual low-light receipt, exact cutoff, capture or close missing");return
        }
        guard await bridge.wait(seconds:15,condition:{
                  controls.action(.inspect,receipt:receipt) != nil && controls.action(.close,receipt:receipt)==nil &&
                      controls.action(.restore,receipt:receipt)==nil && controls.fieldsAbsent
              }),curtainVisible,visual.ordinaryRemoved,sound.currentSleepStopReceipt==receipt,
              sound.previewWindDownCompleted(deadline:cutoff),unchanged(),
              !inspect(),!close(),!oldRestore(),bridge.publish("stop-receipt-closed"),
              let reopen=controls.action(.inspect,receipt:receipt),reopen(),
              await bridge.wait(seconds:15,condition:{inspecting()}),
              let restore=controls.action(.restore,receipt:receipt),restore() else {
            bridge.fail("actual receipt close must retain black curtain and reject stale controls");return
        }
        guard await bridge.wait(seconds:25,condition:{
                  !curtainVisible && !windDownCurtainMounted && visual.ordinaryMounted && controls.absent &&
                      ordinary.single(.clock) != nil && ordinary.single(.scene) != nil && ordinary.absent(.periodic)
              }),sound.dismissedSleepCurtainAt==cutoff,sound.currentSleepStopReceipt==nil,
              sound.previewWindDownCompleted(deadline:cutoff),unchanged(),
              !reopen(),!restore(),bridge.publish("stop-receipt-restored"),
              bridge.publish("stop-receipt-complete") else {
            bridge.fail("receipt restoration did not return the original stopped scene or reject stale control");return
        }
    }

    @MainActor private func verifyLightsOutNaturalExpiry(bridge:WindDownCaptureBridge,originalFocus:FocusSession,
                                                         originalMusicOwner:UUID) async->Bool {
        let probe=ClosedEyesVisualSmoke.shared,visual=WindDownVisualSmoke.shared
        let originalScene=sceneKey,originalQuiet=manualQuiet,originalStill=still,originalBedroom=snowBedroom
        let originalChrome=chrome,originalDetails=nightDetails,originalVolume=sound.volume,originalBlend=sound.blendFraction
        let source=sound.overrideScene,layer=sound.layerScene,fade=sound.sleepFadeSeconds,lead=sound.sleepNightWindowMinutes
        @MainActor func unchanged()->Bool {
            focusSnapshot()==originalFocus && sceneKey==originalScene && manualQuiet==originalQuiet &&
                still==originalStill && snowBedroom==originalBedroom && chrome==originalChrome &&
                nightDetails==originalDetails && sound.volume==originalVolume && sound.blendFraction==originalBlend &&
                sound.overrideScene==source && sound.layerScene==layer && sound.sleepFadeSeconds==fade &&
                sound.sleepNightWindowMinutes==lead && blankOnComplete && visual.musicOwner==originalMusicOwner
        }
        guard !lightsOut,!closedEyes,!curtainVisible,unchanged(),let previous=sound.sleepCompletedAt,
              sound.previewWindDownCompleted(deadline:previous),sound.dismissedSleepCurtainAt==previous,
              sound.startSleepTimer(relative:SleepRelativeStartDraft(revision:sound.sleepScheduleRevision,minutes:1),scene:scene),
              let deadline=sound.sleepTimer.deadline,deadline>previous,
              await bridge.wait(seconds:15,condition:{
                  visual.ordinaryMounted && probe.single(.clock) != nil && probe.single(.periodic) != nil &&
                      sound.previewSleepControlAudio() != nil
              }),let audio=sound.previewSleepControlAudio(),let stop=lightsOutIntent,requestLightsOut(stop) else {
            bridge.fail("actual independent lights-out natural cutoff or original active stage missing");return false
        }
        let timer=sound.sleepTimer,revision=sound.sleepScheduleRevision
        guard await bridge.wait(seconds:15,condition:{
                  lightsOut && !curtainVisible && probe.single(.lightsOut) != nil && probe.absent(.scene) &&
                      probe.absent(.clock) && probe.absent(.periodic) && probe.single(.restore) != nil &&
                      probe.single(.stop) != nil && probe.single(.exit) != nil &&
                      !SleepBlackoutAppointmentSmoke.shared.captionAbsent
              }),unchanged(),sound.sleepTimer==timer,sound.sleepScheduleRevision==revision,
              sound.previewSleepControlAudio()==audio,bridge.publish("lights-out-natural-active") else {
            bridge.fail("actual lights-out stage failed to retain original deadline or two audio players");return false
        }
        guard await bridge.wait(seconds:80,condition:{
                  lightsOut && curtainVisible && windDownCurtainMounted && visual.ordinaryRemoved &&
                      probe.absent(.lightsOut) && probe.absent(.scene) && probe.absent(.clock) &&
                      probe.absent(.periodic) && probe.absent(.restore) && probe.absent(.stop) &&
                      SleepBlackoutAppointmentSmoke.shared.captionAbsent &&
                      sound.previewWindDownCompleted(deadline:deadline)
              }),unchanged() else {
            bridge.fail("natural cutoff did not supersede the actual temporary blackout");return false
        }
        let dismissed=sound.dismissedSleepCurtainAt
        restoreLightsOut()
        guard lightsOut,curtainVisible,!sound.performPureStop(stop),sound.dismissedSleepCurtainAt==dismissed,
              sound.previewWindDownCompleted(deadline:deadline),unchanged(),
              bridge.publish("lights-out-natural-curtain") else {
            bridge.fail("old restore or Stop changed the real completed natural curtain");return false
        }
        dismissCompletionCurtain()
        guard await bridge.wait(seconds:25,condition:{
                  !lightsOut && !closedEyes && !curtainVisible && !windDownCurtainMounted && visual.ordinaryMounted &&
                      probe.single(.scene) != nil && probe.single(.clock) != nil && probe.absent(.periodic) &&
                      probe.absent(.lightsOut) && probe.absent(.restore) && probe.absent(.stop)
              }),unchanged(),sound.dismissedSleepCurtainAt==deadline,sound.previewWindDownCompleted(deadline:deadline),
              bridge.publish("lights-out-natural-restored") else {
            bridge.fail("explicit natural curtain dismissal did not restore original stopped stage");return false
        }
        return true
    }

    @MainActor private func verifyClosedEyesNaturalExpiry(bridge:WindDownCaptureBridge,previousDeadline:Date,
                                                          originalFocus:FocusSession,originalMusicOwner:UUID) async->Bool {
        let probe=ClosedEyesVisualSmoke.shared,visual=WindDownVisualSmoke.shared
        let originalScene=sceneKey,originalQuiet=manualQuiet,originalStill=still,originalBedroom=snowBedroom
        let originalChrome=chrome,originalDetails=nightDetails
        let preferences=[sound.volume,sound.blendFraction]
        let source=sound.overrideScene,layer=sound.layerScene
        let originalFade=sound.sleepFadeSeconds,originalLead=sound.sleepNightWindowMinutes
        @MainActor func unchanged()->Bool {
            focusSnapshot()==originalFocus && sceneKey==originalScene && manualQuiet==originalQuiet &&
                still==originalStill && snowBedroom==originalBedroom && chrome==originalChrome && nightDetails==originalDetails &&
                [sound.volume,sound.blendFraction]==preferences && sound.overrideScene==source &&
                sound.layerScene==layer && sound.sleepFadeSeconds==originalFade && sound.sleepNightWindowMinutes==originalLead &&
                blankOnComplete && visual.musicOwner==originalMusicOwner
        }
        guard !closedEyes,!curtainVisible,sound.previewWindDownCompleted(deadline:previousDeadline),unchanged(),
              sound.startSleepTimer(relative:SleepRelativeStartDraft(revision:sound.sleepScheduleRevision,minutes:1),scene:scene),
              let deadline=sound.sleepTimer.deadline,deadline>previousDeadline,
              await bridge.wait(seconds:15,condition:{
                  probe.single(.clock) != nil && probe.single(.periodic) != nil && probe.single(.scene) != nil &&
                      probe.single(.musicOwner) != nil && sound.previewSleepControlAudio() != nil
              }),let audio=sound.previewSleepControlAudio(),let sceneID=probe.single(.scene),let musicID=probe.single(.musicOwner),
              unchanged(),requestClosedEyes() else {
            bridge.fail("new real closed-eye natural countdown, actual readout or original dual audio missing");return false
        }
        let actualTimer=sound.sleepTimer,actualRevision=sound.sleepScheduleRevision
        guard await bridge.wait(seconds:15,condition:{
                  closedEyes && !curtainVisible && probe.absent(.clock) && probe.absent(.periodic) &&
                      probe.single(.restore) != nil && probe.single(.stop) != nil
              }),unchanged(),sound.sleepTimer==actualTimer,sound.sleepScheduleRevision==actualRevision,
              sound.previewSleepControlAudio()==audio,probe.single(.scene)==sceneID,probe.single(.musicOwner)==musicID,
              let displayedStop=sound.pureStopIntent,bridge.publish("closed-natural-active") else {
            bridge.fail("closed eyes did not actually remove its readout and keep the original active deadline, scene and dual players");return false
        }
        guard await bridge.wait(seconds:80,condition:{
                  closedEyes && curtainVisible && windDownCurtainMounted &&
                      visual.ordinaryRemoved && probe.absent(.clock) && probe.absent(.periodic) &&
                      probe.absent(.scene) && probe.absent(.restore) && probe.absent(.stop) &&
                      sound.previewWindDownCompleted(deadline:deadline)
              }),unchanged(),probe.single(.musicOwner)==musicID else {
            bridge.fail("natural closed-eye deadline failed to stop real audio or mount the existing curtain");return false
        }
        let dismissedBefore=sound.dismissedSleepCurtainAt
        guard !sound.performPureStop(displayedStop),closedEyes,curtainVisible,windDownCurtainMounted,
              sound.previewWindDownCompleted(deadline:deadline),sound.dismissedSleepCurtainAt==dismissedBefore,
              unchanged(),bridge.publish("closed-natural-curtain") else {
            bridge.fail("old closed-eye stop changed the completed real night or dismissed its curtain");return false
        }
        dismissCompletionCurtain()
        guard await bridge.wait(seconds:25,condition:{
                  !closedEyes && !curtainVisible && !windDownCurtainMounted && visual.ordinaryMounted &&
                      probe.single(.clock) != nil && probe.absent(.periodic) &&
                      probe.single(.scene) != nil && probe.absent(.restore) && probe.absent(.stop)
              }),unchanged(),probe.single(.musicOwner)==musicID,sound.dismissedSleepCurtainAt==deadline,
              sound.previewWindDownCompleted(deadline:deadline),bridge.publish("closed-natural-restored") else {
            bridge.fail("explicit curtain dismissal failed to restore original readout or restarted sound");return false
        }
        Logger(subsystem:"com.focushaven.study",category:"WindDownSmoke")
            .notice("actual closed-eye countdown naturally stopped both players, kept the same music owner, and restored only on explicit curtain dismissal")
        return true
    }
    #endif

    private var toolbarStressCategory:String? {
        #if DEBUG && targetEnvironment(simulator)
        return previewToolbarStress ? "SleepWorkspaceSmoke":nil
        #else
        return nil
        #endif
    }
    private var sleepToolbar:some View {
        WindowlineImmersiveToolbar(stressCategory:toolbarStressCategory) {
            Button {dismiss()} label: {
                Image(systemName:"arrow.down.right.and.arrow.up.left").font(.system(size:18,weight:.medium)).frame(width:44,height:44)
            }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle()).accessibilityLabel("退出助眠全屏")
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if SleepNightSleeperSmoke.requested {
                        NativeControlMountProbe {id,view in
                            SleepNightSleeperSmoke.shared.control(.exit,id:id,view:view) {dismiss();return true}
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                .background {
                    if lightsOut {
                        Color.clear.modifier(ClosedEyesVisualMount(part:.exit)).allowsHitTesting(false).accessibilityHidden(true)
                    }
                    if untimedRestActive {
                        Color.clear.modifier(ClosedEyesVisualMount(part:.untimedExit)).allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
        } center: {
            if untimedRestActive {
                Button {restoreUntimedRest()} label: {
                    VStack(spacing:3) {
                        Label(untimedBlackActive ? "窗边散坐 · 已熄灯":"窗边散坐 · 不定时",
                              systemImage:untimedBlackActive ? "moon.fill":"window.vertical.closed")
                            .font(.caption.weight(.medium))
                        Text("声音不会自动停止").font(.caption2)
                        Text(sound.outputReadout.title).font(.caption2)
                    }.multilineTextAlignment(.center).frame(minWidth:44,minHeight:44)
                }.buttonStyle(.glass).tint(scene.accent)
                    .accessibilityLabel(untimedBlackActive ? "窗边散坐，不定时，已熄灯，返回夜旅准备":"窗边散坐，不定时，返回夜旅准备")
                    .accessibilityHint("声音不会自动停止。"+sound.outputReadout.title+"。返回不改变声音")
                    #if DEBUG && targetEnvironment(simulator)
                    .modifier(ClosedEyesVisualMount(part:.untimedRestore))
                    .background {
                        if TimedSittingNativeSmoke.requested {
                            let playback=sound.playbackControlIntent
                            NativeControlMountProbe {id,view in
                                TimedSittingNativeSmoke.shared.observe(.restore,id:id,view:view,playback:playback) {
                                    guard untimedRestActive,sound.playbackControlIntent==playback else {return false}
                                    restoreUntimedRest()
                                    return true
                                }
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
            } else if lightsOut {
                let notice=closedEyesAudioNotice
                let appointment=blackoutAppointment
                let appointmentText=appointment.map {
                    "预约停声 · "+$0.deadline.formatted(date:.abbreviated,time:.shortened)
                }
                Button {restoreLightsOut()} label: {
                    VStack(spacing:2) {
                        Label(sound.sleepCompletedAt != nil ? "已结束 · 恢复夜景":"恢复夜景",systemImage:"moon.stars")
                            .font(.caption.weight(.medium)).multilineTextAlignment(.center)
                        if let notice {ClosedEyesNoticeCaption(notice:notice)}
                        else if let appointment,let appointmentText {
                            Text(appointmentText).font(.caption2.weight(.regular))
                                .foregroundStyle(.white.opacity(0.60)).multilineTextAlignment(.center)
                                .fixedSize(horizontal:false,vertical:true)
                                .accessibilityHidden(true)
                                #if DEBUG && targetEnvironment(simulator)
                                .background {
                                    if SleepBlackoutAppointmentSmoke.requested {
                                        NativeControlMountProbe(minimum:1) {id,view in
                                            SleepBlackoutAppointmentSmoke.shared.caption(id:id,view:view,
                                                value:appointment,text:appointmentText)
                                        }.allowsHitTesting(false).accessibilityHidden(true)
                                    }
                                }
                                #endif
                        }
                    }.frame(minHeight:44)
                }.buttonStyle(.glass).tint(scene.accent)
                    .accessibilityHint(notice.map{$0.accessibilityExplanation+"。恢复原画面，不开始声音"} ??
                        ((appointmentText.map{$0+"。"} ?? "")+"恢复原画面及之前的控件状态，不开始声音"))
                    #if DEBUG && targetEnvironment(simulator)
                    .modifier(ClosedEyesVisualMount(part:.restore))
                    .background {
                        if SleepBlackoutAppointmentSmoke.requested,let intent=sound.pureStopIntent {
                            NativeControlMountProbe {id,view in
                                SleepBlackoutAppointmentSmoke.shared.control(id:id,view:view,restore:true,intent:intent) {
                                    guard lightsOut,sound.pureStopIntent==intent,lightsOutOwnerActive else {return false}
                                    restoreLightsOut();return !lightsOut
                                }
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
            } else if closedEyes {
                let notice=closedEyesAudioNotice
                Button {restoreClosedEyes()} label: {
                    VStack(spacing:2) {
                        Label(sound.sleepCompletedAt != nil ? "已结束 · 恢复倒计时":"恢复倒计时",systemImage:"eye")
                            .font(.caption.weight(.medium)).multilineTextAlignment(.center)
                        if let notice {
                            ClosedEyesNoticeCaption(notice:notice)
                        }
                    }.frame(minHeight:44)
                }.buttonStyle(.glass).tint(scene.accent)
                    .accessibilityHint(notice.map{$0.accessibilityExplanation+"。显示原助眠控件，不开始声音"} ??
                        "显示原来的助眠计时和控件，不开始声音；长按可选择今夜熄灯")
                    .contextMenu {lightsOutMenuAction}
                    #if DEBUG && targetEnvironment(simulator)
                    .modifier(ClosedEyesVisualMount(part:.restore))
                    .background {
                        if SleepDirectClosedStartSmoke.requested {
                            NativeControlMountProbe {id,view in
                                SleepDirectClosedStartSmoke.shared.control(id:id,view:view,part:.restore) {
                                    guard closedEyes,!curtainVisible else {return false}
                                    restoreClosedEyes();return !closedEyes
                                }
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                        if UntimedSleepAppointmentNativeSmoke.requested,let stop=sound.pureStopIntent {
                            NativeControlMountProbe {id,view in
                                UntimedSleepAppointmentNativeSmoke.shared.observe(id:id,view:view,part:.restore,stop:stop) {
                                    guard closedEyes,!curtainVisible,lightsOutOwnerActive,sound.pureStopIntent==stop else {return false}
                                    restoreClosedEyes();return !closedEyes
                                }
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
            } else if automaticNightWindow {
                Button {sound.restoreSleepNightWindow()} label: {
                    Label(manualQuiet ? "结束自动静听":"本次恢复背景",systemImage:"photo")
                        .font(.caption.weight(.medium)).lineLimit(dynamicType.isAccessibilitySize ? 3:2)
                        .multilineTextAlignment(.center).frame(minHeight:44)
                }.buttonStyle(.glass).tint(scene.accent)
                    .accessibilityHint(manualQuiet ? "手动静听仍会保留":"只恢复本次背景，不改变音量或计时")
            } else if chrome {
                sleepSceneMenu
            } else {
                sleepSceneTitle
            }
        } trailing: {
            HStack(spacing:5) {
                if untimedRestActive {
                    untimedBlackButton
                    let intent=sound.playbackControlIntent
                    let displayedScene=scene
                    Button {_=performUntimedPlayback(intent,scene:displayedScene)} label: {
                        Image(systemName:intent.action == .start ? "play.fill":"stop.fill")
                            .font(.system(size:18,weight:.semibold))
                            .frame(width:44,height:44).foregroundStyle(scene.accent)
                    }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle())
                        .accessibilityLabel(intent.action.label)
                        .accessibilityHint("不定时，不影响专注与 Apple Music")
                        #if DEBUG && targetEnvironment(simulator)
                        .modifier(UntimedPlaybackSmokeMount(action:intent.action))
                        .background {
                            if TimedSittingNativeSmoke.requested,!untimedBlackActive {
                                NativeControlMountProbe {id,view in
                                    TimedSittingNativeSmoke.shared.observe(.stop,id:id,view:view,playback:intent) {
                                        performUntimedPlayback(intent,scene:displayedScene)
                                    }
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        .background {
                            if untimedBlackActive,PureControlsCaptureBridge.requested {
                                NativeControlMountProbe {id,view in
                                    UntimedBlackControlSmoke.shared.observePlayback(id:id,view:view,playback:intent) {
                                        performUntimedPlayback(intent,scene:displayedScene)
                                    }
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        #endif
                } else if (lightsOut || closedEyes || !chrome),!curtainVisible,let intent=sound.pureStopIntent {
                    pureSleepAction(intent)
                        #if DEBUG && targetEnvironment(simulator)
                        .modifier(ClosedEyesVisualMount(part:.stop,enabled:closedEyes || lightsOut))
                        #endif
                }
                if !closedEyes && !lightsOut && !untimedRestActive {
                    if manualQuiet {
                        QuietWindowButton(enabled:$manualQuiet,accent:scene.accent)
                    }
                    Button {
                        withAnimation(elaborate ? .spring(response:0.36,dampingFraction:0.9):nil) {chrome.toggle()}
                    } label: {
                        Image(systemName:chrome ? "eye.slash":"eye").font(.system(size:18,weight:.medium)).frame(width:44,height:44)
                            .contentTransition(elaborate ? .symbolEffect(.replace):.identity)
                    }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle()).accessibilityLabel(chrome ? "隐藏助眠控件":"显示助眠控件")
                    .accessibilityHint(canCloseEyes ? "长按可暂时闭眼并隐藏倒计时":"")
                    .contextMenu {
                        lightsOutMenuAction
                        if canCloseEyes {
                            Button("暂时闭眼 · 隐藏倒计时",systemImage:"moon.zzz") {_=requestClosedEyes()}
                        }
                    }
                }
            }
        }
        #if DEBUG && targetEnvironment(simulator)
        .environment(\.dynamicTypeSize,previewToolbarStress ? .accessibility5:dynamicType)
        .frame(width:previewToolbarStress ? 220:nil)
        #endif
    }

    @ViewBuilder private var untimedBlackButton:some View {
        if untimedBlackAvailable {
            let displayed=untimedBlackRequested
            let playback=sound.playbackControlIntent
            let displayedScene=scene
            Button {
                _=changeUntimedBlack(displayed:displayed,playback:playback,scene:displayedScene)
            } label: {
                Image(systemName:displayed ? "photo":"moon.fill")
                    .font(.system(size:18,weight:.medium)).frame(width:44,height:44)
            }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle())
                .accessibilityLabel(displayed ? "恢复散坐窗景":"散坐熄灯")
                .accessibilityHint("仅切换画面，不定时，声音由你主动播放或停止")
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if PureControlsCaptureBridge.requested {
                        NativeControlMountProbe {id,view in
                            UntimedBlackControlSmoke.shared.observe(id:id,view:view,black:displayed,playback:playback) {
                                changeUntimedBlack(displayed:displayed,playback:playback,scene:displayedScene)
                            }
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
        }
    }

    private func pureSleepAction(_ intent:SleepPureStopIntent)->some View {
        Button {sound.performPureStop(intent)} label: {
            Image(systemName:"stop.fill").font(.system(size:18,weight:.semibold))
                .frame(width:44,height:44).foregroundStyle(scene.accent)
        }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle())
            .accessibilityLabel(intent.includesSchedule ? "立即停止环境音与本次助眠计时":
                                (sound.isAwaitingResume ? "取消环境音自动恢复":"立即停止环境音"))
            .accessibilityHint("不影响专注计时或 Apple Music")
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if SleepDirectClosedStartSmoke.requested {
                    NativeControlMountProbe {id,view in
                        SleepDirectClosedStartSmoke.shared.control(id:id,view:view,part:.pureStop) {sound.performPureStop(intent)}
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
                if SleepBlackoutAppointmentSmoke.requested {
                    NativeControlMountProbe {id,view in
                        SleepBlackoutAppointmentSmoke.shared.control(id:id,view:view,restore:false,intent:intent) {
                            sound.performPureStop(intent)
                        }
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
                if UntimedSleepAppointmentNativeSmoke.requested,closedEyes {
                    NativeControlMountProbe {id,view in
                        UntimedSleepAppointmentNativeSmoke.shared.observe(id:id,view:view,part:.stop,stop:intent) {
                            sound.performPureStop(intent)
                        }
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .task {
                if PureControlsCaptureBridge.requested {pureSleepMounted=true}
            }
            .onDisappear {pureSleepMounted=false}
            #endif
    }

    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func verifySnowBedroomCapture(bridge:PureControlsCaptureBridge,focus:FocusSession,sleep:SleepTimerState,
                                                       audio:AmbientSound.SleepControlAudioEvidence) async -> Bool {
        let category="SleepWorkspaceSmoke"
        let log=Logger(subsystem:"com.focushaven.study",category:category)
        let probe=SnowBedroomSmoke.shared
        let defaults=UserDefaults.standard
        let keys=["appearance.photoScenes","appearance.liveSceneVideos","appearance.hdScenes","appearance.sceneDim",
                  "appearance.sleepDim","appearance.trainJourney","focus.stillScene","focus.quietWindow"]
        let sourceSettings:[NSObject?]=keys.map {defaults.object(forKey:$0) as? NSObject}
        func unchanged()->Bool {
            let currentSettings:[NSObject?]=keys.map {defaults.object(forKey:$0) as? NSObject}
            return scene == .snow && focusSnapshot()==focus && sound.sleepTimer==sleep &&
                sound.previewSleepControlAudio()==audio && chrome && !curtainVisible &&
                currentSettings==sourceSettings
        }
        guard !snowBedroom,!still,!quiet,!halfCurtainRequested,unchanged(),probe.rememberOriginal(),
              let originalMusic=ClosedEyesVisualSmoke.shared.single(.musicOwner) else {return false}
        let originalRevision=sound.sleepScheduleRevision,menu=SnowHalfCurtainMenuSmoke.shared
        defer {snowBedroom=false;still=false;manualQuiet=false;halfCurtainRequested=false}
        @MainActor func curtainStateSame()->Bool {
            unchanged() && sound.sleepScheduleRevision==originalRevision &&
                ClosedEyesVisualSmoke.shared.single(.musicOwner)==originalMusic &&
                !closedEyes && !lightsOut && !untimedRestRequested && coverIsPresented
        }
        @MainActor func chooseCurtain(displayed:Bool) async->Bool {
            guard halfCurtainRequested==displayed,halfCurtainAvailable,curtainStateSame(),
                  await bridge.wait(seconds:15,condition:{menu.ready(displayed:displayed)}),
                  menu.choose(displayed:displayed),
                  await bridge.wait(seconds:15,condition:{
                      halfCurtainRequested == !displayed && halfCurtainActive == !displayed &&
                          probe.framedCurtain == !displayed
                  }) else {return false}
            return curtainStateSame()
        }
        @MainActor func verifyDynamicCurtain(_ landscape:Bool) async->Bool {
            guard probe.framedReady,probe.layoutReady(landscape:landscape),let opening=probe.mountedOpening,
                  await chooseCurtain(displayed:false),probe.framedReady,probe.mountedOpening==opening,
                  let position=probe.position,
                  await bridge.wait(seconds:8,condition:{
                      if let current=probe.position {return abs(current-position)>0.06}
                      return false
                  }),probe.framedCurtain,curtainStateSame(),
                  await chooseCurtain(displayed:true),!probe.framedCurtain,probe.framedReady,
                  probe.mountedOpening==opening,probe.layoutReady(landscape:landscape),curtainStateSame() else {return false}
            return bridge.publish(landscape ? "half-curtain-landscape-dynamic":"half-curtain-portrait-dynamic")
        }

        // The identical real action used by the visible snow-only menu.
        toggleSnowBedroom()
        guard await bridge.wait(seconds:30,condition:{probe.framedReady && probe.layoutReady(landscape:false)}),
              let position=probe.position,unchanged(),
              await bridge.wait(seconds:8,condition:{
                  if let next=probe.position {return abs(next-position)>0.06}
                  return false
              }),bridge.publish("snow-bedroom-dynamic-ready"),
              await bridge.wait(seconds:90,condition:{bridge.received("snow-bedroom-dynamic-captured")}),
              probe.framedReady,probe.layoutReady(landscape:false),unchanged(),snowBedroom,!still,!quiet else {return false}
        log.notice("bedroom snow actual original silent player and native window aperture progressed without replacing player")
        log.notice("bedroom portrait actual clock and primary control separated below native window")
        guard bridge.publish("snow-bedroom-portrait-accepted") else {return false}
        // The complete original bedroom group is independent of later
        // expanded-details testing. Finish all its original gates first.
        guard await verifyDynamicCurtain(false) else {
            bridge.fail("half curtain portrait did not retain real original exterior and menu",category:category);return false
        }

        // Rotate the actual UIWindowScene, never an edited screenshot.
        // The original native exterior/player stays the same on both axes.
        guard let windowScene=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                .first(where:{$0.activationState == .foregroundActive}) else {return false}
        func requestOrientation(_ landscape:Bool) {
            for window in windowScene.windows {
                window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
                window.rootViewController?.presentedViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            }
            windowScene.requestGeometryUpdate(.iOS(interfaceOrientations:landscape ? .landscape:.portrait)) {error in
                log.error("bedroom actual geometry request denied: \(error.localizedDescription,privacy:.public)")
            }
        }
        @MainActor func rejectLandscape(_ reason:String) async -> Bool {
            let actual=probe.captureDiagnostic(landscape:true)
            let orientation=windowScene.effectiveGeometry.interfaceOrientation.rawValue
            let state="orientation=\(orientation) bounds=\(windowScene.windows.map {$0.bounds}) unchanged=\(unchanged()) selected=\(snowBedroom) still=\(still) quiet=\(quiet) focusSame=\(focusSnapshot()==focus) sleepSame=\(sound.sleepTimer==sleep) audioSame=\(sound.previewSleepControlAudio()==audio)"
            bridge.fail("bedroom landscape \(reason); \(state); \(actual)",category:category)
            // Keep the real rejected stage mounted just for a bounded
            // diagnostic capture. This acknowledgment cannot pass a gate.
            _=await bridge.wait(seconds:22,condition:{bridge.received("snow-bedroom-diagnostic-captured")})
            return false
        }
        requestOrientation(true)
        guard await bridge.wait(seconds:35,condition:{
            windowScene.effectiveGeometry.interfaceOrientation.isLandscape &&
                probe.framedReady && probe.layoutReady(landscape:true)
        }) else {return await rejectLandscape("actual orientation/aperture/geometry not ready")}
        guard let landscapePosition=probe.position,unchanged() else {
            return await rejectLandscape("actual native player position or original independent state missing")
        }
        guard await bridge.wait(seconds:8,condition:{
            if let next=probe.position {return abs(next-landscapePosition)>0.06}
            return false
        }),bridge.publish("snow-bedroom-landscape-ready") else {
            return await rejectLandscape("original player did not demonstrably progress")
        }
        guard await bridge.wait(seconds:90,condition:{bridge.received("snow-bedroom-landscape-captured")}),
              windowScene.effectiveGeometry.interfaceOrientation.isLandscape,
              probe.framedReady,probe.layoutReady(landscape:true),unchanged() else {
            return await rejectLandscape("actual landscape capture acknowledgment or final unchanged state missing")
        }
        log.notice("bedroom landscape actual native window and separate clock and primary control kept original progressing player")
        guard bridge.publish("snow-bedroom-landscape-accepted") else {return false}
        guard await verifyDynamicCurtain(true) else {
            bridge.fail("half curtain landscape did not retain real original exterior and menu",category:category);return false
        }
        requestOrientation(false)
        guard await bridge.wait(seconds:35,condition:{
            windowScene.effectiveGeometry.interfaceOrientation.isPortrait &&
                probe.framedReady && probe.layoutReady(landscape:false)
        }),unchanged() else {
            bridge.fail("bedroom portrait return lost original player, aperture or actual controls",category:category);return false
        }

        // The original still selection must release the AV layer and mount
        // the actual matched landscape photograph with no weather timeline.
        still=true
        guard await bridge.wait(seconds:30,condition:{probe.framedStillReady && probe.layoutReady(landscape:false)}),
              unchanged(),bridge.publish("snow-bedroom-still-ready"),
              await bridge.wait(seconds:120,condition:{bridge.received("snow-bedroom-still-captured")}),
              probe.framedStillReady,probe.layoutReady(landscape:false),unchanged(),snowBedroom,still,!quiet else {return false}
        log.notice("bedroom snow native still photograph mounted without video or weather timeline")
        guard bridge.publish("snow-bedroom-still-accepted") else {return false}

        @MainActor func captureCurtainStill(landscape:Bool) async->Bool {
            let stage=landscape ? "half-curtain-landscape":"half-curtain-portrait"
            guard probe.framedStillReady,probe.layoutReady(landscape:landscape),
                  let identity=probe.stillMountIdentity,let opening=probe.mountedOpening else {return false}
            @MainActor func samePhoto(on:Bool)->Bool {
                probe.framedStillReady && probe.layoutReady(landscape:landscape) &&
                    probe.stillMountIdentity==identity && probe.mountedOpening==opening &&
                    probe.framedCurtain==on && halfCurtainActive==on && curtainStateSame() &&
                    (landscape ? windowScene.effectiveGeometry.interfaceOrientation.isLandscape:
                        windowScene.effectiveGeometry.interfaceOrientation.isPortrait)
            }
            if landscape {
                // The original still portrait already supplies the OFF
                // paired image. Horizontal needs its own actual OFF capture.
                guard samePhoto(on:false),bridge.publish(stage+"-off-ready"),
                      await bridge.wait(seconds:100,condition:{bridge.received(stage+"-off-captured")}),
                      samePhoto(on:false),bridge.publish(stage+"-off-accepted") else {return false}
            }
            guard await chooseCurtain(displayed:false),samePhoto(on:true),bridge.publish(stage+"-on-ready"),
                  await bridge.wait(seconds:100,condition:{bridge.received(stage+"-on-captured")}),
                  samePhoto(on:true),bridge.publish(stage+"-on-accepted"),
                  await chooseCurtain(displayed:true),samePhoto(on:false),
                  bridge.publish(stage+"-restored") else {return false}
            return true
        }
        guard await captureCurtainStill(landscape:false) else {
            bridge.fail("half curtain portrait static paired native proof failed",category:category);return false
        }
        requestOrientation(true)
        guard await bridge.wait(seconds:35,condition:{
            windowScene.effectiveGeometry.interfaceOrientation.isLandscape &&
                probe.framedStillReady && probe.layoutReady(landscape:true)
        }),await captureCurtainStill(landscape:true) else {
            bridge.fail("half curtain landscape static paired native proof failed",category:category);return false
        }
        requestOrientation(false)
        guard await bridge.wait(seconds:35,condition:{
            windowScene.effectiveGeometry.interfaceOrientation.isPortrait &&
                probe.framedStillReady && probe.layoutReady(landscape:false)
        }),await chooseCurtain(displayed:false),probe.framedCurtain else {
            bridge.fail("half curtain actual portrait return before quiet failed",category:category);return false
        }
        // The ordinary explicit blackout must also remove the selected
        // curtain, not retain a photo or Canvas beneath its black surface.
        let visual=ClosedEyesVisualSmoke.shared
        guard let blackIntent=lightsOutIntent,requestLightsOut(blackIntent),
              await bridge.wait(seconds:25,condition:{
                  lightsOut && !halfCurtainRequested && !halfCurtainActive &&
                      probe.lightsOutUnloaded && !probe.framedCurtain && menu.absent &&
                      visual.single(.lightsOut) != nil && visual.absent(.scene)
              }),unchanged(),sound.sleepScheduleRevision==originalRevision,
              visual.single(.musicOwner)==originalMusic,
              !changeHalfCurtain(displayed:false,scene:.snow),
              bridge.publish("half-curtain-lights-out-released") else {
            bridge.fail("actual blackout did not remove the selected curtain and media",category:category);return false
        }
        restoreLightsOut()
        guard await bridge.wait(seconds:30,condition:{
            !lightsOut && !halfCurtainRequested && !halfCurtainActive && probe.framedStillReady &&
                !probe.framedCurtain && probe.layoutReady(landscape:false) && visual.absent(.lightsOut)
        }),curtainStateSame(),bridge.publish("half-curtain-lights-out-restored"),
              await chooseCurtain(displayed:false),probe.framedCurtain else {
            bridge.fail("actual blackout restoration replayed curtain or lost original state",category:category);return false
        }
        // A real quiet-window branch removes both interior and exterior,
        // not only hides the two newly drawn folds.
        manualQuiet=true
        guard await bridge.wait(seconds:25,condition:{
            probe.blackReady && menu.absent && !halfCurtainRequested && !halfCurtainActive && !probe.framedCurtain
        }),unchanged(),quiet,!changeHalfCurtain(displayed:false,scene:.snow),
              bridge.publish("half-curtain-quiet-released") else {return false}
        log.notice("bedroom snow quiet window removed the actual room and both media branches")
        guard bridge.publish("snow-bedroom-quiet-accepted") else {return false}
        // Explicitly return to original snow while keeping both clocks and
        // original dual natural players (no scene or audio change command).
        toggleSnowBedroom();still=false;manualQuiet=false
        guard await bridge.wait(seconds:30,condition:{probe.plainReady}),
              unchanged(),!snowBedroom,!still,!quiet,!halfCurtainRequested,!halfCurtainActive,
              !probe.framedCurtain,curtainStateSame() else {return false}
        log.notice("bedroom snow returned to original native full scene with exact focus sleep audio and original visual settings")
        return bridge.publish("snow-bedroom-complete")
    }

    @MainActor private func verifyIndependentBedroomDetails(bridge:PureControlsCaptureBridge,focus:FocusSession,
                                                              sleep:SleepTimerState,audio:AmbientSound.SleepControlAudioEvidence) async->Bool {
        let room=SnowBedroomSmoke.shared,details=SleepBreathingNativeSmoke.shared,visual=ClosedEyesVisualSmoke.shared
        let category="SleepWorkspaceSmoke"
        guard await bridge.wait(seconds:90,condition:{bridge.received("bedroom-details-start")}),
              bridge.received("snow-bedroom-complete"),!nightDetails,!snowBedroom,!quiet,!still,
              room.rememberOriginal(),let music=visual.single(.musicOwner),let sceneID=visual.single(.scene) else {return false}
        let revision=sound.sleepScheduleRevision,intent=sound.playbackControlIntent
        @MainActor func sameCurrentContext()->Bool {
            focusSnapshot()==focus && sound.sleepTimer==sleep && sound.sleepScheduleRevision==revision &&
                sound.playbackControlIntent==intent && sound.previewSleepControlAudio()==audio &&
                scene == .snow && chrome && !quiet && !still && !closedEyes && !lightsOut && !curtainVisible &&
                coverIsPresented && lightsOutOwnerActive && visual.single(.musicOwner)==music &&
                visual.single(.scene)==sceneID
        }
        // The old group released its earlier decoder. Start the new
        // independent case with the actual *current* unframed single AV,
        // never claim its identity survived the earlier quiet transition.
        guard sameCurrentContext(),bridge.publish("bedroom-details-baseline") else {return false}
        toggleSnowBedroom()
        guard await bridge.wait(seconds:30,condition:{
                  snowBedroom && room.framedReady && room.layoutReady(landscape:false) && sameCurrentContext()
              }) else {return false}
        let verified=await verifyBedroomDetails(bridge:bridge,focus:focus,sleep:sleep,audio:audio)
        // Rejected new evidence is independent only if an actual close and
        // return preserve the original real business and current AV state.
        // No synthetic reset, assignment to details or new timer.
        if nightDetails {
            guard sameCurrentContext(),
                  await bridge.wait(seconds:20,condition:{details.reveal(part:.details,displayed:true) && details.ready(part:.details,displayed:true)}),
                  details.choose(part:.details,displayed:true),
                  await bridge.wait(seconds:25,condition:{
                      !nightDetails && room.framedReady && room.layoutReady(landscape:false) && sameCurrentContext()
                  }) else {return false}
        }
        guard !nightDetails,room.framedReady,room.layoutReady(landscape:false),sameCurrentContext() else {return false}
        toggleSnowBedroom()
        guard await bridge.wait(seconds:30,condition:{
                  !snowBedroom && room.sameOriginalPlainReady && sameCurrentContext() &&
                      SnowBedroomDetailsNativeSmoke.shared.absent
              }) else {return false}
        if verified {
            return bridge.publish("bedroom-details-unframed") && bridge.publish("bedroom-details-complete")
        }
        Logger(subsystem:"com.focushaven.study",category:category)
            .error("independent bedroom details rejected; actual ordinary scene and real controls safely restored")
        return bridge.publish("bedroom-details-rejected-restored")
    }

    @MainActor private func verifyBedroomDetails(bridge:PureControlsCaptureBridge,focus:FocusSession,
                                                   sleep:SleepTimerState,audio:AmbientSound.SleepControlAudioEvidence) async->Bool {
        let category="SleepWorkspaceSmoke",room=SnowBedroomSmoke.shared,details=SleepBreathingNativeSmoke.shared
        let native=SnowBedroomDetailsNativeSmoke.shared,visual=ClosedEyesVisualSmoke.shared
        @MainActor func reject(_ reason:String) async->Bool {
            let log=Logger(subsystem:"com.focushaven.study",category:category)
            log.error("bedroom details rejected: \(reason,privacy:.public)")
            log.error("bedroom details native measurements: \(native.diagnostic,privacy:.public)")
            log.error("bedroom details actual original media: \(room.captureDiagnostic(landscape:false),privacy:.public)")
            // Preserve this actual rejected presentation briefly for its
            // separate diagnostic, never a successful capture receipt.
            bridge.diagnostic("bedroom-details-rejected",reason+"\n"+native.diagnostic+"\n"+room.captureDiagnostic(landscape:false))
            if bridge.publish("bedroom-details-rejected") {
                _=await bridge.wait(seconds:22,condition:{bridge.received("bedroom-details-diagnostic-captured")})
            }
            return false
        }
        guard !nightDetails,native.absent,room.framedReady,room.layoutReady(landscape:false),
              let opening=room.mountedOpening,let viewport=room.mountedViewportFrame,
              let music=visual.single(.musicOwner),let sceneID=visual.single(.scene),
              let deadline=sleep.deadline,deadline>Date.now,
              let window=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                  .first(where:{$0.activationState == .foregroundActive})?.windows.first(where:{$0.isKeyWindow}),
              window.windowScene?.effectiveGeometry.interfaceOrientation.isPortrait==true else {return await reject("original native bedroom or owner missing")}
        let revision=sound.sleepScheduleRevision,intent=sound.playbackControlIntent
        let originalScene=sceneKey,originalDim=dim,originalDuration=minutes,originalVolume=sound.volume,originalBlend=sound.blendFraction
        let originalFade=sound.sleepFadeSeconds
        let originalBreathing=UserDefaults.standard.bool(forKey:"sleep.breathing")
        let settingsKeys=["appearance.sleepDim","sleep.dimFinal","sleep.autoDim","sleep.dimLead","ambient.sleepFadeSeconds","sleep.blankOnComplete","sleep.durationMinutes","scene.v1"]
        let defaults=UserDefaults.standard
        let settings=settingsKeys.map {defaults.object(forKey:$0) as? NSObject}
        let exterior=CGRect(x:viewport.minX+CGFloat(opening.x),y:viewport.minY+CGFloat(opening.y),
                            width:CGFloat(opening.width),height:CGFloat(opening.height))
        @MainActor func unchanged()->Bool {
            focusSnapshot()==focus && sound.sleepTimer==sleep && sound.sleepScheduleRevision==revision &&
                sound.playbackControlIntent==intent && sound.previewSleepControlAudio()==audio &&
                sound.volume==originalVolume && sound.blendFraction==originalBlend && sound.sleepFadeSeconds==originalFade &&
                sceneKey==originalScene && dim==originalDim && minutes==originalDuration && snowBedroom && chrome && !quiet && !still &&
                !closedEyes && !lightsOut && !curtainVisible && coverIsPresented && lightsOutOwnerActive &&
                visual.single(.musicOwner)==music && visual.single(.scene)==sceneID &&
                visual.single(.clock) != nil && visual.single(.periodic) != nil &&
                room.framedReady && room.mountedOpening==opening && room.mountedViewportFrame==viewport &&
                room.layoutReady(landscape:false) && defaults.bool(forKey:"sleep.breathing")==originalBreathing &&
                settingsKeys.map({defaults.object(forKey:$0) as? NSObject})==settings
        }
        var actualFailure="not evaluated"
        @MainActor func actual()->SnowBedroomDetailsNativeSmoke.Proof? {
            actualFailure="details=\(nightDetails) unchanged=\(unchanged()) focus=\(focusSnapshot()==focus) timer=\(sound.sleepTimer==sleep) rev=\(sound.sleepScheduleRevision==revision) audio=\(sound.previewSleepControlAudio()==audio) sceneOwner=\(visual.single(.scene)==sceneID) music=\(visual.single(.musicOwner)==music) clock=\(visual.single(.clock) != nil) periodic=\(visual.single(.periodic) != nil) layout=\(room.layoutReady(landscape:false))"
            guard nightDetails,unchanged(),let detailView=details.visibleView(part:.details,displayed:true) else {return nil}
            actualFailure="native measured proof"
            guard let proof=native.proof(window:window,intent:intent,timer:sleep,revision:revision,detailsView:detailView),
                  proof.clockRect.minY>exterior.maxY+1,proof.cutoffRect.minY>exterior.maxY+1,
                  proof.stopRect.minY>exterior.maxY+1,proof.viewportRect.minY>=proof.stopRect.maxY,
                  proof.viewportRect.minY>exterior.maxY+1 else {return nil}
            return proof
        }
        guard await bridge.wait(seconds:15,condition:{
                  unchanged() && details.ready(part:.details,displayed:false) &&
                      native.originalStopRect(window:window,intent:intent).map{$0.minY>exterior.maxY+1}==true
              }),
              details.choose(part:.details,displayed:false),
              await bridge.wait(seconds:25,condition:{actual()?.cancelVisible==false}),
              let before=actual(),!before.cancelVisible,
              bridge.publish("bedroom-details-ready"),
              await bridge.wait(seconds:90,condition:{
                  bridge.received("bedroom-details-captured") || bridge.received("bedroom-details-host-abort")
              }),bridge.received("bedroom-details-captured"),!bridge.received("bedroom-details-host-abort"),
              let captured=actual(),captured.sameControls(as:before),!captured.cancelVisible,
              abs(captured.offset-before.offset)<1,bridge.publish("bedroom-details-accepted") else {
            return await reject("measured fixed original controls and actual expanded capture missing: "+actualFailure)
        }
        // Scroll the actual deep existing cancel-only button into view;
        // do not activate it or alter any real timing or audio state.
        // UIScrollView can settle after scrollRectToVisible returns.
        // Only the real later visible target/changed offset/IDs count.
        _=native.revealCancel(captured)
        guard await bridge.wait(seconds:15,condition:{
                  guard let after=actual() else {return false}
                  return after.sameControls(as:before) && after.cancelVisible && abs(after.offset-before.offset)>1
              }),bridge.publish("bedroom-details-scrolled"),
              details.choose(part:.details,displayed:true),
              await bridge.wait(seconds:25,condition:{
                  !nightDetails && native.absent && unchanged() && details.ready(part:.details,displayed:false) &&
                      native.originalStopRect(window:window,intent:intent).map{$0.minY>exterior.maxY+1}==true
              }),bridge.publish("bedroom-details-restored") else {
            return await reject("actual settings scroll, always-visible Stop, or explicit collapse missing")
        }
        return true
    }

    /// After all original bedroom/pure/Stop and actual idle level checks,
    /// exercise the very same visible scene selection with no audio request.
    @MainActor private func verifyCalmSleepTransitions(bridge:PureControlsCaptureBridge,originalFocus:FocusSession) async ->Bool {
        let category="SleepWorkspaceSmoke",probe=SleepSceneTransitionSmoke.shared
        let original=scene,oldQuiet=manualQuiet,oldStill=still,oldBedroom=snowBedroom
        let originalTimer=sound.sleepTimer,originalIntent=sound.playbackControlIntent
        let oldVolume=sound.volume,oldBlend=sound.blendFraction,oldSource=sound.overrideScene,oldLayer=sound.layerScene
        @MainActor func unchanged()->Bool {
            sound.previewSleepControlStopped() && sound.sleepTimer==originalTimer && sound.playbackControlIntent==originalIntent &&
                focusSnapshot()==originalFocus && manualQuiet==oldQuiet && still==oldStill && snowBedroom==oldBedroom &&
                sound.volume==oldVolume && sound.blendFraction==oldBlend && sound.overrideScene==oldSource && sound.layerScene==oldLayer
        }
        guard original == .snow,chrome,!quiet,!still,!snowBedroom,elaborate,
              UserDefaults.standard.volatileDomain(forName:UserDefaults.argumentDomain)["scene.v1"]==nil,
              UserDefaults.standard.string(forKey:"scene.v1")==original.rawValue,
              ProcessInfo.processInfo.thermalState != .serious,ProcessInfo.processInfo.thermalState != .critical,
              unchanged() else {bridge.fail("calm scene fixture requires writable original idle snow and ordinary motion budget",category:category);return false}
        guard await bridge.wait(seconds:20,condition:{probe.owner(for:original) != nil}),
              let sceneOwner=probe.owner(for:original) else {
            bridge.fail("actual original sleep scene native owner missing: "+probe.diagnostics,category:category);return false
        }
        defer {if scene != original {selectSleepScene(original)}}
        probe.expect(from:original,to:.ocean)
        selectSleepScene(.ocean)
        guard await bridge.wait(seconds:12,condition:{
            probe.complete && probe.owner(for:.ocean)==sceneOwner && scene == .ocean &&
                UserDefaults.standard.string(forKey:"scene.v1")==AmbientScene.ocean.rawValue && unchanged()
        }),
              bridge.publish("sleep-calm-scene-out") else {
            bridge.fail("actual sleep outgoing cached photo did not fade at fixed scale or release: "+probe.diagnostics+" sameLogicalOwner=\(probe.owner(for:.ocean)==sceneOwner) unchanged=\(unchanged()) sceneChanged=\(scene == .ocean)",category:category);return false
        }
        probe.expect(from:.ocean,to:original)
        selectSleepScene(original)
        guard await bridge.wait(seconds:12,condition:{
            probe.complete && probe.owner(for:original)==sceneOwner && scene==original &&
                UserDefaults.standard.string(forKey:"scene.v1")==original.rawValue && unchanged()
        }),
              bridge.publish("sleep-calm-scene-restored") else {
            bridge.fail("actual sleep return cached photo did not fade at fixed scale or release: "+probe.diagnostics+" sameLogicalOwner=\(probe.owner(for:original)==sceneOwner) unchanged=\(unchanged()) sceneRestored=\(scene==original)",category:category);return false
        }
        Logger(subsystem:"com.focushaven.study",category:category)
            .notice("actual sleep scene photographs faded in place and both outgoing layers were removed without restarting sound")
        return true
    }

    @MainActor private func verifyGentleOnset(bridge:PureControlsCaptureBridge,originalFocus:FocusSession) async ->Bool {
        let category="SleepWorkspaceSmoke",originalSetting=sound.gentleSleepOnsetEnabled
        let originalScene=sceneKey,source=sound.overrideScene,layer=sound.layerScene
        let originalVolume=sound.volume,blend=sound.blendFraction
        @MainActor func unchanged()->Bool {
            focusSnapshot()==originalFocus && sceneKey==originalScene && sound.overrideScene==source &&
                sound.layerScene==layer && sound.volume==originalVolume && sound.blendFraction==blend
        }
        guard sound.previewSleepControlStopped(),unchanged() else {return false}
        defer {sound.stop();sound.gentleSleepOnsetEnabled=originalSetting}
        // Existing setting only; actual production relative-start handler.
        sound.gentleSleepOnsetEnabled=true
        guard sound.previewSleepControlStopped(),
              sound.startSleepTimer(relative:SleepRelativeStartDraft(revision:sound.sleepScheduleRevision,minutes:30),scene:scene) else {
            bridge.fail("actual fresh gentle sleep did not start",category:category);return false
        }
        let timer=sound.sleepTimer
        guard sound.previewGentleOnsetInProgress,timer.isActive,
              await bridge.wait(seconds:22,condition:{
                  sound.previewGentleOnsetVerified && sound.sleepTimer==timer && unchanged()
              }),let originalAudio=sound.previewSleepControlAudio(),let deadline=timer.deadline,
              bridge.publish("sleep-gentle-onset-verified") else {
            bridge.fail("actual dual original gentle gain commands or original cutoff missing: "+sound.previewGentleOnsetDiagnostics+" unchanged=\(unchanged())",category:category);return false
        }
        // Attaching a cutoff to the original already-playing pair never
        // re-enters the initial envelope or replaces its players.
        guard SleepControlActions.cancelOnly(sound,deadline:deadline,revision:sound.sleepScheduleRevision),
              sound.previewSleepControlAudio()==originalAudio,
              sound.startSleepTimer(relative:SleepRelativeStartDraft(revision:sound.sleepScheduleRevision,minutes:30),scene:scene),
              sound.sleepTimer.isActive,!sound.previewGentleOnsetInProgress,
              sound.previewSleepControlAudio()==originalAudio,unchanged(),
              bridge.publish("sleep-gentle-onset-attach-verified"),
              SleepControlActions.stopNow(sound,intent:sound.playbackControlIntent),
              sound.previewSleepControlStopped() else {
            bridge.fail("actual cutoff attachment restarted gentle onset or original sound",category:category);return false
        }
        // A second explicit fresh start can be interrupted by the real
        // immediate Stop during onset, not a natural completion.
        guard sound.startSleepTimer(relative:SleepRelativeStartDraft(revision:sound.sleepScheduleRevision,minutes:30),scene:scene),
              sound.previewGentleOnsetInProgress,
              SleepControlActions.stopNow(sound,intent:sound.playbackControlIntent),
              sound.previewSleepControlStopped(),!sound.previewGentleOnsetInProgress,unchanged(),
              bridge.publish("sleep-gentle-onset-stop-verified") else {
            bridge.fail("actual immediate stop during beginning left playback or false arrival",category:category);return false
        }
        Logger(subsystem:"com.focushaven.study",category:category)
            .notice("actual original dual gentle gain commands and cutoff verified; existing audio attach did not re-enter and explicit stop released both")
        return true
    }

    @MainActor private func verifyClosedEyesAudioException(bridge:PureControlsCaptureBridge,
                                                          originalFocus:FocusSession) async->Bool {
        let category="SleepWorkspaceSmoke",probe=ClosedEyesVisualSmoke.shared
        let originalScene=sceneKey,originalQuiet=manualQuiet,originalStill=still,originalBedroom=snowBedroom
        let originalChrome=chrome,originalDetails=nightDetails
        let originalLevel=sound.volume,originalBlend=sound.blendFraction,source=sound.overrideScene,layer=sound.layerScene
        let originalFade=sound.sleepFadeSeconds,originalLead=sound.sleepNightWindowMinutes
        @MainActor func unchanged()->Bool {
            focusSnapshot()==originalFocus && sceneKey==originalScene && manualQuiet==originalQuiet &&
                still==originalStill && snowBedroom==originalBedroom && chrome==originalChrome && nightDetails==originalDetails &&
                sound.volume==originalLevel && sound.blendFraction==originalBlend && sound.overrideScene==source &&
                sound.layerScene==layer && sound.sleepFadeSeconds==originalFade && sound.sleepNightWindowMinutes==originalLead &&
                !curtainVisible
        }
        guard !closedEyes,sound.previewSleepControlStopped(),probe.noticeAbsent,unchanged(),
              sound.startSleepTimer(relative:SleepRelativeStartDraft(revision:sound.sleepScheduleRevision,minutes:30),scene:scene),
              await bridge.wait(seconds:20,condition:{sound.previewSleepControlAudio() != nil &&
                  probe.single(.clock) != nil && probe.single(.periodic) != nil}),
              let sceneOwner=probe.single(.scene),let musicOwner=probe.single(.musicOwner),
              let originalAudio=sound.previewSleepControlAudio(),sound.sleepTimer.isActive,requestClosedEyes() else {
            bridge.fail("actual closed-eye exception fixture original active dual sources or ordinary owner absent",category:category);return false
        }
        let timer=sound.sleepTimer,revision=sound.sleepScheduleRevision
        @MainActor func closedReady()->Bool {
            closedEyes && unchanged() && probe.single(.restore) != nil &&
                probe.absent(.clock) && probe.absent(.periodic) &&
                probe.single(.scene)==sceneOwner && probe.single(.musicOwner)==musicOwner &&
                !previewSleepDockMounted && previewMasterButtons.isEmpty
        }
        guard await bridge.wait(seconds:20,condition:{closedReady() && probe.single(.stop) != nil && probe.noticeAbsent}),
              sound.previewSleepControlAudio()==originalAudio,sound.sleepTimer==timer,
              sound.sleepScheduleRevision==revision,bridge.publish("closed-exception-normal-hidden"),
              sound.previewClosedEyesHold(),
              let pending=SleepClosedEyesAudioNotice.resolve(closedEyes:true,curtainVisible:false,output:sound.outputPresentation),
              sound.outputPresentation == .awaitingSystem,
              await bridge.wait(seconds:20,condition:{closedReady() && probe.single(.stop) != nil && probe.hasNotice(pending)}),
              sound.sleepTimer==timer,sound.sleepScheduleRevision==revision,
              sound.previewVisualOnlyAwaitingWithoutPlayers,bridge.publish("closed-exception-awaiting") else {
            bridge.fail("actual pending recovery did not mount a truthful quiet hint with unchanged cutoff and no playing AVs",category:category);return false
        }
        let expectedStop=AmbientSafetyStopNotice(cause:.systemResumeNotPermitted,cancelledSleepSchedule:true)
        guard sound.previewClosedEyesRejectRecovery(),
              let stopped=SleepClosedEyesAudioNotice.resolve(closedEyes:true,curtainVisible:false,output:sound.outputPresentation),
              sound.outputPresentation == .safetyStopped(expectedStop),
              await bridge.wait(seconds:20,condition:{closedReady() && probe.absent(.stop) && probe.hasNotice(stopped)}),
              sound.previewSleepControlStopped(),sound.pureStopIntent==nil,bridge.publish("closed-exception-safety-stop") else {
            bridge.fail("actual safety stop did not remove original cutoff/players and mount truthful still-closed explanation",category:category);return false
        }
        restoreClosedEyes()
        guard await bridge.wait(seconds:20,condition:{
            !closedEyes && probe.noticeAbsent && probe.single(.clock) != nil && probe.absent(.periodic) &&
                probe.absent(.restore) && probe.absent(.stop) && previewSleepDockMounted
        }),unchanged(),probe.single(.scene)==sceneOwner,probe.single(.musicOwner)==musicOwner,
              sound.outputPresentation == .safetyStopped(expectedStop),sound.previewSleepControlStopped() else {
            bridge.fail("actual explicit restore changed the safety stop, restarted sound or failed to remove quiet hint",category:category);return false
        }
        sound.stop()
        guard sound.outputPresentation == .silent,sound.previewSleepControlStopped(),unchanged(),
              bridge.publish("closed-exception-restored") else {
            bridge.fail("actual closed-eye exception fixture did not return to original stopped state",category:category);return false
        }
        Logger(subsystem:"com.focushaven.study",category:category)
            .notice("actual closed-eye exception showed truthful pending and safety-stop captions without readout or automatic sound; fixture input, not hardware")
        return true
    }

    @MainActor private func verifyBedsideVolume(_ mode:SleepMasterVolumeSmokeMode,bridge:PureControlsCaptureBridge,
                                               originalFocus:FocusSession,originalSleep:SleepTimerState,
                                               originalAudio:AmbientSound.SleepControlAudioEvidence?) async ->Bool {
        let prefix="bedside-volume-"+mode.rawValue
        let priorScene=sceneKey,priorQuiet=manualQuiet,priorStill=still,priorBedroom=snowBedroom
        let priorMaster=sound.volume,priorBlend=sound.blendFraction,priorSource=sound.overrideScene,priorLayer=sound.layerScene
        let priorFade=sound.sleepFadeSeconds,priorLead=sound.sleepNightWindowMinutes,priorIntent=sound.playbackControlIntent
        @MainActor func unchanged()->Bool {
            focusSnapshot()==originalFocus && sound.sleepTimer==originalSleep &&
                sound.playbackControlIntent==priorIntent && sceneKey==priorScene &&
                manualQuiet==priorQuiet && still==priorStill && snowBedroom==priorBedroom &&
                sound.volume==priorMaster && sound.blendFraction==priorBlend && sound.overrideScene==priorSource &&
                sound.layerScene==priorLayer && sound.sleepFadeSeconds==priorFade && sound.sleepNightWindowMinutes==priorLead &&
                !curtainVisible && chrome
        }
        let category="SleepWorkspaceSmoke"
        guard await bridge.wait(seconds:12,condition:{previewMasterButtons.count==1 && masterVolumeRequest==nil}),
              unchanged() else {
            bridge.fail("actual original bedside button or independent state missing before presentation",category:category);return false
        }
        var request=SleepMasterVolumeRequest()
        request.previewMode=mode;previewMasterVolumeDismissed=false
        guard bridge.publish(prefix+"-requested") else {return false}
        // The identical actual presentation path as the mounted 44pt control.
        openMasterVolume(request)
        guard masterVolumeRequest?.id==request.id else {
            bridge.fail("actual bedside presentation owner refused request",category:category);return false
        }
        let resolved=await bridge.wait(seconds:50,condition:{
            bridge.received("failure") ||
                (masterVolumeRequest==nil && previewMasterVolumeDismissed && bridge.received(prefix+"-restored"))
        })
        // A precise inner failure remains the authoritative diagnostic,
        // not a second outer failure replacing it 50 seconds later.
        if bridge.received("failure") {return false}
        guard resolved,unchanged(),previewMasterButtons.count==1,
              bridge.received(prefix+"-editor-task"),bridge.received(prefix+"-mounted"),bridge.received(prefix+"-zero"),
              (mode == .active ? sound.previewSleepControlAudio()==originalAudio:sound.previewSleepControlStopped()) else {
            let details="resolved=\(resolved) itemCleared=\(masterVolumeRequest==nil) dismissed=\(previewMasterVolumeDismissed) editorTask=\(bridge.received(prefix+"-editor-task")) mounted=\(bridge.received(prefix+"-mounted")) zero=\(bridge.received(prefix+"-zero")) restored=\(bridge.received(prefix+"-restored")) unchanged=\(unchanged()) buttonCount=\(previewMasterButtons.count) audioSame=\(mode == .active ? sound.previewSleepControlAudio()==originalAudio:sound.previewSleepControlStopped())"
            bridge.fail("actual bedside request or dismissal failed: "+details,category:category);return false
        }
        return bridge.publish(prefix+"-accepted")
    }

    @MainActor private func verifyClosedEyesCapture(bridge:PureControlsCaptureBridge,focus:FocusSession,
                                                     timer:SleepTimerState,audio:AmbientSound.SleepControlAudioEvidence) async->Bool {
        let category="SleepWorkspaceSmoke",probe=ClosedEyesVisualSmoke.shared
        let originalScene=sceneKey,originalQuiet=manualQuiet,originalStill=still,originalBedroom=snowBedroom
        let originalChrome=chrome,originalDetails=nightDetails
        let originalRevision=sound.sleepScheduleRevision,originalDim=dim,originalBreathing=breathing,originalBlank=blankOnComplete
        @MainActor func unchanged()->Bool {
            focusSnapshot()==focus && sound.sleepTimer==timer && sound.sleepScheduleRevision==originalRevision &&
                sound.previewSleepControlAudio()==audio &&
                sceneKey==originalScene && manualQuiet==originalQuiet && still==originalStill && snowBedroom==originalBedroom &&
                chrome==originalChrome && nightDetails==originalDetails && dim==originalDim &&
                breathing==originalBreathing && blankOnComplete==originalBlank && !curtainVisible
        }
        guard !closedEyes,unchanged(),
              await bridge.wait(seconds:20,condition:{
                  probe.single(.scene) != nil && probe.single(.musicOwner) != nil &&
                      probe.single(.clock) != nil && probe.single(.periodic) != nil
              }),let sceneID=probe.single(.scene),let ownerID=probe.single(.musicOwner),requestClosedEyes() else {
            bridge.fail("actual original sleep readout/scene or closed-eye action unavailable",category:category);return false
        }
        @MainActor func closedReady()->Bool {
            closedEyes && unchanged() && probe.absent(.clock) && probe.absent(.periodic) &&
                probe.single(.restore) != nil && probe.single(.stop) != nil &&
                probe.single(.scene)==sceneID && probe.single(.musicOwner)==ownerID &&
                !previewSleepDockMounted && previewMasterButtons.isEmpty
        }
        guard await bridge.wait(seconds:25,condition:{closedReady()}),bridge.publish("closed-eyes-ready"),
              await bridge.wait(seconds:125,condition:{
                  if bridge.received("failure") {return false}
                  if bridge.received("closed-eyes-retry-request"),!bridge.received("closed-eyes-retry-ready") {
                      guard closedReady() else {
                          bridge.fail("closed-eye host retry lost the original actual view or state",category:category);return false
                      }
                      guard bridge.publish("closed-eyes-retry-ready") else {return false}
                  }
                  return bridge.received("closed-eyes-captured")
              }),closedReady(),bridge.publish("closed-eyes-accepted") else {
            bridge.fail("closed-eye capture did not retain actual mounted controls and absence of the periodic clock",category:category);return false
        }
        restoreClosedEyes()
        guard await bridge.wait(seconds:25,condition:{
                  !closedEyes && probe.single(.clock) != nil && probe.single(.periodic) != nil &&
                      probe.absent(.restore) && probe.absent(.stop) && previewSleepDockMounted
              }),unchanged(),probe.single(.scene)==sceneID,probe.single(.musicOwner)==ownerID,
              bridge.publish("closed-eyes-restored") else {
            bridge.fail("explicit restore did not recover original actual countdown without audio or timer changes",category:category);return false
        }
        Logger(subsystem:"com.focushaven.study",category:category)
            .notice("actual closed eyes removed the periodic readout and dock, retained real scene, two players, deadline and music owner, and restored them")
        return true
    }

    /// A real snow AV exterior established by the original bedroom fixture.
    /// Explicit blackout unmounts it completely; restoration may create one
    /// fresh player, while the actual two natural-sound players never change.
    @MainActor private func verifyLightsOutCapture(bridge:PureControlsCaptureBridge,focus:FocusSession,
                                                   timer:SleepTimerState,audio:AmbientSound.SleepControlAudioEvidence) async->Bool {
        let category="SleepWorkspaceSmoke",probe=ClosedEyesVisualSmoke.shared,media=SnowBedroomSmoke.shared
        let revision=sound.sleepScheduleRevision,originalScene=sceneKey,originalQuiet=manualQuiet,originalStill=still
        let originalBedroom=snowBedroom,originalChrome=chrome,originalDetails=nightDetails
        let originalDim=dim,originalBreathing=breathing,originalBlank=blankOnComplete
        @MainActor func unchanged()->Bool {
            focusSnapshot()==focus && sound.sleepTimer==timer && sound.sleepScheduleRevision==revision &&
                sound.previewSleepControlAudio()==audio && sceneKey==originalScene && manualQuiet==originalQuiet &&
                still==originalStill && snowBedroom==originalBedroom && chrome==originalChrome &&
                nightDetails==originalDetails && dim==originalDim && breathing==originalBreathing &&
                blankOnComplete==originalBlank && !curtainVisible
        }
        @MainActor func fail(_ reason:String)->Bool {bridge.fail(reason,category:category);return false}
        guard !lightsOut,!closedEyes,unchanged(),
              await bridge.wait(seconds:25,condition:{
                  media.plainReady && probe.single(.scene) != nil && probe.single(.clock) != nil &&
                      probe.single(.periodic) != nil && probe.single(.musicOwner) != nil
              }),media.rememberOriginal(),let music=probe.single(.musicOwner),
              let displayed=lightsOutIntent,requestLightsOut(displayed) else {
            return fail("actual ordinary snow player or explicit lights-out owner unavailable")
        }
        @MainActor func darkReady()->Bool {
            lightsOut && unchanged() && media.lightsOutUnloaded &&
                probe.absent(.scene) && probe.absent(.clock) && probe.absent(.periodic) &&
                probe.single(.restore) != nil && probe.single(.stop) != nil && probe.single(.exit) != nil &&
                probe.single(.lightsOut) != nil && probe.single(.musicOwner)==music &&
                !previewSleepDockMounted && previewMasterButtons.isEmpty
        }
        guard await bridge.wait(seconds:25,condition:{darkReady() && !closedEyes}),
              bridge.publish("lights-out-ready"),
              await bridge.wait(seconds:120,condition:{bridge.received("lights-out-captured")}),
              darkReady(),!closedEyes,bridge.publish("lights-out-accepted") else {
            return fail("actual full black branch, released exterior, safe controls, dual audio or capture missing")
        }
        restoreLightsOut()
        guard await bridge.wait(seconds:35,condition:{
                  !lightsOut && !closedEyes && media.lightsOutReplacementReady &&
                      probe.single(.scene) != nil && probe.single(.clock) != nil && probe.single(.periodic) != nil &&
                      probe.absent(.lightsOut) && probe.absent(.restore) && probe.absent(.exit) &&
                      probe.single(.musicOwner)==music && previewSleepDockMounted
              }),unchanged(),bridge.publish("lights-out-restored"),media.rememberOriginal(),
              requestClosedEyes(),await bridge.wait(seconds:15,condition:{
                  closedEyes && !lightsOut && media.plainReady && probe.absent(.clock) && probe.absent(.periodic)
              }),let second=lightsOutIntent,requestLightsOut(second),
              await bridge.wait(seconds:25,condition:{darkReady() && closedEyes}),
              bridge.publish("lights-out-from-closed") else {
            return fail("explicit ordinary restoration or subsequent closed-eye blackout lost actual scene or state")
        }
        restoreLightsOut()
        guard await bridge.wait(seconds:35,condition:{
                  !lightsOut && closedEyes && media.lightsOutReplacementReady &&
                      probe.single(.scene) != nil && probe.absent(.clock) && probe.absent(.periodic) &&
                      probe.single(.restore) != nil && probe.single(.stop) != nil &&
                      probe.absent(.lightsOut) && probe.single(.musicOwner)==music
              }),unchanged(),bridge.publish("lights-out-closed-restored") else {
            return fail("explicit lights-out restoration did not retain the prior closed-eye layout")
        }
        restoreClosedEyes()
        guard await bridge.wait(seconds:25,condition:{
                  !closedEyes && !lightsOut && probe.single(.clock) != nil && probe.single(.periodic) != nil &&
                      probe.absent(.restore) && probe.absent(.stop) && previewSleepDockMounted
              }),unchanged(),probe.single(.musicOwner)==music,media.plainReady,
              bridge.publish("lights-out-complete") else {return fail("original ordinary night did not return")}
        return true
    }

    /// Separate repeat of the already archived ordinary/closed-eye blackout.
    /// Uses the existing still-active real night, not a second timer.
    @MainActor private func verifyBlackoutAppointment(bridge:PureControlsCaptureBridge,focus:FocusSession,
        timer:SleepTimerState,audio:AmbientSound.SleepControlAudioEvidence) async->Bool {
        let category="SleepWorkspaceSmoke"
        let proof=SleepBlackoutAppointmentSmoke.shared,probe=ClosedEyesVisualSmoke.shared,media=SnowBedroomSmoke.shared
        guard bridge.received("lights-out-complete"),
              await bridge.wait(seconds:30,condition:{bridge.received("blackout-appointment-start")}),
              let deadline=timer.deadline,let owner=directStartOwner.current(),
              let window=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                .filter({$0.activationState == .foregroundActive}).flatMap({$0.windows}).first(where:{$0.isKeyWindow}),
              let music=probe.single(.musicOwner),let intent=lightsOutIntent,
              sound.sleepTimer==timer,sound.previewSleepControlAudio()==audio,focusSnapshot()==focus,
              proof.captionAbsent,media.plainReady,media.rememberOriginal(),!closedEyes,!lightsOut else {
            bridge.fail("actual initial blackout appointment owner, old archive or same timer unavailable",category:category);return false
        }
        let revision=sound.sleepScheduleRevision,originalScene=sceneKey,originalPlayback=sound.playbackControlIntent
        let originalQuiet=manualQuiet,originalStill=still,originalBedroom=snowBedroom,originalChrome=chrome
        let originalVolume=sound.volume,originalBlend=sound.blendFraction
        let source=sound.overrideScene,layer=sound.layerScene
        guard let expected=SleepBlackoutAppointment(timer:timer,revision:revision,at:.now,lightsOut:true,
                closedEyes:false,curtainVisible:false,ownerActive:true,playing:true,hasScheduledStop:true) else {
            bridge.fail("actual blackout had no valid future appointment",category:category);return false
        }
        let text="预约停声 · "+deadline.formatted(date:.abbreviated,time:.shortened)
        @MainActor func unchanged()->Bool {
            guard let current=directStartOwner.current(),current.0==owner.0,current.1==owner.1 else {return false}
            return focusSnapshot()==focus && sound.sleepTimer==timer && sound.sleepTimer.deadline==deadline &&
                sound.sleepScheduleRevision==revision && sound.playbackControlIntent==originalPlayback &&
                sound.previewSleepControlAudio()==audio && sceneKey==originalScene && manualQuiet==originalQuiet &&
                still==originalStill && snowBedroom==originalBedroom && chrome==originalChrome &&
                sound.volume==originalVolume && sound.blendFraction==originalBlend &&
                sound.overrideScene==source && sound.layerScene==layer && lightsOutOwnerActive &&
                probe.single(.musicOwner)==music && !curtainVisible
        }
        @MainActor func dark()->Bool {
            lightsOut && !closedEyes && unchanged() && media.lightsOutUnloaded &&
                probe.single(.lightsOut) != nil && probe.absent(.scene) && probe.absent(.clock) &&
                probe.absent(.periodic) && probe.single(.restore) != nil && probe.single(.stop) != nil &&
                probe.single(.exit) != nil && !previewSleepDockMounted &&
                proof.mounted(expected,text:text,window:window) &&
                proof.action(intent,restore:true,window:window) != nil && proof.action(intent,restore:false,window:window) != nil
        }
        guard requestLightsOut(intent),
              await bridge.wait(seconds:25,condition:{dark()}),
              bridge.publish("blackout-appointment-ready"),
              await bridge.wait(seconds:100,condition:{bridge.received("blackout-appointment-captured")}),
              dark(),bridge.publish("blackout-appointment-accepted"),
              let restore=proof.action(intent,restore:true,window:window),restore(),
              await bridge.wait(seconds:35,condition:{
                  !lightsOut && !closedEyes && unchanged() && proof.captionAbsent &&
                      media.lightsOutReplacementReady && probe.absent(.lightsOut) &&
                      probe.single(.scene) != nil && probe.single(.clock) != nil && probe.single(.periodic) != nil &&
                      previewSleepDockMounted
              }),!restore(),bridge.publish("blackout-appointment-restored") else {
            bridge.fail("actual appointment caption, all native black controls, original state or restoration missing",category:category);return false
        }
        return true
    }

    @MainActor private func verifyUntimedRestCapture(bridge:PureControlsCaptureBridge,originalFocus:FocusSession) async->Bool {
        let category="SleepWorkspaceSmoke",probe=ClosedEyesVisualSmoke.shared,media=SnowBedroomSmoke.shared
        let originalScene=sceneKey,originalQuiet=manualQuiet,originalStill=still,originalBedroom=snowBedroom
        let originalChrome=chrome,originalDetails=nightDetails,originalMinutes=minutes,originalDim=dim,originalBreathing=breathing
        let originalBlank=blankOnComplete,originalVolume=sound.volume,originalBlend=sound.blendFraction
        let originalSource=sound.overrideScene,originalLayer=sound.layerScene,originalFade=sound.sleepFadeSeconds
        let originalLead=sound.sleepNightWindowMinutes
        @MainActor func unchanged()->Bool {
            focusSnapshot()==originalFocus && sceneKey==originalScene && manualQuiet==originalQuiet &&
                still==originalStill && snowBedroom==originalBedroom && chrome==originalChrome && nightDetails==originalDetails &&
                minutes==originalMinutes && dim==originalDim && breathing==originalBreathing && blankOnComplete==originalBlank &&
                sound.volume==originalVolume && sound.blendFraction==originalBlend && sound.overrideScene==originalSource &&
                sound.layerScene==originalLayer && sound.sleepFadeSeconds==originalFade && sound.sleepNightWindowMinutes==originalLead &&
                coverIsPresented && lightsOutOwnerActive && !curtainVisible && !closedEyes && !lightsOut
        }
        @MainActor func fail(_ stage:String)->Bool {
            let details="stage=\(stage) unchanged=\(unchanged()) active=\(untimedRestActive) requested=\(untimedRestRequested) timed=\(sound.sleepTimer.isActive) playing=\(sound.isPlaying) waiting=\(sound.isAwaitingResume) dock=\(previewSleepDockMounted) clock=\(!probe.absent(.clock)) periodic=\(!probe.absent(.periodic)) entry=\(probe.single(.untimedEntry) != nil) restore=\(probe.single(.untimedRestore) != nil) scene=\(media.sameOriginalPlainReady)"
            bridge.fail("actual untimed sitting failed: "+details,category:category)
            return false
        }
        guard await bridge.wait(seconds:25,condition:{
            sound.previewSleepControlStopped() && unchanged() && media.plainReady &&
                previewSleepDockMounted && probe.single(.clock) != nil && probe.absent(.periodic) &&
                probe.single(.scene) != nil && probe.single(.musicOwner) != nil && probe.single(.untimedEntry) != nil
        }),let originalSceneOwner=probe.single(.scene),let originalMusicOwner=probe.single(.musicOwner),
              media.rememberOriginal(),let entry=untimedRestEntry,entry.action == .start else {return fail("original")}
        let originalTimer=sound.sleepTimer,originalIntent=sound.playbackControlIntent
        @MainActor func visualUnchanged()->Bool {
            unchanged() && media.sameOriginalPlainReady && probe.single(.scene)==originalSceneOwner &&
                probe.single(.musicOwner)==originalMusicOwner
        }
        @MainActor func sittingReady(_ action:AmbientPlaybackControlIntent.Action)->Bool {
            untimedRestActive && visualUnchanged() && !sound.sleepTimer.isActive &&
                probe.absent(.clock) && probe.absent(.periodic) && !previewSleepDockMounted && previewMasterButtons.isEmpty &&
                probe.single(.untimedRestore) != nil && probe.single(.untimedExit) != nil &&
                probe.absent(.untimedEntry) && probe.hasUntimedAction(action)
        }
        @MainActor func normalReady()->Bool {
            !untimedRestRequested && !untimedRestActive && visualUnchanged() &&
                previewSleepDockMounted && probe.single(.clock) != nil &&
                probe.absent(.untimedRestore) && probe.absent(.untimedExit) && probe.untimedActionAbsent
        }
        guard bridge.publish("untimed-original"),
              requestUntimedRest(entry,scene:scene),
              await bridge.wait(seconds:20,condition:{sittingReady(.start)}),
              sound.previewSleepControlStopped(),sound.sleepTimer==originalTimer,sound.playbackControlIntent==originalIntent,
              bridge.publish("untimed-idle"),performUntimedPlayback(originalIntent,scene:scene),
              await bridge.wait(seconds:25,condition:{sittingReady(.stop) && sound.previewSleepControlAudio() != nil}),
              let firstAudio=sound.previewSleepControlAudio(),sound.sleepTimer==originalTimer else {return fail("idle-to-play")}
        let firstStop=sound.playbackControlIntent
        guard firstStop.action == .stop,!firstStop.includesSchedule,bridge.publish("untimed-playing"),
              await bridge.wait(seconds:120,condition:{bridge.received("untimed-captured")}),
              sittingReady(.stop),sound.previewSleepControlAudio()==firstAudio,sound.playbackControlIntent==firstStop,
              sound.sleepTimer==originalTimer,bridge.publish("untimed-accepted"),
              performUntimedPlayback(firstStop,scene:scene),
              await bridge.wait(seconds:20,condition:{sittingReady(.start) && sound.previewSleepControlStopped()}),
              visualUnchanged(),bridge.publish("untimed-stopped") else {return fail("capture-or-stop")}
        restoreUntimedRest()
        guard await bridge.wait(seconds:25,condition:{normalReady() && probe.absent(.periodic) && probe.single(.untimedEntry) != nil}),
              sound.previewSleepControlStopped(),sound.sleepTimer==originalTimer,
              bridge.publish("untimed-restored"),let secondEntry=untimedRestEntry,
              requestUntimedRest(secondEntry,scene:scene),
              await bridge.wait(seconds:20,condition:{sittingReady(.start)}),
              performUntimedPlayback(secondEntry,scene:scene),
              await bridge.wait(seconds:25,condition:{sittingReady(.stop) && sound.previewSleepControlAudio() != nil}),
              let secondAudio=sound.previewSleepControlAudio() else {return fail("explicit-restore-and-reenter")}
        let oldStop=sound.playbackControlIntent
        // This is the existing explicit real relative start from another
        // control path. No extra time source or simulated system event.
        guard sound.startSleepTimer(relative:SleepRelativeStartDraft(revision:sound.sleepScheduleRevision,minutes:30),scene:scene),
              let cutoff=sound.sleepTimer.deadline,sound.sleepTimer.duration==1800,
              !performUntimedPlayback(oldStop,scene:scene),
              await bridge.wait(seconds:25,condition:{normalReady() && probe.single(.periodic) != nil}),
              sound.sleepTimer.deadline==cutoff,sound.previewSleepControlAudio()==secondAudio,
              probe.absent(.untimedEntry),bridge.publish("untimed-real-cutoff-restored"),
              let realStop=sound.pureStopIntent,realStop.includesSchedule,sound.performPureStop(realStop),
              await bridge.wait(seconds:25,condition:{normalReady() && probe.absent(.periodic) && probe.single(.untimedEntry) != nil}),
              sound.previewSleepControlStopped(),visualUnchanged(),bridge.publish("untimed-complete") else {return fail("new-real-timer-or-stop")}
        Logger(subsystem:"com.focushaven.study",category:category)
            .notice("actual untimed sitting kept the original movie, two clocks and music owner; explicit sound actions and a later real cutoff restored ordinary controls")
        // Only after the original explicit untimed-sitting contract completed.
        // Use the original real Start, Cancel-only and Stop handlers under
        // ordinary visible controls, no new timer or fake operating-system event.
        let face=OrdinarySleepReadoutSmoke.shared
        @MainActor func ordinaryFace(_ mode:SleepOrdinaryReadout,periodic:Bool)->Bool {
            normalReady() && face.shows(mode) &&
                (periodic ? probe.single(.periodic) != nil:probe.absent(.periodic))
        }
        let actualDisplayed=SleepDisplayedPreparation(revision:sound.sleepScheduleRevision,minutes:SleepRoutine.clampedMinutes(minutes))
        let freshStartLower=Date.now
        guard await bridge.wait(seconds:20,condition:{
                  ordinaryFace(.numeric,periodic:false) && face.hasStart(actualDisplayed)
              }),
              sound.previewSleepControlStopped(),
              face.chooseStart(actualDisplayed),
              let realCutoff=sound.sleepTimer.deadline,
              abs(sound.sleepTimer.duration-Double(actualDisplayed.minutes*60))<0.01,
              realCutoff>=freshStartLower.addingTimeInterval(Double(actualDisplayed.minutes*60)),
              realCutoff<=Date.now.addingTimeInterval(Double(actualDisplayed.minutes*60)),
              bridge.publish("ordinary-night-current-prepared-start"),
              await bridge.wait(seconds:20,condition:{ordinaryFace(.numeric,periodic:true) && sound.previewSleepControlAudio() != nil}),
              let pair=sound.previewSleepControlAudio(),sound.sleepTimer.deadline==realCutoff,
              SleepControlActions.cancelOnly(sound,deadline:realCutoff,revision:sound.sleepScheduleRevision),
              await bridge.wait(seconds:20,condition:{
                  ordinaryFace(.untimed,periodic:false) && face.hasStop(sound.playbackControlIntent)
              }),
              sound.sleepTimer==originalTimer,sound.previewSleepControlAudio()==pair,
              sound.sleepCompletedAt==nil,bridge.publish("ordinary-night-untimed-ready") else {return fail("ordinary-cancel-only")}
        let plainStop=sound.playbackControlIntent
        guard plainStop.action == .stop,!plainStop.includesSchedule,
              await bridge.wait(seconds:120,condition:{bridge.received("ordinary-night-untimed-captured")}),
              ordinaryFace(.untimed,periodic:false),sound.sleepTimer==originalTimer,
              sound.previewSleepControlAudio()==pair,sound.playbackControlIntent==plainStop,
              sound.sleepCompletedAt==nil,bridge.publish("ordinary-night-untimed-accepted"),
              face.chooseStop(plainStop),
              await bridge.wait(seconds:20,condition:{ordinaryFace(.numeric,periodic:false)}),
              sound.previewSleepControlStopped(),sound.sleepTimer==originalTimer,
              bridge.publish("ordinary-night-idle-restored") else {return fail("ordinary-capture-or-stop")}
        // A genuine common recovery hold while timed, then cancel only, must
        // present a waiting request, never a fake countdown or resumed AV.
        guard sound.startSleepTimer(relative:SleepRelativeStartDraft(revision:sound.sleepScheduleRevision,minutes:30),scene:scene),
              let heldCutoff=sound.sleepTimer.deadline,
              await bridge.wait(seconds:20,condition:{ordinaryFace(.numeric,periodic:true) && sound.previewSleepControlAudio() != nil}),
              sound.previewClosedEyesHold(),sound.previewVisualOnlyAwaitingWithoutPlayers,
              sound.sleepTimer.deadline==heldCutoff,ordinaryFace(.numeric,periodic:true),
              SleepControlActions.cancelOnly(sound,deadline:heldCutoff,revision:sound.sleepScheduleRevision),
              await bridge.wait(seconds:20,condition:{
                  ordinaryFace(.awaiting,periodic:false) && face.hasStop(sound.playbackControlIntent)
              }),
              sound.previewVisualOnlyAwaitingWithoutPlayers,sound.sleepTimer==originalTimer,
              sound.sleepCompletedAt==nil,bridge.publish("ordinary-night-held"),
              face.chooseStop(sound.playbackControlIntent),
              await bridge.wait(seconds:20,condition:{ordinaryFace(.numeric,periodic:false)}),
              sound.previewSleepControlStopped(),sound.sleepTimer==originalTimer,
              bridge.publish("ordinary-night-complete") else {return fail("ordinary-held-or-restore")}
        Logger(subsystem:"com.focushaven.study",category:category)
            .notice("actual ordinary no-cutoff playing and held readouts removed numeric face without changing original clocks or dual sources, explicit Stop restored real idle preparation")
        return true
    }

    /// Separately requested only after all original sleep receipts are archived.
    @MainActor private func verifyUntimedBlackCapture(bridge:PureControlsCaptureBridge,originalFocus:FocusSession) async {
        guard await bridge.wait(seconds:120,condition:{bridge.received("untimed-black-start")}),
              bridge.received("complete"),bridge.received("ordinary-night-complete") else {return}
        let category="SleepWorkspaceSmoke"
        let media=SnowBedroomSmoke.shared,probe=ClosedEyesVisualSmoke.shared,control=UntimedBlackControlSmoke.shared
        let originalScene=sceneKey,originalQuiet=manualQuiet,originalStill=still,originalBedroom=snowBedroom
        let originalChrome=chrome,originalDetails=nightDetails,originalMinutes=minutes,originalDim=dim,originalBreathing=breathing
        let originalVolume=sound.volume,originalBlend=sound.blendFraction,originalSource=sound.overrideScene
        let originalLayer=sound.layerScene,originalFade=sound.sleepFadeSeconds,originalLead=sound.sleepNightWindowMinutes
        let originalTimer=sound.sleepTimer
        guard sound.previewSleepControlStopped(),!untimedRestActive,!untimedBlackRequested,
              media.plainReady,media.rememberOriginal(),let music=probe.single(.musicOwner),
              let entry=untimedRestEntry,entry.action == .start,
              requestUntimedRest(entry,scene:scene),
              await bridge.wait(seconds:20,condition:{
                  untimedRestActive && probe.single(.untimedRestore) != nil &&
                      probe.hasUntimedAction(.start) && media.sameOriginalPlainReady &&
                      control.action(black:false,playback:entry) != nil
              }),sound.previewSleepControlStopped(),sound.sleepTimer==originalTimer,
              performUntimedPlayback(entry,scene:scene),
              await bridge.wait(seconds:25,condition:{
                  probe.hasUntimedAction(.stop) && sound.previewSleepControlAudio() != nil
              }),let audio=sound.previewSleepControlAudio() else {
            bridge.fail("actual untimed black original idle/explicit playback setup failed",category:category);return
        }
        var stop=sound.playbackControlIntent,revision=sound.sleepScheduleRevision
        var activeAudio=audio
        @MainActor func baseUnchanged()->Bool {
            focusSnapshot()==originalFocus && sceneKey==originalScene && manualQuiet==originalQuiet &&
                still==originalStill && snowBedroom==originalBedroom && chrome==originalChrome && nightDetails==originalDetails &&
                minutes==originalMinutes && dim==originalDim && breathing==originalBreathing &&
                sound.volume==originalVolume && sound.blendFraction==originalBlend && sound.overrideScene==originalSource &&
                sound.layerScene==originalLayer && sound.sleepFadeSeconds==originalFade && sound.sleepNightWindowMinutes==originalLead &&
                lightsOutOwnerActive && coverIsPresented && !curtainVisible && !closedEyes && !lightsOut &&
                probe.single(.musicOwner)==music
        }
        @MainActor func unchanged()->Bool {
            baseUnchanged() && sound.sleepTimer==originalTimer && !sound.sleepTimer.isActive &&
                sound.sleepScheduleRevision==revision && sound.playbackControlIntent==stop &&
                sound.previewSleepControlAudio()==activeAudio
        }
        // The retained async View may carry an old SwiftUI scenePhase.
        // The genuine current black root and its visible native control
        // independently report the production-rendered value. Production
        // enablement, owner checks and actions remain unchanged.
        @MainActor func actualBlack(_ intent:AmbientPlaybackControlIntent)->Bool {
            untimedRestRequested && untimedBlackRequested && lightsOutOwnerActive && coverIsPresented &&
                probe.single(.untimedBlack) != nil && control.action(black:true,playback:intent) != nil
        }
        @MainActor func blackReady()->Bool {
            untimedRestActive && actualBlack(stop) && unchanged() && media.lightsOutUnloaded &&
                probe.single(.untimedBlack) != nil && probe.absent(.scene) && probe.absent(.clock) &&
                probe.absent(.periodic) && !previewSleepDockMounted &&
                probe.single(.untimedRestore) != nil && probe.single(.untimedExit) != nil &&
                probe.hasUntimedAction(.stop) && control.action(black:true,playback:stop) != nil &&
                control.playbackAction(stop) != nil
        }
        @MainActor func sceneRestored()->Bool {
            untimedRestActive && !untimedBlackRequested && unchanged() && media.lightsOutReplacementReady &&
                probe.absent(.untimedBlack) && probe.single(.scene) != nil && probe.absent(.clock) &&
                probe.absent(.periodic) && probe.hasUntimedAction(.stop) && control.action(black:false,playback:stop) != nil
        }
        @MainActor func rejectBlack(_ stage:String) {
            let timing="timer=\(sound.sleepTimer==originalTimer) revision=\(sound.sleepScheduleRevision==revision) playback=\(sound.playbackControlIntent==stop) audio=\(sound.previewSleepControlAudio()==activeAudio)"
            let state="base=\(baseUnchanged()) focus=\(focusSnapshot()==originalFocus) scene=\(sceneKey==originalScene) owner=\(lightsOutOwnerActive && coverIsPresented) retainedPhase=\(untimedRestPhase) actualBlack=\(actualBlack(sound.playbackControlIntent)) music=\(probe.single(.musicOwner)==music)"
            let mount="sitting=\(untimedRestActive) requested=\(untimedBlackRequested) black=\(untimedBlackActive) blackMount=\(probe.single(.untimedBlack) != nil) sceneAbsent=\(probe.absent(.scene)) clockAbsent=\(probe.absent(.clock)) periodicAbsent=\(probe.absent(.periodic)) dockAbsent=\(!previewSleepDockMounted) restore=\(probe.single(.untimedRestore) != nil) exit=\(probe.single(.untimedExit) != nil) stopLabel=\(probe.hasUntimedAction(.stop))"
            let controls="toggleVisible=\(control.action(black:untimedBlackActive,playback:stop) != nil) stopVisible=\(control.playbackAction(stop) != nil) "+control.diagnostic
            bridge.fail("actual untimed black \(stage): \(timing); \(state); \(mount); \(controls); \(media.blackoutDiagnostic)",category:category)
        }
        guard unchanged(),stop.action == .stop,!stop.includesSchedule,media.sameOriginalPlainReady,
              let darken=control.action(black:false,playback:stop),darken() else {
            rejectBlack("entry intent or original actual media");return
        }
        guard await bridge.wait(seconds:20,condition:{blackReady()}),
              !darken(),bridge.publish("untimed-black-ready") else {
            rejectBlack("first actual darken mount/teardown or stale intent");return
        }
        guard await bridge.wait(seconds:120,condition:{bridge.received("untimed-black-captured")}),
              blackReady(),bridge.publish("untimed-black-accepted") else {
            rejectBlack("capture acknowledgement or unchanged black");return
        }
        let sharedAppointmentLimit=ContinuousClock().now.advanced(by:.seconds(25))
        guard let restore=control.action(black:true,playback:stop),restore(),
              await bridge.wait(seconds:25,condition:{sceneRestored()}),
              !restore(),bridge.publish("untimed-black-restored"),media.rememberOriginal() else {
            rejectBlack("explicit restore or replacement native media");return
        }
        // Use the already playing returned window, with only the remainder
        // of the original restore window. A rejected new subcase must
        // leave the actual original untimed request and media safe.
        guard await verifyUntimedAppointment(bridge:bridge,originalFocus:originalFocus,music:music,
                  audio:activeAudio,originalTimer:originalTimer,limit:sharedAppointmentLimit) else {
            rejectBlack("new explicit appointment could not safely return the original untimed playback");return
        }
        stop=sound.playbackControlIntent;revision=sound.sleepScheduleRevision
        guard unchanged(),let secondDarken=control.action(black:false,playback:stop),secondDarken(),
              await bridge.wait(seconds:20,condition:{blackReady()}) else {
            rejectBlack("second actual darken");return
        }
        // The same original untimed button remains genuinely actionable
        // on black. Only explicit Stop/Play may replace these audio players.
        guard let stopAction=control.playbackAction(stop),stopAction(),
              await bridge.wait(seconds:20,condition:{
                  actualBlack(sound.playbackControlIntent) && baseUnchanged() && media.lightsOutUnloaded &&
                      sound.previewSleepControlStopped() && sound.sleepTimer==originalTimer &&
                      probe.hasUntimedAction(.start) && control.playbackAction(sound.playbackControlIntent) != nil
              }),!stopAction(),bridge.publish("untimed-black-stopped"),
              let playAction=control.playbackAction(sound.playbackControlIntent),playAction(),
              await bridge.wait(seconds:25,condition:{
                  actualBlack(sound.playbackControlIntent) && baseUnchanged() && media.lightsOutUnloaded &&
                      sound.sleepTimer==originalTimer && sound.previewSleepControlAudio() != nil &&
                      probe.hasUntimedAction(.stop) && control.playbackAction(sound.playbackControlIntent) != nil
              }),let restarted=sound.previewSleepControlAudio(),!playAction() else {
            bridge.fail("actual black untimed native Stop/Play failed",category:category);return
        }
        stop=sound.playbackControlIntent;revision=sound.sleepScheduleRevision;activeAudio=restarted
        guard blackReady(),bridge.publish("untimed-black-restarted"),
              sound.startSleepTimer(relative:SleepRelativeStartDraft(revision:revision,minutes:30),scene:scene),
              let cutoff=sound.sleepTimer.deadline,sound.sleepTimer.duration==1800,
              !secondDarken(),!performUntimedPlayback(stop,scene:scene),
              await bridge.wait(seconds:25,condition:{
                  baseUnchanged() && !untimedRestActive && !untimedRestRequested && !untimedBlackRequested &&
                      control.absent && probe.absent(.untimedBlack) && probe.single(.scene) != nil &&
                      probe.single(.clock) != nil && probe.single(.periodic) != nil && media.lightsOutReplacementReady
              }),sound.sleepTimer.deadline==cutoff,sound.previewSleepControlAudio()==activeAudio,
              bridge.publish("untimed-black-real-cutoff"),
              let timedStop=sound.pureStopIntent,timedStop.includesSchedule,sound.performPureStop(timedStop),
              await bridge.wait(seconds:25,condition:{
                  baseUnchanged() && sound.previewSleepControlStopped() && sound.sleepTimer==originalTimer &&
                      probe.single(.clock) != nil && probe.absent(.periodic) && probe.absent(.untimedBlack) &&
                      probe.single(.musicOwner)==music && media.plainReady
              }),bridge.publish("untimed-black-complete") else {
            bridge.fail("actual new cutoff or explicit stop failed to supersede untimed black safely",category:category);return
        }
    }

    /// Independent same-player, same-window appointment within the
    /// original bounded first restoration, without another natural wait.
    @MainActor private func verifyUntimedAppointment(bridge:PureControlsCaptureBridge,originalFocus:FocusSession,
                music:UUID,audio:AmbientSound.SleepControlAudioEvidence,originalTimer:SleepTimerState,
                limit:ContinuousClock.Instant) async->Bool {
        let control=UntimedSleepAppointmentNativeSmoke.shared,probe=ClosedEyesVisualSmoke.shared
        let media=SnowBedroomSmoke.shared
        let originalSource=sceneKey,originalMinutes=minutes,originalDim=dim,originalStill=still
        let originalBedroom=snowBedroom,originalChrome=chrome,originalBreathing=breathing,originalQuiet=manualQuiet
        let originalBlank=blankOnComplete,originalDetails=nightDetails
        let oldStop=sound.playbackControlIntent,originalRevision=sound.sleepScheduleRevision
        guard let window=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                  .first(where:{$0.activationState == .foregroundActive})?.windows.first(where:{$0.isKeyWindow}),
              let cover=window.rootViewController?.presentedViewController,
              let sceneOwner=probe.single(.scene) else {return false}
        var ownedCutoff:Date?,ownedRevision:UInt64?
        @MainActor func originalContext()->Bool {
            focusSnapshot()==originalFocus && sceneKey==originalSource && minutes==originalMinutes &&
                dim==originalDim && still==originalStill && snowBedroom==originalBedroom && chrome==originalChrome &&
                breathing==originalBreathing && manualQuiet==originalQuiet && blankOnComplete==originalBlank &&
                nightDetails==originalDetails && sound.previewSleepControlAudio()==audio &&
                probe.single(.musicOwner)==music &&
                probe.single(.scene)==sceneOwner && media.sameOriginalPlainReady &&
                coverIsPresented && lightsOutOwnerActive && !curtainVisible && !lightsOut && !untimedBlackRequested &&
                window.isKeyWindow && window.rootViewController?.presentedViewController===cover &&
                cover.viewIfLoaded?.window===window
        }
        @MainActor func stable()->Bool {originalContext() && sound.previewUntimedAppointmentGainsMatch}
        @MainActor func originalSitting()->Bool {
            originalContext() && untimedRestActive && !closedEyes && sound.sleepTimer==originalTimer &&
                probe.absent(.clock) && probe.absent(.periodic) && probe.hasUntimedAction(.stop) &&
                probe.single(.untimedRestore) != nil
        }
        @MainActor func sitting()->Bool {originalSitting() && sound.previewUntimedAppointmentGainsMatch}
        @MainActor func within(_ condition:()->Bool) async->Bool {
            let components=ContinuousClock().now.duration(to:limit).components
            let remaining=Double(components.seconds)+Double(components.attoseconds)/1e18
            guard remaining>0 else {return false}
            return await bridge.wait(seconds:remaining,condition:condition)
        }
        @MainActor func recover(_ stage:String) async->Bool {
            bridge.diagnostic("untimed-appointment-rejected","stage=\(stage) owner=\(lightsOutOwnerActive) stable=\(stable()) sitting=\(sitting()) closed=\(closedEyes) timer=\(sound.sleepTimer.isActive) "+control.diagnostic)
            _=bridge.publish("untimed-appointment-rejected")
            if sitting() {return true}
            // If the new strict entry refused before installing anything,
            // do not demote the independently true original restored state.
            if ownedCutoff==nil,originalSitting() {return true}
            // Only restore this exact appointment, never another schedule
            // or new sound. A real mounted original Restore is mandatory.
            guard stable(),let cutoff=ownedCutoff,let revision=ownedRevision,
                  sound.sleepTimer.deadline==cutoff,sound.sleepScheduleRevision==revision else {return false}
            if closedEyes {
                guard let stop=sound.pureStopIntent,let restore=control.control(.restore,window:window,stop:stop),
                      restore() else {return false}
            }
            guard !closedEyes,SleepControlActions.cancelOnly(sound,deadline:cutoff,revision:revision),
                  let entry=untimedRestEntry,requestUntimedRest(entry,scene:scene) else {return false}
            if sitting() {return true}
            return await within({sitting()})
        }

        guard await within({sitting() && control.entry(window:window) != nil}),
              let displayed=control.entry(window:window),
              displayed.0.preparation.minutes==SleepRoutine.clampedMinutes(originalMinutes),
              displayed.0.playback==oldStop,displayed.0.sourceSummary==sound.sourcePresentation(visual:scene).summary,
              bridge.publish("untimed-appointment-ready") else {return await recover("entry")}
        let lower=Date.now
        let requested=displayed.1()
        if requested {ownedCutoff=sound.sleepTimer.deadline;ownedRevision=sound.sleepScheduleRevision}
        guard requested,let cutoff=ownedCutoff,let revision=ownedRevision,
              revision==(originalRevision &+ 1),
              sound.sleepTimer.duration==Double(displayed.0.preparation.minutes*60),
              cutoff>=lower.addingTimeInterval(sound.sleepTimer.duration),
              cutoff<=Date.now.addingTimeInterval(sound.sleepTimer.duration),
              !displayed.1(),!performUntimedPlayback(oldStop,scene:scene),
              await within({
                  stable() && closedEyes && !untimedRestRequested && !untimedRestActive &&
                      sound.sleepTimer.deadline==cutoff && sound.sleepScheduleRevision==revision &&
                      probe.absent(.clock) && probe.absent(.periodic) && !previewSleepDockMounted &&
                      control.entryAbsent && sound.pureStopIntent.map{
                          control.control(.restore,window:window,stop:$0) != nil &&
                          control.control(.stop,window:window,stop:$0) != nil
                      }==true
              }),let scheduledStop=sound.pureStopIntent,scheduledStop.includesSchedule,
              let restore=control.control(.restore,window:window,stop:scheduledStop),
              bridge.publish("untimed-appointment-closed"),restore(),
              await within({
                  stable() && !closedEyes && !untimedRestActive && sound.sleepTimer.deadline==cutoff &&
                      probe.single(.clock) != nil && probe.single(.periodic) != nil && previewSleepDockMounted
              }),!restore(),bridge.publish("untimed-appointment-restored"),
              SleepControlActions.cancelOnly(sound,deadline:cutoff,revision:revision),
              !sound.performPureStop(scheduledStop),sound.sleepTimer==originalTimer,
              let current=untimedRestEntry,requestUntimedRest(current,scene:scene),
              await within({sitting() && control.entry(window:window) != nil}),
              !displayed.1(),!restore(),bridge.publish("untimed-appointment-complete") else {
            // If cancellation already truly restored the no-cutoff request,
            // preserve it only if the original real sitting UI is back.
            if sitting() {
                bridge.diagnostic("untimed-appointment-rejected","late proof missing "+control.diagnostic)
                _=bridge.publish("untimed-appointment-rejected");return true
            }
            return await recover("schedule-restore")
        }
        return sitting()
    }

    /// The previous timed, untimed, blackout and explicit Stop groups
    /// have genuinely completed. A separate idle visual selection now uses
    /// the original gallery's actual controls and photo geometry receipts.
    @MainActor private func verifyIdleSleepGallery(bridge:PureControlsCaptureBridge,originalFocus:FocusSession) async {
        let category="SleepWorkspaceSmoke",gallery=SceneGalleryFirstLookSmoke.shared,art=GalleryArtworkSmoke.shared
        let probe=ClosedEyesVisualSmoke.shared,media=SnowBedroomSmoke.shared
        let selectedMedia=StandardVideoCaptureSmoke.shared,defaults=UserDefaults.standard
        @MainActor func actualScene()->AmbientScene? {
            AmbientScene(rawValue:defaults.string(forKey:"scene.v1") ?? AmbientScene.rain.rawValue)
        }
        let useHD=HDScenePolicy.video(sceneKey:"window",enabled:defaults.object(forKey:"appearance.hdScenes")==nil ||
            defaults.bool(forKey:"appearance.hdScenes"))
        let expectedWindow=(useHD && Bundle.main.url(forResource:"window-hd-loop",withExtension:"mp4") != nil)
            ? "window-hd-loop.mp4":"window-live-loop.mp4"
        guard bridge.received("untimed-black-complete"),
              await bridge.wait(seconds:60,condition:{bridge.received("sleep-gallery-start")}),
              actualScene() == .snow,sound.previewSleepControlStopped(),sound.permitsIdleSleepGallery,
              let music=probe.single(.musicOwner),let owner=directStartOwner.current(),
              let window=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                .filter({$0.activationState == .foregroundActive}).flatMap({$0.windows}).first(where:{$0.isKeyWindow}),
              media.plainReady,media.rememberOriginal() else {
            bridge.fail("actual stopped snow night unavailable after old archive",category:category);return
        }
        let timer=sound.sleepTimer,playback=sound.playbackControlIntent,revision=sound.sleepScheduleRevision
        let original:AmbientScene = .snow
        let source=sound.overrideScene,layer=sound.layerScene,volume=sound.volume,blend=sound.blendFraction
        let originalMinutes=minutes,originalDim=dim,originalBreathing=breathing,originalBedroom=snowBedroom
        let originalFade=sound.sleepFadeSeconds,originalLead=sound.sleepNightWindowMinutes
        @MainActor func unchanged(scene wanted:AmbientScene)->Bool {
            guard let current=directStartOwner.current(),current.0==owner.0,current.1==owner.1 else {return false}
            // The retained async View's @AppStorage still reported snow
            // after actual explicit Use visibly switched the live scene.
            // Read the authoritative shared selection, not its stale copy.
            return actualScene()==wanted && sound.previewSleepControlStopped() && sound.permitsIdleSleepGallery &&
                sound.sleepTimer==timer && sound.playbackControlIntent==playback && sound.sleepScheduleRevision==revision &&
                sound.overrideScene==source && sound.layerScene==layer && sound.volume==volume && sound.blendFraction==blend &&
                minutes==originalMinutes && dim==originalDim && breathing==originalBreathing && snowBedroom==originalBedroom &&
                sound.sleepFadeSeconds==originalFade && sound.sleepNightWindowMinutes==originalLead &&
                focusSnapshot()==originalFocus && probe.single(.musicOwner)==music &&
                !closedEyes && !lightsOut && !quiet && !still && !curtainVisible && lightsOutOwnerActive
        }
        @MainActor func browsing()->Bool {
            guard let request=idleGalleryRequest,idleGalleryOwner.matches(request),matchesIdleGallery(request) else {return false}
            return request.scene==original && unchanged(scene:original) && media.sameOriginalPlainReady
        }
        @MainActor func gridReady()->Bool {
            browsing() && gallery.cardsVisible(selected:original,other:.window) &&
                art.action(.inspect,scene:.window,window:window) != nil && art.previewAbsent
        }
        @MainActor func fail(_ stage:String) {
            let detail="retainedScene=\(scene.rawValue) actualScene=\(String(describing:actualScene())) idle=\(sound.permitsIdleSleepGallery) stopped=\(sound.previewSleepControlStopped()) request=\(idleGalleryRequest != nil) unchangedOriginal=\(unchanged(scene:original)) unchangedWindow=\(unchanged(scene:.window)) sameMedia=\(media.sameOriginalPlainReady) snowReleased=\(media.gallerySnowReleased) windowReady=\(selectedMedia.sleepGalleryWindowReady(filename:expectedWindow,window:window)) previewAbsent=\(art.previewAbsent) \(gallery.diagnostic) "+selectedMedia.diagnostic(filename:expectedWindow)
            bridge.fail("actual idle sleep gallery "+stage+": "+detail,category:category)
        }
        guard await bridge.wait(seconds:25,condition:{unchanged(scene:original) && gallery.openAction != nil}),
              let open=gallery.openAction else {fail("entry");return}
        open()
        guard await bridge.wait(seconds:30,condition:{gridReady()}),
              let firstRequest=idleGalleryRequest,bridge.publish("sleep-gallery-grid-ready"),
              await bridge.wait(seconds:110,condition:{bridge.received("sleep-gallery-grid-captured")}),
              gridReady(),bridge.publish("sleep-gallery-grid-accepted"),
              let inspect=art.action(.inspect,scene:.window,window:window) else {fail("actual grid");return}
        inspect()
        guard await bridge.wait(seconds:25,condition:{browsing() && art.ready(scene:.window,aspect:.portrait,window:window) != nil}),
              let snapshot=art.ready(scene:.window,aspect:.portrait,window:window),
              let staleUse=art.action(.select,scene:.window,window:window,snapshot:snapshot),
              let back=art.action(.back,scene:.window,window:window,snapshot:snapshot),
              bridge.publish("sleep-gallery-art-ready"),
              await bridge.wait(seconds:110,condition:{bridge.received("sleep-gallery-art-captured")}),
              browsing(),art.ready(scene:.window,aspect:.portrait,window:window)==snapshot,
              bridge.publish("sleep-gallery-art-accepted") else {fail("exact artwork or capture");return}
        back()
        guard await bridge.wait(seconds:25,condition:{gridReady()}) else {fail("back");return}
        staleUse()
        guard gridReady(),let close=gallery.closeAction else {fail("old use accepted");return}
        close()
        guard await bridge.wait(seconds:30,condition:{
                  idleGalleryRequest==nil && gallery.dismissed && art.previewAbsent &&
                      unchanged(scene:original) && media.sameOriginalPlainReady && gallery.openAction != nil
              }),!useIdleGallery(firstRequest,scene:.window),bridge.publish("sleep-gallery-cancelled") else {
            fail("cancel or stale actual use");return
        }
        open()
        guard idleGalleryRequest==nil,let nextOpen=gallery.openAction else {fail("stale entry");return}
        nextOpen()
        guard await bridge.wait(seconds:30,condition:{gridReady()}),
              let nextInspect=art.action(.inspect,scene:.window,window:window) else {fail("reopen");return}
        nextInspect()
        guard await bridge.wait(seconds:25,condition:{browsing() && art.ready(scene:.window,aspect:.portrait,window:window) != nil}),
              let next=art.ready(scene:.window,aspect:.portrait,window:window),next != snapshot,
              let choose=art.action(.select,scene:.window,window:window,snapshot:next) else {fail("explicit use");return}
        choose()
        guard await bridge.wait(seconds:30,condition:{
                  idleGalleryRequest==nil && gallery.dismissed && art.previewAbsent && unchanged(scene:.window) &&
                      media.gallerySnowReleased && selectedMedia.sleepGalleryWindowReady(filename:expectedWindow,window:window)
              }),!useIdleGallery(firstRequest,scene:original),unchanged(scene:.window),
              media.gallerySnowReleased,selectedMedia.sleepGalleryWindowReady(filename:expectedWindow,window:window),
              bridge.publish("sleep-gallery-chosen"),
              bridge.publish("sleep-gallery-complete") else {fail("selection changed actual idle state");return}
        await verifyActiveSleepGallery(bridge:bridge,originalFocus:originalFocus,expectedWindow:expectedWindow)
    }

    @MainActor private func verifyActiveSleepGallery(bridge:PureControlsCaptureBridge,originalFocus:FocusSession,
                                                      expectedWindow:String) async {
        let category="SleepWorkspaceSmoke",gallery=SceneGalleryFirstLookSmoke.shared,art=GalleryArtworkSmoke.shared
        let visual=StandardVideoCaptureSmoke.shared,snow=SnowBedroomSmoke.shared
        let probe=ClosedEyesVisualSmoke.shared,defaults=UserDefaults.standard
        guard await bridge.wait(seconds:155,condition:{bridge.received("active-sleep-gallery-start")}),
              defaults.string(forKey:"scene.v1")==AmbientScene.window.rawValue,
              sound.previewSleepControlStopped(),focusSnapshot()==originalFocus,
              let owner=directStartOwner.current(),let music=probe.single(.musicOwner),
              let window=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                .filter({$0.activationState == .foregroundActive}).flatMap({$0.windows}).first(where:{$0.isKeyWindow}),
              let originalMovie=visual.rememberActiveSleepGalleryWindow(filename:expectedWindow,window:window) else {
            bridge.fail("actual old gallery archive or new active baseline unavailable",category:category);return
        }
        let clock=ContinuousClock(),limit=clock.now.advanced(by:.seconds(100))
        @MainActor func remaining(_ predicate:()->Bool) async->Bool {
            let delta=clock.now.duration(to:limit).components
            let seconds=Double(delta.seconds)+Double(delta.attoseconds)/1e18
            guard seconds>0 else {return false}
            return await bridge.wait(seconds:seconds,condition:{clock.now<limit && predicate()})
        }
        // Separate DEBUG fixture setup after the real old idle gallery
        // archive. Production preview never starts or replaces audio.
        guard sound.prepareMixerPreview(scene:.window) else {bridge.fail("actual distinct sound setup unavailable",category:category);return}
        sound.volume=0.36;sound.blendFraction=0.35
        sound.startSleepTimer(minutes:60,scene:.window)
        guard await remaining({sound.previewSleepControlAudio() != nil && sound.activeSleepWindowPreviewRequest(visual:.window) != nil}),
              let audio=sound.previewSleepControlAudio(),let active=sound.activeSleepWindowPreviewRequest(visual:.window),
              let firstDeadline=sound.sleepTimer.deadline,
              audio.overrideSource==nil else {bridge.fail("actual active timed dual following request unavailable",category:category);return}
        let revision=sound.sleepScheduleRevision,timer=sound.sleepTimer,control=sound.playbackControlIntent
        let originalMinutes=SleepControlActions.actualPreparedMinutes,originalDim=dim,originalBreathing=breathing
        let originalBedroom=snowBedroom
        @MainActor func unchanged(target:AmbientScene)->Bool {
            guard let current=directStartOwner.current(),current.0==owner.0,current.1==owner.1,
                  let actual=sound.previewSleepControlAudio() else {return false}
            return defaults.string(forKey:"scene.v1")==target.rawValue &&
                actual.primary==audio.primary && actual.secondary==audio.secondary &&
                actual.source==audio.source && actual.layer==audio.layer &&
                actual.configuredLayer==audio.configuredLayer && actual.volume==audio.volume && actual.blend==audio.blend &&
                actual.fade==audio.fade && actual.nightLead==audio.nightLead &&
                actual.overrideSource==(target == .window ? nil:.window) &&
                sound.previewActiveGalleryAudioRetained(active) && sound.sleepTimer==timer &&
                sound.sleepTimer.deadline==firstDeadline && sound.sleepScheduleRevision==revision &&
                sound.playbackControlIntent==control && focusSnapshot()==originalFocus &&
                SleepControlActions.actualPreparedMinutes==originalMinutes && dim==originalDim &&
                breathing==originalBreathing && snowBedroom==originalBedroom && probe.single(.musicOwner)==music &&
                !quiet && !still && !closedEyes && !lightsOut && !curtainVisible && lightsOutOwnerActive
        }
        @MainActor func browsing()->Bool {
            guard let request=idleGalleryRequest,request.activeSound==active,
                  idleGalleryOwner.matches(request),request.scene == .window,
                  sound.activeSleepWindowPreviewRequest(visual:.window)==active else {return false}
            return unchanged(target:.window) && visual.ready(filename:expectedWindow)==originalMovie &&
                visual.sleepGalleryWindowReady(filename:expectedWindow,window:window)
        }
        @MainActor func grid()->Bool {
            browsing() && gallery.cardsVisible(selected:.window,other:.snow) &&
                art.action(.inspect,scene:.snow,window:window) != nil && art.previewAbsent
        }
        @MainActor func fail(_ stage:String) {
            bridge.fail("actual active gallery "+stage+" original=\(unchanged(target:.window)) chosen=\(unchanged(target:.snow)) browsing=\(browsing()) "+gallery.diagnostic,category:category)
        }
        guard await remaining({gallery.activeSleepOpenAction != nil}),
              let open=gallery.activeSleepOpenAction,unchanged(target:.window),
              !sound.permitsIdleSleepGallery,bridge.publish("active-sleep-gallery-original") else {fail("entry");return}
        open()
        guard await remaining({grid()}),let request=idleGalleryRequest,let inspect=art.action(.inspect,scene:.snow,window:window),
              bridge.publish("active-sleep-gallery-grid") else {fail("grid");return}
        inspect()
        guard await remaining({browsing() && art.ready(scene:.snow,aspect:.portrait,window:window) != nil}),
              let snapshot=art.ready(scene:.snow,aspect:.portrait,window:window),
              let use=art.action(.select,scene:.snow,window:window,snapshot:snapshot),
              bridge.publish("active-sleep-gallery-art-ready"),
              await remaining({bridge.received("active-sleep-gallery-art-captured")}),
              browsing(),art.ready(scene:.snow,aspect:.portrait,window:window)==snapshot,
              bridge.publish("active-sleep-gallery-art-accepted") else {fail("artwork");return}
        use()
        guard await remaining({idleGalleryRequest==nil && gallery.dismissed && art.previewAbsent &&
            unchanged(target:.snow) && visual.activeSleepGalleryWindowReleased(originalMovie) && snow.plainReady}),
              !useIdleGallery(request,scene:.window),unchanged(target:.snow),
              visual.activeSleepGalleryWindowReleased(originalMovie),snow.plainReady,
              bridge.publish("active-sleep-gallery-visual-selected"),bridge.publish("active-sleep-gallery-complete") else {
            fail("actual visual-only selection or audio/AV retirement");return
        }
        // The host first independently archives all eight old phases and
        // its original artwork. This new transaction uses only the same
        // original post-art absolute deadline remaining, not a new wait.
        await verifyTimedSitting(bridge:bridge,focus:originalFocus,limit:limit)
    }

    @MainActor private func verifyTimedSitting(bridge:PureControlsCaptureBridge,focus:FocusSession,
                                               limit:ContinuousClock.Instant) async {
        let control=TimedSittingNativeSmoke.shared,probe=ClosedEyesVisualSmoke.shared
        let media=SnowBedroomSmoke.shared,details=SleepBreathingNativeSmoke.shared
        let clock=ContinuousClock(),category="SleepWorkspaceSmoke"
        @MainActor func within(_ predicate:()->Bool) async->Bool {
            let delta=clock.now.duration(to:limit).components
            let seconds=Double(delta.seconds)+Double(delta.attoseconds)/1e18
            guard seconds>0 else {return false}
            return await bridge.wait(seconds:seconds,condition:{clock.now<limit && predicate()})
        }
        @MainActor func fail(_ stage:String) {
            bridge.fail("actual timed sitting "+stage+" timed=\(sound.sleepTimer.isActive) sitting=\(untimedRestActive) details=\(nightDetails) sameMedia=\(media.sameOriginalPlainReady) (warning requires its actual complete >=100x15 text and both 44pt buttons jointly visible in the same current cover) "+control.diagnostic,category:category)
        }
        // No independent start means the host may still be archiving the
        // older complete case. Do not retrospectively invalidate that case.
        guard await within({bridge.received("timed-sitting-start")}) else {
            bridge.diagnostic("timed-sitting-rejected","new independent start did not arrive within original bound")
            return
        }
        guard UserDefaults.standard.string(forKey:"scene.v1")==AmbientScene.snow.rawValue,
              let owner=directStartOwner.currentOrdinaryPortrait(),
              let window=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                .filter({$0.activationState == .foregroundActive}).flatMap({$0.windows}).first(where:{$0.isKeyWindow}),
              let sceneOwner=probe.single(.scene),let music=probe.single(.musicOwner),
              media.rememberOriginal(),let original=sound.timedSittingRequest(visual:.snow),
              let oldStop=sound.pureStopIntent,oldStop.includesSchedule,
              let audio=sound.previewSleepControlAudio() else {fail("actual original after gallery archive");return}
        let originalMinutes=SleepControlActions.actualPreparedMinutes,originalDim=dim,originalBreathing=breathing
        let originalBedroom=snowBedroom
        @MainActor func visualUnchanged()->Bool {
            guard let live=directStartOwner.current(),live.0==owner.0,live.1==owner.1 else {return false}
            return UserDefaults.standard.string(forKey:"scene.v1")==AmbientScene.snow.rawValue &&
                focusSnapshot()==focus && SleepControlActions.actualPreparedMinutes==originalMinutes &&
                dim==originalDim && breathing==originalBreathing && snowBedroom==originalBedroom &&
                !quiet && !still && !closedEyes && !lightsOut && !curtainVisible && lightsOutOwnerActive &&
                media.sameOriginalPlainReady && probe.single(.scene)==sceneOwner && probe.single(.musicOwner)==music
        }
        @MainActor func stillTimed()->Bool {
            visualUnchanged() && sound.timedSittingRequest(visual:.snow)==original &&
                sound.sleepTimer==original.timer && sound.sleepScheduleRevision==original.revision &&
                sound.previewSleepControlAudio()==audio && !untimedRestActive
        }
        if !nightDetails {
            guard await within({details.reveal(part:.details,displayed:false) &&
                details.visibleView(part:.details,displayed:false)?.window===window}),
                  details.choose(part:.details,displayed:false) else {fail("actual details entry");return}
        }
        guard await within({stillTimed() && control.offer(.ask,window:window) != nil}),
              let first=control.offer(.ask,window:window),first.0.audio==original,first.1(),
              await within({stillTimed() && control.offer(.confirm,window:window) != nil}),
              let staleConfirm=control.offer(.confirm,window:window),staleConfirm.0==first.0,
              await within({control.offer(.keep,window:window) != nil}),
              let keep=control.offer(.keep,window:window),keep.0==first.0,keep.1(),
              stillTimed(),!staleConfirm.1(),!first.1(),
              bridge.publish("timed-sitting-kept") else {fail("actual ask, retain original cutoff and stale refusal");return}
        guard await within({stillTimed() && control.offer(.ask,window:window) != nil}),
              let fresh=control.offer(.ask,window:window),fresh.0 != first.0,fresh.0.audio==original,
              fresh.1(),await within({stillTimed() && control.revealWarningGroup(window:window,offer:fresh.0)}),
              let confirm=control.offer(.confirm,window:window),confirm.0==fresh.0,
              control.warningGroupVisible(window:window,offer:fresh.0),bridge.publish("timed-sitting-warning-ready"),
              await within({bridge.received("timed-sitting-warning-captured")}),
              stillTimed(),control.warningGroupVisible(window:window,offer:fresh.0),
              bridge.publish("timed-sitting-warning-accepted"),confirm.1() else {fail("actual warning, capture or explicit confirmation");return}
        @MainActor func sittingReady()->Bool {
            visualUnchanged() && untimedRestActive && !untimedRestBlocked && !untimedBlackActive &&
                !sound.sleepTimer.isActive && sound.sleepTimer.deadline==nil &&
                sound.sleepScheduleRevision==(original.revision &+ 1) &&
                sound.previewTimedSittingRetainsSound(original,visual:.snow) &&
                probe.absent(.clock) && probe.absent(.periodic) && !previewSleepDockMounted &&
                probe.single(.untimedRestore) != nil && probe.single(.untimedExit) != nil &&
                probe.hasUntimedAction(.stop) && control.confirmationAbsent
        }
        guard await within({sittingReady()}),!confirm.1(),!fresh.1(),!staleConfirm.1(),
              !sound.performPureStop(oldStop),sittingReady() else {fail("actual no-cutoff sitting, retained pair or old requests");return}
        let stop=sound.playbackControlIntent
        guard stop.action == .stop,!stop.includesSchedule,
              let stopAction=control.control(.stop,window:window,playback:stop),
              control.control(.restore,window:window,playback:stop) != nil,
              bridge.publish("timed-sitting-playing"),stopAction(),
              await within({visualUnchanged() && untimedRestActive && sound.previewSleepControlStopped() &&
                  probe.hasUntimedAction(.start) && probe.absent(.periodic)}),
              !stopAction(),bridge.publish("timed-sitting-stopped") else {fail("actual original explicit Stop");return}
        let stopped=sound.playbackControlIntent
        guard let restore=control.control(.restore,window:window,playback:stopped),restore(),
              await within({visualUnchanged() && !untimedRestActive && !untimedRestRequested &&
                  sound.previewSleepControlStopped() && previewSleepDockMounted &&
                  probe.single(.clock) != nil && probe.absent(.periodic) &&
                  probe.absent(.untimedRestore) && probe.untimedActionAbsent}),
              !restore(),bridge.publish("timed-sitting-complete") else {fail("actual ordinary preparation restored");return}
    }

    /// Real preference control in the existing expanded night-detail area,
    /// real 15fps-request Timeline and label, safe geometry versus the
    /// original clock. All captures and suppression phases keep the actual
    /// independent clocks, both audio players, exterior and MusicKit owner.
    @MainActor private func verifyBreathingCue(bridge:PureControlsCaptureBridge,focus:FocusSession,
                                              timer:SleepTimerState,audio:AmbientSound.SleepControlAudioEvidence) async->Bool {
        let category="SleepWorkspaceSmoke",probe=SleepBreathingNativeSmoke.shared
        let visual=ClosedEyesVisualSmoke.shared,media=SnowBedroomSmoke.shared
        let originalScene=sceneKey,originalQuiet=manualQuiet,originalStill=still,originalBedroom=snowBedroom
        let originalMinutes=minutes,originalDim=dim,originalBlank=blankOnComplete
        let originalRevision=sound.sleepScheduleRevision,originalIntent=sound.playbackControlIntent
        let originalEconomy=UserDefaults.standard.bool(forKey:"appearance.economyRendering")
        defer {
            // DEBUG fixture isolation even when a strict later phase fails.
            if UserDefaults.standard.bool(forKey:"appearance.economyRendering") != originalEconomy {
                UserDefaults.standard.set(originalEconomy,forKey:"appearance.economyRendering")
            }
        }
        @MainActor func reject(_ phase:String)->Bool {
            bridge.fail("actual breathing cue rejected: "+phase,category:category);return false
        }
        guard chrome,!quiet,!closedEyes,!lightsOut,!curtainVisible,!nightDetails,!breathing,!economy,elaborate,
              UserDefaults.standard.volatileDomain(forName:UserDefaults.argumentDomain)["sleep.breathing"]==nil,
              UserDefaults.standard.volatileDomain(forName:UserDefaults.argumentDomain)["appearance.economyRendering"]==nil,
              await bridge.wait(seconds:25,condition:{
                  visual.single(.scene) != nil && visual.single(.musicOwner) != nil &&
                      visual.single(.clock) != nil && visual.single(.periodic) != nil &&
                      probe.absent && media.plainReady && probe.ready(part:.details,displayed:false) &&
                      probe.stageOwner(breathing:false,economy:false) != nil
              }),let sceneID=visual.single(.scene),let musicID=visual.single(.musicOwner),
              let stageOwner=probe.stageOwner(breathing:false,economy:false),media.rememberOriginal() else {
            return reject("original-opt-in-or-actual-owners")
        }
        @MainActor func unchanged(requireOriginalMedia:Bool=true)->Bool {
            focusSnapshot()==focus && sound.sleepTimer==timer && sound.sleepScheduleRevision==originalRevision &&
                sound.playbackControlIntent==originalIntent && sound.previewSleepControlAudio()==audio &&
                sceneKey==originalScene && manualQuiet==originalQuiet && still==originalStill &&
                snowBedroom==originalBedroom && minutes==originalMinutes && dim==originalDim && blankOnComplete==originalBlank &&
                !curtainVisible && visual.single(.scene)==sceneID && visual.single(.musicOwner)==musicID &&
                (!requireOriginalMedia || media.sameOriginalPlainReady)
        }
        @MainActor func livePreference(_ expected:Bool,economy:Bool)->Bool {
            let defaults=UserDefaults.standard
            return defaults.bool(forKey:"sleep.breathing")==expected &&
                defaults.bool(forKey:"appearance.economyRendering")==economy &&
                probe.stageOwner(breathing:expected,economy:economy)==stageOwner
        }
        @MainActor func phase()->(id:UUID,sample:SleepBreathingCuePolicy.Sample)? {
            guard livePreference(true,economy:false),chrome,!nightDetails,!closedEyes,!lightsOut,unchanged() else {return nil}
            return probe.phase(expectedSeconds:SleepRoutine.displaySeconds(timer.remaining(at:.now)))
        }
        @MainActor func preferenceDiagnostic(_ stage:String,part:SleepBreathingNativeSmoke.Part,displayed:Bool)->Bool {
            let actualPreference=UserDefaults.standard.bool(forKey:"sleep.breathing")
            let detail="stage=\(stage) retainedBreathing=\(breathing) storedBreathing=\(actualPreference) details=\(nightDetails) unchanged=\(unchanged()) absent=\(probe.absent) probe=\(probe.diagnostic(part:part,displayed:displayed)) \(probe.phaseDiagnostic) \(probe.stageDiagnostic)"
            Logger(subsystem:"com.focushaven.study",category:category).error("breathing native detail: \(detail,privacy:.public)")
            return false
        }
        @MainActor func setPreference(from old:Bool) async->Bool {
            guard unchanged(),livePreference(old,economy:false),!nightDetails,
                  await bridge.wait(seconds:25,condition:{
                      !nightDetails && probe.reveal(part:.details,displayed:false) &&
                          probe.ready(part:.details,displayed:false)
                  }),unchanged(),probe.choose(part:.details,displayed:false) else {
                return preferenceDiagnostic("open-details",part:.details,displayed:false)
            }
            // Expanding the real options can switch the layout to its
            // existing ScrollView. The target must actually be revealed.
            guard await bridge.wait(seconds:25,condition:{
                      nightDetails && probe.reveal(part:.toggle,displayed:old) &&
                          probe.ready(part:.toggle,displayed:old) && probe.absent
                  }),unchanged(),probe.choose(part:.toggle,displayed:old) else {
                return preferenceDiagnostic("visible-toggle-and-action",part:.toggle,displayed:old)
            }
            guard await bridge.wait(seconds:25,condition:{
                      livePreference(!old,economy:false) && probe.ready(part:.toggle,displayed:!old) && probe.absent
                  }),let verifiedToggle=probe.attachedID(part:.toggle,displayed:!old) else {
                return preferenceDiagnostic("actual-preference",part:.toggle,displayed:!old)
            }
            // The first native control may now be outside the viewport.
            // Keep both original visible-control proofs in order, not by
            // demanding two distant controls fit a short viewport at once.
            guard await bridge.wait(seconds:25,condition:{
                      nightDetails && probe.reveal(part:.details,displayed:true) &&
                          probe.ready(part:.details,displayed:true) && probe.absent &&
                          livePreference(!old,economy:false) &&
                          probe.attachedID(part:.toggle,displayed:!old)==verifiedToggle
                  }),unchanged(),probe.choose(part:.details,displayed:true),
                  await bridge.wait(seconds:25,condition:{
                      !nightDetails && probe.reveal(part:.details,displayed:false) &&
                          probe.ready(part:.details,displayed:false) && livePreference(!old,economy:false)
                  }),unchanged() else {
                return preferenceDiagnostic("close-details-and-restore",part:.details,displayed:false)
            }
            return true
        }
        guard await setPreference(from:false),livePreference(true,economy:false) else {return reject("native-toggle")}
        guard await bridge.wait(seconds:14,condition:{phase()?.sample.phase == .inhale}),
              let inhale=phase(),inhale.sample.phase == .inhale,
              await bridge.wait(seconds:14,condition:{
                  guard let current=phase(),current.id==inhale.id else {return false}
                  return current.sample.phase == .exhale && abs(current.sample.expansion-inhale.sample.expansion)>0.05
              }),let exhale=phase(),exhale.id==inhale.id,exhale.sample.phase == .exhale,
              bridge.publish("breathing-both-real-phases"),bridge.publish("breathing-ready"),
              await bridge.wait(seconds:100,condition:{bridge.received("breathing-captured")}),
              phase() != nil,bridge.publish("breathing-accepted") else {
            _=preferenceDiagnostic("phase-geometry-or-capture",part:.details,displayed:false)
            return reject("native-phase-geometry-or-capture")
        }
        // Real economy mode keeps the static fallback only; no audio or
        // clock changes. Then test existing pure and closed-eye layouts.
        economy=true
        guard await bridge.wait(seconds:25,condition:{
            livePreference(true,economy:true) && probe.absent && visual.single(.periodic) != nil &&
                unchanged(requireOriginalMedia:false) && media.plainEconomyReady
        }),bridge.publish("breathing-economy-static") else {
            let details="live=\(livePreference(true,economy:true)) cueAbsent=\(probe.absent) periodic=\(visual.single(.periodic) != nil) unchanged=\(unchanged(requireOriginalMedia:false)) actualPhotoAndReleasedVideo=\(media.plainEconomyReady) "+media.captureDiagnostic(landscape:false)
            return reject("economy-timeline-or-render-budget: "+details)
        }
        economy=false
        guard await bridge.wait(seconds:25,condition:{
                  livePreference(true,economy:false) && unchanged(requireOriginalMedia:false) &&
                      media.plainEconomyPhotoAbsent && media.lightsOutReplacementReady &&
                      probe.phase(expectedSeconds:SleepRoutine.displaySeconds(timer.remaining(at:.now))) != nil
              }),media.rememberOriginal(),phase() != nil else {return reject("economy-restore-native-decoder")}
        chrome=false
        guard await bridge.wait(seconds:25,condition:{
            !chrome && livePreference(true,economy:false) && probe.absent && pureSleepMounted && !previewSleepDockMounted &&
                visual.single(.periodic) != nil && unchanged()
        }),bridge.publish("breathing-pure-hidden") else {return reject("pure-timeline-not-removed")}
        chrome=true
        guard await bridge.wait(seconds:25,condition:{phase() != nil}),requestClosedEyes(),
              await bridge.wait(seconds:25,condition:{
                  closedEyes && livePreference(true,economy:false) && probe.absent && visual.absent(.clock) && visual.absent(.periodic) &&
                      visual.single(.restore) != nil && visual.single(.stop) != nil && unchanged()
              }),bridge.publish("breathing-closed-hidden") else {return reject("closed-eye-timeline-not-removed")}
        restoreClosedEyes()
        guard await bridge.wait(seconds:25,condition:{phase() != nil}),await setPreference(from:true),
              livePreference(false,economy:false),!nightDetails,chrome,!closedEyes,
              await bridge.wait(seconds:25,condition:{
                  probe.absent && visual.single(.clock) != nil && visual.single(.periodic) != nil && unchanged()
              }),bridge.publish("breathing-restored") else {return reject("explicit-off-or-original-state")}
        return true
    }

    @MainActor private func runPureSleepCapture() async {
        guard ProcessInfo.processInfo.arguments.contains("--preview-sleep-running"),
              let bridge=PureControlsCaptureBridge() else {return}
        let category="SleepWorkspaceSmoke"
        let log=Logger(subsystem:"com.focushaven.study",category:category)
        let snowFixture=ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom")
        if snowFixture {
            // The existing ordinary sanctuary screenshot remains a genuine
            // original snow scene, with no bedroom or static mode preselected.
            snowBedroom=false;still=false;manualQuiet=false
            guard scene == .snow,await bridge.wait(seconds:40,condition:{
                SnowBedroomSmoke.shared.plainReady && sound.sleepTimer.isActive && sound.previewSleepControlAudio() != nil
            }),bridge.publish("snow-original-ready") else {
                bridge.fail("ordinary actual snow scene or dual audio was not ready",category:category);return
            }
        }
        // Both actual old markers have independent same-process receipts
        // at their real production/visible Text origin. This is stronger
        // than querying a congested host log before the actual capture.
        func actualOriginalReady()->Bool {
            let focus=focusSnapshot()
            guard chrome,previewSleepDockMounted,!curtainVisible,focus.isRunning,
                  let deadline=sound.sleepTimer.deadline,let started=focus.startedAt,
                  sound.previewSleepControlAudio() != nil else {return false}
            return bridge.received("sleep-active-\(deadline.timeIntervalSinceReferenceDate)-\(started.timeIntervalSinceReferenceDate)") &&
                bridge.received("sleep-cutoff-\(deadline.timeIntervalSinceReferenceDate)")
        }
        guard await bridge.wait(seconds:60,condition:{actualOriginalReady()}),
              let audio=sound.previewSleepControlAudio() else {
            bridge.fail("actual original sleep start, mounted cutoff, normal dock or real dual audio missing",category:category);return
        }
        let originalFocus=focusSnapshot(),originalSleep=sound.sleepTimer
        let originalScene=sceneKey,originalQuiet=manualQuiet,originalStill=still
        guard bridge.publish("sleep-original-ready"),
              await bridge.wait(seconds:240,condition:{
                  if bridge.received("failure") {return false}
                  if bridge.received("original-retry-request"),!bridge.received("original-retry-ready") {
                      guard actualOriginalReady(),(!snowFixture || SnowBedroomSmoke.shared.plainReady),
                            focusSnapshot()==originalFocus,sound.sleepTimer==originalSleep,
                            sound.previewSleepControlAudio()==audio,sceneKey==originalScene,
                            manualQuiet==originalQuiet,still==originalStill else {
                          bridge.fail("original capture retry was not the same actual mounted night",category:category)
                          return false
                      }
                      guard bridge.publish("original-retry-ready") else {return false}
                  }
                  return bridge.received("original-captured")
              }),
              actualOriginalReady(),focusSnapshot()==originalFocus,sound.sleepTimer==originalSleep,
              sound.previewSleepControlAudio()==audio,sceneKey==originalScene,
              manualQuiet==originalQuiet,still==originalStill,
              bridge.publish("sleep-original-accepted") else {
            bridge.fail("original real sleep image acknowledgment changed session, audio or visible cutoff",category:category);return
        }
        log.notice("original sleep screenshot acknowledged with actual mounted cutoff and unchanged original two timers and players")
        func unchangedPreferences()->Bool {
            focusSnapshot()==originalFocus && sceneKey==originalScene &&
                manualQuiet==originalQuiet && still==originalStill &&
                sound.overrideScene==audio.overrideSource && sound.layerScene==audio.configuredLayer &&
                sound.volume==audio.volume && sound.blendFraction==audio.blend &&
                sound.sleepFadeSeconds==audio.fade && sound.sleepNightWindowMinutes==audio.nightLead
        }
        guard originalFocus.isRunning else {
            bridge.fail("independent actual focus interval missing",category:category);return
        }
        if snowFixture {
            guard await verifyBreathingCue(bridge:bridge,focus:originalFocus,timer:originalSleep,audio:audio),
                  unchangedPreferences(),sound.sleepTimer==originalSleep,sound.previewSleepControlAudio()==audio else {return}
            guard await verifySnowBedroomCapture(bridge:bridge,focus:originalFocus,sleep:originalSleep,audio:audio),
                  unchangedPreferences() else {
                bridge.fail("bedroom did not preserve genuine focus and night state",category:category);return
            }
            guard await verifyIndependentBedroomDetails(bridge:bridge,focus:originalFocus,sleep:originalSleep,audio:audio),
                  unchangedPreferences(),sound.sleepTimer==originalSleep,sound.previewSleepControlAudio()==audio else {
                bridge.fail("independent bedroom details did not safely return original focus and night state",category:category);return
            }
        }
        guard await verifyBedsideVolume(.active,bridge:bridge,originalFocus:originalFocus,originalSleep:originalSleep,originalAudio:audio),
              unchangedPreferences(),sound.previewSleepControlAudio()==audio else {
            if !bridge.received("failure") {bridge.fail("actual active bedside volume did not preserve original cutoff and dual audio",category:category)}
            return
        }
        guard await verifyClosedEyesCapture(bridge:bridge,focus:originalFocus,timer:originalSleep,audio:audio),
              unchangedPreferences(),sound.sleepTimer==originalSleep,sound.previewSleepControlAudio()==audio else {return}
        if snowFixture {
            guard !sound.permitsIdleSleepGallery,idleGalleryCandidate==nil,bridge.publish("sleep-gallery-active-refused") else {
                bridge.fail("actual active sleep offered the idle-only gallery",category:category);return
            }
            guard await verifyLightsOutCapture(bridge:bridge,focus:originalFocus,timer:originalSleep,audio:audio),
                  unchangedPreferences(),sound.sleepTimer==originalSleep,sound.previewSleepControlAudio()==audio else {return}
            guard await verifyBlackoutAppointment(bridge:bridge,focus:originalFocus,timer:originalSleep,audio:audio),
                  unchangedPreferences(),sound.sleepTimer==originalSleep,sound.previewSleepControlAudio()==audio else {return}
        }
        chrome=false
        guard await bridge.wait(seconds:25,condition:{
            !chrome && pureSleepMounted && !previewSleepDockMounted && previewMasterButtons.isEmpty && bridge.received("calm-sleep-readout")
        }),sound.sleepTimer==originalSleep,sound.previewSleepControlAudio()==audio,
              unchangedPreferences(),!curtainVisible,bridge.publish("pure-ready") else {
            bridge.fail("actual pure night stop action not mounted",category:category);return
        }
        log.notice("pure sleep actual hidden dock and mounted stop preserve real active cutoff and both players")
        guard await bridge.wait(seconds:120,condition:{bridge.received("pure-captured")}),
              !chrome,pureSleepMounted,!previewSleepDockMounted,previewMasterButtons.isEmpty,!curtainVisible,
              sound.sleepTimer==originalSleep,sound.previewSleepControlAudio()==audio,
              unchangedPreferences() else {
            bridge.fail("pure sleep screenshot did not preserve real active deadline",category:category);return
        }
        if ProcessInfo.processInfo.arguments.contains("--pure-toolbar-stress") {
            previewToolbarStress=true
            guard await bridge.wait(seconds:25,condition:{
                bridge.received("toolbar-stress-layout") && pureSleepMounted &&
                    !previewSleepDockMounted && !chrome
            }),sound.sleepTimer==originalSleep,sound.previewSleepControlAudio()==audio,
                  unchangedPreferences(),!curtainVisible,bridge.publish("stress-ready"),
                  await bridge.wait(seconds:120,condition:{bridge.received("stress-captured")}),
                  previewToolbarStress,pureSleepMounted,!curtainVisible,sound.sleepTimer==originalSleep,
                  sound.previewSleepControlAudio()==audio,unchangedPreferences() else {
                bridge.fail("sleep AX5 narrow toolbar capture was not real active stage",category:category);return
            }
            previewToolbarStress=false
            guard await bridge.wait(seconds:25,condition:{pureSleepMounted && !chrome}),
                  sound.sleepTimer==originalSleep,sound.previewSleepControlAudio()==audio,unchangedPreferences() else {
                bridge.fail("sleep normal size did not preserve active stage",category:category);return
            }
            log.notice("pure sleep AX5 constrained toolbar screenshot acknowledged without changing real night deadline")
            guard bridge.publish("sleep-stress-accepted") else {
                bridge.fail("could not preserve actual sleep AX5 evidence",category:category);return
            }
        }
        guard let intent=sound.pureStopIntent else {
            bridge.fail("actual pure night stop intent disappeared",category:category);return
        }
        let stopped:Bool
        if snowFixture {
            let proof=SleepBlackoutAppointmentSmoke.shared
            guard let window=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                .filter({$0.activationState == .foregroundActive}).flatMap({$0.windows}).first(where:{$0.isKeyWindow}),
                  let stopAction=proof.action(intent,restore:false,window:window),proof.captionAbsent else {
                bridge.fail("actual original mounted Stop after blackout restoration unavailable",category:category);return
            }
            stopped=stopAction()
            guard stopped,!stopAction(),proof.captionAbsent,bridge.publish("blackout-appointment-stop-accepted") else {
                bridge.fail("actual old Stop repeated or stale appointment survived",category:category);return
            }
        } else {stopped=sound.performPureStop(intent)}
        guard stopped,sound.previewSleepControlStopped(),
              sound.pureStopIntent==nil,unchangedPreferences(),
              await bridge.wait(seconds:25,condition:{!pureSleepMounted && !chrome}) else {
            bridge.fail("actual pure night stop did not release both players or changed focus",category:category);return
        }
        chrome=true
        guard await bridge.wait(seconds:25,condition:{previewSleepDockMounted && !pureSleepMounted}),
              sound.previewSleepControlStopped(),unchangedPreferences(),!curtainVisible else {
            bridge.fail("restoring night controls changed focus or restarted audio",category:category);return
        }
        guard await verifyBedsideVolume(.idle,bridge:bridge,originalFocus:originalFocus,originalSleep:sound.sleepTimer,originalAudio:nil),
              sound.previewSleepControlStopped(),unchangedPreferences() else {
            if !bridge.received("failure") {bridge.fail("actual idle bedside volume started sound or changed independent focus",category:category)}
            return
        }
        if snowFixture {
            guard await verifyCalmSleepTransitions(bridge:bridge,originalFocus:originalFocus),
                  sound.previewSleepControlStopped(),unchangedPreferences() else {return}
        }
        log.notice("pure sleep actual stop released both players without false completion and retained focus restored normal dock")
        guard bridge.publish("sleep-stop-accepted"),
              await verifyGentleOnset(bridge:bridge,originalFocus:originalFocus),
              sound.previewSleepControlStopped(),unchangedPreferences(),
              await verifyClosedEyesAudioException(bridge:bridge,originalFocus:originalFocus),
              sound.previewSleepControlStopped(),unchangedPreferences() else {
            if !bridge.received("failure") {bridge.fail("could not preserve actual completed pure sleep evidence",category:category)}
            return
        }
        if snowFixture {
            guard await verifyUntimedRestCapture(bridge:bridge,originalFocus:originalFocus),
                  sound.previewSleepControlStopped(),unchangedPreferences() else {return}
        }
        guard bridge.publish("complete") else {
            bridge.fail("could not preserve actual completed pure sleep receipt",category:category);return
        }
        if snowFixture {
            await verifyUntimedBlackCapture(bridge:bridge,originalFocus:originalFocus)
            if bridge.received("untimed-black-complete") {await verifyIdleSleepGallery(bridge:bridge,originalFocus:originalFocus)}
        }
    }
    #endif

    private func toggleSnowBedroom() {snowBedroom.toggle()}
    private func selectSleepScene(_ item:AmbientScene) {
        sceneKey=item.rawValue;sound.changeScene(item)
    }

    private var idleGalleryAvailable:Bool {
        let defaults=UserDefaults.standard
        let actualScene=AmbientScene(rawValue:defaults.string(forKey:"scene.v1") ?? AmbientScene.rain.rawValue) ?? .rain
        return chrome && !quiet && !still && !closedEyes && !lightsOut && !untimedRestRequested &&
            !untimedBlackRequested && !curtainVisible && !nightDetails &&
            !presetLibrary && !mixerLibrary && masterVolumeRequest==nil &&
            coverIsPresented && lightsOutOwnerActive && sound.permitsIdleSleepGallery &&
            !defaults.bool(forKey:"sleep.quietWindow") && !defaults.bool(forKey:"sleep.stillScene") && actualScene==scene
    }

    private var idleGalleryInvalidation:SleepIdleGalleryInvalidation {
        SleepIdleGalleryInvalidation(available:idleGalleryAvailable,scene:sceneKey,
            playback:sound.playbackControlIntent,source:sound.overrideScene,layer:sound.layerScene,
            volume:sound.volume,blend:sound.blendFraction,minutes:minutes,focus:focusSnapshot())
    }

    private var activeGallerySound:AmbientSound.ActiveSleepWindowPreviewRequest? {
        guard chrome && !quiet && !still && !closedEyes && !lightsOut && !untimedRestRequested &&
              !untimedBlackRequested && !curtainVisible && !nightDetails &&
              !presetLibrary && !mixerLibrary && masterVolumeRequest==nil &&
              coverIsPresented && lightsOutOwnerActive else {return nil}
        return sound.activeSleepWindowPreviewRequest(visual:scene)
    }

    private var activeGalleryCandidate:SleepIdleGalleryRequest? {
        guard let active=activeGallerySound,let owner=directStartOwner.current() else {return nil}
        return SleepIdleGalleryRequest(id:idleGalleryLease,owner:owner.0,cover:owner.1,scene:scene,focus:focusSnapshot(),
            timer:sound.sleepTimer,playback:sound.playbackControlIntent,source:sound.overrideScene,layer:sound.layerScene,
            volume:sound.volume,blend:sound.blendFraction,minutes:SleepControlActions.actualPreparedMinutes,activeSound:active)
    }

    private var idleGalleryCandidate:SleepIdleGalleryRequest? {
        guard idleGalleryAvailable,let owner=directStartOwner.current() else {return nil}
        return SleepIdleGalleryRequest(id:idleGalleryLease,owner:owner.0,cover:owner.1,scene:scene,focus:focusSnapshot(),
            timer:sound.sleepTimer,playback:sound.playbackControlIntent,source:sound.overrideScene,layer:sound.layerScene,
            volume:sound.volume,blend:sound.blendFraction,minutes:SleepControlActions.actualPreparedMinutes)
    }

    private func revokeIdleGallery() {idleGalleryLease=UUID();idleGalleryRequest=nil}

    private func matchesIdleGallery(_ request:SleepIdleGalleryRequest)->Bool {
        let allowed:Bool
        if let active=request.activeSound {allowed=activeGallerySound==active}
        else {allowed=idleGalleryAvailable}
        guard allowed,let owner=directStartOwner.current(),
              owner.0==request.owner,owner.1==request.cover else {return false}
        return request.scene==scene && request.focus==focusSnapshot() && request.timer==sound.sleepTimer &&
            request.playback==sound.playbackControlIntent && request.source==sound.overrideScene &&
            request.layer==sound.layerScene && request.volume==sound.volume && request.blend==sound.blendFraction &&
            request.minutes==SleepControlActions.actualPreparedMinutes
    }

    @discardableResult private func openIdleGallery(_ displayed:SleepIdleGalleryRequest)->Bool {
        guard idleGalleryRequest==nil,idleGalleryLease==displayed.id,matchesIdleGallery(displayed) else {return false}
        idleGalleryLease=UUID()
        idleGalleryRequest=displayed
        return true
    }

    @discardableResult private func useIdleGallery(_ displayed:SleepIdleGalleryRequest,scene wanted:AmbientScene)->Bool {
        guard idleGalleryRequest==displayed,matchesIdleGallery(displayed),idleGalleryOwner.matches(displayed) else {return false}
        if let active=displayed.activeSound {
            guard sound.applyActiveSleepWindowPreview(active,visual:displayed.scene,target:wanted) else {return false}
            // Only the shared visual updates. The existing explicit pin of
            // the original source remains independent until the user follows.
            idleGalleryRequest=nil
            sceneKey=wanted.rawValue
        } else {
            // Only explicit Use follows the original selection, at genuine idle.
            idleGalleryRequest=nil
            selectSleepScene(wanted)
        }
        return true
    }

    private var sleepSceneTitle:some View {
        Label(quiet ? "静听模式":(still ? "静景":(nightSleeperRequested && nightSleeperAvailable ? "雨夜卧铺":
            (scene == .snow && snowBedroom ? "卧室雪夜":scene.title))),
              systemImage:quiet ? "headphones":(still ? "photo":scene.symbol))
            .font(.subheadline.weight(.medium)).foregroundStyle(scene.accent)
            .lineLimit(dynamicType.isAccessibilitySize ? 3:2)
    }

    private var sleepSceneMenu:some View {
        let displayedGallery=idleGalleryRequest==nil ? idleGalleryCandidate:nil
        let displayedActive=idleGalleryRequest==nil ? activeGalleryCandidate:nil
        return Menu {
            lightsOutMenuAction
            if let intent=untimedRestEntry {
                let displayedScene=scene
                Button("窗边散坐 · 不定时",systemImage:"window.vertical.closed") {
                    _=requestUntimedRest(intent,scene:displayedScene)
                }.accessibilityHint("只隐藏准备倒计时，声音由你主动播放或停止，不会自动停声")
            }
            if canCloseEyes {
                Button("暂时闭眼 · 隐藏倒计时",systemImage:"moon.zzz") {_=requestClosedEyes()}
                    .accessibilityHint("保留原窗景、声音和真实停声时刻")
            }
            if automaticNightWindow {
                // The actual night deadline still owns this automatic black
                // window. Its existing restore action remains separate.
                Button(manualQuiet ? "关闭手动静听":"开启手动静听",systemImage:"headphones") {manualQuiet.toggle()}
            } else {
                WindowSceneMenuChoices(selection:WindowSceneSelection.binding(quiet:$manualQuiet,still:$still))
            }
            SleepNightWindowPicker(sound:sound)
            if let offer=nightSleeperOffer {
                Button(offer.displayed ? "恢复雨林全景":"雨夜卧铺",systemImage:offer.displayed ? "photo":"bed.double.fill") {
                    _=toggleNightSleeper(offer)
                }.accessibilityHint("只改变本次全屏雨林窗的构图，不开始或结束声音，也不改变停声时刻")
            }
            if scene == .snow && !quiet {
                Button(snowBedroom ? "恢复雪夜全景":"卧室窗景",systemImage:snowBedroom ? "photo":"window.vertical.closed") {
                    toggleSnowBedroom()
                }
                .accessibilityHint("只更改画面，不影响原有声音或计时")
                if let action=halfCurtainMenuAction {
                    Button(halfCurtainRequested ? "拉开窗帘":"半掩窗帘",systemImage:"curtains.closed") {
                        _=action()
                    }.accessibilityHint("仅改变卧室窗边布帘，中央雪景、声音和停声时刻不变")
                }
            }
            if !quiet {
                if let request=displayedActive {
                    Button("先看窗景 · 保持声音",systemImage:"photo.on.rectangle") {_=openIdleGallery(request)}
                        .accessibilityHint("先预览，明确选择只换画面；原声音保持独立，直到恢复跟随")
                }
                VisualOnlyWindowMenu(sound:sound,sceneKey:$sceneKey,owner:.sleep)
            }
            if let request=displayedGallery {
                Button("查看并选择窗景",systemImage:"photo.on.rectangle") {_=openIdleGallery(request)}
                    .accessibilityHint("先看原画幅，明确选择使用；不开始播放")
            } else {
                ForEach(AmbientScene.allCases) {item in
                    Button(item.title,systemImage:item.symbol) {selectSleepScene(item)}
                }
            }
        } label: {
            HStack(spacing:4) {
                sleepSceneTitle
                Image(systemName:"chevron.down").font(.caption2).foregroundStyle(scene.accent)
            }.frame(minHeight:44)
        }.accessibilityLabel("助眠场景与画面模式")
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if SleepNightSleeperSmoke.requested,let offer=nightSleeperOffer {
                    // Observe a raw attached native control for diagnostics;
                    // SleepNightSleeperSmoke.mount still strictly requires
                    // the full visible 44pt original control before acting.
                    NativeScrollableControlProbe(minimum:1) {id,view in
                        SleepNightSleeperSmoke.shared.control(.menu,id:id,view:view,displayed:offer.displayed) {
                            toggleNightSleeper(offer)
                        }
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
            .accessibilityHint(untimedRestEntry != nil ? "可选择窗边散坐，不定时":"")
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom"),let request=displayedGallery ?? displayedActive {
                    NativeControlMountProbe {id,view in
                        // Actual menu owner, same explicit menu-item command.
                        SceneGalleryFirstLookSmoke.shared.entry(id:id,view:view,requestID:request.id,activeSleep:request.activeSound != nil,action:{_=openIdleGallery(request)})
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .background {
                if ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom"),let action=halfCurtainMenuAction {
                    NativeControlMountProbe {id,view in
                        SnowHalfCurtainMenuSmoke.shared.observe(id:id,view:view,displayed:halfCurtainRequested,action:action)
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .background {
                if untimedRestEntry != nil {
                    Color.clear.modifier(ClosedEyesVisualMount(part:.untimedEntry))
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
    }

    private func bedroomDetailsAvailable(width:CGFloat,lower:CGFloat,diameter:CGFloat)->Bool {
        guard nightDetails,chrome,snowBedroom,scene == .snow,!quiet,!still,
              !closedEyes,!lightsOut,!untimedRestRequested,!untimedBlackRequested,!curtainVisible,
              !presetLibrary,!mixerLibrary,masterVolumeRequest==nil,coverIsPresented,
              sleepCoverPresented,lightsOutOwnerActive,untimedRestPhase != .background,
              untimedRestWorkspace==FocusWorkspaceMode.sleep.rawValue,
              ([DynamicTypeSize.xSmall,.small,.medium,.large]).contains(dynamicType),
              sound.sleepTimer.isActive,sound.sleepCompletedAt==nil,
              sound.isPlaying,!sound.isAwaitingResume,!sound.masterLevel.isZero,sound.masterLevel.value != nil,
              let deadline=sound.sleepTimer.deadline,deadline>Date.now,
              Double(diameter)>=SnowBedroomPolicy.detailsClockDiameter else {return false}
        return SnowBedroomPolicy.canKeepDetailsBelowWindow(width:Double(width),lower:Double(lower),
            diameter:SnowBedroomPolicy.detailsClockDiameter)
    }

    @ViewBuilder private func sleepContent(size:CGSize,wideAndShort:Bool,room:SnowBedroomPolicy.Composition,roomBottom:CGFloat?,roomRight:CGFloat?)->some View {
        if room == .original,!wideAndShort,!dynamicType.isAccessibilitySize,
           finalDimPreviewCandidate != nil {
            idleNightDetailsContent(size:size,wideAndShort:wideAndShort)
        } else if room != .original && (!chrome || !nightDetails || room == .windowAbove) {
            // Preserve the genuine bedroom's aperture. Expanded portrait
            // details may keep the original primary/readout outside it,
            // but only if the available lower area and measured controls fit.
            GeometryReader {available in
                let area=available.size
                if room == .windowBeside {
                    let left=max(0,min(area.width,(roomRight ?? available.frame(in:.global).minX)-available.frame(in:.global).minX))
                    HStack(spacing:12) {
                        Color.clear.frame(width:left).accessibilityHidden(true)
                        VStack(spacing:4) {
                            sleepReadout(diameter:min(148,area.height*0.49,area.width*0.36),bedroom:true)
                            if chrome {sleepDock(maxHeight:max(74,area.height*0.48),bedroom:true)}
                        }.frame(maxWidth:.infinity,maxHeight:.infinity)
                    }
                } else {
                    let top=max(0,min(area.height,max(0,(roomBottom ?? available.frame(in:.global).minY)-available.frame(in:.global).minY)))
                    let lower=max(1,area.height-top)
                    let diameter=min(208,area.width*0.60,max(112,lower*0.57))
                    if nightDetails && chrome {
                        if roomBottom != nil,bedroomDetailsAvailable(width:area.width,lower:lower,diameter:diameter) {
                            // Measure the real fixed clock, original controls
                            // and minimum scroll viewport as a full candidate.
                            // If these cannot fit, use the unchanged ordinary
                            // layout in the full area, not a clipped bedroom.
                            ViewThatFits(in:.vertical) {
                                expandedBedroomDetails(diameter:CGFloat(SnowBedroomPolicy.detailsClockDiameter))
                                    .padding(.top,top)
                                ordinarySleepContent(size:size,wideAndShort:wideAndShort)
                            }
                        } else {
                            ordinarySleepContent(size:size,wideAndShort:wideAndShort)
                        }
                    } else {
                        ScrollView {
                            VStack(spacing:6) {
                                sleepReadout(diameter:diameter,bedroom:true)
                                if chrome {sleepDock(maxHeight:nil,bedroom:true)}
                            }.frame(maxWidth:.infinity,minHeight:lower,alignment:.center)
                        }.scrollIndicators(.hidden).frame(height:lower).padding(.top,top)
                    }
                }
            }
            #if DEBUG
            .modifier(SnowBedroomConditionalEvidence(enabled:true,part:.content))
            #endif
        } else {
            ordinarySleepContent(size:size,wideAndShort:wideAndShort)
        }
    }

    /// The final-darkness review must remain a useful live preparation
    /// screen, not a whole-page scroll that clips its original clock and
    /// pushes a bright Start over the window. Measure one fixed compact
    /// copy of the original controls and scroll only the lower settings.
    /// The same eligible layout is used before/during/after preview so
    /// the genuine disclosure instance need not be remounted by toggling.
    private func idleNightDetailsContent(size:CGSize,wideAndShort:Bool)->some View {
        GeometryReader {available in
            let area=available.size
            if area.width>=310,area.height>area.width {
                ViewThatFits(in:.vertical) {
                    VStack(spacing:8) {
                        sleepReadout(diameter:160,compactPreparation:true)
                        sleepDock(maxHeight:nil,includesDetails:false,fixedPreparation:true)
                        ScrollView {
                            sleepNightDetailsContent()
                        }
                        .scrollIndicators(.visible)
                        .frame(minHeight:140,idealHeight:140,maxHeight:.infinity)
                        #if DEBUG && targetEnvironment(simulator)
                        .background {
                            if SleepFinalDimPreviewSmoke.requested {
                                NativeControlMountProbe(minimum:1) {id,view in
                                    SleepFinalDimPreviewSmoke.shared.layout(.viewport,id:id,view:view)
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        #endif
                    }.frame(maxWidth:430,maxHeight:.infinity,alignment:.top)
                    ordinarySleepContent(size:size,wideAndShort:wideAndShort)
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                ordinarySleepContent(size:size,wideAndShort:wideAndShort)
            }
        }
    }

    @ViewBuilder private func ordinarySleepContent(size:CGSize,wideAndShort:Bool)->some View {
        if wideAndShort && chrome && !dynamicType.isAccessibilitySize {
            HStack(spacing:12) {
                sleepReadout(diameter:min(248,size.height*0.52,size.width*0.48))
                    .frame(maxWidth:.infinity)
                sleepDock(maxHeight:size.height*0.67).frame(width:min(400,size.width*0.54))
            }
        } else if chrome {
            let diameter=dynamicType.isAccessibilitySize ? min(308,size.width*0.79):min(308,size.width*0.79,size.height*0.40)
            ViewThatFits(in:.vertical) {
                VStack(spacing:8) {
                    sleepReadout(diameter:diameter)
                    sleepDock(maxHeight:nil).frame(maxWidth:430)
                }
                ScrollView {
                    VStack(spacing:6) {
                        sleepReadout(diameter:diameter)
                        sleepDock(maxHeight:nil).frame(maxWidth:430)
                    }.frame(maxWidth:.infinity)
                }.scrollIndicators(.hidden)
            }
        } else if dynamicType.isAccessibilitySize {
            ScrollView {
                sleepReadout(diameter:min(364,size.width*0.84))
            }.scrollIndicators(.hidden)
        } else {
            sleepReadout(diameter:min(364,size.width*0.84,size.height*0.64))
        }
    }

    private func expandedBedroomDetails(diameter:CGFloat)->some View {
        VStack(spacing:6) {
            sleepReadout(diameter:diameter,bedroom:true,nativeBedroomDetailsEvidence:true)
            // One existing Stop and existing detail/volume row remain
            // fixed. Only the original expanded settings can scroll.
            sleepDock(maxHeight:nil,bedroom:true,includesDetails:false)
            ScrollView {
                sleepNightDetailsContent(nativeBedroomDetailsEvidence:true)
            }
            .scrollIndicators(.visible)
            .frame(minHeight:CGFloat(SnowBedroomPolicy.detailsMinimumScrollHeight),
                   idealHeight:CGFloat(SnowBedroomPolicy.detailsMinimumScrollHeight),maxHeight:.infinity)
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if SnowBedroomDetailsNativeSmoke.requested {
                    NativeControlMountProbe(minimum:1) {id,view in
                        SnowBedroomDetailsNativeSmoke.shared.viewport(id:id,view:view)
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
        }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
    }

    private func sleepReadout(diameter:CGFloat,bedroom:Bool=false,nativeBedroomDetailsEvidence:Bool=false,
                              compactPreparation:Bool=false)->some View {
        VStack(spacing:0) {
            if !bedroom {WindowlineEyebrow(title:"静夜旅程",symbol:"moon.stars")}
            SleepClockFace(sound:sound,minutes:SleepRoutine.clampedMinutes(minutes),scene:scene,
                breathing:breathing && sound.sleepCompletedAt == nil,
                elaborate:elaborate,quiet:quiet,diameter:max(112,diameter),windowline:true,pure:!chrome,closedEyesEvidence:true,
                breathingVisible:coverIsPresented && sleepCoverPresented && untimedRestWorkspace==FocusWorkspaceMode.sleep.rawValue &&
                    chrome && !nightDetails && !presetLibrary && !mixerLibrary && masterVolumeRequest==nil,
                expandedBedroomDetails:nativeBedroomDetailsEvidence || compactPreparation,
                nativeBedroomDetailsEvidence:nativeBedroomDetailsEvidence,
                nativeFixedPreparationEvidence:compactPreparation)
        }.frame(maxWidth:.infinity)
        #if DEBUG
        .modifier(SnowBedroomConditionalEvidence(enabled:bedroom,part:.readout))
        #endif
    }

    private func sleepDock(maxHeight:CGFloat?,bedroom:Bool=false,includesDetails:Bool=true,
                           fixedPreparation:Bool=false)->some View {
        Group {
            if let maxHeight {
                ScrollView {sleepDockContents(bedroom:bedroom,includesDetails:includesDetails,fixedPreparation:fixedPreparation)}
                    .scrollIndicators(.hidden).frame(maxHeight:maxHeight)
            } else {
                sleepDockContents(bedroom:bedroom,includesDetails:includesDetails,fixedPreparation:fixedPreparation)
            }
        }
        #if DEBUG && targetEnvironment(simulator)
        .modifier(PreviewVisibleDockMount {id,mounted in
            guard PureControlsCaptureBridge.requested || SleepDirectClosedStartSmoke.requested else {return}
            if mounted {previewSleepDockIDs.insert(id)}
            else {previewSleepDockIDs.remove(id)}
        })
        #endif
    }

    private func openMasterVolume(_ request:SleepMasterVolumeRequest=SleepMasterVolumeRequest()) {
        guard chrome,!curtainVisible,!presetLibrary,!mixerLibrary,masterVolumeRequest==nil else {return}
        masterVolumeRequest=request
    }

    @discardableResult private func chooseNightDetails(displayed:Bool)->Bool {
        guard chrome,!curtainVisible,!closedEyes,!lightsOut,!untimedRestActive,
              nightDetails==displayed,!presetLibrary,!mixerLibrary,masterVolumeRequest==nil else {return false}
        if displayed {revokeTimedSittingConfirmation();revokeFinalDimPreview()}
        withAnimation(elaborate ? .spring(response:0.30,dampingFraction:0.94):nil) {nightDetails.toggle()}
        return true
    }
    private var nightDetailsButton:some View {
        let displayed=nightDetails
        return Button {_=chooseNightDetails(displayed:displayed)} label: {
            Label("夜旅与音景",systemImage:displayed ? "chevron.up":"moon.haze.fill")
                .font(.caption.weight(.medium)).frame(minHeight:44)
        }.buttonStyle(.glass).accessibilityValue(displayed ? "已展开":"已折叠")
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if SleepFinalDimPreviewSmoke.requested {
                    NativeScrollableControlProbe {id,view in
                        SleepFinalDimPreviewSmoke.shared.control(.details,id:id,view:view,displayed:displayed) {
                            chooseNightDetails(displayed:displayed)
                        }
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .background {
                if ProcessInfo.processInfo.arguments.contains("--preview-snow-bedroom") {
                    NativeScrollableControlProbe {id,view in
                        SleepBreathingNativeSmoke.shared.control(part:.details,id:id,displayed:displayed,view:view,action:chooseNightDetails)
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
    }
    private func sleepDockContents(bedroom:Bool,includesDetails:Bool,fixedPreparation:Bool)->some View {
        VStack(spacing:8) {
            SleepSessionControls(sound:sound,scene:scene,compact:true,elaborate:elaborate,
                                 showsOptions:false,showsDurationGlance:true,nativeOrdinaryEvidence:true,
                                 nativeBedroomDetailsEvidence:bedroom && !includesDetails,
                                 directClosedStart:directClosedStartRequest,onDirectClosedStart:startAndCloseEyes,
                                 lowLightPreparationPreview:finalDimPreviewVisual != nil,
                                 nativeFixedPreparationEvidence:fixedPreparation)
                .frame(maxWidth:340)
                #if DEBUG
                .modifier(SnowBedroomConditionalEvidence(enabled:bedroom,part:.primary))
                #endif
            let controls=dynamicType.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing:6)):AnyLayout(HStackLayout(spacing:6))
            controls {
                nightDetailsButton
                Button {openMasterVolume()} label: {
                    Label(sound.masterLevel.percentageLabel,systemImage:"speaker.wave.2.fill")
                        .font(.caption.weight(.medium)).monospacedDigit().frame(minWidth:44,minHeight:44)
                }.buttonStyle(.glass)
                    .accessibilityLabel("助眠环境音音量")
                    .accessibilityValue(sound.masterLevel.percentageLabel)
                    .accessibilityHint("打开环境音音量调节，不改变定时或音乐")
                    #if DEBUG && targetEnvironment(simulator)
                    .background {
                        if bedroom && !includesDetails && SnowBedroomDetailsNativeSmoke.requested {
                            NativeControlMountProbe {id,view in
                                SnowBedroomDetailsNativeSmoke.shared.volume(id:id,view:view)
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    .modifier(PreviewVisibleDockMount {id,mounted in
                        guard PureControlsCaptureBridge.requested else {return}
                        if mounted {previewMasterButtons.insert(id)} else {previewMasterButtons.remove(id)}
                    })
                    #endif
            }
            if nightDetails && includesDetails {sleepNightDetailsContent()}
        }
    }

    private func sleepNightDetailsContent(nativeBedroomDetailsEvidence:Bool=false)->some View {
        VStack(spacing:12) {
            SleepSetupPanel(sound:sound,scene:scene,compact:true,elaborate:elaborate,nativeBreathingEvidence:true,
                            nativeBedroomDetailsEvidence:nativeBedroomDetailsEvidence,
                            finalDimPreviewDisclosure:finalDimPreviewVisual == nil ? nil:finalDimPreviewDisclosure,
                            finalDimPreviewAction:finalDimPreviewAction,onFinalDimPreviewDismiss:{id in
                                revokeFinalDimPreview(disclosure:id)
                            })
            HStack(spacing:8) {
                AmbientSourceControl(sound:sound,scene:scene,onOpenMixer:{mixerLibrary=true})
                Spacer(minLength:0)
                Button {presetLibrary=true} label: {
                    Image(systemName:"bookmark").frame(width:44,height:44)
                }.buttonStyle(.glass).accessibilityLabel("助眠音景收藏")
            }
            timedSittingControl
        }
        .padding(10).background(.black.opacity(0.34),in:RoundedRectangle(cornerRadius:18))
    }
}
