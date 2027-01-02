import SwiftUI
import UIKit
#if DEBUG
import OSLog
#endif

#if DEBUG && targetEnvironment(simulator)
/// Instance-scoped evidence of the actual dock lifecycle, never a new product
/// state. The stable token belongs to this mounted modifier, not its parent.
struct PreviewVisibleDockMount: ViewModifier {
    @State private var id=UUID()
    let report:(UUID,Bool)->Void

    func body(content:Content)->some View {
        content.onAppear {report(id,true)}
            .onDisappear {report(id,false)}
    }
}
/// Explicit coastal gallery control and actual quiet subtree. The fixture
/// never writes the coastal window choice directly.
@MainActor final class CoastalWindowNativeSmoke {
    static let shared=CoastalWindowNativeSmoke()
    private struct Control {
        let on:Bool
        weak var view:UIView?
        let action:@MainActor (Bool)->Bool
    }
    private var controls:[UUID:Control]=[:]
    private var blackRoots=Set<UUID>()
    func observe(id:UUID,on:Bool,view:UIView?,action:@escaping @MainActor (Bool)->Bool) {
        if let view {controls[id]=Control(on:on,view:view,action:action)}
        else {controls[id]=nil}
    }
    var absent:Bool {controls.isEmpty}
    var diagnostic:String {
        let entries=controls.values.map{"on=\($0.on) "+NativeSmokeScrollVisibility.describe($0.view)}
        return "coastControls=\(controls.count) [\(entries.joined(separator:" | "))]"
    }
    func reveal(on:Bool)->Bool {
        guard controls.count==1,let item=controls.values.first,item.on==on,let view=item.view else {return false}
        return NativeSmokeScrollVisibility.reveal(view) && NativeSmokeScrollVisibility.visible(view)
    }
    func choose(on:Bool)->Bool {
        guard controls.count==1,let item=controls.values.first,item.on==on,let view=item.view,
              NativeSmokeScrollVisibility.visible(view) else {return false}
        return item.action(on)
    }
    func black(id:UUID,mounted:Bool) {if mounted {blackRoots.insert(id)} else {blackRoots.remove(id)}}
    var blackOnly:Bool {blackRoots.count==1}
    var noBlack:Bool {blackRoots.isEmpty}
}
/// Explicit current-gallery and restore actions for the already verified
/// coastal window. No test-only user control or hidden action invocation.
@MainActor final class CoastalGlanceNativeSmoke {
    static let shared=CoastalGlanceNativeSmoke()
    enum Part:Hashable {case entry,restore}
    private struct Mount {
        weak var view:UIView?
        let action:@MainActor ()->Void
    }
    private var entries:[Part:[UUID:Mount]]=[:]
    static var requested:Bool {ProcessInfo.processInfo.arguments.contains("--preview-coastal-window")}
    func observe(id:UUID,part:Part,view:UIView?,action:@escaping @MainActor ()->Void) {
        if let view {entries[part,default:[:]][id]=Mount(view:view,action:action)}
        else {entries[part]?[id]=nil}
    }
    func action(_ part:Part,reveal:Bool=false)->(@MainActor ()->Void)? {
        guard let entries=entries[part],entries.count==1,let actual=entries.values.first,
              let view=actual.view,view.window?.isKeyWindow==true else {return nil}
        if reveal,!NativeSmokeScrollVisibility.reveal(view) {return nil}
        guard NativeSmokeScrollVisibility.visible(view) else {return nil}
        return actual.action
    }
    func absent(_ part:Part)->Bool {entries[part]?.isEmpty != false}
}
/// Actual mounted full-screen TimelineView and actual compact native view
/// frames. A covered home readout or calculated layout alone is not proof.
@MainActor final class RouteWaitingGlanceSmoke {
    static let shared=RouteWaitingGlanceSmoke()
    static var requested:Bool {ProcessInfo.processInfo.arguments.contains("--preview-window-glance")}
    private struct Ticket {
        weak var view:UIView?
        let waiting:FocusGlanceRouteWaiting
    }
    private struct Next {
        weak var view:UIView?
        let waiting:FocusGlanceRouteWaiting
        let action:@MainActor ()->Bool
    }
    private var tickets:[UUID:Ticket]=[:]
    private var nexts:[UUID:Next]=[:]
    private struct Entry {
        weak var view:UIView?
        let action:@MainActor ()->Void
    }
    private var entries:[UUID:Entry]=[:]
    func ticket(id:UUID,view:UIView?,waiting:FocusGlanceRouteWaiting) {
        if let view {tickets[id]=Ticket(view:view,waiting:waiting)} else {tickets[id]=nil}
    }
    func next(id:UUID,view:UIView?,waiting:FocusGlanceRouteWaiting,action:@escaping @MainActor ()->Bool) {
        if let view {nexts[id]=Next(view:view,waiting:waiting,action:action)} else {nexts[id]=nil}
    }
    func entry(id:UUID,view:UIView?,action:@escaping @MainActor ()->Void) {
        if let view {entries[id]=Entry(view:view,action:action)} else {entries[id]=nil}
    }
    func revealEntry(window:UIWindow)->(@MainActor ()->Void)? {
        guard entries.count==1,let item=entries.values.first,let view=item.view,view.window===window,
              NativeSmokeScrollVisibility.reveal(view),NativeSmokeScrollVisibility.visible(view) else {return nil}
        return item.action
    }
    func ready(_ waiting:FocusGlanceRouteWaiting,window:UIWindow)->Bool {
        guard tickets.count==1,let ticket=tickets.values.first,ticket.waiting==waiting,
              let view=ticket.view,view.window===window,NativeSmokeScrollVisibility.visible(view),
              window.isKeyWindow else {return false}
        return nextAction(waiting,window:window) != nil
    }
    func nextAction(_ waiting:FocusGlanceRouteWaiting,window:UIWindow)->(@MainActor ()->Bool)? {
        guard nexts.count==1,let next=nexts.values.first,next.waiting==waiting,
              let view=next.view,view.window===window,NativeSmokeScrollVisibility.visible(view) else {return nil}
        return next.action
    }
    var absent:Bool {tickets.isEmpty && nexts.isEmpty}
}

/// Independent real native entry/return and visible caption for a final
/// arrival window. Never invokes a hidden or detached production action.
@MainActor final class ArrivalWindowNativeSmoke {
    static let shared=ArrivalWindowNativeSmoke()
    static var requested:Bool {ProcessInfo.processInfo.arguments.contains("--preview-window-glance")}
    enum Part:Equatable {case entry,restore}
    private struct Mount {
        weak var view:UIView?
        let part:Part
        let action:@MainActor ()->Bool
    }
    private var mounts:[UUID:Mount]=[:]
    func observe(id:UUID,view:UIView?,part:Part,action:@escaping @MainActor ()->Bool) {
        if let view {mounts[id]=Mount(view:view,part:part,action:action)}
        else {mounts[id]=nil}
    }
    func action(_ part:Part,window:UIWindow,reveal:Bool=false)->(@MainActor ()->Bool)? {
        let attached=mounts.values.filter {$0.part==part && $0.view?.window != nil}
        guard attached.count==1,let entry=attached.first,let view=entry.view,
              view.window===window else {return nil}
        if reveal,!NativeSmokeScrollVisibility.reveal(view) {return nil}
        guard NativeSmokeScrollVisibility.visible(view) else {return nil}
        return entry.action
    }
    func absent(_ part:Part)->Bool {
        !mounts.values.contains {$0.part==part && $0.view?.window != nil}
    }
}

@MainActor final class StopoverLoungeNativeSmoke {
    static let shared=StopoverLoungeNativeSmoke()
    static var requested:Bool {ProcessInfo.processInfo.arguments.contains("--stopover-token")}
    enum Part:Hashable {case clear,ticket,dock,clock,primary,reset,advance,adjust,music}
    private struct Mount {
        let part:Part
        let session:FocusSession
        let seconds:Int?
        weak var view:UIView?
    }
    private var mounts:[UUID:Mount]=[:]
    private var layoutContext="no actual ordinary stopover layout observation"
    func observeLayout(_ value:String) {layoutContext=value}
    struct Ready:Equatable {
        let ids:[UUID]
        let clear:CGRect
        let ticket:CGRect
        let dock:CGRect
        let clock:CGRect
        let music:CGRect
    }
    func observe(_ part:Part,id:UUID,view:UIView?,session:FocusSession,seconds:Int?=nil) {
        if let view {mounts[id]=Mount(part:part,session:session,seconds:seconds,view:view)}
        else {mounts[id]=nil}
    }
    var loungeAbsent:Bool {mounts.values.allSatisfy{![Part.clear,.ticket,.dock,.clock].contains($0.part)}}
    func ready(session:FocusSession,aperture:TrainJourneyPolicy.Aperture,window:UIWindow,cover:UIViewController)->Ready? {
        guard window.isKeyWindow,!window.isHidden,window.windowScene?.activationState == .foregroundActive,
              window.rootViewController?.presentedViewController===cover,cover.presentedViewController==nil,
              !cover.isBeingDismissed,!cover.isBeingPresented,let root=cover.viewIfLoaded else {return nil}
        func frame(_ part:Part,minWidth:CGFloat,minHeight:CGFloat)->(UUID,CGRect,Int?)? {
            let matches=mounts.filter{$0.value.part==part}
            guard matches.count==1,let (id,mount)=matches.first,mount.session==session,
                  let view=mount.view,view.window===window,view.isDescendant(of:root),
                  !view.isHidden,view.alpha>0.01,view.bounds.width>=minWidth,view.bounds.height>=minHeight else {return nil}
            let rect=view.convert(view.bounds,to:window)
            guard window.bounds.contains(rect) else {return nil}
            var parent=view.superview
            while let ancestor=parent {
                guard !ancestor.isHidden,ancestor.alpha>0.01 else {return nil}
                if ancestor.clipsToBounds && !ancestor.convert(ancestor.bounds,to:window).contains(rect) {return nil}
                parent=ancestor.superview
            }
            return (id,rect,mount.seconds)
        }
        guard let clear=frame(.clear,minWidth:340,minHeight:170),let ticket=frame(.ticket,minWidth:250,minHeight:100),
              let dock=frame(.dock,minWidth:250,minHeight:100),let clock=frame(.clock,minWidth:80,minHeight:38),
              let primary=frame(.primary,minWidth:44,minHeight:44),let reset=frame(.reset,minWidth:44,minHeight:44),
              let advance=frame(.advance,minWidth:44,minHeight:44),let adjust=frame(.adjust,minWidth:44,minHeight:44),
              let music=frame(.music,minWidth:44,minHeight:44),let seconds=clock.2,
              abs(seconds-session.displaySeconds(at:.now))<=1,
              clear.1.maxY<=ticket.1.minY,ticket.1.maxY<=dock.1.minY,dock.1.maxY<=music.1.minY,
              ticket.1.contains(clock.1),[primary,reset,advance,adjust].allSatisfy({dock.1.contains($0.1)}) else {return nil}
        let opening=CGRect(x:CGFloat(aperture.x),y:CGFloat(aperture.y),
            width:CGFloat(aperture.width),height:CGFloat(aperture.height))
        let exposed=opening.intersection(clear.1)
        guard !exposed.isNull,exposed.width>=opening.width*0.75,exposed.height>=opening.height*0.22 else {return nil}
        return Ready(ids:[clear.0,ticket.0,dock.0,clock.0,primary.0,reset.0,advance.0,adjust.0,music.0],
            clear:clear.1,ticket:ticket.1,dock:dock.1,clock:clock.1,music:music.1)
    }
    var diagnostic:String {
        layoutContext+"; "+mounts.values.map{"\($0.part):"+NativeSmokeScrollVisibility.describe($0.view)}.sorted().joined(separator:"; ")
    }
}
@MainActor final class WindowGlanceNativeSmoke {
    static let shared=WindowGlanceNativeSmoke()
    private var timelines:[UUID:Bool]=[:]
    private var musicOwners=Set<UUID>()
    private var musicPrivacyMounts:[UUID:Bool]=[:]
    func musicPrivacy(id:UUID,privateSummary:Bool,visible:Bool) {
        musicPrivacyMounts[id]=visible ? privateSummary:nil
    }
    func musicPrivacyOnly(_ hidden:Bool)->Bool {
        musicPrivacyMounts.count==1 && musicPrivacyMounts.values.first==hidden
    }
    func appearTimeline(id:UUID,glance:Bool) {timelines[id]=glance}
    func updateTimeline(id:UUID,glance:Bool) {if timelines[id] != nil {timelines[id]=glance}}
    func disappearTimeline(id:UUID) {timelines[id]=nil}
    func singleTimeline(glance:Bool)->Bool {timelines.count==1 && timelines.values.first==glance}
    var normalTimelineOwner:UUID? {singleTimeline(glance:false) ? timelines.keys.first:nil}
    var noTimeline:Bool {timelines.isEmpty}
    func music(id:UUID,visible:Bool) {if visible {musicOwners.insert(id)} else {musicOwners.remove(id)}}
    var musicOwner:UUID? {musicOwners.count==1 ? musicOwners.first:nil}
    var musicOwnerCount:Int {musicOwners.count}
}
struct WindowGlanceTimelineMount:ViewModifier {
    let enabled:Bool
    let glance:Bool
    @State private var id=UUID()
    func body(content:Content)->some View {
        content.onAppear {
            let args=ProcessInfo.processInfo.arguments
            if enabled,args.contains("--preview-window-glance") || args.contains("--preview-route-ticket") ||
                args.contains("--completion-task-token") || args.contains("--preview-coastal-window") ||
                args.contains("--preview-snow-train-window") || args.contains("--preview-rain-pane") || args.contains("--preview-pause-cabin") ||
                args.contains("--cabin-tone-token") {
                WindowGlanceNativeSmoke.shared.appearTimeline(id:id,glance:glance)
            }
        }.onChange(of:glance) {_,value in
            let args=ProcessInfo.processInfo.arguments
            if enabled,args.contains("--preview-window-glance") || args.contains("--preview-route-ticket") ||
                args.contains("--completion-task-token") || args.contains("--preview-coastal-window") ||
                args.contains("--preview-snow-train-window") || args.contains("--preview-rain-pane") || args.contains("--preview-pause-cabin") ||
                args.contains("--cabin-tone-token") {
                WindowGlanceNativeSmoke.shared.updateTimeline(id:id,glance:value)
            }
        }.onDisappear {WindowGlanceNativeSmoke.shared.disappearTimeline(id:id)}
    }
}
struct MusicBarPrivacyEvidenceMount:ViewModifier {
    let enabled:Bool
    let privateSummary:Bool
    @State private var id=UUID()
    func body(content:Content)->some View {
        content.onAppear {
            if enabled,ProcessInfo.processInfo.arguments.contains("--preview-window-glance") {
                WindowGlanceNativeSmoke.shared.musicPrivacy(id:id,privateSummary:privateSummary,visible:true)
            }
        }.onDisappear {
            WindowGlanceNativeSmoke.shared.musicPrivacy(id:id,privateSummary:privateSummary,visible:false)
        }
    }
}
struct WindowGlanceMusicOwnerMount:ViewModifier {
    @State private var id=UUID()
    func body(content:Content)->some View {
        content.onAppear {
            let args=ProcessInfo.processInfo.arguments
            if args.contains("--preview-window-glance") || args.contains("--preview-route-ticket") ||
                args.contains("--completion-task-token") || args.contains("--preview-coastal-window") ||
                args.contains("--preview-snow-train-window") || args.contains("--preview-rain-pane") || args.contains("--preview-pause-cabin") ||
                args.contains("--immersive-pad-plan-proof-token") || args.contains("--cabin-tone-token") ||
                args.contains("--ticket-token") {
                WindowGlanceNativeSmoke.shared.music(id:id,visible:true)
            }
        }.onDisappear {WindowGlanceNativeSmoke.shared.music(id:id,visible:false)}
    }
}
/// The actual native gallery action; a test cannot write the lamp state
/// directly or replace it with a diagnostic-only Canvas.
@MainActor final class CabinReadingLampNativeSmoke {
    static let shared=CabinReadingLampNativeSmoke()
    private struct Mount {
        let on:Bool
        weak var view:UIView?
        let action:@MainActor (Bool)->Void
    }
    private var mounts:[UUID:Mount]=[:]
    func observe(id:UUID,on:Bool,view:UIView?,action:@escaping @MainActor (Bool)->Void) {
        if let view {mounts[id]=Mount(on:on,view:view,action:action)} else {mounts[id]=nil}
    }
    func reveal(on:Bool)->Bool {
        guard mounts.count==1,let item=mounts.values.first,item.on==on,let view=item.view else {return false}
        return NativeSmokeScrollVisibility.reveal(view) && NativeSmokeScrollVisibility.visible(view)
    }
    func ready(on:Bool)->Bool {
        guard mounts.count==1,let item=mounts.values.first,item.on==on,let view=item.view else {return false}
        return NativeSmokeScrollVisibility.visible(view)
    }
    var absent:Bool {mounts.isEmpty}
    func choose(on:Bool)->Bool {
        guard ready(on:on),let action=mounts.values.first?.action else {return false}
        action(on);return true
    }
}
/// The production glass control must really be mounted in its native
/// foreground gallery; no fixture-only setter or strong UIView owner.
@MainActor final class CabinRainGlassNativeSmoke {
    static let shared=CabinRainGlassNativeSmoke()
    private struct Mount {
        let on:Bool
        weak var view:UIView?
        let action:@MainActor (Bool)->Bool
    }
    private var mounts:[UUID:Mount]=[:]
    func observe(id:UUID,on:Bool,view:UIView?,action:@escaping @MainActor (Bool)->Bool) {
        if let view {mounts[id]=Mount(on:on,view:view,action:action)}
        else {mounts[id]=nil}
    }
    var absent:Bool {mounts.isEmpty}
    func reveal(on:Bool)->Bool {
        guard mounts.count==1,let entry=mounts.values.first,entry.on==on,let view=entry.view else {return false}
        return NativeSmokeScrollVisibility.reveal(view) && NativeSmokeScrollVisibility.visible(view)
    }
    func ready(on:Bool)->Bool {
        guard mounts.count==1,let entry=mounts.values.first,entry.on==on,let view=entry.view else {return false}
        return NativeSmokeScrollVisibility.visible(view)
    }
    func choose(on:Bool)->Bool {
        guard ready(on:on),let entry=mounts.values.first else {return false}
        return entry.action(on)
    }
}
@MainActor final class DestinationOnlyNativeSmoke {
    static let shared=DestinationOnlyNativeSmoke()
    private struct Entry {
        weak var view:UIView?
        let action:@MainActor ()->Bool
    }
    private var actions:[UUID:Entry]=[:]
    func observe(id:UUID,view:UIView?,action:@escaping @MainActor ()->Bool) {
        if let view {actions[id]=Entry(view:view,action:action)} else {actions[id]=nil}
    }
    var ready:Bool {
        guard actions.count==1,let view=actions.values.first?.view else {return false}
        return NativeSmokeScrollVisibility.visible(view)
    }
    func reveal()->Bool {
        guard actions.count==1,let view=actions.values.first?.view else {return false}
        return NativeSmokeScrollVisibility.reveal(view)
    }
    var diagnostic:String {
        "entries=\(actions.count) "+NativeSmokeScrollVisibility.describe(actions.values.first?.view)
    }
    var absent:Bool {actions.isEmpty}
    func choose()->Bool {guard ready,let action=actions.values.first?.action else {return false};return action()}
}
/// Actual native controls in the normal paused dock and the away toolbar.
@MainActor final class SeatAwayNativeSmoke {
    static let shared=SeatAwayNativeSmoke()
    enum Kind:Equatable {case enter,restore}
    private struct Entry {
        weak var view:UIView?
        let kind:Kind
        let action:@MainActor ()->Bool
    }
    private var entries:[UUID:Entry]=[:]
    func observe(id:UUID,view:UIView?,kind:Kind = .enter,action:@escaping @MainActor ()->Bool) {
        if let view {entries[id]=Entry(view:view,kind:kind,action:action)}
        else {entries[id]=nil}
    }
    private func live(_ kind:Kind)->[Entry] {
        entries.values.filter {entry in
            guard entry.kind==kind,let view=entry.view,let window=view.window,
                  window.windowScene?.activationState == .foregroundActive,
                  view.bounds.width>=44,view.bounds.height>=44 else {return false}
            return window.bounds.insetBy(dx:-1,dy:-1).contains(view.convert(view.bounds,to:window))
        }
    }
    func ready(_ kind:Kind)->Bool {live(kind).count==1}
    func choose(_ kind:Kind)->Bool {
        let matches=live(kind)
        guard matches.count==1,let action=matches.first?.action else {return false}
        return action()
    }
}
enum WindowGlanceFrameArea:Equatable {
    case ticket,clock,goal,station,restore,safeControl,exit,seatStatus
    case snowHeader,snowMusic,snowReadout,snowDock,snowClock,snowGoal,snowScene,snowPlan,snowQuiet,snowChrome
}
struct WindowGlanceFrame:Equatable {
    let area:WindowGlanceFrameArea
    let rect:CGRect
    let value:String?
    let seconds:Int?
}
struct WindowGlanceFrames:PreferenceKey {
    static let defaultValue:[WindowGlanceFrame]=[]
    static func reduce(value:inout [WindowGlanceFrame],nextValue:()->[WindowGlanceFrame]) {value.append(contentsOf:nextValue())}
}
struct WindowGlanceFrameProbe:ViewModifier {
    let area:WindowGlanceFrameArea
    var enabled=true
    var value:String?=nil
    var seconds:Int?=nil
    func body(content:Content)->some View {
        content.background {
            if enabled,(ProcessInfo.processInfo.arguments.contains("--preview-window-glance") ||
                ProcessInfo.processInfo.arguments.contains("--preview-coastal-window") ||
                ProcessInfo.processInfo.arguments.contains("--preview-snow-train-window")) {
                GeometryReader {geometry in
                    Color.clear.preference(key:WindowGlanceFrames.self,value:[
                        WindowGlanceFrame(area:area,rect:geometry.frame(in:.global),value:value,seconds:seconds)])
                }.allowsHitTesting(false).accessibilityHidden(true)
            }
        }
    }
}
private enum PlanCaptureArea:Equatable {case panel,stage,music}
private struct PlanCaptureFrame:Equatable {
    let area:PlanCaptureArea
    let rect:CGRect
    let filter:TaskFilter?
    let completed:Set<UUID>
}
private struct PlanCaptureFrames:PreferenceKey {
    static let defaultValue:[PlanCaptureFrame]=[]
    static func reduce(value:inout [PlanCaptureFrame],nextValue:()->[PlanCaptureFrame]) {value.append(contentsOf:nextValue())}
}
private struct PlanCaptureProbe:ViewModifier {
    let area:PlanCaptureArea
    var filter:TaskFilter?=nil
    var completed:Set<UUID>=[]
    func body(content:Content)->some View {
        content.background {
            if ProcessInfo.processInfo.arguments.contains("--immersive-plan-resize-token") ||
                ProcessInfo.processInfo.arguments.contains("--immersive-pad-plan-proof-token") ||
                ProcessInfo.processInfo.arguments.contains("--preview-window-glance") ||
                ProcessInfo.processInfo.arguments.contains("--preview-coastal-window") {
                GeometryReader {geometry in
                    Color.clear.preference(key:PlanCaptureFrames.self,value:[
                        PlanCaptureFrame(area:area,rect:geometry.frame(in:.global),filter:filter,completed:completed)
                    ])
                }.allowsHitTesting(false).accessibilityHidden(true)
            }
        }
    }
}
#endif

/// The real owning window changes independently of a captured SwiftUI
/// environment value during rotation. Weak references never retain a cover.
@MainActor private final class ImmersiveActionWindow {
    private weak var owner:UIView?
    private(set) weak var window:UIWindow?
    var foreground:Bool {
        guard let owner,let window,owner.window===window else {return false}
        return UIApplication.shared.applicationState == .active &&
            window.windowScene?.activationState == .foregroundActive
    }
    /// The exact current native cover, rather than another mounted view
    /// in the same key window after the previous cover has left.
    struct CoverOwner:Equatable {
        let view:ObjectIdentifier
        let cover:ObjectIdentifier
        let lease:UUID
    }
    private var completionLease=UUID()
    func owns(_ candidate:UIView)->Bool {owner===candidate && candidate.window===window}
    func revokeCompletionOwner() {completionLease=UUID()}
    func currentCoverOwner(requiresStable:Bool=false)->CoverOwner? {
        guard foreground,let owner,let window,window.isKeyWindow,!window.isHidden,
              let cover=window.rootViewController?.presentedViewController,
              let coverView=cover.viewIfLoaded,coverView.window===window,owner.isDescendant(of:coverView),
              !cover.isBeingDismissed,
              !requiresStable || (!cover.isBeingPresented && cover.presentedViewController==nil &&
                                    cover.transitionCoordinator==nil) else {return nil}
        return CoverOwner(view:ObjectIdentifier(owner),cover:ObjectIdentifier(cover),lease:completionLease)
    }
    func observe(_ view:UIView) {
        if owner !== view || window !== view.window {revokeCompletionOwner()}
        owner=view;window=view.window
    }
    func remove(_ view:UIView) {
        if owner===view {revokeCompletionOwner();owner=nil;window=nil}
    }
}
@MainActor private struct ImmersiveActionWindowProbe:UIViewRepresentable {
    let owner:ImmersiveActionWindow
    let onStableOwner:(ImmersiveActionWindow.CoverOwner?)->Void
    final class Probe:UIView {
        weak var owner:ImmersiveActionWindow?
        var onStableOwner:((ImmersiveActionWindow.CoverOwner?)->Void)?
        private var awaitingTransition=false
        // Native mounting can precede the end of a UIKit cover transition.
        // Report readiness once the real owner is stable, on the next main
        // queue turn so SwiftUI is never mutated from updateUIView.
        func refreshStableOwner() {
            guard window != nil,!awaitingTransition else {return}
            awaitingTransition=true
            DispatchQueue.main.async { [weak self] in
                guard let self else {return}
                self.awaitingTransition=false
                guard let window=self.window,let owner=self.owner,owner.window===window,owner.owns(self) else {return}
                if let stable=owner.currentCoverOwner(requiresStable:true),stable.view==ObjectIdentifier(self) {
                    self.onStableOwner?(stable)
                } else if let cover=window.rootViewController?.presentedViewController,
                          let coverView=cover.viewIfLoaded,self.isDescendant(of:coverView),
                          let coordinator=cover.transitionCoordinator {
                    // A previously stable cover can become temporarily
                    // unavailable without acquiring a different lease.
                    // Publish actual instability so the same stable owner
                    // can restore a previously absent user action.
                    self.onStableOwner?(nil)
                    self.awaitingTransition=true
                    if !coordinator.animate(alongsideTransition:nil,completion:{ [weak self] _ in
                        DispatchQueue.main.async {
                            guard let self else {return}
                            self.awaitingTransition=false
                            guard let window=self.window,let owner=self.owner,owner.window===window,
                                  let stable=owner.currentCoverOwner(requiresStable:true),stable.view==ObjectIdentifier(self) else {return}
                            self.onStableOwner?(stable)
                        }
                    }) {self.awaitingTransition=false}
                } else {
                    self.onStableOwner?(nil)
                }
            }
        }
        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil {owner?.observe(self);refreshStableOwner()} else {owner?.remove(self)}
        }
    }
    func makeUIView(context:Context)->Probe {
        let view=Probe();view.owner=owner;view.onStableOwner=onStableOwner
        view.isUserInteractionEnabled=false;view.backgroundColor = .clear
        return view
    }
    func updateUIView(_ uiView:Probe,context:Context) {
        uiView.owner=owner;uiView.onStableOwner=onStableOwner
        if uiView.window != nil {owner.observe(uiView);uiView.refreshStableOwner()}
    }
    static func dismantleUIView(_ uiView:Probe,coordinator:()) {uiView.owner?.remove(uiView)}
}

/// A responsive, distraction-free timer. Online video remains an interactive official player;
/// controls never cover its playback chrome. Native and local backgrounds stay edge-to-edge.
struct ImmersiveView: View {
    @Bindable var store: StudyStore
    @Bindable var sound: AmbientSound
    let presets:ScenePresetStore
    // Explicit owner is the actual parent full-screen presentation binding.
    @Binding var coverIsPresented:Bool
    let onPrepareSleep:(FocusArrivalSnapshot)->Void
    let onPrepareDestination:(FocusDestinationNavigationIntent)->Void
    var availableArrivalRestChoices:(@MainActor ()->[ArrivalRestRequest])?=nil
    var onPrepareArrivalRest:(@MainActor (ArrivalRestRequest)->Void)?=nil
    var availablePausedStudyRest:(@MainActor ()->PausedStudyRestRequest?)?=nil
    var onPreparePausedStudyRest:(@MainActor (PausedStudyRestRequest,ObjectIdentifier)->Bool)?=nil
    @State private var presetLibrary=false
    // Stable owner for the new task draft, independent of the plan's
    // responsive row/panel and the current focus or audio session.
    @State private var quickTaskDraft:ImmersiveQuickTaskDraft?
    @State private var actionWindow=ImmersiveActionWindow()
    // The native probe's publication invalidates the SwiftUI offer when a
    // real cover becomes stable. It is not another authority on the lease:
    // a previous publication can lag the currently attached UIKit owner.
    @State private var pausedRestStableOwner:ImmersiveActionWindow.CoverOwner?
    @State private var arrivalTaskOwnerRefresh=UUID()
    @AppStorage("workspace.mode") private var quickTaskWorkspaceKey=FocusWorkspaceMode.focus.rawValue
    // This previously lived inside the responsive dock. A rotation, plan
    // reflow or keyboard resize must not replace an in-progress draft.
    @State private var continuationRequest:FocusSession?
    @State private var remainingRouteRequest:RouteRemainingRequest?
    @State private var arrivalTicketRequest:FocusArrivalTicketRequest?
    // Fixed device idiom, never a changing orientation/size class. The
    // native phone full-screen editor supports true rotation; iPad keeps
    // the existing medium/large sheet for a short note.
    private var continuationUsesFullScreen:Bool {UIDevice.current.userInterfaceIdiom == .phone}
    @AppStorage("scene.v1") private var sceneKey = AmbientScene.rain.rawValue
    @AppStorage("rain.useVideo") private var useRainVideo = false
    @AppStorage("rain.videoFilename") private var rainVideoFilename = ""
    private var scene: AmbientScene { AmbientScene(rawValue: sceneKey) ?? .rain }
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicType
    @AppStorage("focus.quietWindow") private var quiet=false
    @AppStorage("focus.stillScene") private var still=false
    @AppStorage("appearance.trainJourney") private var trainJourney=true
    @AppStorage("appearance.trainSeatPerspective") private var seatPerspectiveKey=TrainSeatPerspective.rightSeat.rawValue
    @AppStorage("appearance.immersiveDial") private var dialStyleKey=ImmersiveDialStyle.journey.rawValue
    private var dialStyle:ImmersiveDialStyle {ImmersiveDialStyle(rawValue:dialStyleKey) ?? .journey}
    @AppStorage("rain.useBilibili") private var useBilibili = false
    @AppStorage("rain.bilibiliURL") private var bilibiliURL = ""
    @AppStorage("rain.bundledVideo") private var bundledVideo=true
    @AppStorage("appearance.hdScenes") private var hdScenes=true
    @AppStorage("appearance.photoScenes") private var photoScenes=true
    @AppStorage("appearance.liveSceneVideos") private var liveSceneVideos=true
    @AppStorage("appearance.cinematicMotion") private var cinematicMotion=true
    @AppStorage("appearance.economyRendering") private var economyMotion=false
    @State private var lowPowerMotion=ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var revealed=false
    #if DEBUG
    @State private var showcaseStarted=false
    #endif
    private var elaborateMotion:Bool { !quiet && MotionPolicy.allowsElaborate(enabled:cinematicMotion,reduceMotion:reduceMotion,economy:economyMotion,lowPower:lowPowerMotion) }
    @State private var showChrome = true
    // Only this live cover owns the user's deliberate alternate layout.
    // Original pure/plan/filter/scene preferences are never written.
    @State private var cabinReadout:FocusCabinReadoutChoice?
    // Exact, nonpersisted owner/receipt and a revocable rendered action.
    // It does not inherit the normal glance lease across a terminal.
    private struct ArrivalWindowLease:Equatable {
        let moment:FocusArrivalWindowMoment
        let window:ObjectIdentifier
        let cover:ObjectIdentifier
        let plan:ImmersivePlanPresentation
        let wide:Bool
        let details:Bool
    }
    @State private var arrivalWindowLease:ArrivalWindowLease?
    @State private var arrivalWindowGeneration=UUID()
    private var arrivalWindowCandidate:ArrivalWindowLease? {
        let defaults=UserDefaults.standard
        guard (FocusWorkspaceMode(rawValue:defaults.string(forKey:"workspace.mode") ?? "") ?? .focus) == .focus,
              !defaults.bool(forKey:"focus.quietWindow"),
              (AmbientScene(rawValue:defaults.string(forKey:"scene.v1") ?? AmbientScene.rain.rawValue) ?? .rain) == .rain,
              showChrome,cabinReadout==nil,let owner=routeGlanceOwner,
              let window=actionWindow.window,window.bounds.width>=390,window.bounds.height>=800,
              let cover=window.rootViewController?.presentedViewController,
              cover.presentedViewController==nil,cover.transitionCoordinator==nil,
              !presetLibrary,!showSceneGallery,continuationRequest==nil,quickTaskDraft==nil,
              remainingRouteRequest==nil,arrivalTicketRequest==nil,
              let receipt=store.arrivalSnapshot,
              let moment=FocusArrivalWindowMoment(receipt:receipt,session:store.session) else {return nil}
        return ArrivalWindowLease(moment:moment,window:owner.0,cover:owner.1,
                                  plan:planPresentation,wide:widePlanVisible,details:soundDetails)
    }
    private var arrivalWindowActive:Bool {
        guard let lease=arrivalWindowLease else {return false}
        return arrivalWindowCandidate==lease
    }
    @discardableResult private func openArrivalWindow(_ lease:ArrivalWindowLease,generation:UUID)->Bool {
        guard arrivalWindowLease==nil,arrivalWindowGeneration==generation,
              arrivalWindowCandidate==lease else {return false}
        arrivalWindowGeneration=UUID();arrivalWindowLease=lease
        return true
    }
    private func invalidateArrivalWindow() {
        arrivalWindowGeneration=UUID();arrivalWindowLease=nil
    }
    @discardableResult private func closeArrivalWindow(_ lease:ArrivalWindowLease,generation:UUID)->Bool {
        guard arrivalWindowGeneration==generation,arrivalWindowLease==lease,arrivalWindowActive else {return false}
        invalidateArrivalWindow();return true
    }
    private var arrivalWindowEntry:(@MainActor ()->Bool)? {
        guard arrivalWindowLease==nil,let candidate=arrivalWindowCandidate else {return nil}
        let generation=arrivalWindowGeneration
        return {openArrivalWindow(candidate,generation:generation)}
    }
    // Exact ephemeral receipt of this presentation's own accepted ordinary
    // Pause. A different session, owner or visual state cannot rearm it.
    @State private var pausedCabinSession:FocusSession?
    private var pauseCabinOwner:Bool {
        coverIsPresented && visibleChrome && cabinReadout==nil && actionWindow.foreground &&
            actionWindow.window?.isKeyWindow==true && actionWindow.window?.isHidden==false &&
            scenePhase == .active && quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue &&
            !presetLibrary && !showSceneGallery && continuationRequest==nil && quickTaskDraft==nil &&
            remainingRouteRequest==nil && arrivalTicketRequest==nil && !readingLampActive &&
            TrainJourneyPolicy.framesOfflineRain(enabled:trainJourney,quiet:quiet,sceneKey:sceneKey,
                                                localVideo:useRainVideo,onlineVideo:useBilibili)
    }
    private var pausedCabinReflection:Bool {
        TrainPauseReflectionPolicy.visible(paused:pausedCabinSession,current:store.session,owner:pauseCabinOwner)
    }
    // Only this current, explicitly entered, normal rain clock-glance
    // may keep a naturally finished intermediate station compact.
    private struct RouteGlanceLease:Equatable {
        let running:FocusSession
        let window:ObjectIdentifier
        let cover:ObjectIdentifier
    }
    @State private var routeGlanceLease:RouteGlanceLease?
    private var routeGlanceOwner: (ObjectIdentifier,ObjectIdentifier)? {
        guard coverIsPresented,actionWindow.foreground,
              quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue,!quiet,!still,
              !dynamicType.isAccessibilitySize,
              TrainJourneyPolicy.framesOfflineRain(enabled:trainJourney,quiet:quiet,sceneKey:sceneKey,
                  localVideo:useRainVideo,onlineVideo:useBilibili),
              let window=actionWindow.window,window.isKeyWindow,!window.isHidden,
              window.windowScene?.activationState == .foregroundActive,
              window.windowScene?.effectiveGeometry.interfaceOrientation.isPortrait==true,
              window.bounds.width>=320,window.bounds.height>=640,
              UIApplication.shared.applicationState == .active,
              let cover=window.rootViewController?.presentedViewController,
              cover.viewIfLoaded?.window===window,!cover.isBeingDismissed,!cover.isBeingPresented else {return nil}
        return (ObjectIdentifier(window),ObjectIdentifier(cover))
    }
    private func armRouteGlance(_ session:FocusSession) {
        guard let owner=routeGlanceOwner,session.isRunning,session.mode == .countdown,
              let route=session.activeRoute,route.isValid,!route.isLast else {
            routeGlanceLease=nil;return
        }
        routeGlanceLease=RouteGlanceLease(running:session,window:owner.0,cover:owner.1)
    }
    private var routeGlanceWaiting:FocusGlanceRouteWaiting? {
        guard windowGlanceRequested,let lease=routeGlanceLease,let owner=routeGlanceOwner,
              owner.0==lease.window,owner.1==lease.cover,
              !presetLibrary,!showSceneGallery,continuationRequest==nil,quickTaskDraft==nil,
              remainingRouteRequest==nil,arrivalTicketRequest==nil,
              actionWindow.window?.rootViewController?.presentedViewController?.presentedViewController==nil else {return nil}
        return FocusGlanceRouteWaiting(before:lease.running,current:store.session,
            arrival:store.arrivalSnapshot,at:.now)
    }
    @discardableResult private func continueRouteGlance(_ displayed:FocusGlanceRouteWaiting)->Bool {
        guard routeGlanceWaiting==displayed,store.performPrimaryControl(displayed.primary) else {return false}
        armRouteGlance(store.session)
        return true
    }

    private var windowGlanceRequested:Bool {cabinReadout == .clock}
    private var destinationOnlyRequested:Bool {
        if case .destination? = cabinReadout {return true}
        return false
    }
    private var seatAwayRequested:Bool {
        if case .away? = cabinReadout {return true}
        return false
    }
    @State private var readingLampRequested=false
    @State private var rainGlassRequested=false
    @State private var coastalWindowRequested=false
    private var coastalWindowAvailable:Bool {
        coverIsPresented && quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue &&
            scenePhase != .background && !seatAwayRequested &&
            TrainJourneyPolicy.allowsCoastalWindow(enabled:trainJourney,quiet:quiet,still:still,
                sceneKey:sceneKey,localVideo:useRainVideo,onlineVideo:useBilibili)
    }
    private var coastalWindowActive:Bool {coastalWindowRequested && coastalWindowAvailable}
    @State private var rainPaneRequested=false
    @State private var rainPaneGeneration=UUID()
    private var rainPaneAvailable:Bool {
        coverIsPresented && quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue &&
            scenePhase != .background && !seatAwayRequested &&
            TrainJourneyPolicy.allowsRainPane(enabled:trainJourney,quiet:quiet,still:still,sceneKey:sceneKey,
                photos:photoScenes,videos:liveSceneVideos,localVideo:useRainVideo,onlineVideo:useBilibili)
    }
    private var rainPaneActive:Bool {rainPaneRequested && rainPaneAvailable}
    private func invalidateRainPane() {rainPaneRequested=false;rainPaneGeneration=UUID()}
    @State private var snowWindowRequested=false
    private var snowWindowAvailable:Bool {
        coverIsPresented && quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue &&
            scenePhase != .background && !seatAwayRequested && photoScenes &&
            TrainJourneyPolicy.allowsSnowWindow(enabled:trainJourney,quiet:quiet,still:still,
                sceneKey:sceneKey,localVideo:useRainVideo,onlineVideo:useBilibili)
    }
    private var snowWindowActive:Bool {snowWindowRequested && snowWindowAvailable}
    private var rainGlassAvailable:Bool {
        coverIsPresented && quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue &&
            scenePhase != .background &&
            TrainRainGlassPolicy.eligible(train:trainJourney,quiet:quiet,sceneKey:sceneKey,
                                         localVideo:useRainVideo,onlineVideo:useBilibili)
    }
    private var rainGlassActive:Bool {rainGlassRequested && rainGlassAvailable}
    private var readingLampAvailable:Bool {
        coverIsPresented && quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue &&
            scenePhase != .background &&
            TrainReadingLampPolicy.eligible(train:trainJourney,quiet:quiet,sceneKey:sceneKey,
                                           localVideo:useRainVideo,onlineVideo:useBilibili)
    }
    private var readingLampActive:Bool {readingLampRequested && readingLampAvailable}
    private var rainGlanceAvailable:Bool {
        FocusWindowGlancePolicy.eligible(session:store.session,at:.now,train:trainJourney,quiet:quiet,
            sceneKey:sceneKey,localVideo:useRainVideo,onlineVideo:useBilibili,accessibility:dynamicType.isAccessibilitySize)
    }
    private var coastalGlanceAvailable:Bool {
        guard coastalWindowActive,coverIsPresented,actionWindow.foreground,scenePhase == .active,
              let window=actionWindow.window,window.isKeyWindow,!window.isHidden,
              window.windowScene?.effectiveGeometry.interfaceOrientation.isPortrait==true else {return false}
        return FocusWindowGlancePolicy.coastalEligible(session:store.session,at:.now,selected:coastalWindowActive,
            train:trainJourney,quiet:quiet,still:still,sceneKey:sceneKey,
            localVideo:useRainVideo,onlineVideo:useBilibili,accessibility:dynamicType.isAccessibilitySize,
            width:Double(window.bounds.width),height:Double(window.bounds.height))
    }
    private var windowGlanceAvailable:Bool {rainGlanceAvailable || coastalGlanceAvailable}
    private var windowGlanceActive:Bool {windowGlanceRequested && (windowGlanceAvailable || routeGlanceWaiting != nil)}
    private var destinationOnlyAvailable:Bool {
        FocusDestinationOnlyPolicy.eligible(session:store.session,at:.now,
            glanceEligible:rainGlanceAvailable,
            owner:coverIsPresented && showChrome && actionWindow.foreground && scenePhase != .background &&
                actionWindow.window?.isKeyWindow==true && actionWindow.window?.isHidden==false &&
                quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue && !presetLibrary &&
                continuationRequest==nil && quickTaskDraft==nil && remainingRouteRequest==nil)
    }
    private var destinationOnlyActive:Bool {
        guard case .destination(let displayed)?=cabinReadout else {return false}
        return destinationOnlyAvailable && store.session==displayed && !showSceneGallery
    }
    private var seatAwayAvailable:Bool {
        FocusSeatAwayPolicy.eligible(session:store.session,at:.now,glanceEligible:rainGlanceAvailable,
            owner:coverIsPresented && actionWindow.foreground && actionWindow.window?.isKeyWindow==true &&
                actionWindow.window?.isHidden==false && scenePhase != .background &&
                quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue &&
                !presetLibrary && !showSceneGallery && continuationRequest==nil && quickTaskDraft==nil &&
                remainingRouteRequest==nil)
    }
    private var seatAwayActive:Bool {
        guard case .away(let displayed)?=cabinReadout else {return false}
        return seatAwayAvailable && store.session==displayed
    }
    private var cabinTicketActive:Bool {windowGlanceActive || destinationOnlyActive || seatAwayActive || arrivalWindowActive}
    private var visibleChrome:Bool {showChrome && !cabinTicketActive}
    #if DEBUG && targetEnvironment(simulator)
    @State private var pureFocusMounted:FocusPureControlIntent.Action?
    // ViewThatFits measures/replaces more than one real dock candidate.
    // A different candidate's disappearance must not erase the live one.
    @State private var previewFocusDockIDs=Set<UUID>()
    private var previewFocusDockMounted:Bool {!previewFocusDockIDs.isEmpty}
    @State private var previewToolbarStress=false
    private struct ContinuationPlanBaseline:Equatable {
        let chrome:Bool
        let plan:ImmersivePlanPresentation
        let widePreference:Bool
        let soundDetails:Bool
    }
    private var continuationPlanBaseline:ContinuationPlanBaseline {
        ContinuationPlanBaseline(chrome:showChrome,plan:planPresentation,
                                 widePreference:widePlanVisible,soundDetails:soundDetails)
    }
    @State private var previewContinuationPlanBaseline:ContinuationPlanBaseline?
    @State private var previewContinuationEditorVerified=false
    @State private var previewPlanFrames:[PlanCaptureFrame]=[]
    @State private var previewPlanViewport:CGRect = .zero
    @State private var previewGlanceFrames:[WindowGlanceFrame]=[]
    @State private var previewQuickTaskAction:ImmersiveQuickTaskSmokeAction?
    #endif
    @State private var showSceneGallery=false
    @AppStorage("appearance.immersivePlan") private var widePlanVisible=false
    @State private var soundDetails=false
    @State private var planPresentation=ImmersivePlanPresentation()
    #if DEBUG
    @State private var galleryPreviewStarted=false
    @State private var planPreviewStarted=false
    #endif

    private var online: BilibiliVideoReference? {
        guard BackgroundRenderBudget.sceneMode(quiet:quiet,still:still) == .dynamic,useBilibili, scene == .rain else { return nil }
        return BilibiliVideoReference(bilibiliURL)
    }

    private func snowCabinSideBands(_ geometry:GeometryProxy,planVisible:Bool,short:Bool)->TrainJourneyPolicy.SnowCabinSideBands? {
        // This is only a composition of the existing normal controls,
        // never a new mode or a change to the selected window/source.
        guard snowWindowActive,visibleChrome,!planVisible,!soundDetails,!sound.isAwaitingResume,
              coverIsPresented,actionWindow.foreground,scenePhase != .background,
              actionWindow.window?.isKeyWindow==true,actionWindow.window?.isHidden==false,
              actionWindow.window?.windowScene?.effectiveGeometry.interfaceOrientation.isLandscape==true,
              ([DynamicTypeSize.xSmall,.small,.medium,.large]).contains(dynamicType),
              store.session.activeRoute==nil,store.session.isRunning,store.session.isStudyPhase,
              store.session.mode != .stopwatch,let deadline=store.session.deadline,deadline>Date.now else {return nil}
        let insets=geometry.safeAreaInsets
        return TrainJourneyPolicy.snowCabinSideBands(
            width:Double(geometry.size.width+insets.leading+insets.trailing),
            height:Double(geometry.size.height+insets.top+insets.bottom),
            leading:Double(insets.leading),trailing:Double(insets.trailing),
            top:Double(insets.top),bottom:Double(insets.bottom),horizontalPadding:short ? 12:18)
    }

    private func studyDeskCabinLayout(_ geometry:GeometryProxy,planVisible:Bool)->TrainStudyDeskPolicy.CabinLayout? {
        guard TrainSeatPerspective(stored:seatPerspectiveKey) == .studyDesk,
              scene == .rain,trainJourney,photoScenes,hdScenes,!useRainVideo,!useBilibili,
              !quiet,!still,!planVisible,!soundDetails,!sound.isAwaitingResume,!cabinTicketActive,
              visibleChrome,coverIsPresented,actionWindow.foreground,scenePhase != .background,
              actionWindow.window?.windowScene?.effectiveGeometry.interfaceOrientation.isPortrait==true,
              [DynamicTypeSize.xSmall,.small,.medium,.large].contains(dynamicType),
              store.session.mode == .countdown,store.session.isRunning,store.session.isStudyPhase,
              let deadline=store.session.deadline,deadline>Date.now else {return nil}
        let route=store.session.activeRoute
        if let route,(!route.isValid || route.current?.isStop != false ||
            !FocusRouteRemainingSnapshot.canOpen(session:store.session,at:.now)) {return nil}
        let i=geometry.safeAreaInsets
        return TrainStudyDeskPolicy.cabin(width:Double(geometry.size.width+i.leading+i.trailing),
            height:Double(geometry.size.height+i.top+i.bottom),top:Double(i.top),bottom:Double(i.bottom),
            leading:Double(i.leading),trailing:Double(i.trailing),route:route != nil)
    }

    var body: some View {
        GeometryReader { geometry in
            let size=geometry.size
            let landscape=size.width>size.height*1.15
            let wide=size.width>=700
            let short=size.height<510
            let planVisible=planPresentation.visible(chrome:visibleChrome,wide:wide,widePreference:widePlanVisible)
            let snowBands=snowCabinSideBands(geometry,planVisible:planVisible,short:short)
            let deskCabin=studyDeskCabinLayout(geometry,planVisible:planVisible)
            ZStack {
                if seatAwayActive {
                    // Actual pause presentation removes the entire window
                    // media subtree, not a black veil over the decoder.
                    Color.black.ignoresSafeArea().transition(.identity).accessibilityHidden(true)
                } else {
                    FocusJourneyBackdrop(scene:scene,quiet:quiet,immersiveSurface:true,still:still,
                                         readingLamp:readingLampActive,rainGlass:rainGlassActive,coastalWindow:coastalWindowActive,
                                         rainPane:rainPaneActive,snowWindow:snowWindowActive,pauseReflection:pausedCabinReflection,
                                         studyDeskCabin:deskCabin)
                        .transition(.identity)
                    if !quiet { WindowlineSceneScrim(sleeping:false) }
                }
                VStack(spacing:short ? 5:10) {
                    header(wide:wide)
                        .modifier(PanelReveal(visible:revealed,order:0,elaborate:elaborateMotion))
                        .frame(width:snowBands.map {CGFloat($0.left)})
                        #if DEBUG && targetEnvironment(simulator)
                        .modifier(WindowGlanceFrameProbe(area:.snowHeader,enabled:snowBands != nil))
                        #endif
                        .frame(maxWidth:.infinity,alignment:snowBands == nil ? .center:.leading)
                    if let snowBands {
                        snowCabinContent(snowBands)
                    } else if let deskCabin {
                        studyDeskCabinContent(deskCabin)
                    } else if planVisible && (wide || landscape) {
                        HStack(spacing:12) {
                            immersiveContent(planVisible:planVisible)
                            planPanel(compact:short)
                                .frame(width:wide ? min(310,size.width*0.30):min(248,size.width*0.38))
                                .frame(maxHeight:min(480,size.height*0.64))
                        }.frame(maxHeight:.infinity)
                    } else if planVisible {
                        VStack(spacing:8) {
                            immersiveContent(planVisible:planVisible)
                            planPanel(compact:true).frame(height:min(242,max(142,size.height*0.30)))
                        }.frame(maxHeight:.infinity)
                    } else {
                        immersiveContent(planVisible:planVisible)
                    }
                    NowPlayingBar(immersive:true,quiet:quiet || seatAwayActive,summaryOnly:!visibleChrome,
                                  privateSummary:seatAwayActive)
                        .frame(maxWidth:500)
                        #if DEBUG && targetEnvironment(simulator)
                        .modifier(PlanCaptureProbe(area:.music))
                        .modifier(WindowGlanceMusicOwnerMount())
                        .background {
                            if StopoverLoungeNativeSmoke.requested,store.session.activeRoute?.current?.isStop==true {
                                stopoverLoungeProbe(.music)
                            }
                        }
                        .background {
                            if deskCabin != nil,StudyDeskPerspectiveNativeSmoke.requested {
                                NativeControlMountProbe {id,view in
                                    StudyDeskPerspectiveNativeSmoke.shared.observe(.coverMusic,id:id,view:view,action:{false})
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        #endif
                        .frame(width:snowBands.map {CGFloat($0.right)})
                        #if DEBUG && targetEnvironment(simulator)
                        .modifier(WindowGlanceFrameProbe(area:.snowMusic,enabled:snowBands != nil))
                        #endif
                        .frame(maxWidth:.infinity,alignment:snowBands == nil ? .center:.trailing)
                }
                .padding(.horizontal,short ? 12:18)
                .padding(.vertical,short ? 4:11)
                .frame(maxWidth:1400,maxHeight:.infinity)
            }
            #if DEBUG && targetEnvironment(simulator)
            .onPreferenceChange(PlanCaptureFrames.self) {actual in
                if ProcessInfo.processInfo.arguments.contains("--immersive-plan-resize-token") ||
                ProcessInfo.processInfo.arguments.contains("--immersive-pad-plan-proof-token") ||
                    ProcessInfo.processInfo.arguments.contains("--preview-window-glance") ||
                    ProcessInfo.processInfo.arguments.contains("--preview-coastal-window") {previewPlanFrames=actual}
            }
            .onPreferenceChange(WindowGlanceFrames.self) {actual in
                if ProcessInfo.processInfo.arguments.contains("--preview-window-glance") ||
                    ProcessInfo.processInfo.arguments.contains("--preview-coastal-window") ||
                    ProcessInfo.processInfo.arguments.contains("--preview-snow-train-window") {previewGlanceFrames=actual}
            }
            .onChange(of:geometry.frame(in:.global),initial:true) {_,actual in
                if ProcessInfo.processInfo.arguments.contains("--immersive-plan-resize-token") ||
                ProcessInfo.processInfo.arguments.contains("--immersive-pad-plan-proof-token") ||
                    ProcessInfo.processInfo.arguments.contains("--preview-window-glance") ||
                    ProcessInfo.processInfo.arguments.contains("--preview-coastal-window") ||
                    ProcessInfo.processInfo.arguments.contains("--preview-snow-train-window") {previewPlanViewport=actual}
            }
            #endif
            .onChange(of:size,initial:true) {_,actual in
                guard actual.width>0,actual.height>0 else {return}
                if actual.width>=actual.height {routeGlanceLease=nil;invalidateArrivalWindow()}
                if arrivalWindowLease != nil,!arrivalWindowActive {invalidateArrivalWindow()}
                // GeometryReader observes the actual resize even if the
                // weak UIKit owner itself is not a SwiftUI observable.
                if coastalWindowActive && windowGlanceRequested &&
                    (actual.width>=actual.height || !coastalGlanceAvailable) {cabinReadout=nil}
                // First measured window adopts the previous wide preference
                // or the original compact closed default exactly once.
                if planPresentation.requested==nil {
                    planPresentation.initialize(wide:actual.width>=700,widePreference:widePlanVisible)
                }
            }
        }
        .background {
            ImmersiveActionWindowProbe(owner:actionWindow,onStableOwner:{owner in
                if pausedRestStableOwner != owner {pausedRestStableOwner=owner}
            }).frame(width:0,height:0)
                .allowsHitTesting(false).accessibilityHidden(true)
        }
        .statusBarHidden(true)
        // A changed real stage, scene, accessibility size or quiet mode
        // reveals the previous composition; it never silently re-enters.
        .onChange(of:windowGlanceAvailable || routeGlanceWaiting != nil) {_,available in
            if !available {cabinReadout=nil}
        }
        .onChange(of:windowGlanceRequested) {_,requested in
            if !requested {routeGlanceLease=nil}
        }
        .onChange(of:routeGlanceOwner != nil) {_,valid in
            if !valid {routeGlanceLease=nil}
        }
        .onChange(of:coastalWindowActive) {wasActive,isActive in
            if wasActive && !isActive && windowGlanceRequested {cabinReadout=nil}
        }
        .onChange(of:destinationOnlyActive) {_,active in
            if !active,destinationOnlyRequested {cabinReadout=nil}
        }
        .onChange(of:seatAwayActive) {_,active in
            if !active,seatAwayRequested {cabinReadout=nil}
        }
        .animation(nil,value:cabinReadout)
        .animation(nil,value:arrivalWindowLease)
        .onChange(of:arrivalWindowCandidate) {old,current in
            if old != current {invalidateArrivalWindow()}
        }
        .onChange(of:scenePhase) {_,value in
            if value != .active {invalidateArrivalWindow()}
        }
        .onDisappear {invalidateArrivalWindow()}
        .onDisappear {
            if destinationOnlyRequested || seatAwayRequested || (coastalWindowRequested && windowGlanceRequested) {cabinReadout=nil}
        }
        .onReceive(NotificationCenter.default.publisher(for:UIWindow.didResignKeyNotification)) {note in
            if let window=note.object as? UIWindow,window===actionWindow.window {
                if destinationOnlyRequested || seatAwayRequested || (coastalWindowRequested && windowGlanceRequested) {cabinReadout=nil}
                arrivalTicketRequest=nil
                pausedCabinSession=nil
                invalidateArrivalWindow()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for:UIWindow.didBecomeHiddenNotification)) {note in
            if let window=note.object as? UIWindow,window===actionWindow.window {
                if destinationOnlyRequested || seatAwayRequested || (coastalWindowRequested && windowGlanceRequested) {cabinReadout=nil}
                arrivalTicketRequest=nil;pausedCabinSession=nil
                invalidateArrivalWindow()
            }
        }
        .onChange(of:readingLampAvailable) {_,available in
            if !available {readingLampRequested=false}
        }
        .animation(nil,value:readingLampRequested)
        .onChange(of:rainGlassAvailable) {_,available in
            if !available {rainGlassRequested=false}
        }
        .animation(nil,value:rainGlassRequested)
        .onChange(of:coastalWindowAvailable) {_,available in
            if !available {coastalWindowRequested=false}
        }
        .onChange(of:snowWindowAvailable) {_,available in
            if !available {snowWindowRequested=false}
        }
        .onChange(of:rainPaneAvailable) {_,available in
            if !available {invalidateRainPane()}
        }
        .onDisappear {coastalWindowRequested=false;snowWindowRequested=false;invalidateRainPane()}
        .onReceive(NotificationCenter.default.publisher(for:UIWindow.didResignKeyNotification)) {note in
            if let window=note.object as? UIWindow,window===actionWindow.window {
                actionWindow.revokeCompletionOwner();arrivalTaskOwnerRefresh=UUID()
                coastalWindowRequested=false;snowWindowRequested=false;invalidateRainPane()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for:UIWindow.didBecomeHiddenNotification)) {note in
            if let window=note.object as? UIWindow,window===actionWindow.window {
                actionWindow.revokeCompletionOwner();arrivalTaskOwnerRefresh=UUID()
                coastalWindowRequested=false;snowWindowRequested=false;invalidateRainPane()
            }
        }
        .animation(nil,value:coastalWindowRequested)
        .onChange(of:showSceneGallery) {_,shown in
            if !shown {rainPaneGeneration=UUID()}
        }
        .animation(nil,value:snowWindowRequested)
        .animation(nil,value:rainPaneRequested)
        #if DEBUG && targetEnvironment(simulator)
        .task {await runPureFocusCapture()}
        .task {await runCoastalWindowCapture()}
        .task {await runRainPaneCapture()}
        .task {await runSnowWindowCapture()}
        .task {await runPauseCabinCapture()}
        #endif
        .sheet(isPresented:Binding(get:{quickTaskDraft != nil},set:{if !$0 {quickTaskDraft=nil}})) {
            if let draft=quickTaskDraft {
                let editor=ImmersiveQuickTaskEditor(
                    title:Binding(get:{quickTaskDraft?.id==draft.id ? quickTaskDraft?.title ?? "":""},
                                  set:{value in
                        if var latest=quickTaskDraft,latest.id==draft.id {
                            latest.title=value;quickTaskDraft=latest
                        }
                    }),
                    filter:planPresentation.filter,accent:scene.accent,
                    onSave:{commitQuickTask(id:draft.id)},onCancel:{cancelQuickTask(id:draft.id)})
                #if DEBUG && targetEnvironment(simulator)
                editor.preview(action:previewQuickTaskAction)
                    .presentationDetents([.medium,.large])
                #else
                editor.presentationDetents([.medium,.large])
                #endif
            }
        }
        .onChange(of:store.session) {_,current in
            if pausedCabinSession != current {pausedCabinSession=nil}
        }
        .onChange(of:pauseCabinOwner) {_,valid in
            if !valid {pausedCabinSession=nil}
        }
        .onChange(of:quickTaskWorkspaceKey) {_,value in
            if value != FocusWorkspaceMode.focus.rawValue {
                actionWindow.revokeCompletionOwner();arrivalTaskOwnerRefresh=UUID()
                quickTaskDraft=nil;cabinReadout=nil;remainingRouteRequest=nil;arrivalTicketRequest=nil
            }
        }
        .onChange(of:scenePhase) {_,value in
            if value != .active,(destinationOnlyRequested || seatAwayRequested) {cabinReadout=nil}
            if value == .background {
                actionWindow.revokeCompletionOwner();arrivalTaskOwnerRefresh=UUID()
                quickTaskDraft=nil;remainingRouteRequest=nil;arrivalTicketRequest=nil
            }
        }
        .onChange(of:coverIsPresented) {_,value in
            if !value {
                actionWindow.revokeCompletionOwner();arrivalTaskOwnerRefresh=UUID()
                quickTaskDraft=nil;cabinReadout=nil;remainingRouteRequest=nil;arrivalTicketRequest=nil
            }
        }
        .onChange(of:quiet) {_,enabled in
            if enabled {
                actionWindow.revokeCompletionOwner();arrivalTaskOwnerRefresh=UUID()
                remainingRouteRequest=nil;arrivalTicketRequest=nil
            }
        }
        .onChange(of:arrivalTicketCurrent) {_,valid in
            if !valid {arrivalTicketRequest=nil}
        }
        .onChange(of:arrivalTaskOwnerValid) {_,valid in
            if !valid {
                actionWindow.revokeCompletionOwner();arrivalTaskOwnerRefresh=UUID()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for:UIApplication.willResignActiveNotification)) {_ in
            arrivalTicketRequest=nil;pausedCabinSession=nil;routeGlanceLease=nil
            invalidateArrivalWindow()
        }
        .onChange(of:sceneKey) {_,_ in
            actionWindow.revokeCompletionOwner();arrivalTaskOwnerRefresh=UUID()
            arrivalTicketRequest=nil;snowWindowRequested=false;invalidateRainPane()
        }
        .sheet(item:$arrivalTicketRequest) {request in
            if request.matches(current:store.session,arrival:store.arrivalSnapshot) {
                FocusArrivalTicketSheet(ticket:request.ticket,requestID:request.id)
                    .presentationDetents([.large])
            }
        }
        .sheet(item:$remainingRouteRequest) {request in
            RouteRemainingSheet(request:request,accent:scene.accent,current:{store.session},
                canPrepareCompletedPlan:{canPrepareCompletedPlan(request)},
                prepareCompletedPlan:{prepareCompletedPlan(request,lease:$0)},
                saveCompletedPlan:{finishCompletedPlan(request,lease:$0,intent:$1,undoing:false)},
                undoCompletedPlan:{finishCompletedPlan(request,lease:$0,intent:$1,undoing:true)})
                .presentationDetents([.large])
        }
        .sheet(isPresented:$presetLibrary) {
            ScenePresetSheet(presets:presets,sound:sound,scene:scene,workspace:.focus)
        }
        .sheet(isPresented:Binding(get:{!continuationUsesFullScreen && continuationRequest != nil},
                                   set:{if !$0 && !continuationUsesFullScreen {continuationRequest=nil}}),
               onDismiss:continuationDidDismiss) {
            continuationEditor.presentationDetents([.medium,.large])
        }
        .background {
            if continuationUsesFullScreen {
                PhoneContinuationPresentation(request:continuationRequest,onSave:{store.updateContinuationCue($0,ifUnchanged:$1)},
                    onVerified:continuationEditorDidVerify,onDismiss:{
                        continuationRequest=nil
                        continuationDidDismiss()
                    }).frame(width:0,height:0).accessibilityHidden(true)
            }
        }
        .onAppear {
            if !revealed {
                Task { @MainActor in
                    await Task.yield()
                    revealed=true
                }
            }
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--preview-clean-stage"),
               !widePlanVisible,planPresentation.requested != true {
                Logger(subsystem:"com.focushaven.study",category:"FocusStageSmoke").notice("clean immersive stage mounted")
                #if targetEnvironment(simulator)
                Task { @MainActor in
                    if let bridge=PureControlsCaptureBridge() {_=bridge.publish("focus-clean-stage")}
                }
                #endif
            }
            if ProcessInfo.processInfo.arguments.contains("--preview-scene-gallery"), !galleryPreviewStarted {
                galleryPreviewStarted=true
                Task { @MainActor in
                    try? await Task.sleep(for:.seconds(2))
                    guard !Task.isCancelled else { return }
                    showSceneGallery=true
                }
            }
            if ProcessInfo.processInfo.arguments.contains("--preview-immersive-plan"), !planPreviewStarted {
                planPreviewStarted=true
                Task { @MainActor in
                    try? await Task.sleep(for:.seconds(2))
                    guard !Task.isCancelled else {return}
                    widePlanVisible=true;planPresentation.chooseVisible(true)
                    if store.tasks.isEmpty {
                        var math=StudyTask(title:"数学课后作业"); math.subject = .math; math.dueDate = .now
                        var physics=StudyTask(title:"物理练习册"); physics.subject = .physics; physics.dueDate = .now
                        var english=StudyTask(title:"复习英语单词");english.subject = .english
                        store.addTask(math);store.addTask(physics);store.addTask(english)
                        try? await Task.sleep(for:.milliseconds(500))
                        guard !Task.isCancelled else {return}
                        store.toggle(physics.id)
                        if store.tasks.first(where:{$0.id==physics.id})?.isDone == true {
                            Logger(subsystem:"com.focushaven.study",category:"ImmersivePlanSmoke").notice("plan shared task checked")
                            #if targetEnvironment(simulator)
                            if let bridge=PureControlsCaptureBridge(argument:"--immersive-plan-resize-token",directoryPrefix:"immersive-plan-") {
                                if bridge.publish("plan-shared-checked") {
                                    await verifyPlanContinuity(bridge:bridge,checkedTask:physics.id)
                                } else {bridge.fail("original shared task checkbox evidence unavailable",category:"ImmersivePlanSmoke")}
                            } else if let bridge=PureControlsCaptureBridge(argument:"--immersive-pad-plan-proof-token",directoryPrefix:"immersive-pad-plan-") {
                                if bridge.publish("plan-shared-checked") {
                                    await verifyOriginalPadPlan(bridge:bridge,taskIDs:Set([math.id,physics.id,english.id]),checkedTask:physics.id)
                                } else {bridge.fail("original shared task checkbox evidence unavailable",category:"ImmersivePlanSmoke")}
                            }
                            #endif
                        }
                    }
                }
            }
            if ProcessInfo.processInfo.arguments.contains("--preview-motion-showcase"), !showcaseStarted {
                showcaseStarted=true
                Task { @MainActor in
                    // Actual UI scene selection and independent running timer, only in CI Debug.
                    try? await Task.sleep(for:.seconds(6))
                    guard !Task.isCancelled else { return };selectScene(.window)
                    try? await Task.sleep(for:.seconds(3))
                    guard !Task.isCancelled else { return };selectScene(.snow)
                    try? await Task.sleep(for:.seconds(3))
                    guard !Task.isCancelled else { return };selectScene(.fireplace)
                }
            }
            #endif
        }
        .onReceive(NotificationCenter.default.publisher(for:.NSProcessInfoPowerStateDidChange)) { _ in
            lowPowerMotion=ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .alert("环境音",isPresented:Binding(get:{sound.errorMessage != nil},set:{if !$0 {sound.errorMessage=nil}})) {
            Button("好",role:.cancel) {sound.errorMessage=nil}
        } message: {Text(sound.errorMessage ?? "")}
    }

    private var toolbarStressCategory:String? {
        #if DEBUG && targetEnvironment(simulator)
        return previewToolbarStress ? "FocusStageSmoke":nil
        #else
        return nil
        #endif
    }
    private func header(wide:Bool) -> some View {
        let leave:@MainActor ()->Bool = {quickTaskDraft=nil;dismiss();return true}
        return WindowlineImmersiveToolbar(stressCategory:toolbarStressCategory) {
            Button {_=leave()} label: {
                Image(systemName:"arrow.down.right.and.arrow.up.left").font(.system(size:18,weight:.medium)).frame(width:44,height:44)
            }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle()).accessibilityLabel("退出沉浸模式")
            #if DEBUG && targetEnvironment(simulator)
            .modifier(WindowGlanceFrameProbe(area:.exit,enabled:cabinTicketActive ||
                ProcessInfo.processInfo.arguments.contains("--preview-snow-train-window")))
            .background {
                if StudyDeskPerspectiveNativeSmoke.requested {
                    NativeControlMountProbe {id,view in
                        StudyDeskPerspectiveNativeSmoke.shared.observe(.leave,id:id,view:view,action:leave)
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
        } center: {
            if arrivalWindowActive,let lease=arrivalWindowLease {
                let generation=arrivalWindowGeneration
                Button {_=closeArrivalWindow(lease,generation:generation)} label: {
                    Label("查看抵达回执",systemImage:"ticket")
                        .font(.caption.weight(.medium)).multilineTextAlignment(.center)
                        .frame(minWidth:44,minHeight:44)
                }.buttonStyle(.glass).tint(scene.accent)
                    .accessibilityHint("恢复原来的到站和学习控件，不开始计时或声音")
                    #if DEBUG && targetEnvironment(simulator)
                    .modifier(WindowGlanceFrameProbe(area:.restore))
                    .background {
                        if ArrivalWindowNativeSmoke.requested {
                            NativeControlMountProbe {id,view in
                                ArrivalWindowNativeSmoke.shared.observe(id:id,view:view,part:.restore) {
                                    closeArrivalWindow(lease,generation:generation)
                                }
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
            } else if cabinTicketActive {
                Button {restoreWindowGlance()} label: {
                    Label(seatAwayActive ? "回到座位":(destinationOnlyActive ? "显示计时":"恢复原界面"),
                          systemImage:"eye").font(.caption.weight(.medium))
                        .multilineTextAlignment(.center).frame(minHeight:44)
                }.buttonStyle(.glass).tint(scene.accent)
                    .accessibilityHint(seatAwayActive ? "恢复原界面，仍保持暂停，不改变声音":"恢复之前的计时和计划布局，不改变声音")
                    #if DEBUG && targetEnvironment(simulator)
                    .modifier(WindowGlanceFrameProbe(area:.restore))
                    .background {
                        if windowGlanceActive,coastalWindowActive,CoastalGlanceNativeSmoke.requested {
                            NativeControlMountProbe {id,view in
                                CoastalGlanceNativeSmoke.shared.observe(id:id,part:.restore,view:view,action:{restoreWindowGlance()})
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    .background {
                        if seatAwayActive,ProcessInfo.processInfo.arguments.contains("--preview-window-glance") {
                            NativeControlMountProbe {id,view in
                                SeatAwayNativeSmoke.shared.observe(id:id,view:view,kind:.restore) {
                                    guard seatAwayActive else {return false}
                                    restoreWindowGlance();return true
                                }
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
            } else if showChrome {scenePicker} else {sceneTitle}
        } trailing: {
            HStack(spacing:5) {
                if visibleChrome {
                    Button {togglePlan(wide:wide)} label: {
                        Image(systemName:"list.bullet.clipboard").font(.system(size:18,weight:.medium)).frame(width:44,height:44)
                            .foregroundStyle(planPresentation.visibleChoice(wide:wide,widePreference:widePlanVisible) ? scene.accent:.white)
                    }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle())
                        .accessibilityLabel(planPresentation.visibleChoice(wide:wide,widePreference:widePlanVisible) ? "隐藏学习计划":"显示学习计划")
                        #if DEBUG && targetEnvironment(simulator)
                        .modifier(WindowGlanceFrameProbe(area:.snowPlan,enabled:ProcessInfo.processInfo.arguments.contains("--preview-snow-train-window")))
                        #endif
                }
                if let waiting=routeGlanceWaiting {
                    Button {_=continueRouteGlance(waiting)} label: {
                        Image(systemName:waiting.primary.action.symbol)
                            .font(.system(size:18,weight:.semibold)).frame(width:44,height:44)
                            .foregroundStyle(scene.accent)
                    }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle())
                        .accessibilityLabel(waiting.primary.action.title)
                        .accessibilityHint("明确开始计划中的下一段，不自动续程")
                        #if DEBUG && targetEnvironment(simulator)
                        .modifier(WindowGlanceFrameProbe(area:.safeControl))
                        .background {
                            if RouteWaitingGlanceSmoke.requested {
                                NativeControlMountProbe {id,view in
                                    RouteWaitingGlanceSmoke.shared.next(id:id,view:view,waiting:waiting) {
                                        continueRouteGlance(waiting)
                                    }
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        #endif
                } else if !visibleChrome,let intent=FocusPureControlIntent(session:store.session) {
                    pureFocusAction(intent)
                        #if DEBUG && targetEnvironment(simulator)
                        .modifier(WindowGlanceFrameProbe(area:.safeControl,enabled:cabinTicketActive))
                        #endif
                }
                if !cabinTicketActive {
                    if showChrome || quiet {
                        QuietWindowButton(enabled:$quiet,accent:scene.accent)
                            #if DEBUG && targetEnvironment(simulator)
                            .modifier(WindowGlanceFrameProbe(area:.snowQuiet,enabled:ProcessInfo.processInfo.arguments.contains("--preview-snow-train-window")))
                            #endif
                    }
                    let displayed=store.session
                    Button {
                        toggleChrome()
                    } label: {
                        Image(systemName:showChrome ? "eye.slash":"eye").font(.system(size:18,weight:.medium)).frame(width:44,height:44)
                            .contentTransition(elaborateMotion ? .symbolEffect(.replace):.identity)
                    }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle())
                        .accessibilityLabel(showChrome ? "开启纯净模式":"显示计时和声音控件")
                        #if DEBUG && targetEnvironment(simulator)
                        .modifier(WindowGlanceFrameProbe(area:.snowChrome,enabled:ProcessInfo.processInfo.arguments.contains("--preview-snow-train-window")))
                        #endif
                        .accessibilityHint(seatAwayAvailable ? "长按可暂离座位，保留实际暂停":(windowGlanceAvailable ? "长按可进入望窗时刻":""))
                        .contextMenu {
                            if windowGlanceAvailable {
                                Button("望窗时刻 · 小钟",systemImage:"window.horizontal") {
                                    _=requestWindowGlance(displayed:displayed)
                                }
                            }
                            if destinationOnlyAvailable {
                                Button("只看目的地",systemImage:"scope") {
                                    _=requestDestinationOnly(displayed:displayed)
                                }
                            }
                            if seatAwayAvailable {
                                Button("暂离座位",systemImage:"figure.walk.departure") {
                                    _=requestSeatAway(displayed:displayed)
                                }
                            }
                        }
                }
            }
        }
        #if DEBUG && targetEnvironment(simulator)
        // The actual toolbar alone receives AX5 and a constrained real
        // width. The ordinary image and live readout remain separate.
        .environment(\.dynamicTypeSize,previewToolbarStress ? .accessibility5:dynamicType)
        .frame(width:previewToolbarStress ? 220:nil)
        #endif
    }

    private func pureFocusAction(_ intent:FocusPureControlIntent)->some View {
        Button {store.performPureControl(intent)} label: {
            Image(systemName:intent.action == .pause ? "pause.fill":"play.fill")
                .font(.system(size:18,weight:.semibold)).frame(width:44,height:44)
                .foregroundStyle(scene.accent)
        }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle())
            .accessibilityLabel(intent.action == .pause ? "暂停当前计时":"继续当前计时")
            .accessibilityHint("保留当前旅途与音景")
            #if DEBUG && targetEnvironment(simulator)
            .task(id:intent.action) {
                if PureControlsCaptureBridge.requested || ProcessInfo.processInfo.arguments.contains("--preview-coastal-window") {
                    pureFocusMounted=intent.action
                }
            }
            .onDisappear {pureFocusMounted=nil}
            #endif
    }

    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func verifyOriginalPadPlan(bridge:PureControlsCaptureBridge,taskIDs:Set<UUID>,checkedTask:UUID) async {
        let category="ImmersivePlanSmoke",native=WindowGlanceNativeSmoke.shared
        let originalFocus=store.session,originalArrival=store.arrivalSnapshot,originalTasks=store.tasks
        let originalSleep=sound.sleepTimer,originalPlayback=sound.playbackControlIntent
        let originalAudio=sound.previewSleepControlAudio(),originalScene=scene
        let originalQuiet=quiet,originalStill=still,originalWide=widePlanVisible
        let originalSource=sound.overrideScene,originalLayer=sound.layerScene
        let originalVolume=sound.volume,originalBlend=sound.blendFraction,originalFade=sound.sleepFadeSeconds
        let originalSchedule=sound.sleepScheduleRevision
        @MainActor func unchanged()->Bool {
            store.session==originalFocus && store.arrivalSnapshot==originalArrival && store.tasks==originalTasks &&
                sound.sleepTimer==originalSleep && sound.playbackControlIntent==originalPlayback &&
                sound.previewSleepControlAudio()==originalAudio && scene==originalScene && quiet==originalQuiet && still==originalStill &&
                sound.overrideScene==originalSource && sound.layerScene==originalLayer &&
                sound.volume==originalVolume && sound.blendFraction==originalBlend && sound.sleepFadeSeconds==originalFade &&
                sound.sleepScheduleRevision==originalSchedule && widePlanVisible==originalWide
        }
        func separated(_ first:CGRect,_ second:CGRect)->Bool {
            let overlap=first.intersection(second)
            return overlap.isNull || overlap.width<=2 || overlap.height<=2
        }
        @MainActor func mounted()->Bool {
            let panels=previewPlanFrames.filter{$0.area == .panel}
            let stages=previewPlanFrames.filter{$0.area == .stage}
            let music=previewPlanFrames.filter{$0.area == .music}
            guard UIDevice.current.userInterfaceIdiom == .pad,coverIsPresented,showChrome,
                  actionWindow.currentCoverOwner(requiresStable:true) != nil,
                  let window=actionWindow.window,window.windowScene?.effectiveGeometry.interfaceOrientation.isPortrait==true,
                  window.bounds.height>window.bounds.width,previewPlanViewport.width>=700,
                  planPresentation.requested==true,planPresentation.filter == .today,
                  store.tasks.count==3,Set(store.tasks.map(\.id))==taskIDs,
                  Set(store.tasks.filter(\.isDone).map(\.id))==Set([checkedTask]),
                  panels.count==1,stages.count==1,music.count==1,
                  let panel=panels.first,let stage=stages.first?.rect,let player=music.first?.rect,
                  panel.filter == .today,panel.completed==Set([checkedTask]),
                  panel.rect.width>0,panel.rect.height>0,stage.width>0,stage.height>0,
                  player.width>0,player.height>0,previewPlanViewport.height>0 else {return false}
            let safe=previewPlanViewport.insetBy(dx:-2,dy:-2)
            return safe.contains(panel.rect) && safe.contains(stage) && safe.contains(player) &&
                separated(panel.rect,stage) && separated(panel.rect,player) && separated(stage,player)
        }
        guard await bridge.wait(seconds:25,condition:{mounted() && unchanged() && native.musicOwner != nil}),
              let owner=actionWindow.currentCoverOwner(requiresStable:true),let music=native.musicOwner,
              bridge.publish("plan-original-ready"),
              await bridge.wait(seconds:45,condition:{bridge.received("plan-original-captured")}),
              mounted(),unchanged(),actionWindow.currentCoverOwner(requiresStable:true)==owner,
              native.musicOwner==music,bridge.publish("plan-original-complete") else {
            let detail="actual iPad original shared plan or capture unavailable: mounted=\(mounted()) unchanged=\(unchanged()) owner=\(actionWindow.currentCoverOwner(requiresStable:true) != nil) music=\(native.musicOwner != nil) tasks=\(store.tasks.count) checked=\(store.tasks.filter(\.isDone).count) viewport=\(previewPlanViewport) frames=\(previewPlanFrames.count)"
            bridge.fail(detail,category:category);return
        }
    }

    @MainActor private func verifyPlanContinuity(bridge:PureControlsCaptureBridge,checkedTask:UUID) async {
        let category="ImmersivePlanSmoke"
        let log=Logger(subsystem:"com.focushaven.study",category:category)
        let originalFocus=store.session,originalArrival=store.arrivalSnapshot,originalTasks=store.tasks
        let originalSleep=sound.sleepTimer,originalPlayback=sound.playbackControlIntent
        let originalAudio=sound.previewSleepControlAudio(),originalScene=scene
        let originalQuiet=quiet,originalStill=still,originalWide=widePlanVisible
        let originalSource=sound.overrideScene,originalLayer=sound.layerScene
        let originalVolume=sound.volume,originalBlend=sound.blendFraction,originalFade=sound.sleepFadeSeconds
        @MainActor func unchanged()->Bool {
            store.session==originalFocus && store.arrivalSnapshot==originalArrival && store.tasks==originalTasks &&
            sound.sleepTimer==originalSleep && sound.playbackControlIntent==originalPlayback &&
            sound.previewSleepControlAudio()==originalAudio && scene==originalScene && quiet==originalQuiet && still==originalStill &&
            sound.overrideScene==originalSource && sound.layerScene==originalLayer &&
            sound.volume==originalVolume && sound.blendFraction==originalBlend && sound.sleepFadeSeconds==originalFade
        }
        @MainActor func presentedWindow()->(UIWindowScene,UIWindow,UIViewController)? {
            guard let scene=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                .first(where:{$0.activationState == .foregroundActive}),
                  let window=scene.windows.first(where:{$0.isKeyWindow}),
                  let root=window.rootViewController else {return nil}
            var top=root
            while let next=top.presentedViewController {top=next}
            guard top !== root,top.viewIfLoaded?.window === window else {return nil}
            return (scene,window,top)
        }
        @MainActor func orientation(_ landscape:Bool)->Bool {
            guard let (scene,window,top)=presentedWindow(),top.transitionCoordinator==nil else {return false}
            let actual=scene.effectiveGeometry.interfaceOrientation,size=window.bounds.size
            if landscape {return actual.isLandscape && size.width>size.height && previewPlanViewport.width>=700}
            return actual.isPortrait && size.height>size.width && previewPlanViewport.width>0 && previewPlanViewport.width<700
        }
        @MainActor func request(_ landscape:Bool)->Bool {
            guard let (scene,window,top)=presentedWindow() else {return false}
            window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            top.setNeedsUpdateOfSupportedInterfaceOrientations()
            scene.requestGeometryUpdate(.iOS(interfaceOrientations:landscape ? .landscape:.portrait)) {error in
                log.error("actual plan geometry request denied: \(error.localizedDescription,privacy:.public)")
            }
            return true
        }
        func separated(_ first:CGRect,_ second:CGRect)->Bool {
            let overlap=first.intersection(second)
            return overlap.isNull || overlap.width<=2 || overlap.height<=2
        }
        @MainActor func mounted(visible:Bool,filter:TaskFilter)->Bool {
            let panels=previewPlanFrames.filter{$0.area == .panel}
            let stages=previewPlanFrames.filter{$0.area == .stage}
            let music=previewPlanFrames.filter{$0.area == .music}
            guard planPresentation.filter==filter,stages.count==1,music.count==1,
                  let stage=stages.first?.rect,let player=music.first?.rect,
                  stage.width>0,stage.height>0,player.width>0,player.height>0,
                  previewPlanViewport.width>0,previewPlanViewport.height>0 else {return false}
            if !visible {return panels.isEmpty}
            let safe=previewPlanViewport.insetBy(dx:-2,dy:-2)
            guard panels.count==1,let panel=panels.first,
                  panel.filter==filter,panel.completed.contains(checkedTask),
                  panel.rect.width>0,panel.rect.height>0,
                  safe.contains(panel.rect),safe.contains(stage),safe.contains(player),
                  separated(panel.rect,stage),separated(panel.rect,player) else {return false}
            return true
        }
        guard await bridge.wait(seconds:25,condition:{
            orientation(false) && showChrome && mounted(visible:true,filter:.today) && unchanged()
        }),bridge.publish("plan-original-ready"),
            await bridge.wait(seconds:90,condition:{bridge.received("plan-original-captured")}),
            orientation(false),mounted(visible:true,filter:.today),unchanged() else {
            bridge.fail("original actual portrait plan or shared checked task was not captured",category:category);return
        }

        // The original real picture was acknowledged. Exercise exactly the
        // same toggle used by the user and the same bound filter, with no
        // task or audio operations before rotating the actual window.
        togglePlan(wide:false)
        guard await bridge.wait(seconds:15,condition:{mounted(visible:false,filter:.today)}),unchanged() else {
            bridge.fail("actual compact plan did not close or original state changed",category:category);return
        }
        // Deliberately make the old saved wide default disagree with the
        // current compact choice, after the original image and checkoff.
        // A geometry-based two-state implementation would lose the panel.
        widePlanVisible=false
        planPresentation.filter = .all
        togglePlan(wide:false)
        guard await bridge.wait(seconds:15,condition:{mounted(visible:true,filter:.all)}),unchanged(),
              !widePlanVisible,bridge.publish("plan-compact-choice"),
              request(true),await bridge.wait(seconds:35,condition:{
                  orientation(true) && mounted(visible:true,filter:.all) && unchanged()
              }),!widePlanVisible,bridge.publish("plan-landscape-ready"),
              await bridge.wait(seconds:90,condition:{bridge.received("plan-landscape-captured")}),
              orientation(true),mounted(visible:true,filter:.all),!widePlanVisible,unchanged() else {
            bridge.fail("actual landscape did not retain the original plan filter or separated stage controls",category:category);return
        }
        log.notice("actual compact plan and selected filter remained visible in native landscape without changing original state")
        // Temporary pure mode must preserve the explicit plan choice.
        toggleChrome()
        guard await bridge.wait(seconds:15,condition:{!showChrome && mounted(visible:false,filter:.all)}),
              planPresentation.requested==true,unchanged() else {
            bridge.fail("pure mode lost the actual plan choice",category:category);return
        }
        toggleChrome()
        guard await bridge.wait(seconds:15,condition:{showChrome && mounted(visible:true,filter:.all)}),
              unchanged(),bridge.publish("plan-pure-restored") else {
            bridge.fail("pure mode did not restore actual plan and selected filter",category:category);return
        }
        // Explicit wide closing changes only the old existing preference;
        // returning portrait must not reopen this same cover automatically.
        togglePlan(wide:true)
        guard await bridge.wait(seconds:15,condition:{mounted(visible:false,filter:.all)}),
              !widePlanVisible,unchanged(),request(false),
              await bridge.wait(seconds:35,condition:{
                  orientation(false) && mounted(visible:false,filter:.all) && unchanged()
              }),bridge.publish("plan-portrait-closed") else {
            bridge.fail("actual portrait return reopened an explicitly closed wide plan",category:category);return
        }
        togglePlan(wide:false)
        guard await bridge.wait(seconds:15,condition:{mounted(visible:true,filter:.all)}),
              !widePlanVisible,unchanged() else {
            bridge.fail("explicit compact reopen lost selected filter or wrote the wide preference",category:category);return
        }
        // Restore isolated fixture choices for any subsequent existing case.
        widePlanVisible=originalWide;planPresentation.filter = .today
        guard await bridge.wait(seconds:15,condition:{mounted(visible:true,filter:.today)}),
              orientation(false),unchanged(),widePlanVisible==originalWide,
              let originalCover=presentedWindow()?.2 else {
            bridge.fail("original portrait plan state was not restored",category:category);return
        }
        log.notice("actual wide close stayed closed on native portrait return; compact reopen retained filter, original timers audio and tasks unchanged")
        // The original plan fixture and both orientation images are already
        // complete. A separate real running pair now verifies quick add and
        // cancel without using the inactive original view as timing proof.
        guard await verifyQuickTaskAdd(bridge:bridge,originalCover:originalCover),
              bridge.publish("plan-complete") else {return}
    }

    @MainActor private func verifyQuickTaskAdd(bridge:PureControlsCaptureBridge,originalCover:UIViewController) async ->Bool {
        let category="ImmersivePlanSmoke"
        let log=Logger(subsystem:"com.focushaven.study",category:category)
        guard await bridge.wait(seconds:15,condition:{
            ownsVisibleQuickTask && quickTaskDraft==nil &&
                originalCover.viewIfLoaded?.window != nil &&
                originalCover.viewIfLoaded?.window===actionWindow.window && originalCover.presentedViewController==nil &&
                originalCover.transitionCoordinator==nil
        }) else {
            let details="cover=\(coverIsPresented) environmentActive=\(scenePhase == .active) actualOwnerActive=\(actionWindow.foreground) sameOwnerWindow=\(actionWindow.window===originalCover.viewIfLoaded?.window) workspace=\(quickTaskWorkspaceKey) chrome=\(showChrome) plan=\(planPresentation.requested == true) preset=\(presetLibrary) continuation=\(continuationRequest != nil) gallery=\(showSceneGallery) draft=\(quickTaskDraft != nil) window=\(originalCover.viewIfLoaded?.window != nil) presented=\(originalCover.presentedViewController != nil)"
            bridge.fail("actual quick add owner missing: "+details,category:category);return false
        }
        guard sound.prepareMixerPreview(scene:scene) else {
            bridge.fail("actual distinct dual sound preparation missing",category:category);return false
        }
        // Explicit isolated DEBUG setup, never part of the user add action.
        // Both actual clocks and actual dual-player evidence must exist
        // before opening either real native editor.
        store.resetTimer();store.setMode(.countdown)
        store.configure(focus:25,rest:5,countdown:25);store.toggleTimer()
        sound.volume=0.36;sound.blendFraction=0.35
        sound.startSleepTimer(minutes:30,scene:scene)
        defer {
            quickTaskDraft=nil;previewQuickTaskAction=nil
            sound.stop();store.resetTimer()
        }
        var originalAudio=sound.previewSleepControlAudio()
        for _ in 0..<25 {
            if originalAudio != nil {break}
            do {try await Task.sleep(for:.milliseconds(100))} catch {return false}
            originalAudio=sound.previewSleepControlAudio()
        }
        let focus=store.session,sleep=sound.sleepTimer,arrival=store.arrivalSnapshot
        let goal=store.focusIntention,oldTasks=store.tasks,oldScene=scene
        let oldPlayback=sound.playbackControlIntent,oldPlan=planPresentation
        let oldQuiet=quiet,oldStill=still,oldWide=widePlanVisible
        guard focus.isRunning,sleep.isActive,let audio=originalAudio,
              bridge.publish("plan-task-active") else {
            bridge.fail("actual quick task independent timers or two actual players unavailable",category:category);return false
        }
        @MainActor func unchanged()->Bool {
            store.session==focus && store.arrivalSnapshot==arrival && store.focusIntention==goal &&
                sound.sleepTimer==sleep && sound.playbackControlIntent==oldPlayback &&
                sound.previewSleepControlAudio()==audio && scene==oldScene && quiet==oldQuiet && still==oldStill &&
                planPresentation==oldPlan && widePlanVisible==oldWide
        }
        @MainActor func editorCleared()->Bool {
            quickTaskDraft==nil && originalCover.viewIfLoaded?.window != nil &&
                originalCover.presentedViewController==nil && ownsVisibleQuickTask
        }

        previewQuickTaskAction = .cancel
        requestQuickTask()
        guard let cancelledID=quickTaskDraft?.id,
              await bridge.wait(seconds:45,condition:{
                  bridge.received("plan-task-cancel-typed") && editorCleared()
              }),unchanged(),store.tasks==oldTasks,bridge.publish("plan-task-cancel-accepted") else {
            bridge.fail("actual typed quick-task cancel changed task/goal/timers or did not dismiss",category:category);return false
        }
        previewQuickTaskAction = .save
        requestQuickTask()
        guard let currentID=quickTaskDraft?.id,currentID != cancelledID,
              !commitQuickTask(id:cancelledID),quickTaskDraft?.id==currentID,
              unchanged(),store.tasks==oldTasks,
              await bridge.wait(seconds:45,condition:{
                  bridge.received("plan-task-save-typed") && editorCleared()
              }),unchanged(),store.tasks.count==oldTasks.count+1,
              Array(store.tasks.dropLast())==oldTasks,let added=store.tasks.last,
              added.id==currentID,added.title==ImmersiveQuickTaskSmokeAction.save.title,
              !added.isDone,added.dueDate==nil,added.estimatedMinutes==nil,
              !commitQuickTask(id:currentID),store.tasks.count==oldTasks.count+1,
              unchanged(),bridge.publish("plan-task-save-accepted") else {
            bridge.fail("actual native quick add lost request, duplicated task or changed original dual player/clock state",category:category);return false
        }
        log.notice("actual quick task typed cancel and explicit add retained original running focus sleep and both players; stale request did not duplicate")
        // This is the fixture's own new app-local task, not a pre-existing
        // user's task. Remove it only after actual successful evidence.
        store.delete(currentID)
        guard store.tasks==oldTasks,unchanged() else {
            bridge.fail("isolated quick task fixture cleanup changed original state",category:category);return false
        }
        return bridge.publish("plan-task-complete")
    }

    @MainActor private func runPauseCabinCapture() async {
        guard PauseCabinPrimarySmoke.requested,
              let bridge=PureControlsCaptureBridge(argument:"--pause-cabin-token",directoryPrefix:"pause-cabin-") else {return}
        let category="PauseCabinSmoke",controls=PauseCabinPrimarySmoke.shared
        let cabin=CabinToneSmoke.shared,native=WindowGlanceNativeSmoke.shared
        let oldQuiet=quiet
        defer {quiet=oldQuiet}
        quiet=false
        // This is the current actual UIWindow/cover, not the SwiftUI
        // scenePhase value captured by this long-lived async View. The
        // production Pause still must arm from its own real mounted action.
        @MainActor func actualWindow()->Bool {
            guard coverIsPresented,actionWindow.foreground,let window=actionWindow.window,
                  window.isKeyWindow,!window.isHidden,
                  let cover=window.rootViewController?.presentedViewController,
                  cover.viewIfLoaded?.window===window,!cover.isBeingDismissed,!cover.isBeingPresented else {return false}
            return true
        }
        @MainActor func actualOwner()->Bool {
            actualWindow() && visibleChrome && cabinReadout==nil &&
                quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue && !presetLibrary && !showSceneGallery &&
                continuationRequest==nil && quickTaskDraft==nil && remainingRouteRequest==nil &&
                arrivalTicketRequest==nil && !readingLampActive &&
                TrainJourneyPolicy.framesOfflineRain(enabled:trainJourney,quiet:quiet,sceneKey:sceneKey,
                    localVideo:useRainVideo,onlineVideo:useBilibili)
        }
        @MainActor func initialDetail()->String {
            let owner="retainedOwner=\(pauseCabinOwner) actualOwner=\(actualOwner()) actualWindow=\(actualWindow()) foreground=\(actionWindow.foreground) key=\(actionWindow.window?.isKeyWindow==true) hidden=\(actionWindow.window?.isHidden==true) retainedPhase=\(scenePhase) cover=\(coverIsPresented) chrome=\(visibleChrome)"
            let layout="rain=\(scene == .rain) quiet=\(quiet) still=\(still) train=\(trainJourney) local=\(useRainVideo) online=\(useBilibili) reading=\(readingLampActive) glass=\(rainGlassActive) cabin=\(String(describing:cabin.mounted?.aperture)) music=\(native.musicOwner != nil)"
            let media=cabin.mounted.map{cabin.pauseCabinReturnedPortraitReady($0)} ?? false
            return owner+"; "+layout+" portraitMediaReady=\(media)"
        }
        guard await bridge.wait(seconds:35,condition:{actualOwner() && cabin.mounted != nil && native.musicOwner != nil}),
              scene == .rain,!still,!readingLampActive,!rainGlassActive,
              let exterior=cabin.mounted,exterior.aperture.portrait,
              let music=native.musicOwner else {
            bridge.fail("actual original rain cabin or immersive owner unavailable: "+initialDetail(),category:category);return
        }
        guard cabin.captureBaseline(tone:exterior.tone,landscape:false,perspective:exterior.perspective),
              sound.prepareMixerPreview(scene:.rain) else {
            bridge.fail("actual original native photo or audio preparation refused: "+initialDetail(),category:category);return
        }
        store.resetTimer();store.setMode(.countdown)
        store.configure(focus:25,rest:5,countdown:25)
        let task=StudyTask(title:"复习本段练习")
        store.addTask(task)
        // Use the actual checked departure API to establish the existing
        // private goal and task attribution; do not expose their setters.
        guard let single=FocusSingleDeparture(minutes:25),
              let selection=FocusDepartureTaskSelection(task:task) else {
            bridge.fail("actual single focus departure or task invalid",category:category);return
        }
        let draft=FocusDepartureDraft(destination:.single(single),intention:"完成本段练习",
                                      withSound:false,enterImmersive:false,taskSelection:selection)
        let departure=FocusDepartureIntent(session:store.session,draft:draft)
        guard store.depart(departure,currentDraft:draft,confirmed:false),
              store.focusIntention=="完成本段练习",store.session.selectedTaskID==task.id else {
            bridge.fail("actual existing departure rejected goal or task attribution",category:category);return
        }
        sound.volume=0.36;sound.blendFraction=0.35
        sound.startSleepTimer(minutes:30,scene:.rain)
        guard let started=store.session.startedAt,store.session.isRunning,
              await bridge.wait(seconds:20,condition:{
                  sound.previewSleepControlAudio() != nil && Date.now.timeIntervalSince(started)>=2 &&
                      controls.action(FocusPrimaryControlIntent(session:store.session)) != nil
              }),let audio=sound.previewSleepControlAudio(),sound.sleepTimer.isActive else {
            bridge.fail("actual running single focus, dual audio or original primary unavailable",category:category);return
        }
        let running=store.session,sleep=sound.sleepTimer,revision=sound.sleepScheduleRevision,playback=sound.playbackControlIntent
        let arrival=store.arrivalSnapshot,tasks=store.tasks,goal=store.focusIntention,selected=store.selectedTask
        let sceneBefore=sceneKey,volume=sound.volume,blend=sound.blendFraction
        let originalPlan=planPresentation,originalWide=widePlanVisible,originalDetails=soundDetails
        @MainActor func common()->Bool {
            sound.sleepTimer==sleep && sound.sleepScheduleRevision==revision && sound.playbackControlIntent==playback &&
                sound.previewSleepControlAudio()==audio && sound.volume==volume && sound.blendFraction==blend &&
                store.arrivalSnapshot==arrival && store.tasks==tasks && store.focusIntention==goal && store.selectedTask==selected &&
                store.selectedTask?.id==task.id && sceneKey==sceneBefore && !still && !readingLampActive && !rainGlassActive &&
                planPresentation==originalPlan && widePlanVisible==originalWide && soundDetails==originalDetails &&
                native.musicOwner==music && native.singleTimeline(glance:false) && actualWindow()
        }
        @MainActor func exactPauseReceipt(_ lit:Bool)->Bool {
            if lit {
                return TrainPauseReflectionPolicy.visible(paused:pausedCabinSession,current:store.session,owner:actualOwner())
            }
            return pausedCabinSession==nil
        }
        @MainActor func originalMedia(_ lit:Bool)->Bool {
            common() && actualOwner() && exactPauseReceipt(lit) &&
                cabin.matches(tone:exterior.tone,aperture:exterior.aperture,landscape:false,
                              perspective:exterior.perspective,pauseReflection:lit)
        }
        let pauseIntent=FocusPrimaryControlIntent(session:running)
        guard pauseIntent.action == .pause,store.session==running,originalMedia(false),
              bridge.publish("pause-cabin-running-ready"),
              await bridge.wait(seconds:70,condition:{bridge.received("pause-cabin-running-captured")}),
              store.session==running,originalMedia(false),
              let pause=controls.action(pauseIntent),pause(),
              let actualEnd=store.session.history?.last?.end else {
            bridge.fail("actual running original or explicit native Pause failed",category:category);return
        }
        var expectedPause=running
        expectedPause.pause(at:actualEnd)
        let paused=store.session,resumeIntent=FocusPrimaryControlIntent(session:store.session)
        guard paused==expectedPause,paused.history?.last?.taskID==task.id,paused.elapsed>0,
              resumeIntent.action == .resume,!pause(),
              await bridge.wait(seconds:25,condition:{
                  self.store.session==paused && originalMedia(true) && controls.action(resumeIntent) != nil
              }),bridge.publish("pause-cabin-paused-ready"),
              await bridge.wait(seconds:70,condition:{bridge.received("pause-cabin-paused-captured")}),
              store.session==paused,originalMedia(true),bridge.publish("pause-cabin-paused-accepted"),
              let resume=controls.action(resumeIntent),resume(),let resumedAt=store.session.startedAt else {
            bridge.fail("actual pause history, same source, warm reflection or visible Resume failed",category:category);return
        }
        var expectedResume=paused
        expectedResume.start(at:resumedAt)
        let resumed=store.session
        guard resumed==expectedResume,!resume(),
              await bridge.wait(seconds:25,condition:{self.store.session==resumed && originalMedia(false)}),
              pausedCabinSession==nil,bridge.publish("pause-cabin-resumed-ready"),
              await bridge.wait(seconds:70,condition:{bridge.received("pause-cabin-resumed-captured")}),
              store.session==resumed,originalMedia(false),bridge.publish("pause-cabin-resumed-accepted") else {
            bridge.fail("actual resume did not restore material and exact recorded focus",category:category);return
        }
        // The original portrait is the real decoded photo/weather. Also
        // prove the original landscape AV view/layer/player stays identical
        // across real Pause and Resume, without restarting that decoder.
        guard let window=actionWindow.window,let root=window.rootViewController,
              let cover=root.presentedViewController,let windowScene=window.windowScene else {
            bridge.fail("actual native orientation owner missing",category:category);return
        }
        root.setNeedsUpdateOfSupportedInterfaceOrientations();cover.setNeedsUpdateOfSupportedInterfaceOrientations()
        windowScene.requestGeometryUpdate(.iOS(interfaceOrientations:.landscape)) {error in
            Logger(subsystem:"com.focushaven.study",category:category).error("actual pause cabin landscape denied: \(error.localizedDescription,privacy:.public)")
        }
        guard await bridge.wait(seconds:35,condition:{
                  windowScene.effectiveGeometry.interfaceOrientation.isLandscape && self.store.session==resumed && common() &&
                      exactPauseReceipt(false) && cabin.mounted?.aperture.portrait==false &&
                      cabin.captureBaseline(tone:exterior.tone,landscape:true,perspective:exterior.perspective)
              }),let landscape=cabin.mounted,
              let landscapePause=controls.action(FocusPrimaryControlIntent(session:resumed)),landscapePause(),
              let landscapeEnd=store.session.history?.last?.end else {
            bridge.fail("actual landscape original AV or real Pause unavailable",category:category);return
        }
        var exactLandscapePause=resumed
        exactLandscapePause.pause(at:landscapeEnd)
        let landscapePaused=store.session
        guard landscapePaused==exactLandscapePause,!landscapePause(),
              await bridge.wait(seconds:25,condition:{
                  common() && self.store.session==landscapePaused && exactPauseReceipt(true) &&
                      cabin.matches(tone:landscape.tone,aperture:landscape.aperture,landscape:true,
                                    perspective:landscape.perspective,pauseReflection:true)
              }),bridge.publish("pause-cabin-landscape-held"),
              let landscapeResume=controls.action(FocusPrimaryControlIntent(session:landscapePaused)),landscapeResume(),
              let landscapeStarted=store.session.startedAt else {
            bridge.fail("landscape Pause lost original native source or exact focus record",category:category);return
        }
        var exactLandscapeResume=landscapePaused
        exactLandscapeResume.start(at:landscapeStarted)
        let afterLandscape=store.session
        guard afterLandscape==exactLandscapeResume,!landscapeResume(),
              await bridge.wait(seconds:25,condition:{
                  common() && self.store.session==afterLandscape && exactPauseReceipt(false) &&
                      cabin.matches(tone:landscape.tone,aperture:landscape.aperture,landscape:true,
                                    perspective:landscape.perspective)
              }),bridge.publish("pause-cabin-landscape-restored") else {
            bridge.fail("landscape Resume did not retain actual original AV",category:category);return
        }
        root.setNeedsUpdateOfSupportedInterfaceOrientations();cover.setNeedsUpdateOfSupportedInterfaceOrientations()
        windowScene.requestGeometryUpdate(.iOS(interfaceOrientations:.portrait)) {error in
            Logger(subsystem:"com.focushaven.study",category:category).error("actual pause cabin portrait denied: \(error.localizedDescription,privacy:.public)")
        }
        guard await bridge.wait(seconds:35,condition:{
                  windowScene.effectiveGeometry.interfaceOrientation.isPortrait && self.store.session==afterLandscape && common() &&
                      cabin.mounted?.aperture==exterior.aperture &&
                      cabin.captureBaseline(tone:exterior.tone,landscape:false,perspective:exterior.perspective)
              }),bridge.publish("pause-cabin-portrait-returned") else {
            bridge.fail("actual original portrait source return failed",category:category);return
        }
        // Another real explicit pause followed by existing quiet invalidates
        // the local cue. Returning the scene must never rearm an old Pause.
        let secondIntent=FocusPrimaryControlIntent(session:afterLandscape)
        guard let second=controls.action(secondIntent),second(),
              await bridge.wait(seconds:20,condition:{originalMedia(true)}) else {
            bridge.fail("second real pause or warm cue missing",category:category);return
        }
        let lastPaused=store.session
        quiet=true
        guard await bridge.wait(seconds:25,condition:{
                  exactPauseReceipt(false) && cabin.measuredExteriorReleased
              }),common(),store.session==lastPaused,!second(),bridge.publish("pause-cabin-quiet-cleared") else {
            bridge.fail("actual quiet retained pause reflection or changed real state",category:category);return
        }
        quiet=false
        guard await bridge.wait(seconds:25,condition:{
                  exactPauseReceipt(false) && self.store.session==lastPaused &&
                      cabin.pauseCabinReturnedPortraitReady(exterior)
              }),common(),bridge.publish("pause-cabin-complete") else {
            bridge.fail("quiet return rearmed an old pause or failed to restore rain",category:category);return
        }
    }

    @MainActor private func runSnowWindowCapture() async {
        guard ProcessInfo.processInfo.arguments.contains("--preview-snow-train-window"),
              let bridge=PureControlsCaptureBridge(argument:"--standard-video-token",directoryPrefix:"standard-video-") else {return}
        let category="StandardVideoSmoke",controls=CoastalWindowNativeSmoke.shared
        let media=StandardVideoCaptureSmoke.shared,cabin=CabinToneSmoke.shared,native=WindowGlanceNativeSmoke.shared
        let primary=PauseCabinPrimarySmoke.shared
        @MainActor func fail(_ reason:String) {
            let frames=previewGlanceFrames.map{"\($0.area):\($0.rect)"}.joined(separator:" | ")
            let detail=media.snowDiagnostic(aperture:cabin.mounted?.aperture)+"; "+controls.diagnostic
                + "; viewport=\(previewPlanViewport) frames=[\(frames)]"
            bridge.fail("actual snow side window: "+reason+"; "+detail,category:category)
        }
        // Original standard snow is accepted independently before any
        // explicit side window, not replaced by the new scene receipts.
        guard await bridge.wait(seconds:300,condition:{
            bridge.received("standard-complete") && bridge.received("snow-train-start")
        }),scene == .snow,snowWindowAvailable,!snowWindowRequested,!quiet,!still,
              UserDefaults.standard.volatileDomain(forName:UserDefaults.argumentDomain)["focus.quietWindow"]==nil,
              let window=actionWindow.window,let root=window.rootViewController,
              let cover=root.presentedViewController,cover.viewIfLoaded?.window===window,
              let originalPlayer=media.snowReady(aperture:nil),cabin.mounted==nil,
              let music=native.musicOwner else {fail("original snow source or owner unavailable");return}
        if !store.session.isRunning {
            store.resetTimer();store.setMode(.countdown)
            store.configure(focus:25,rest:5,countdown:25);store.toggleTimer()
        }
        guard store.session.isRunning,let deadline=store.session.deadline,sound.prepareMixerPreview(scene:.snow) else {
            fail("original actual focus or dual sound preparation unavailable");return
        }
        sound.volume=0.36;sound.blendFraction=0.35
        sound.startSleepTimer(minutes:30,scene:.snow)
        guard await bridge.wait(seconds:20,condition:{sound.previewSleepControlAudio() != nil && sound.sleepTimer.isActive}),
              let audio=sound.previewSleepControlAudio(),let clock=native.normalTimelineOwner,
              media.snowReady(aperture:nil)==originalPlayer else {fail("actual original AV/dual audio/readout missing");return}
        let focus=store.session,sleep=sound.sleepTimer,revision=sound.sleepScheduleRevision,playback=sound.playbackControlIntent
        let sceneBefore=sceneKey,task=store.selectedTask,tasks=store.tasks,goal=store.focusIntention,arrival=store.arrivalSnapshot
        let originalQuiet=quiet,originalStill=still,originalTrain=trainJourney,originalPerspective=seatPerspectiveKey
        let originalVolume=sound.volume,originalBlend=sound.blendFraction
        let pause=FocusPrimaryControlIntent(session:focus)
        @MainActor func unchanged()->Bool {
            store.session==focus && store.session.deadline==deadline && store.tasks==tasks &&
                store.selectedTask==task && store.focusIntention==goal && store.arrivalSnapshot==arrival &&
                sound.sleepTimer==sleep && sound.sleepScheduleRevision==revision && sound.playbackControlIntent==playback &&
                sound.previewSleepControlAudio()==audio && sound.volume==originalVolume && sound.blendFraction==originalBlend &&
                sceneKey==sceneBefore && still==originalStill && trainJourney==originalTrain && seatPerspectiveKey==originalPerspective &&
                quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue &&
                actionWindow.foreground && actionWindow.window===window && root.presentedViewController===cover &&
                cover.viewIfLoaded?.window===window && coverIsPresented && visibleChrome &&
                native.musicOwner==music && native.singleTimeline(glance:false)
        }
        @MainActor func cleared()->Bool {
            cover.presentedViewController==nil && cover.transitionCoordinator==nil &&
                !cover.isBeingPresented && !cover.isBeingDismissed && !showSceneGallery
        }
        @MainActor func separatedFrame(_ area:WindowGlanceFrameArea)->WindowGlanceFrame? {
            let found=previewGlanceFrames.filter{$0.area==area}
            return found.count==1 ? found.first:nil
        }
        @MainActor func separatedLayout()->Bool {
            guard let aperture=cabin.mounted?.aperture,!aperture.portrait,
                  previewPlanViewport.width>previewPlanViewport.height,
                  let header=separatedFrame(.snowHeader),let musicBar=separatedFrame(.snowMusic),
                  let readout=separatedFrame(.snowReadout),let dock=separatedFrame(.snowDock),
                  let digits=separatedFrame(.snowClock),let goalFrame=separatedFrame(.snowGoal),
                  let primaryRect=primary.visibleRect(pause,window:window),
                  let clockPoints=digits.value.flatMap({Double($0)}),clockPoints>=38,
                  digits.rect.width>=120,digits.rect.height>=38,
                  let seconds=digits.seconds,seconds>0,
                  abs(seconds-focus.displaySeconds(at:.now))<=2 else {return false}
            let pane=CGRect(x:CGFloat(aperture.x),y:CGFloat(aperture.y),
                            width:CGFloat(aperture.width),height:CGFloat(aperture.height))
            let safe=previewPlanViewport.insetBy(dx:-1,dy:-1)
            let leftFrames=[header.rect,readout.rect,digits.rect,goalFrame.rect]
            let rightFrames=[musicBar.rect,dock.rect,primaryRect]
            func valid(_ rect:CGRect,left:Bool)->Bool {
                rect.width>0 && rect.height>0 && safe.contains(rect) &&
                    (left ? rect.maxX<=pane.minX-1:rect.minX>=pane.maxX+1)
            }
            let headerControls:[WindowGlanceFrameArea]=[.exit,.snowScene,.snowPlan,.snowQuiet,.snowChrome]
            guard leftFrames.allSatisfy({valid($0,left:true)}),rightFrames.allSatisfy({valid($0,left:false)}),
                  primaryRect.width>=43,primaryRect.height>=43,
                  dock.rect.insetBy(dx:-1,dy:-1).contains(primaryRect),
                  readout.rect.insetBy(dx:-1,dy:-1).contains(digits.rect),
                  readout.rect.insetBy(dx:-1,dy:-1).contains(goalFrame.rect) else {return false}
            let controls=headerControls.compactMap {separatedFrame($0)?.rect}
            guard controls.count==headerControls.count,
                  controls.allSatisfy({$0.width>=43 && $0.height>=43 && valid($0,left:true) &&
                      header.rect.insetBy(dx:-1,dy:-1).contains($0)}) else {return false}
            for i in controls.indices {
                for j in controls.indices where j>i {
                    if controls[i].insetBy(dx:0.5,dy:0.5).intersects(controls[j].insetBy(dx:0.5,dy:0.5)) {
                        return false
                    }
                }
            }
            return true
        }
        @MainActor func separationAbsent()->Bool {
            let areas:[WindowGlanceFrameArea]=[.snowHeader,.snowMusic,.snowReadout,.snowDock]
            return areas.allSatisfy {area in
                !previewGlanceFrames.contains(where:{$0.area==area})
            }
        }
        @MainActor func framed(_ landscape:Bool)->Bool {
            guard window.windowScene?.effectiveGeometry.interfaceOrientation.isLandscape==landscape,
                  snowWindowActive,snowWindowRequested,snowWindowAvailable,quiet==originalQuiet,
                  unchanged(),cleared(),controls.absent,controls.noBlack,
                  previewFocusDockMounted,
                  // The original helper may reveal its control if needed.
                  // The new layout must already have the real primary
                  // fully visible before that helper is allowed to run.
                  (!landscape || primary.visibleRect(pause,window:window) != nil),
                  primary.action(pause) != nil,
                  let mounted=cabin.mounted,mounted.aperture.portrait != landscape,
                  let expected=TrainJourneyPolicy.snowWindowAperture(width:Double(window.bounds.width),height:Double(window.bounds.height)),
                  abs(mounted.aperture.x-expected.x)<=1,abs(mounted.aperture.y-expected.y)<=1,
                  abs(mounted.aperture.width-expected.width)<=1,abs(mounted.aperture.height-expected.height)<=1,
                  !mounted.readingLamp,!mounted.rainGlass,!mounted.pauseReflection,
                  media.snowReady(aperture:mounted.aperture)==originalPlayer else {return false}
            return landscape ? separatedLayout():separationAbsent()
        }
        @MainActor func setWindow(from old:Bool) async->Bool {
            guard unchanged(),snowWindowAvailable,snowWindowRequested==old,snowWindowActive==old,
                  cleared(),controls.absent else {return false}
            showSceneGallery=true
            guard await bridge.wait(seconds:25,condition:{showSceneGallery && controls.reveal(on:old)}),
                  unchanged(),controls.choose(on:old),
                  await bridge.wait(seconds:30,condition:{
                      cleared() && controls.absent && snowWindowRequested != old &&
                          snowWindowActive != old && unchanged()
                  }) else {return false}
            return true
        }
        guard unchanged(),native.normalTimelineOwner==clock,bridge.publish("snow-train-original"),
              await setWindow(from:false),await bridge.wait(seconds:30,condition:{framed(false)}),
              native.normalTimelineOwner==clock,bridge.publish("snow-train-portrait-ready"),
              await bridge.wait(seconds:100,condition:{bridge.received("snow-train-portrait-captured")}),
              framed(false),native.normalTimelineOwner==clock,bridge.publish("snow-train-portrait-accepted"),
              let windowScene=window.windowScene else {fail("explicit portrait side pane, real fit or capture missing");return}
        root.setNeedsUpdateOfSupportedInterfaceOrientations();cover.setNeedsUpdateOfSupportedInterfaceOrientations()
        windowScene.requestGeometryUpdate(.iOS(interfaceOrientations:.landscape)) {error in
            Logger(subsystem:"com.focushaven.study",category:category).error("snow side-window landscape denied: \(error.localizedDescription,privacy:.public)")
        }
        guard await bridge.wait(seconds:35,condition:{framed(true)}),
              bridge.publish("snow-train-separated-ready"),bridge.publish("snow-train-landscape-ready"),
              await bridge.wait(seconds:100,condition:{bridge.received("snow-train-landscape-captured")}),
              framed(true),bridge.publish("snow-train-separated-accepted"),bridge.publish("snow-train-landscape-accepted"),
              await setWindow(from:true),
              await bridge.wait(seconds:25,condition:{
                  !snowWindowActive && cabin.mounted==nil && media.snowReady(aperture:nil)==originalPlayer &&
                      unchanged() && cleared() && primary.action(pause) != nil && separationAbsent()
              }),bridge.publish("snow-train-unframed") else {fail("landscape original 9:16 fit or explicit restore failed");return}
        guard await setWindow(from:false),await bridge.wait(seconds:25,condition:{framed(true)}) else {
            fail("second actual snow side pane missing");return
        }
        media.resetSnowRetirement()
        quiet=true
        guard await bridge.wait(seconds:30,condition:{
            quiet && !snowWindowRequested && !snowWindowAvailable && !snowWindowActive &&
                cabin.mounted==nil && controls.blackOnly && media.snowReleased(originalPlayer) &&
                unchanged() && cleared() && separationAbsent()
        }),bridge.publish("snow-train-quiet-released") else {fail("actual quiet retained original decoder or temporary cabin");return}
        quiet=originalQuiet
        guard await bridge.wait(seconds:30,condition:{
            !snowWindowRequested && !snowWindowActive && controls.noBlack && cabin.mounted==nil &&
                media.snowReady(aperture:nil).map{$0 != originalPlayer}==true &&
                unchanged() && cleared()
        }),let restored=media.snowReady(aperture:nil) else {fail("quiet restoration did not return one unframed original-source player");return}
        root.setNeedsUpdateOfSupportedInterfaceOrientations();cover.setNeedsUpdateOfSupportedInterfaceOrientations()
        windowScene.requestGeometryUpdate(.iOS(interfaceOrientations:.portrait)) {error in
            Logger(subsystem:"com.focushaven.study",category:category).error("snow side-window portrait denied: \(error.localizedDescription,privacy:.public)")
        }
        guard await bridge.wait(seconds:35,condition:{
            windowScene.effectiveGeometry.interfaceOrientation.isPortrait &&
                !snowWindowRequested && !snowWindowActive && cabin.mounted==nil && media.snowReady(aperture:nil)==restored &&
                unchanged() && cleared() && previewFocusDockMounted && primary.action(pause) != nil
        }),bridge.publish("snow-train-complete") else {fail("original portrait controls/window did not restore");return}
    }

    @MainActor private func runRainPaneCapture() async {
        guard ProcessInfo.processInfo.arguments.contains("--preview-rain-pane"),
              let bridge=PureControlsCaptureBridge(argument:"--standard-video-token",directoryPrefix:"standard-video-") else {return}
        let controls=CoastalWindowNativeSmoke.shared,media=StandardVideoCaptureSmoke.shared
        let cabin=CabinToneSmoke.shared,native=WindowGlanceNativeSmoke.shared
        let category="StandardVideoSmoke"
        @MainActor func fail(_ reason:String) {bridge.fail("actual rain pane: "+reason,category:category)}
        guard await bridge.wait(seconds:300,condition:{bridge.received("standard-complete") && bridge.received("rain-pane-start")}) else {return}
        let clock=ContinuousClock(),limit=clock.now.advanced(by:.seconds(45))
        @MainActor func remaining(_ predicate:()->Bool) async->Bool {
            let delta=clock.now.duration(to:limit).components
            let seconds=Double(delta.seconds)+Double(delta.attoseconds)/1e18
            guard seconds>0 else {return false}
            return await bridge.wait(seconds:seconds,condition:{clock.now<limit && predicate()})
        }
        guard await remaining({actionWindow.currentCoverOwner(requiresStable:true) != nil && native.musicOwner != nil}),
              scene == .window,rainPaneAvailable,!rainPaneRequested,!quiet,!still,
              let window=actionWindow.window,let root=window.rootViewController,
              let cover=root.presentedViewController,let windowScene=window.windowScene,
              windowScene.effectiveGeometry.interfaceOrientation.isPortrait,
              let music=native.musicOwner,let original=media.rainPaneReady(aperture:nil),cabin.mounted==nil else {
            fail("original standard rain source, current cover or Music owner missing");return
        }
        let baseline=LiveActivityReturnSmokeSnapshot.capture(store:store,sound:sound)
        let revision=sound.sleepScheduleRevision,audio=sound.previewSleepControlAudio(),tasks=store.tasks
        let perspective=seatPerspectiveKey,originalTrain=trainJourney
        guard audio != nil || sound.previewSleepControlStopped() else {fail("actual original audio identity unavailable");return}
        @MainActor func unchanged()->Bool {
            LiveActivityReturnSmokeSnapshot.capture(store:store,sound:sound)==baseline &&
                revision==sound.sleepScheduleRevision && sound.previewSleepControlAudio()==audio &&
                (audio != nil || sound.previewSleepControlStopped()) &&
                store.tasks==tasks && perspective==seatPerspectiveKey && originalTrain==trainJourney &&
                scene == .window && !quiet && !still && coverIsPresented && visibleChrome &&
                quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue &&
                actionWindow.foreground && actionWindow.window===window && window.isKeyWindow &&
                root.presentedViewController===cover && cover.viewIfLoaded?.window===window &&
                native.musicOwner==music
        }
        @MainActor func clear()->Bool {
            !showSceneGallery && controls.absent && cover.presentedViewController==nil && cover.transitionCoordinator==nil
        }
        @MainActor func framed(landscape:Bool)->Bool {
            guard unchanged(),clear(),rainPaneActive,rainPaneRequested,
                  windowScene.effectiveGeometry.interfaceOrientation.isLandscape==landscape,
                  let mounted=cabin.mounted,let expected=TrainJourneyPolicy.coastalAperture(
                    width:Double(window.bounds.width),height:Double(window.bounds.height)),
                  mounted.aperture.portrait != landscape,
                  abs(mounted.aperture.x-expected.x)<=1,abs(mounted.aperture.y-expected.y)<=1,
                  abs(mounted.aperture.width-expected.width)<=1,abs(mounted.aperture.height-expected.height)<=1,
                  !mounted.readingLamp,!mounted.rainGlass,
                  media.rainPaneReady(aperture:mounted.aperture)==original else {return false}
            return true
        }
        @MainActor func choose(from old:Bool) async->Bool {
            guard unchanged(),clear(),rainPaneRequested==old else {return false}
            showSceneGallery=true
            guard await remaining({controls.reveal(on:old)}),unchanged(),controls.choose(on:old),
                  await remaining({clear() && rainPaneRequested != old && unchanged()}) else {return false}
            return true
        }
        guard unchanged(),bridge.publish("rain-pane-original"),await choose(from:false),
              await remaining({framed(landscape:false)}),bridge.publish("rain-pane-portrait-ready"),
              await remaining({bridge.received("rain-pane-portrait-captured")}),
              framed(landscape:false),bridge.publish("rain-pane-portrait-accepted") else {
            fail("original native pane, 16:9 portrait or exact same-player capture rejected");return
        }
        root.setNeedsUpdateOfSupportedInterfaceOrientations();cover.setNeedsUpdateOfSupportedInterfaceOrientations()
        windowScene.requestGeometryUpdate(.iOS(interfaceOrientations:.landscape)) {error in
            Logger(subsystem:"com.focushaven.study",category:category).error("rain pane landscape denied: \(error.localizedDescription,privacy:.public)")
        }
        guard await remaining({framed(landscape:true)}),bridge.publish("rain-pane-landscape-verified"),
              await choose(from:true),await remaining({clear() && !rainPaneActive && cabin.mounted==nil &&
                media.rainPaneReady(aperture:nil)==original && unchanged()}) else {
            fail("actual landscape native full source or same-player unframe rejected");return
        }
        root.setNeedsUpdateOfSupportedInterfaceOrientations();cover.setNeedsUpdateOfSupportedInterfaceOrientations()
        windowScene.requestGeometryUpdate(.iOS(interfaceOrientations:.portrait)) {error in
            Logger(subsystem:"com.focushaven.study",category:category).error("rain pane portrait return denied: \(error.localizedDescription,privacy:.public)")
        }
        guard await remaining({windowScene.effectiveGeometry.interfaceOrientation.isPortrait && clear() &&
            !rainPaneActive && cabin.mounted==nil && media.rainPaneReady(aperture:nil)==original && unchanged()}),
              bridge.publish("rain-pane-complete") else {fail("actual original portrait/source/state not restored");return}
    }

    @MainActor private func runCoastalWindowCapture() async {
        guard ProcessInfo.processInfo.arguments.contains("--preview-coastal-window"),
              let bridge=PureControlsCaptureBridge(argument:"--standard-video-token",directoryPrefix:"standard-video-") else {return}
        let category="StandardVideoSmoke",controls=CoastalWindowNativeSmoke.shared
        let media=StandardVideoCaptureSmoke.shared,cabin=CabinToneSmoke.shared,native=WindowGlanceNativeSmoke.shared
        @MainActor func fail(_ reason:String) {bridge.fail("actual coastal window: "+reason,category:category)}
        // Keep the original standard-ocean screenshot and entire ordinary
        // same-player receipt first, before establishing this separate test.
        guard await bridge.wait(seconds:300,condition:{
            bridge.received("standard-complete") && bridge.received("coast-start")
        }),
              scene == .ocean,coastalWindowAvailable,!coastalWindowRequested,!quiet,!still,
              UserDefaults.standard.volatileDomain(forName:UserDefaults.argumentDomain)["focus.quietWindow"]==nil,
              let window=actionWindow.window,let root=window.rootViewController,
              let cover=root.presentedViewController,cover.viewIfLoaded?.window===window,
              let originalPlayer=media.coastReady(aperture:nil),cabin.mounted==nil,
              let music=native.musicOwner else {fail("original lawful night-ocean, cover or source missing");return}
        if !store.session.isRunning {
            store.resetTimer();store.setMode(.countdown)
            store.configure(focus:25,rest:5,countdown:25);store.toggleTimer()
        }
        guard store.session.isRunning,let deadline=store.session.deadline,sound.prepareMixerPreview(scene:.ocean) else {
            fail("independent actual focus or audio setup missing");return
        }
        sound.volume=0.36;sound.blendFraction=0.35
        sound.startSleepTimer(minutes:30,scene:.ocean)
        guard await bridge.wait(seconds:20,condition:{sound.previewSleepControlAudio() != nil && sound.sleepTimer.isActive}),
              let audio=sound.previewSleepControlAudio(),let clock=native.normalTimelineOwner,
              media.coastReady(aperture:nil)==originalPlayer else {fail("dual real sound or normal readout missing");return}
        let originalFocus=store.session,originalSleep=sound.sleepTimer,revision=sound.sleepScheduleRevision
        let originalScene=sceneKey,originalTasks=store.tasks,originalQuiet=quiet,originalStill=still
        let originalTrain=trainJourney,originalPerspective=seatPerspectiveKey
        @MainActor func unchanged()->Bool {
            store.session==originalFocus && store.session.deadline==deadline && store.tasks==originalTasks &&
                sound.sleepTimer==originalSleep && sound.sleepScheduleRevision==revision &&
                sound.previewSleepControlAudio()==audio && sceneKey==originalScene && still==originalStill &&
                trainJourney==originalTrain && seatPerspectiveKey==originalPerspective &&
                quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue &&
                actionWindow.foreground && actionWindow.window===window && root.presentedViewController===cover &&
                cover.viewIfLoaded?.window===window && coverIsPresented && visibleChrome &&
                native.musicOwner==music && native.singleTimeline(glance:false)
        }
        @MainActor func galleryCleared()->Bool {
            cover.presentedViewController==nil && cover.transitionCoordinator==nil &&
                !cover.isBeingPresented && !cover.isBeingDismissed && !showSceneGallery
        }
        @MainActor func framed(_ landscape:Bool)->Bool {
            guard let scene=window.windowScene,scene.effectiveGeometry.interfaceOrientation.isLandscape==landscape,
                  coastalWindowActive,coastalWindowRequested,coastalWindowAvailable,quiet==originalQuiet,
                  unchanged(),galleryCleared(),controls.absent,controls.noBlack,
                  let mounted=cabin.mounted,mounted.aperture.portrait != landscape,
                  let expected=TrainJourneyPolicy.coastalAperture(width:Double(window.bounds.width),height:Double(window.bounds.height)),
                  abs(mounted.aperture.x-expected.x)<=1,abs(mounted.aperture.y-expected.y)<=1,
                  abs(mounted.aperture.width-expected.width)<=1,abs(mounted.aperture.height-expected.height)<=1,
                  !mounted.readingLamp,!mounted.rainGlass,
                  media.coastReady(aperture:mounted.aperture)==originalPlayer else {return false}
            return true
        }
        @MainActor func setCoast(from old:Bool) async->Bool {
            guard unchanged(),coastalWindowAvailable,coastalWindowRequested==old,coastalWindowActive==old,
                  galleryCleared(),controls.absent else {return false}
            showSceneGallery=true
            guard await bridge.wait(seconds:25,condition:{showSceneGallery && controls.reveal(on:old)}),
                  unchanged(),controls.choose(on:old),
                  await bridge.wait(seconds:30,condition:{
                      galleryCleared() && controls.absent && coastalWindowRequested != old &&
                          coastalWindowActive != old && unchanged()
                  }) else {return false}
            return true
        }
        guard unchanged(),native.normalTimelineOwner==clock,bridge.publish("coast-original"),
              await setCoast(from:false),await bridge.wait(seconds:30,condition:{framed(false)}),
              native.normalTimelineOwner==clock,bridge.publish("coast-portrait-ready"),
              await bridge.wait(seconds:100,condition:{bridge.received("coast-portrait-captured")}),
              framed(false),native.normalTimelineOwner==clock,bridge.publish("coast-portrait-accepted"),
              let windowScene=window.windowScene else {fail("actual portrait geometry, explicit gallery or capture missing");return}
        root.setNeedsUpdateOfSupportedInterfaceOrientations();cover.setNeedsUpdateOfSupportedInterfaceOrientations()
        windowScene.requestGeometryUpdate(.iOS(interfaceOrientations:.landscape)) {error in
            Logger(subsystem:"com.focushaven.study",category:category).error("coastal landscape request denied: \(error.localizedDescription,privacy:.public)")
        }
        guard await bridge.wait(seconds:35,condition:{framed(true)}),
              bridge.publish("coast-landscape-ready"),
              await bridge.wait(seconds:100,condition:{bridge.received("coast-landscape-captured")}),
              framed(true),bridge.publish("coast-landscape-accepted"),
              await setCoast(from:true),
              await bridge.wait(seconds:25,condition:{
                  !coastalWindowActive && cabin.mounted==nil && media.coastReady(aperture:nil)==originalPlayer &&
                      unchanged() && galleryCleared()
              }),bridge.publish("coast-unframed") else {fail("actual landscape or explicit return lost original player, clock or scene");return}
        // Re-enter through the same real gallery control. The existing
        // explicit quiet binding must release the sole source and cabin.
        guard await setCoast(from:false),await bridge.wait(seconds:25,condition:{framed(true)}) else {
            fail("actual second native coast entry missing");return
        }
        media.resetCoastalRetirement()
        quiet=true
        guard await bridge.wait(seconds:30,condition:{
            quiet && !coastalWindowRequested && !coastalWindowAvailable && !coastalWindowActive &&
                cabin.mounted==nil && controls.blackOnly && media.coastReleased(originalPlayer) &&
                unchanged() && galleryCleared()
        }),bridge.publish("coast-quiet-released") else {fail("quiet retained a native media player or temporary cabin");return}
        quiet=originalQuiet
        guard await bridge.wait(seconds:30,condition:{
            !coastalWindowRequested && !coastalWindowActive && controls.noBlack && cabin.mounted==nil &&
                media.coastReady(aperture:nil).map{$0 != originalPlayer}==true &&
                unchanged() && galleryCleared()
        }),let restoredPlayer=media.coastReady(aperture:nil) else {fail("quiet restoration unexpectedly enabled coastal view or changed state");return}
        root.setNeedsUpdateOfSupportedInterfaceOrientations();cover.setNeedsUpdateOfSupportedInterfaceOrientations()
        windowScene.requestGeometryUpdate(.iOS(interfaceOrientations:.portrait)) {error in
            Logger(subsystem:"com.focushaven.study",category:category).error("coastal portrait return denied: \(error.localizedDescription,privacy:.public)")
        }
        guard await bridge.wait(seconds:35,condition:{
            windowScene.effectiveGeometry.interfaceOrientation.isPortrait && !coastalWindowRequested && !coastalWindowActive &&
                controls.noBlack && cabin.mounted==nil && media.coastReady(aperture:nil)==restoredPlayer &&
                unchanged() && galleryCleared()
        }),bridge.publish("coast-complete") else {fail("original portrait return after quiet failed");return}
        await verifyCoastalGlance(bridge:bridge)
    }

    @MainActor private func verifyCoastalGlance(bridge:PureControlsCaptureBridge) async {
        guard await bridge.wait(seconds:120,condition:{bridge.received("coast-glance-start")}),
              bridge.received("coast-complete") else {return}
        let category="StandardVideoSmoke",media=StandardVideoCaptureSmoke.shared,cabin=CabinToneSmoke.shared
        let coast=CoastalWindowNativeSmoke.shared,glance=CoastalGlanceNativeSmoke.shared,native=WindowGlanceNativeSmoke.shared
        let focus=store.session,arrival=store.arrivalSnapshot,tasks=store.tasks,goal=store.focusIntention,task=store.selectedTask
        let sleep=sound.sleepTimer,revision=sound.sleepScheduleRevision,playback=sound.playbackControlIntent
        let plan=planPresentation,wide=widePlanVisible,chrome=showChrome,details=soundDetails,perspective=seatPerspectiveKey
        guard focus.isRunning,focus.isStudyPhase,let deadline=focus.deadline,sleep.isActive,
              let audio=sound.previewSleepControlAudio(),let music=native.musicOwner,
              let window=actionWindow.window,let root=window.rootViewController,let cover=root.presentedViewController,
              let sceneWindow=window.windowScene,sceneWindow.effectiveGeometry.interfaceOrientation.isPortrait,
              let originalPlayer=media.coastReady(aperture:nil),!coastalWindowRequested,coastalWindowAvailable,
              visibleChrome,!showSceneGallery,cabinReadout==nil,coast.absent,glance.absent(.entry),
              cover.presentedViewController==nil else {
            bridge.fail("actual original coastal state after archive unavailable",category:category);return
        }
        @MainActor func unchanged()->Bool {
            store.session==focus && store.session.deadline==deadline && store.arrivalSnapshot==arrival &&
                store.tasks==tasks && store.focusIntention==goal && store.selectedTask==task &&
                sound.sleepTimer==sleep && sound.sleepScheduleRevision==revision && sound.playbackControlIntent==playback &&
                sound.previewSleepControlAudio()==audio && scene == .ocean && !quiet && !still &&
                trainJourney && !useRainVideo && !useBilibili && seatPerspectiveKey==perspective &&
                planPresentation==plan && widePlanVisible==wide && showChrome==chrome && soundDetails==details &&
                native.musicOwner==music && coverIsPresented && actionWindow.foreground &&
                actionWindow.window===window && root.presentedViewController===cover &&
                cover.viewIfLoaded?.window===window
        }
        @MainActor func framed()->Bool {
            guard let exterior=cabin.mounted,coastalWindowActive,!exterior.readingLamp,!exterior.rainGlass else {return false}
            return media.coastReady(aperture:exterior.aperture)==originalPlayer
        }
        @MainActor func cleared()->Bool {
            !showSceneGallery && cover.presentedViewController==nil && cover.transitionCoordinator==nil
        }
        @MainActor func normal()->Bool {
            unchanged() && framed() && visibleChrome && cabinReadout==nil &&
                native.singleTimeline(glance:false) && previewFocusDockMounted && cleared()
        }
        // Real UIKit owner and the same unchanged Core geometry/clock
        // eligibility. The production gallery must still mount and execute
        // its own real currently-rendered action; never use the stale
        // phase of this retained async View as a native owner observation.
        @MainActor func nativeCandidate()->Bool {
            guard actionWindow.foreground,window.isKeyWindow,!window.isHidden,
                  root.presentedViewController===cover,cover.viewIfLoaded?.window===window,
                  !cover.isBeingDismissed,!cover.isBeingPresented,
                  sceneWindow.effectiveGeometry.interfaceOrientation.isPortrait else {return false}
            return FocusWindowGlancePolicy.coastalEligible(session:store.session,at:.now,selected:coastalWindowActive,
                train:trainJourney,quiet:quiet,still:still,sceneKey:sceneKey,
                localVideo:useRainVideo,onlineVideo:useBilibili,accessibility:dynamicType.isAccessibilitySize,
                width:Double(window.bounds.width),height:Double(window.bounds.height))
        }
        @MainActor func rejectCoast(_ stage:String) {
            let layout="show=\(showSceneGallery) cleared=\(cleared()) visibleChrome=\(visibleChrome) ticketAbsent=\(cabinReadout==nil) timeline=\(native.singleTimeline(glance:false)) dock=\(previewFocusDockMounted) requested=\(coastalWindowRequested) active=\(coastalWindowActive)"
            let owner="foreground=\(actionWindow.foreground) key=\(window.isKeyWindow) hidden=\(window.isHidden) phase=\(scenePhase) orientation=\(sceneWindow.effectiveGeometry.interfaceOrientation.rawValue) window=\(window.bounds) accessibility=\(dynamicType.isAccessibilitySize) retainedEligible=\(coastalGlanceAvailable) nativeCandidate=\(nativeCandidate())"
            let state="unchanged=\(unchanged()) focus=\(store.session==focus) sleep=\(sound.sleepTimer==sleep) audio=\(sound.previewSleepControlAudio()==audio) music=\(native.musicOwner==music) framed=\(framed())"
            let exterior=String(describing:cabin.mounted?.aperture)
            let mediaStatus=media.coastDiagnostic(aperture:cabin.mounted?.aperture,original:originalPlayer)
            bridge.fail("actual coastal gallery \(stage): \(layout); \(owner); \(state); aperture=\(exterior); \(mediaStatus); \(coast.diagnostic)",category:category)
        }
        showSceneGallery=true
        guard await bridge.wait(seconds:25,condition:{showSceneGallery && unchanged() && coast.reveal(on:false)}) else {
            rejectCoast("entry mount or original state");return
        }
        guard coast.choose(on:false) else {
            rejectCoast("explicit framed choice rejected");return
        }
        guard await bridge.wait(seconds:30,condition:{normal() && nativeCandidate()}),
              bridge.publish("coast-glance-original") else {
            rejectCoast("framed restore or eligible compact layout");return
        }
        @MainActor func enter()->Bool {
            guard let action=glance.action(.entry,reveal:true),showSceneGallery,unchanged(),framed() else {return false}
            action();return true
        }
        @MainActor func openGlance() async->Bool {
            guard normal(),nativeCandidate(),glance.absent(.entry) else {return false}
            showSceneGallery=true
            guard await bridge.wait(seconds:25,condition:{
                      showSceneGallery && unchanged() && framed() && glance.action(.entry,reveal:true) != nil
                  }),enter() else {return false}
            return await bridge.wait(seconds:25,condition:{compact()})
        }
        @MainActor func one(_ area:WindowGlanceFrameArea)->WindowGlanceFrame? {
            let frames=previewGlanceFrames.filter{$0.area==area}
            return frames.count==1 ? frames.first:nil
        }
        @MainActor func compact()->Bool {
            guard unchanged(),framed(),nativeCandidate(),windowGlanceRequested,
                  cleared(),glance.absent(.entry),glance.action(.restore) != nil,
                  native.singleTimeline(glance:true),!previewFocusDockMounted,pureFocusMounted == .pause,
                  let exterior=cabin.mounted,let ticket=one(.ticket),let clock=one(.clock),let goal=one(.goal),
                  let restore=one(.restore),let control=one(.safeControl),let exit=one(.exit),
                  let musicFrame=previewPlanFrames.first(where:{$0.area == .music}),
                  previewPlanFrames.filter({$0.area == .music}).count==1,
                  !previewPlanFrames.contains(where:{$0.area == .panel}),
                  let actual=clock.seconds,previewPlanViewport.width>0,previewPlanViewport.height>0 else {return false}
            let opening=CGRect(x:window.bounds.minX+CGFloat(exterior.aperture.x),
                y:window.bounds.minY+CGFloat(exterior.aperture.y),width:CGFloat(exterior.aperture.width),height:CGFloat(exterior.aperture.height))
            let safe=previewPlanViewport.insetBy(dx:-2,dy:-2),card=ticket.rect.insetBy(dx:-1,dy:-1)
            let controls=[restore.rect,control.rect,exit.rect]
            let now=Date.now
            let journey=FocusJourney(session:focus,intention:store.focusIntention,taskTitle:task?.title,at:now)
            let stationMatches:Bool
            if let title=journey.routePresentation.glance?.compactCurrentTitle {
                stationMatches=one(.station).map{card.contains($0.rect) && $0.value==title}==true
            } else {stationMatches=one(.station)==nil}
            return ticket.rect.width>0 && ticket.rect.width<=246 && ticket.rect.height>0 && ticket.rect.height<=125 &&
                ticket.rect.minY>=opening.maxY && ticket.rect.intersection(opening).isEmpty &&
                ticket.rect.maxY<=musicFrame.rect.minY+2 && safe.contains(ticket.rect) && safe.contains(musicFrame.rect) &&
                card.contains(clock.rect) && card.contains(goal.rect) &&
                abs(actual-focus.displaySeconds(at:now))<=2 && goal.value==journey.destination &&
                stationMatches &&
                controls.allSatisfy{safe.contains($0) && $0.width>=43.5 && $0.height>=43.5 && $0.maxY<=ticket.rect.minY+2} &&
                restore.rect.intersection(control.rect).isEmpty && restore.rect.intersection(exit.rect).isEmpty &&
                exit.rect.intersection(control.rect).isEmpty
        }
        @MainActor func compactDetail()->String {
            let geometry=previewGlanceFrames.map{"\($0.area):\($0.rect)"}.joined(separator:" | ")
            return "retainedEligible=\(coastalGlanceAvailable) nativeCandidate=\(nativeCandidate()) requested=\(windowGlanceRequested) retainedActive=\(windowGlanceActive) unchanged=\(unchanged()) media=\(framed()) galleryCleared=\(cleared()) timeline=\(native.singleTimeline(glance:true)) dock=\(previewFocusDockMounted) viewport=\(previewPlanViewport) aperture=\(String(describing:cabin.mounted?.aperture)) frames=[\(geometry)]"
        }
        guard await openGlance(),bridge.publish("coast-glance-portrait-ready"),
              await bridge.wait(seconds:100,condition:{bridge.received("coast-glance-portrait-captured")}),
              compact(),bridge.publish("coast-glance-portrait-accepted"),
              let restore=glance.action(.restore) else {
            bridge.fail("actual compact coastal ticket did not clear the real panorama or preserve the original states: "+compactDetail(),category:category);return
        }
        restore()
        guard await bridge.wait(seconds:25,condition:{normal() && glance.absent(.restore)}),
              bridge.publish("coast-glance-restored"),await openGlance() else {
            bridge.fail("actual coastal compact restore or repeat entry rejected",category:category);return
        }
        // A wide short window is not promised enough space below the
        // original panorama. Return to original controls on real rotation.
        root.setNeedsUpdateOfSupportedInterfaceOrientations();cover.setNeedsUpdateOfSupportedInterfaceOrientations()
        sceneWindow.requestGeometryUpdate(.iOS(interfaceOrientations:.landscape)) {error in
            Logger(subsystem:"com.focushaven.study",category:category).error("coastal glance landscape denied: \(error.localizedDescription,privacy:.public)")
        }
        guard await bridge.wait(seconds:35,condition:{
                  sceneWindow.effectiveGeometry.interfaceOrientation.isLandscape && !nativeCandidate() &&
                      normal() && glance.absent(.restore) && !requestWindowGlance(displayed:focus)
              }),bridge.publish("coast-glance-landscape-fallback") else {
            bridge.fail("actual landscape did not restore original controls and same coastal player",category:category);return
        }
        root.setNeedsUpdateOfSupportedInterfaceOrientations();cover.setNeedsUpdateOfSupportedInterfaceOrientations()
        sceneWindow.requestGeometryUpdate(.iOS(interfaceOrientations:.portrait)) {error in
            Logger(subsystem:"com.focushaven.study",category:category).error("coastal glance portrait denied: \(error.localizedDescription,privacy:.public)")
        }
        guard await bridge.wait(seconds:35,condition:{
                  sceneWindow.effectiveGeometry.interfaceOrientation.isPortrait && normal() &&
                      nativeCandidate() && glance.absent(.restore)
              }),bridge.publish("coast-glance-complete") else {
            bridge.fail("coastal portrait return re-entered compact mode or changed native states",category:category);return
        }
    }

    @MainActor private func runPureFocusCapture() async {
        guard ProcessInfo.processInfo.arguments.contains("--preview-clean-stage"),
              let bridge=PureControlsCaptureBridge() else {return}
        let category="FocusStageSmoke"
        let log=Logger(subsystem:"com.focushaven.study",category:category)
        // Capture only after the actual normal dock and running Pause are
        // mounted; a disappearing ViewThatFits candidate cannot clear another
        // instance's evidence. The same real session must survive the host ack.
        guard await bridge.wait(seconds:60,condition:{
            showChrome && previewFocusDockMounted && store.session.isRunning &&
                FocusPureControlIntent(session:store.session)?.action == .pause &&
                bridge.received("focus-clean-stage") && bridge.received("focus-clean-cabin") &&
                bridge.received("focus-visible-clock") && bridge.received("focus-covered-clock")
        }) else {
            log.error("normal focus readiness: chrome=\(showChrome) docks=\(previewFocusDockIDs.count) running=\(store.session.isRunning)")
            bridge.fail("original actual focus dock or running Pause did not mount",category:category);return
        }
        let original=store.session
        let originalScene=sceneKey,originalQuiet=quiet,originalStill=still
        guard bridge.publish("focus-original-ready"),
              await bridge.wait(seconds:240,condition:{bridge.received("original-captured")}) else {
            bridge.fail("original focus screenshot acknowledgment missing",category:category);return
        }
        guard showChrome,previewFocusDockMounted,store.session==original,store.session.isRunning,
              FocusPureControlIntent(session:store.session)?.action == .pause,
              sceneKey==originalScene,quiet==originalQuiet,still==originalStill else {
            log.error("normal focus ack: chrome=\(showChrome) docks=\(previewFocusDockIDs.count) running=\(store.session.isRunning) sameSession=\(store.session==original)")
            bridge.fail("original focus screenshot did not preserve mounted dock and actual session",category:category);return
        }
        log.notice("original focus screenshot acknowledged with live dock and same actual running session")
        guard bridge.publish("focus-original-accepted") else {
            bridge.fail("could not preserve actual original focus evidence",category:category);return
        }
        guard sound.prepareMixerPreview(scene:scene) else {
            bridge.fail("distinct original mixer fixture unavailable",category:category);return
        }
        sound.startSleepTimer(minutes:30,scene:scene)
        guard await bridge.wait(seconds:20,condition:{sound.previewSleepControlAudio() != nil}),
              let audio=sound.previewSleepControlAudio(),sound.sleepTimer.isActive,
              store.session==original else {
            bridge.fail("independent real sleep and audio setup missing",category:category);return
        }
        let sleep=sound.sleepTimer
        func unaffected()->Bool {
            sound.sleepTimer==sleep && sound.previewSleepControlAudio()==audio &&
                sceneKey==originalScene && quiet==originalQuiet && still==originalStill
        }
        showChrome=false
        guard await bridge.wait(seconds:25,condition:{
            !showChrome && !previewFocusDockMounted && pureFocusMounted == .pause
        }),store.session==original,unaffected(),
              let pause=FocusPureControlIntent(session:store.session),pause.action == .pause else {
            bridge.fail("actual hidden focus pause action missing",category:category);return
        }
        let pausedAt=Date.now
        var paused=original
        paused.pause(at:pausedAt)
        guard store.performPureControl(pause,at:pausedAt),store.session==paused,!paused.isRunning,
              !paused.finishedCountdown,paused.elapsed>0,unaffected(),
              await bridge.wait(seconds:25,condition:{
                  pureFocusMounted == .resume && !previewFocusDockMounted && !showChrome &&
                      bridge.received("focus-paused-readout")
              }),bridge.publish("pure-ready") else {
            bridge.fail("actual hidden focus pause or resume action invalid",category:category);return
        }
        log.notice("pure focus actual hidden dock and mounted resume reflect exact real pause")
        guard await bridge.wait(seconds:120,condition:{bridge.received("pure-captured")}),
              store.session==paused,unaffected(),!showChrome,!previewFocusDockMounted,
              pureFocusMounted == .resume else {
            bridge.fail("pure focus screenshot did not preserve real paused stage",category:category);return
        }
        if ProcessInfo.processInfo.arguments.contains("--pure-toolbar-stress") {
            previewToolbarStress=true
            guard await bridge.wait(seconds:25,condition:{
                bridge.received("toolbar-stress-layout") && pureFocusMounted == .resume &&
                    !previewFocusDockMounted && !showChrome
            }),store.session==paused,unaffected(),bridge.publish("stress-ready"),
                  await bridge.wait(seconds:120,condition:{bridge.received("stress-captured")}),
                  previewToolbarStress,pureFocusMounted == .resume,store.session==paused,unaffected() else {
                bridge.fail("focus AX5 narrow toolbar capture was not real paused stage",category:category);return
            }
            previewToolbarStress=false
            guard await bridge.wait(seconds:25,condition:{pureFocusMounted == .resume && !showChrome}),
                  store.session==paused,unaffected() else {
                bridge.fail("focus normal size did not preserve paused stage",category:category);return
            }
            log.notice("pure focus AX5 constrained toolbar screenshot acknowledged without changing real paused session")
            guard bridge.publish("focus-stress-accepted") else {
                bridge.fail("could not preserve actual focus AX5 evidence",category:category);return
            }
        }
        if UIDevice.current.userInterfaceIdiom == .phone,
           ProcessInfo.processInfo.arguments.contains("--preview-window-glance") {
            let native=WindowGlanceNativeSmoke.shared,cabin=CabinToneSmoke.shared,entry=SeatAwayNativeSmoke.shared
            let originalGoal=store.focusIntention,originalTask=store.selectedTask,originalTasks=store.tasks
            let originalArrival=store.arrivalSnapshot,revision=sound.sleepScheduleRevision
            let originalPlan=planPresentation,originalWide=widePlanVisible,originalDetails=soundDetails
            guard paused.activeRoute==nil,store.session==paused,!paused.isRunning,unaffected() else {
                bridge.fail("actual single paused stage unavailable for leave seat: route=\(paused.activeRoute != nil) pausedSame=\(store.session==paused) running=\(paused.isRunning) unchanged=\(unaffected())",category:category);return
            }
            // Pure/AX restoration can replace the SwiftUI mount briefly.
            // Restore normal chrome before requiring one current real owner,
            // using eight seconds from the existing 35-second ready budget.
            showChrome=true
            guard await bridge.wait(seconds:8,condition:{
                store.session==paused && unaffected() && store.focusIntention==originalGoal &&
                    store.selectedTask==originalTask && store.tasks==originalTasks &&
                    store.arrivalSnapshot==originalArrival && sound.sleepScheduleRevision==revision &&
                    planPresentation==originalPlan && widePlanVisible==originalWide && soundDetails==originalDetails &&
                    coverIsPresented && actionWindow.currentCoverOwner(requiresStable:true) != nil &&
                    native.musicOwner != nil
            }),let musicOwner=native.musicOwner else {
                bridge.fail("actual paused leave-seat owner unavailable: musicMounts=\(native.musicOwnerCount) cover=\(coverIsPresented) nativeCover=\(actionWindow.currentCoverOwner(requiresStable:true) != nil) foreground=\(actionWindow.foreground) pausedSame=\(store.session==paused) unchanged=\(unaffected())",category:category);return
            }
            @MainActor func samePaused()->Bool {
                store.session==paused && store.session.activeRoute==nil && !store.session.isRunning &&
                    store.focusIntention==originalGoal && store.selectedTask==originalTask && store.tasks==originalTasks &&
                    store.arrivalSnapshot==originalArrival && unaffected() && sound.sleepScheduleRevision==revision &&
                    planPresentation==originalPlan && widePlanVisible==originalWide && soundDetails==originalDetails &&
                    native.musicOwner==musicOwner && coverIsPresented && actionWindow.foreground
            }
            @MainActor func orientation(_ landscape:Bool)->Bool {
                guard let scene=actionWindow.window?.windowScene,let window=actionWindow.window else {return false}
                return landscape ? scene.effectiveGeometry.interfaceOrientation.isLandscape && window.bounds.width>window.bounds.height :
                    scene.effectiveGeometry.interfaceOrientation.isPortrait && window.bounds.height>window.bounds.width
            }
            @MainActor func rotate(_ landscape:Bool)->Bool {
                guard let window=actionWindow.window,let scene=window.windowScene,let root=window.rootViewController,
                      let cover=root.presentedViewController,cover.viewIfLoaded?.window===window else {return false}
                root.setNeedsUpdateOfSupportedInterfaceOrientations();cover.setNeedsUpdateOfSupportedInterfaceOrientations()
                scene.requestGeometryUpdate(.iOS(interfaceOrientations:landscape ? .landscape:.portrait)) {error in
                    Logger(subsystem:"com.focushaven.study",category:category).error("actual leave-seat rotation denied: \(error.localizedDescription,privacy:.public)")
                }
                return true
            }
            @MainActor func normalReady(_ landscape:Bool)->Bool {
                guard orientation(landscape),samePaused(),cabinReadout==nil,showChrome,
                      native.singleTimeline(glance:false),native.musicPrivacyOnly(false),
                      previewFocusDockMounted,entry.ready(.enter),
                      let exterior=cabin.mounted else {return false}
                return cabin.captureBaseline(tone:exterior.tone,landscape:landscape,perspective:exterior.perspective)
            }
            @MainActor func one(_ area:WindowGlanceFrameArea)->WindowGlanceFrame? {
                let actual=previewGlanceFrames.filter{$0.area==area}
                return actual.count==1 ? actual.first:nil
            }
            @MainActor func awayReady(_ landscape:Bool)->Bool {
                guard orientation(landscape),samePaused(),seatAwayActive,seatAwayRequested,
                      native.noTimeline,native.musicPrivacyOnly(true),!previewFocusDockMounted,pureFocusMounted == .resume,
                      !previewGlanceFrames.contains(where:{$0.area == .clock || $0.area == .goal || $0.area == .station}),
                      cabin.measuredExteriorReleased,entry.ready(.restore),
                      let ticket=one(.ticket),let status=one(.seatStatus),let restore=one(.restore),
                      let resume=one(.safeControl),let exit=one(.exit),
                      let music=previewPlanFrames.first(where:{$0.area == .music}),
                      previewPlanFrames.filter({$0.area == .music}).count==1,
                      !previewPlanFrames.contains(where:{$0.area == .panel}) else {return false}
                let safe=previewPlanViewport.insetBy(dx:-2,dy:-2)
                let controls=[restore.rect,resume.rect,exit.rect]
                return ticket.rect.width>0 && ticket.rect.height>0 && safe.contains(ticket.rect) &&
                    safe.contains(music.rect) && ticket.rect.insetBy(dx:-1,dy:-1).contains(status.rect) &&
                    status.value=="已暂停" && ticket.rect.maxY<=music.rect.minY+2 &&
                    controls.allSatisfy{safe.contains($0) && $0.width>=43.5 && $0.height>=43.5 && $0.maxY<=ticket.rect.minY+2} &&
                    restore.rect.intersection(resume.rect).isEmpty && restore.rect.intersection(exit.rect).isEmpty &&
                    exit.rect.intersection(resume.rect).isEmpty
            }
            guard await bridge.wait(seconds:27,condition:{normalReady(false)}),
                  !requestSeatAway(displayed:original),entry.choose(.enter),
                  await bridge.wait(seconds:35,condition:{awayReady(false)}),
                  bridge.publish("seat-away-portrait-ready"),
                  await bridge.wait(seconds:100,condition:{bridge.received("seat-away-portrait-captured")}),
                  awayReady(false),bridge.publish("seat-away-portrait-accepted"),
                  entry.choose(.restore),await bridge.wait(seconds:45,condition:{normalReady(false)}),
                  bridge.publish("seat-away-portrait-restored") else {
                bridge.fail("actual single paused seat portrait release, owner, capture or restore failed",category:category);return
            }
            guard rotate(true),await bridge.wait(seconds:55,condition:{normalReady(true)}),
                  entry.choose(.enter),await bridge.wait(seconds:40,condition:{awayReady(true)}),
                  bridge.publish("seat-away-landscape-released"),entry.choose(.restore),
                  await bridge.wait(seconds:45,condition:{normalReady(true)}),
                  bridge.publish("seat-away-landscape-restored"),
                  rotate(false),await bridge.wait(seconds:50,condition:{normalReady(false)}),
                  bridge.publish("seat-away-portrait-returned") else {
                bridge.fail("actual single paused seat landscape AV release/geometry or restored portrait failed",category:category);return
            }
            // Continue the original pure-mode test with the original exact
            // paused session, never treating display restoration as resume.
            showChrome=false
            guard await bridge.wait(seconds:25,condition:{
                pureFocusMounted == .resume && !previewFocusDockMounted && native.singleTimeline(glance:false)
            }),samePaused() else {
                bridge.fail("leave-seat fixture did not restore original pure pause",category:category);return
            }
        }
        guard let resume=FocusPureControlIntent(session:store.session),resume.action == .resume else {
            bridge.fail("actual pure focus resume intent absent",category:category);return
        }
        let resumedAt=Date.now
        var resumed=paused
        resumed.start(at:resumedAt)
        guard store.performPureControl(resume,at:resumedAt),store.session==resumed,
              resumed.isRunning,unaffected(),
              await bridge.wait(seconds:25,condition:{
                  pureFocusMounted == .pause && !showChrome &&
                      bridge.received("calm-focus-\(resumedAt.timeIntervalSinceReferenceDate)")
              }) else {
            bridge.fail("actual pure focus resume changed timer or independent night",category:category);return
        }
        showChrome=true
        guard await bridge.wait(seconds:25,condition:{previewFocusDockMounted && pureFocusMounted==nil}),
              store.session==resumed,unaffected() else {
            bridge.fail("restoring original focus controls changed state",category:category);return
        }
        if UIDevice.current.userInterfaceIdiom == .phone,
           ProcessInfo.processInfo.arguments.contains("--preview-window-glance") {
            guard cabinReadout==nil,!seatAwayAvailable,!requestSeatAway(displayed:paused),
                  bridge.publish("seat-away-real-resume-rejected") else {
                bridge.fail("running focus accepted old leave-seat action",category:category);return
            }
        }
        log.notice("pure focus actual pause and resume kept independent sleep audio scene and restored normal dock")
        guard bridge.publish("focus-resume-accepted") else {
            bridge.fail("could not preserve original actual focus resume evidence",category:category);return
        }
        if ProcessInfo.processInfo.arguments.contains("--preview-window-glance") {
            guard await verifyWindowGlance(bridge:bridge,originalSleep:sleep,originalAudio:audio) else {return}
        }
        guard bridge.publish("complete") else {
            bridge.fail("could not preserve actual restored focus evidence",category:category);return
        }
        if UIDevice.current.userInterfaceIdiom == .phone,SceneGalleryFirstLookSmoke.requested {
            await verifyGalleryFirstLook(bridge:bridge)
            if bridge.received("gallery-artwork-complete") {await verifyRouteWaitingGlance(bridge:bridge)}
        }
    }

    @MainActor private func verifyRouteWaitingGlance(bridge:PureControlsCaptureBridge) async {
        let category="FocusStageSmoke",proof=RouteWaitingGlanceSmoke.shared
        let native=WindowGlanceNativeSmoke.shared,cabin=CabinToneSmoke.shared,gallery=SceneGalleryFirstLookSmoke.shared
        guard bridge.received("destination-only-natural-restored"),bridge.received("gallery-artwork-complete"),
              await bridge.wait(seconds:60,condition:{bridge.received("route-glance-wait-start")}),
              let exterior=cabin.mounted,exterior.aperture.portrait,
              cabin.captureBaseline(tone:exterior.tone,landscape:false,perspective:exterior.perspective),
              let window=actionWindow.window,let cover=window.rootViewController?.presentedViewController,
              let music=native.musicOwner,let audio=sound.previewSleepControlAudio(),sound.sleepTimer.isActive,
              let task=store.selectedTask,let owner=routeGlanceOwner,visibleChrome,proof.absent,
              let route=FocusRoutePlan(goal:store.focusIntention ?? "完成复习",studyMinutes:[1,1],stopMinutes:1,
                stationNames:["基础题","错题复盘"]) else {
            bridge.fail("actual independent route-glance waiting original proof or owner unavailable",category:category);return
        }
        let sleeper=sound.sleepTimer,revision=sound.sleepScheduleRevision,playback=sound.playbackControlIntent
        let originalTasks=store.tasks,originalPlan=planPresentation,originalWide=widePlanVisible
        let originalHistory=store.session.history ?? []
        @MainActor func exteriorSame()->Bool {
            cabin.matches(tone:exterior.tone,aperture:exterior.aperture,landscape:false,perspective:exterior.perspective) &&
                cabin.pauseCabinReturnedPortraitReady(exterior)
        }
        @MainActor func independentSame()->Bool {
            guard let current=routeGlanceOwner,current.0==owner.0,current.1==owner.1 else {return false}
            return sound.sleepTimer==sleeper && sound.sleepScheduleRevision==revision &&
                sound.playbackControlIntent==playback && sound.previewSleepControlAudio()==audio &&
                store.tasks==originalTasks && store.selectedTask==task && store.focusIntention==route.goal &&
                planPresentation==originalPlan && widePlanVisible==originalWide &&
                native.musicOwner==music && actionWindow.window===window &&
                window.rootViewController?.presentedViewController===cover && exteriorSame()
        }
        @MainActor func one(_ area:WindowGlanceFrameArea)->WindowGlanceFrame? {
            let frames=previewGlanceFrames.filter {$0.area==area}
            return frames.count==1 ? frames.first:nil
        }
        @MainActor func waitingReady(_ wanted:FocusGlanceRouteWaiting)->Bool {
            guard routeGlanceWaiting==wanted,windowGlanceActive,independentSame(),proof.ready(wanted,window:window),
                  native.noTimeline,!previewFocusDockMounted,one(.clock)==nil,
                  let ticket=one(.ticket),let restore=one(.restore),let control=one(.safeControl),let exit=one(.exit),
                  let musicFrame=previewPlanFrames.first(where:{$0.area == .music}),
                  previewPlanFrames.filter({$0.area == .music}).count==1,
                  !previewPlanFrames.contains(where:{$0.area == .panel}) else {return false}
            let safe=previewPlanViewport.insetBy(dx:-2,dy:-2)
            let buttons=[restore.rect,control.rect,exit.rect]
            return ticket.rect.width>0 && ticket.rect.width<=246 && ticket.rect.height>0 && ticket.rect.height<=125 &&
                safe.contains(ticket.rect) && safe.contains(musicFrame.rect) && ticket.rect.midY>=safe.midY &&
                ticket.rect.maxY<=musicFrame.rect.minY+2 &&
                buttons.allSatisfy {safe.contains($0) && $0.width>=43.5 && $0.height>=43.5 && $0.maxY<=ticket.rect.minY+2} &&
                restore.rect.intersection(control.rect).isEmpty && restore.rect.intersection(exit.rect).isEmpty &&
                control.rect.intersection(exit.rect).isEmpty
        }
        @MainActor func fail(_ stage:String) {
            let state="owner=\(routeGlanceOwner != nil) actual=\(routeGlanceWaiting != nil) requested=\(windowGlanceRequested) timerRunning=\(store.session.isRunning) same=\(independentSame()) noTimeline=\(native.noTimeline) frames=\(previewGlanceFrames.count)"
            bridge.fail("actual compact intermediate station waiting "+stage+": "+state,category:category)
        }
        store.resetTimer()
        guard store.startRoute(route),store.session.selectedTaskID==task.id,let firstEnd=store.session.deadline,
              let open=gallery.openAction,independentSame() else {fail("actual departure");return}
        let first=store.session
        open()
        guard await bridge.wait(seconds:25,condition:{
                  showSceneGallery && independentSame() && store.session==first &&
                      proof.revealEntry(window:window) != nil
              }),let enter=proof.revealEntry(window:window) else {fail("actual mounted glance entry");return}
        enter()
        guard await bridge.wait(seconds:25,condition:{
                  windowGlanceActive && native.singleTimeline(glance:true) && routeGlanceLease?.running==first &&
                      !showSceneGallery && independentSame()
              }),bridge.publish("route-glance-running"),
              await bridge.wait(seconds:85,condition:{
                  guard let waiting=routeGlanceWaiting,waiting.primary.action == .nextStop else {return false}
                  return waitingReady(waiting)
              }),let firstWaiting=routeGlanceWaiting,firstWaiting.arrival.completedAt==firstEnd,
              firstWaiting.arrival.kind == .routeStudy,firstWaiting.next.isStop,firstWaiting.next.minutes==1,
              let firstHistory=store.session.history,firstHistory.count==originalHistory.count+1,
              Array(firstHistory.dropLast())==originalHistory,let firstRecord=firstHistory.last,
              firstRecord.taskID==task.id,firstRecord.end==firstEnd,
              abs(firstRecord.end.timeIntervalSince(firstRecord.start)-60)<0.01,
              bridge.publish("route-glance-stopover-ready"),
              await bridge.wait(seconds:110,condition:{bridge.received("route-glance-stopover-captured")}),
              waitingReady(firstWaiting),store.session.history==firstHistory,
              bridge.publish("route-glance-stopover-accepted"),
              let startStop=proof.nextAction(firstWaiting,window:window) else {fail("natural study or waiting capture");return}
        let beginStop=Date.now
        guard startStop(),!startStop(),let stopDeadline=store.session.deadline,
              let stopStart=store.session.startedAt,stopStart>=beginStop,
              stopDeadline.timeIntervalSince(stopStart)==60,store.session.activeRoute?.current?.isStop==true,
              store.session.history==firstHistory,store.arrivalSnapshot==nil,
              await bridge.wait(seconds:25,condition:{
                  independentSame() && native.singleTimeline(glance:true) && proof.absent &&
                      routeGlanceLease?.running==store.session && windowGlanceActive
              }),bridge.publish("route-glance-stopover-started") else {fail("explicit next stop");return}
        guard await bridge.wait(seconds:85,condition:{
                  guard let waiting=routeGlanceWaiting,waiting.primary.action == .nextStudy else {return false}
                  return waitingReady(waiting)
              }),let secondWaiting=routeGlanceWaiting,secondWaiting.arrival.kind == .routeStop,
              secondWaiting.arrival.completedAt==stopDeadline,secondWaiting.arrival.focusSeconds==0,
              secondWaiting.nextTitle=="第 2 站 · 错题复盘",secondWaiting.next.minutes==1,
              store.session.history==firstHistory,bridge.publish("route-glance-study-ready"),
              await bridge.wait(seconds:110,condition:{bridge.received("route-glance-study-captured")}),
              waitingReady(secondWaiting),!startStop(),bridge.publish("route-glance-study-accepted"),
              let startStudy=proof.nextAction(secondWaiting,window:window) else {fail("natural stop or waiting capture");return}
        let beginStudy=Date.now
        guard startStudy(),!startStudy(),let finalDeadline=store.session.deadline,
              let finalStart=store.session.startedAt,finalStart>=beginStudy,
              finalDeadline.timeIntervalSince(finalStart)==60,
              store.session.activeRoute?.isLast==true,store.session.isStudyPhase,store.session.history==firstHistory,
              await bridge.wait(seconds:25,condition:{
                  independentSame() && native.singleTimeline(glance:true) && proof.absent && windowGlanceActive
              }),bridge.publish("route-glance-study-started") else {
            fail("explicit next study or continuing original readout");return
        }
        let finalWindowClock=ContinuousClock()
        let finalWindowLimit=finalWindowClock.now.advanced(by:.seconds(85))
        guard await bridge.wait(seconds:85,condition:{
                  store.session.finishedCountdown && store.session.activeRoute?.isLast==true &&
                      !windowGlanceActive && !windowGlanceRequested && native.singleTimeline(glance:false) &&
                      previewFocusDockMounted && proof.absent && routeGlanceWaiting==nil
              }),independentSame(),let finalReceipt=store.arrivalSnapshot,finalReceipt.kind == .routeFinal,
              finalReceipt.completedAt==finalDeadline,finalReceipt.isCurrent(for:store.session),
              let finalHistory=store.session.history,finalHistory.count==firstHistory.count+1,
              Array(finalHistory.dropLast())==firstHistory,let finalRecord=finalHistory.last,
              finalRecord.taskID==task.id,finalRecord.end==finalDeadline,
              abs(finalRecord.end.timeIntervalSince(finalRecord.start)-60)<0.01,
              !startStudy(),bridge.publish("route-glance-terminal-restored"),bridge.publish("route-glance-wait-complete") else {
            fail("explicit next study, genuine final arrival or old actions");return
        }

        // The independently archived old route's terminal proof remains
        // mandatory. Only its existing final-stage wait remainder can be
        // used for the explicitly requested new static terminal window.
        let terminal=store.session,windowProof=ArrivalWindowNativeSmoke.shared
        @MainActor func remaining(_ condition:()->Bool) async->Bool {
            let delta=finalWindowClock.now.duration(to:finalWindowLimit).components
            let seconds=Double(delta.seconds)+Double(delta.attoseconds)/1e18
            guard seconds>0 else {return false}
            return await bridge.wait(seconds:seconds,condition:{
                finalWindowClock.now<finalWindowLimit && condition()
            })
        }
        @MainActor func terminalSame()->Bool {
            independentSame() && store.session==terminal && store.arrivalSnapshot==finalReceipt &&
                store.session.history==finalHistory &&
                finalReceipt.isCurrent(for:store.session) && !store.session.isRunning
        }
        @MainActor func originalReady()->Bool {
            let panels=previewPlanFrames.filter {$0.area == .panel}
            let expectsPanel=originalPlan.visible(chrome:true,wide:window.bounds.width>=700,widePreference:originalWide)
            return terminalSame() && arrivalWindowLease==nil && !arrivalWindowActive &&
                visibleChrome && native.singleTimeline(glance:false) && previewFocusDockMounted &&
                panels.count==(expectsPanel ? 1:0) &&
                (!expectsPanel || panels.first?.filter==originalPlan.filter) && windowProof.absent(.restore)
        }
        @MainActor func windowReady(_ moment:FocusArrivalWindowMoment)->Bool {
            guard terminalSame(),arrivalWindowActive,arrivalWindowLease?.moment==moment,
                  native.noTimeline,!previewFocusDockMounted,windowProof.absent(.entry),
                  let ticket=one(.ticket),let restore=one(.restore),let exit=one(.exit),
                  one(.clock)==nil,one(.safeControl)==nil,
                  let musicFrame=previewPlanFrames.first(where:{$0.area == .music}),
                  previewPlanFrames.filter({$0.area == .music}).count==1,
                  !previewPlanFrames.contains(where:{$0.area == .panel}) else {return false}
            let safe=previewPlanViewport.insetBy(dx:-2,dy:-2)
            let buttons=[restore.rect,exit.rect]
            return ticket.value==moment.caption && ticket.rect.width>0 && ticket.rect.width<=246 &&
                ticket.rect.height>0 && ticket.rect.height<=125 &&
                safe.contains(ticket.rect) && safe.contains(musicFrame.rect) && ticket.rect.midY>=safe.midY &&
                ticket.rect.maxY<=musicFrame.rect.minY+2 &&
                buttons.allSatisfy {safe.contains($0) && $0.width>=43.5 && $0.height>=43.5 && $0.maxY<=ticket.rect.minY+2} &&
                restore.rect.intersection(exit.rect).isEmpty &&
                windowProof.action(.restore,window:window) != nil
        }
        @MainActor func rejectWindow(_ reason:String) {
            let detail="terminalSame=\(terminalSame()) originalReady=\(originalReady()) active=\(arrivalWindowActive) noTimeline=\(native.noTimeline) frames=\(previewGlanceFrames.count) entryAbsent=\(windowProof.absent(.entry)) restoreAbsent=\(windowProof.absent(.restore))"
            bridge.diagnostic("arrival-window-rejected",reason+"; "+detail)
            _=bridge.publish("arrival-window-rejected")
        }
        guard await remaining({bridge.received("arrival-window-start")}),
              let moment=FocusArrivalWindowMoment(receipt:finalReceipt,session:terminal),
              await remaining({originalReady() && windowProof.action(.entry,window:window,reveal:true) != nil}),
              let enterWindow=windowProof.action(.entry,window:window),enterWindow(),!enterWindow(),
              await remaining({windowReady(moment)}),bridge.publish("arrival-window-ready"),
              await remaining({bridge.received("arrival-window-captured")}),
              windowReady(moment),bridge.publish("arrival-window-accepted"),
              let restoreWindow=windowProof.action(.restore,window:window),
              restoreWindow(),!restoreWindow(),!enterWindow(),
              await remaining({originalReady() && windowProof.action(.entry,window:window,reveal:true) != nil}),
              bridge.publish("arrival-window-restored"),bridge.publish("arrival-window-complete") else {
            rejectWindow("actual final window entry, geometry, capture, return or remaining budget rejected")
            // Do not leave a fixture-only mode armed after an independent
            // failure; the old proved terminal receipt is not modified.
            invalidateArrivalWindow()
            return
        }
    }

    @MainActor private func verifyGalleryFirstLook(bridge:PureControlsCaptureBridge) async {
        let category="FocusStageSmoke"
        guard await bridge.wait(seconds:120,condition:{bridge.received("gallery-first-look-start")}),
              bridge.received("complete") else {return}
        let gallery=SceneGalleryFirstLookSmoke.shared,cabin=CabinToneSmoke.shared,native=WindowGlanceNativeSmoke.shared
        let focus=store.session,arrival=store.arrivalSnapshot,task=store.selectedTask,tasks=store.tasks,goal=store.focusIntention
        let sleep=sound.sleepTimer,revision=sound.sleepScheduleRevision,playback=sound.playbackControlIntent
        let originalPlan=planPresentation,originalWide=widePlanVisible,originalChrome=showChrome,originalDetails=soundDetails
        guard scene == .rain,!quiet,!still,!useRainVideo,!useBilibili,trainJourney,
              !showSceneGallery,visibleChrome,coverIsPresented,actionWindow.foreground,
              let exterior=cabin.mounted,let musicOwner=native.musicOwner,let window=actionWindow.window,
              let cover=window.rootViewController?.presentedViewController,
              window.windowScene?.effectiveGeometry.interfaceOrientation.isPortrait==true,
              let audio=sound.previewSleepControlAudio(),sleep.isActive,
              let open=gallery.openAction,gallery.dismissed else {
            bridge.fail("actual first-look initial gallery or original exterior/two clocks missing",category:category);return
        }
        @MainActor func unchanged()->Bool {
            store.session==focus && store.arrivalSnapshot==arrival && store.selectedTask==task &&
                store.tasks==tasks && store.focusIntention==goal && sound.sleepTimer==sleep &&
                sound.sleepScheduleRevision==revision && sound.playbackControlIntent==playback &&
                sound.previewSleepControlAudio()==audio && scene == .rain && !quiet && !still &&
                !useRainVideo && !useBilibili && trainJourney && native.musicOwner==musicOwner &&
                planPresentation==originalPlan && widePlanVisible==originalWide && showChrome==originalChrome &&
                soundDetails==originalDetails && coverIsPresented && cover.viewIfLoaded?.window===window &&
                window.rootViewController?.presentedViewController===cover &&
                cabin.matches(tone:exterior.tone,aperture:exterior.aperture,landscape:false,perspective:exterior.perspective)
        }
        @MainActor func detail()->String {
            let presented=cover.presentedViewController?.viewIfLoaded?.window===window
            let source=WindowSourceStatusSmoke.shared.matches(.bundledAdaptive,animatedPhoto:true,titleIncludes:"摄影＋动态雨雾")
            return "show=\(showSceneGallery) presented=\(presented) source=\(source) unchanged=\(unchanged()) focusSame=\(store.session==focus) sleepSame=\(sound.sleepTimer==sleep) audioSame=\(sound.previewSleepControlAudio()==audio) "+gallery.diagnostic
        }
        open()
        guard await bridge.wait(seconds:25,condition:{
                  showSceneGallery && gallery.firstLookReady && unchanged() &&
                      cover.presentedViewController?.viewIfLoaded?.window===window &&
                      WindowSourceStatusSmoke.shared.matches(.bundledAdaptive,animatedPhoto:true,titleIncludes:"摄影＋动态雨雾")
              }),bridge.publish("gallery-first-look-ready") else {
            bridge.fail("actual first look ready rejected: "+detail(),category:category);return
        }
        let firstLookAckDeadline=Date.now.addingTimeInterval(85)
        @MainActor func actualFirstLookReady()->Bool {
            showSceneGallery && gallery.firstLookReady && unchanged() && gallery.closeAction != nil &&
                cover.presentedViewController?.viewIfLoaded?.window===window &&
                WindowSourceStatusSmoke.shared.matches(.bundledAdaptive,animatedPhoto:true,titleIncludes:"摄影＋动态雨雾")
        }
        guard await bridge.wait(seconds:85,condition:{
                  if bridge.received("gallery-first-look-retry-request"),!bridge.received("gallery-first-look-retry-ready") {
                      guard firstLookAckDeadline.timeIntervalSinceNow>=25,actualFirstLookReady(),
                            bridge.publish("gallery-first-look-retry-ready") else {
                          bridge.fail("actual first look changed or original ACK time insufficient for host retry: "+detail(),category:category)
                          return true
                      }
                  }
                  return bridge.received("gallery-first-look-captured") || bridge.received("failure")
              }),!bridge.received("failure"),Date.now<=firstLookAckDeadline,
              bridge.received("gallery-first-look-captured"),actualFirstLookReady(),
              bridge.publish("gallery-first-look-accepted"),let close=gallery.closeAction else {
            bridge.fail("actual first look capture or visible close rejected: "+detail(),category:category);return
        }
        close()
        guard await bridge.wait(seconds:30,condition:{
                  !showSceneGallery && gallery.dismissed && unchanged() && actionWindow.foreground &&
                      cover.presentedViewController==nil && cover.transitionCoordinator==nil &&
                      native.singleTimeline(glance:false) && previewFocusDockMounted
              }),bridge.publish("gallery-first-look-complete") else {
            bridge.fail("actual gallery close changed the original scene, clocks, audio or native cabin",category:category);return
        }
        // The old gallery's complete receipt is already accepted. A distinct
        // host request now tests read-only original-aspect inspection.
        guard await bridge.wait(seconds:120,condition:{bridge.received("gallery-artwork-start")}),
              bridge.received("gallery-first-look-complete"),unchanged(),
              let liveOpen=gallery.openAction else {return}
        let artwork=GalleryArtworkSmoke.shared
        guard artwork.previewAbsent else {
            bridge.fail("actual artwork inspection was not initially removed",category:category);return
        }
        liveOpen()
        guard await bridge.wait(seconds:25,condition:{
                  showSceneGallery && gallery.firstLookReady && unchanged() &&
                      cover.presentedViewController?.viewIfLoaded?.window===window &&
                      artwork.action(.inspect,scene:.window,window:window) != nil
              }),let pickerOwner=cover.presentedViewController,
              let inspect=artwork.action(.inspect,scene:.window,window:window) else {
            bridge.fail("actual unselected window photography inspection entry unavailable",category:category);return
        }
        @MainActor func inspectionOwner()->Bool {
            showSceneGallery && unchanged() && actionWindow.foreground &&
                cover.presentedViewController===pickerOwner && pickerOwner.viewIfLoaded?.window===window &&
                !pickerOwner.isBeingDismissed && !pickerOwner.isBeingPresented
        }
        @MainActor func photo(_ aspect:GalleryArtworkAspect,snapshot:UUID?=nil)->UUID? {
            guard inspectionOwner(),gallery.dismissed,
                  let live=artwork.ready(scene:.window,aspect:aspect,window:window),
                  snapshot==nil || live==snapshot else {return nil}
            return live
        }
        inspect()
        guard await bridge.wait(seconds:20,condition:{photo(.portrait) != nil}),
              let upright=photo(.portrait),
              let oldBack=artwork.action(.back,scene:.window,window:window,snapshot:upright),
              bridge.publish("gallery-artwork-upright-ready"),
              await bridge.wait(seconds:75,condition:{bridge.received("gallery-artwork-upright-captured")}),
              photo(.portrait,snapshot:upright)==upright,bridge.publish("gallery-artwork-upright-accepted"),
              let wide=artwork.action(.landscape,scene:.window,window:window,snapshot:upright) else {
            bridge.fail("actual portrait bundled photograph geometry, source, capture or original state missing",category:category);return
        }
        wide()
        guard await bridge.wait(seconds:20,condition:{photo(.landscape) != nil}),
              let horizontal=photo(.landscape),horizontal != upright else {
            bridge.fail("actual landscape photograph did not replace the original preview",category:category);return
        }
        oldBack()
        guard photo(.landscape,snapshot:horizontal)==horizontal,
              bridge.publish("gallery-artwork-wide-ready"),
              await bridge.wait(seconds:75,condition:{bridge.received("gallery-artwork-wide-captured")}),
              photo(.landscape,snapshot:horizontal)==horizontal,bridge.publish("gallery-artwork-wide-accepted"),
              let back=artwork.action(.back,scene:.window,window:window,snapshot:horizontal) else {
            bridge.fail("actual wide fit, stale back rejection or capture changed original state",category:category);return
        }
        back()
        guard await bridge.wait(seconds:25,condition:{
                  inspectionOwner() && artwork.previewAbsent && gallery.firstLookReady &&
                      artwork.action(.select,scene:.rain,window:window) != nil
              }),let selectOriginal=artwork.action(.select,scene:.rain,window:window),
              bridge.publish("gallery-artwork-returned") else {
            bridge.fail("artwork inspection did not return to genuine selected rain and unselected window choices",category:category);return
        }
        // The existing selection action remains a distinct real mounted
        // control. Selecting the already selected rain is its original no-op;
        // do not change or recreate either actual ambient player here.
        selectOriginal()
        guard inspectionOwner(),gallery.firstLookReady,artwork.previewAbsent,unchanged(),
              bridge.publish("gallery-artwork-original-selected"),let done=gallery.closeAction else {
            bridge.fail("actual original selection action or original state changed",category:category);return
        }
        done()
        guard await bridge.wait(seconds:30,condition:{
                  !showSceneGallery && gallery.dismissed && artwork.previewAbsent && unchanged() && actionWindow.foreground &&
                      cover.presentedViewController==nil && cover.transitionCoordinator==nil &&
                      native.singleTimeline(glance:false) && previewFocusDockMounted
              }),bridge.publish("gallery-artwork-complete") else {
            bridge.fail("actual artwork close changed original native cabin, focus, sleep or audio",category:category);return
        }
    }

    @MainActor private func verifyWindowGlance(bridge:PureControlsCaptureBridge,originalSleep:SleepTimerState,
                                               originalAudio:AmbientSound.SleepControlAudioEvidence) async->Bool {
        let category="FocusStageSmoke",native=WindowGlanceNativeSmoke.shared,cabin=CabinToneSmoke.shared
        // The original clean/pure/pause/resume captures are already accepted.
        // A separate real named, task-linked route makes the new compact goal
        // and station visible, without changing the independent night/audio.
        store.resetTimer()
        let task=StudyTask(title:"望窗数学练习")
        store.addTask(task);store.selectTask(task.id)
        guard let route=FocusRoutePlan(goal:"完成两组数学练习",studyMinutes:[25,15],stopMinutes:5,
                                       stationNames:["基础题","错题复盘"]) else {
            bridge.fail("actual named glance route missing",category:category);return false
        }
        // A genuine explicit start while the actual dock is hidden must not
        // animate, including when the same live route is subsequently revealed.
        showChrome=false
        guard await bridge.wait(seconds:25,condition:{!previewFocusDockMounted && !showChrome}),
              store.startRoute(route),let hiddenPulse=store.departurePulse,
              hiddenPulse.matches(store.session),store.selectedTask?.id==task.id,
              await bridge.wait(seconds:25,condition:{pureFocusMounted == .pause && !previewFocusDockMounted}),
              !DepartureVisualRegistry.claimed(hiddenPulse.id) else {
            bridge.fail("actual hidden departure was not suppressed",category:category);return false
        }
        let hiddenSession=store.session
        showChrome=true
        guard await bridge.wait(seconds:25,condition:{previewFocusDockMounted && pureFocusMounted==nil}),
              store.session==hiddenSession,sound.sleepTimer==originalSleep,sound.previewSleepControlAudio()==originalAudio else {
            bridge.fail("actual hidden departure restore changed clocks or audio",category:category);return false
        }
        do {try await Task.sleep(for:.milliseconds(600))} catch {return false}
        guard !DepartureVisualRegistry.claimed(hiddenPulse.id),store.session==hiddenSession,
              bridge.publish("departure-hidden-not-replayed") else {
            bridge.fail("revealed dock replayed hidden departure",category:category);return false
        }
        store.resetTimer()
        guard store.startRoute(route),let shownPulse=store.departurePulse,
              shownPulse.id != hiddenPulse.id,shownPulse.matches(store.session),
              store.selectedTask?.id==task.id else {
            bridge.fail("new actual visible departure missing",category:category);return false
        }
        let shownSession=store.session
        guard await bridge.wait(seconds:12,condition:{DepartureVisualRegistry.completed(shownPulse.id)}),
              store.session==shownSession,shownPulse.matches(store.session),
              sound.sleepTimer==originalSleep,sound.previewSleepControlAudio()==originalAudio,
              bridge.publish("departure-native-once") else {
            bridge.fail("visible departure native label keyframes did not settle or changed actual clocks/audio",category:category);return false
        }
        planPresentation.chooseVisible(true);planPresentation.filter = .all
        let originalFocus=store.session,originalReceipt=store.arrivalSnapshot,originalTask=store.selectedTask
        let originalTasks=store.tasks,originalPlan=planPresentation,originalWide=widePlanVisible
        let originalGoal=store.focusIntention,originalChrome=showChrome,originalDetails=soundDetails
        let originalScene=sceneKey,originalQuiet=quiet,originalStill=still,originalRevision=sound.sleepScheduleRevision
        @MainActor func unchanged(expectedStill:Bool?=nil,expectedQuiet:Bool?=nil)->Bool {
            store.session==originalFocus && store.arrivalSnapshot==originalReceipt && store.selectedTask==originalTask &&
                store.tasks==originalTasks && store.focusIntention==originalGoal &&
                planPresentation==originalPlan && widePlanVisible==originalWide && showChrome==originalChrome &&
                soundDetails==originalDetails && sound.sleepTimer==originalSleep &&
                sound.sleepScheduleRevision==originalRevision && sound.previewSleepControlAudio()==originalAudio &&
                sceneKey==originalScene && quiet==(expectedQuiet ?? originalQuiet) && still==(expectedStill ?? originalStill) &&
                !useRainVideo && !useBilibili && trainJourney && coverIsPresented && actionWindow.foreground
        }
        @MainActor func orientation(_ landscape:Bool)->Bool {
            guard let window=actionWindow.window,let scene=window.windowScene,
                  window.bounds.width>0,window.bounds.height>0 else {return false}
            let current=scene.effectiveGeometry.interfaceOrientation
            return landscape ? current.isLandscape && window.bounds.width>window.bounds.height:
                current.isPortrait && window.bounds.height>window.bounds.width
        }
        @MainActor func requestOrientation(_ landscape:Bool)->Bool {
            guard let window=actionWindow.window,let scene=window.windowScene,
                  let root=window.rootViewController else {return false}
            var top=root
            while let next=top.presentedViewController {top=next}
            guard top !== root,top.viewIfLoaded?.window === window else {return false}
            root.setNeedsUpdateOfSupportedInterfaceOrientations();top.setNeedsUpdateOfSupportedInterfaceOrientations()
            scene.requestGeometryUpdate(.iOS(interfaceOrientations:landscape ? .landscape:.portrait)) {error in
                Logger(subsystem:"com.focushaven.study",category:category).error("actual glance rotation denied: \(error.localizedDescription,privacy:.public)")
            }
            return true
        }
        @MainActor func ordinaryReady(_ landscape:Bool,expectedStill:Bool?=nil)->Bool {
            let panels=previewPlanFrames.filter{$0.area == .panel}
            return orientation(landscape) && !windowGlanceRequested && !windowGlanceActive && unchanged(expectedStill:expectedStill) &&
                native.singleTimeline(glance:false) && native.musicOwner != nil && previewFocusDockMounted &&
                pureFocusMounted==nil && panels.count==1 && panels.first?.filter==originalPlan.filter
        }
        guard await bridge.wait(seconds:30,condition:{ordinaryReady(false)}),
              let musicOwner=native.musicOwner else {
            bridge.fail("actual original portrait plan/readout/music owner before glance missing",category:category);return false
        }
        @MainActor func oneFrame(_ area:WindowGlanceFrameArea)->WindowGlanceFrame? {
            let frames=previewGlanceFrames.filter{$0.area==area}
            return frames.count==1 ? frames.first:nil
        }
        @MainActor func compactLayoutReady(_ landscape:Bool)->Bool {
            guard orientation(landscape),let ticket=oneFrame(.ticket),let clock=oneFrame(.clock),
                  let goal=oneFrame(.goal),let station=oneFrame(.station),
                  let restore=oneFrame(.restore),let control=oneFrame(.safeControl),let exit=oneFrame(.exit),
                  let music=previewPlanFrames.first(where:{$0.area == .music}),
                  previewPlanFrames.filter({$0.area == .music}).count==1,
                  !previewPlanFrames.contains(where:{$0.area == .panel}),
                  let actual=clock.seconds,previewPlanViewport.width>0,previewPlanViewport.height>0 else {return false}
            let now=Date.now
            let journey=FocusJourney(session:store.session,intention:store.focusIntention,taskTitle:store.selectedTask?.title,at:now)
            let safe=previewPlanViewport.insetBy(dx:-2,dy:-2)
            let card=ticket.rect.insetBy(dx:-1,dy:-1)
            let controls=[restore.rect,control.rect,exit.rect]
            return ticket.rect.width>0 && ticket.rect.width<=246 && ticket.rect.height>0 && ticket.rect.height<=125 &&
                ticket.rect.width<previewPlanViewport.width*0.72 && ticket.rect.midY>=previewPlanViewport.midY &&
                ticket.rect.maxY<=music.rect.minY+2 && safe.contains(ticket.rect) && safe.contains(music.rect) &&
                card.contains(clock.rect) && card.contains(goal.rect) && card.contains(station.rect) &&
                clock.rect.width>0 && clock.rect.height>0 &&
                abs(actual-store.session.displaySeconds(at:now))<=2 &&
                goal.value==journey.destination && station.value==journey.routePresentation.glance?.compactCurrentTitle &&
                controls.allSatisfy{safe.contains($0) && $0.width>=43.5 && $0.height>=43.5 && $0.maxY<=ticket.rect.minY+2} &&
                restore.rect.intersection(control.rect).isEmpty && restore.rect.intersection(exit.rect).isEmpty &&
                exit.rect.intersection(control.rect).isEmpty
        }
        @MainActor func phase(_ landscape:Bool)->Bool {
            ordinaryReady(landscape) && native.musicOwner==musicOwner &&
                cabin.mounted.map {mounted in
                    mounted.aperture.portrait != landscape &&
                    cabin.captureBaseline(tone:mounted.tone,landscape:landscape,perspective:mounted.perspective)
                } == true
        }
        @MainActor func captureGlance(landscape:Bool) async->Bool {
            let prefix=landscape ? "glance-landscape":"glance-portrait"
            guard await bridge.wait(seconds:60,condition:{phase(landscape)}),
                  let exterior=cabin.mounted,requestWindowGlance(displayed:originalFocus) else {
                bridge.fail("actual original cabin geometry/native source or glance owner unavailable: "+prefix,category:category);return false
            }
            @MainActor func actualReady()->Bool {
                windowGlanceRequested && windowGlanceActive && unchanged() &&
                    native.singleTimeline(glance:true) && native.musicOwner==musicOwner &&
                    !previewFocusDockMounted && pureFocusMounted == .pause && compactLayoutReady(landscape) &&
                    cabin.matches(tone:exterior.tone,aperture:exterior.aperture,landscape:landscape,perspective:exterior.perspective)
            }
            guard await bridge.wait(seconds:30,condition:{actualReady()}),bridge.publish(prefix+"-ready"),
                  await bridge.wait(seconds:125,condition:{
                      if bridge.received("failure") {return false}
                      if bridge.received(prefix+"-retry-request"),!bridge.received(prefix+"-retry-ready") {
                          guard actualReady() else {
                              bridge.fail("actual glance changed before host-only retry: "+prefix,category:category);return false
                          }
                          guard bridge.publish(prefix+"-retry-ready") else {return false}
                      }
                      return bridge.received(prefix+"-captured")
                  }),actualReady(),bridge.publish(prefix+"-accepted") else {
                bridge.fail("actual glance compact safe geometry, single readout, original media or state failed: "+prefix,category:category);return false
            }
            restoreWindowGlance()
            guard await bridge.wait(seconds:30,condition:{
                      ordinaryReady(landscape) && native.musicOwner==musicOwner &&
                          cabin.matches(tone:exterior.tone,aperture:exterior.aperture,landscape:landscape,perspective:exterior.perspective)
                  }),bridge.publish(prefix+"-restored") else {
                bridge.fail("actual restored original layout/plan/native source failed: "+prefix,category:category);return false
            }
            if UIDevice.current.userInterfaceIdiom == .phone {
                let lampProbe=CabinReadingLampNativeSmoke.shared
                let lampPrefix=landscape ? "lamp-landscape":"lamp-portrait"
                @MainActor func galleryCleared()->Bool {
                    guard let window=actionWindow.window,let root=window.rootViewController,
                          let cover=root.presentedViewController,cover.viewIfLoaded?.window===window else {return false}
                    return cover.presentedViewController==nil && cover.transitionCoordinator==nil &&
                        !cover.isBeingDismissed && !cover.isBeingPresented
                }
                @MainActor func setLamp(from displayed:Bool) async->Bool {
                    guard ordinaryReady(landscape),readingLampActive==displayed,readingLampAvailable,
                          !showSceneGallery,lampProbe.absent,galleryCleared() else {return false}
                    showSceneGallery=true
                    // Prove the actual first-view source before scrolling
                    // it offscreen. The same real scene/state must persist
                    // while UIKit reveals the original 44pt lamp control.
                    guard await bridge.wait(seconds:12,condition:{
                        showSceneGallery && unchanged() &&
                            WindowSourceStatusSmoke.shared.matches(.bundledAdaptive,animatedPhoto:true,titleIncludes:"摄影＋动态雨雾")
                    }),await bridge.wait(seconds:13,condition:{
                        showSceneGallery && unchanged() && lampProbe.reveal(on:displayed) && lampProbe.ready(on:displayed)
                    }),
                          readingLampActive==displayed,unchanged(),
                          (displayed || bridge.publish(landscape ? "source-rain-landscape":"source-rain-portrait")),
                          lampProbe.choose(on:displayed),
                          await bridge.wait(seconds:30,condition:{
                              !showSceneGallery && lampProbe.absent && galleryCleared() && ordinaryReady(landscape) &&
                                  readingLampActive == !displayed && native.musicOwner==musicOwner &&
                                  cabin.matches(tone:exterior.tone,aperture:exterior.aperture,landscape:landscape,
                                                perspective:exterior.perspective,readingLamp:!displayed)
                          }) else {return false}
                    return true
                }
                guard !readingLampRequested,exterior.perspective == .rightSeat,
                      await setLamp(from:false),bridge.publish(lampPrefix+"-on"),
                      requestWindowGlance(displayed:originalFocus) else {
                    bridge.fail("actual mounted gallery light-on or original native exterior missing: "+lampPrefix,category:category);return false
                }
                @MainActor func lampReady()->Bool {
                    readingLampActive && windowGlanceRequested && windowGlanceActive && unchanged() &&
                        native.singleTimeline(glance:true) && native.musicOwner==musicOwner &&
                        !previewFocusDockMounted && pureFocusMounted == .pause && compactLayoutReady(landscape) &&
                        cabin.matches(tone:exterior.tone,aperture:exterior.aperture,landscape:landscape,
                                      perspective:exterior.perspective,readingLamp:true)
                }
                guard await bridge.wait(seconds:30,condition:{lampReady()}),bridge.publish(lampPrefix+"-ready"),
                      await bridge.wait(seconds:120,condition:{bridge.received(lampPrefix+"-captured")}),
                      lampReady(),bridge.publish(lampPrefix+"-accepted") else {
                    bridge.fail("actual local reading light, same original media or real state changed at capture: "+lampPrefix,category:category);return false
                }
                restoreWindowGlance()
                guard await bridge.wait(seconds:30,condition:{ordinaryReady(landscape)}),
                      await setLamp(from:true),!readingLampRequested,!readingLampActive,
                      unchanged(),bridge.publish(lampPrefix+"-restored") else {
                    bridge.fail("actual gallery light-off did not restore original material and native media: "+lampPrefix,category:category);return false
                }

                // Portrait uses the genuine existing static HD branch for
                // strict pixel attribution, not two moving weather frames.
                // Landscape keeps the actual original playing native AV.
                let glassProbe=CabinRainGlassNativeSmoke.shared
                let glassPrefix=landscape ? "glass-landscape":"glass-portrait"
                let expectedStill = landscape ? originalStill:true
                guard !originalStill,!originalQuiet,!rainGlassRequested,!rainGlassActive else {
                    bridge.fail("rain glass requires original dynamic visible cabin",category:category);return false
                }
                if !landscape {still=true}
                guard await bridge.wait(seconds:30,condition:{
                    guard ordinaryReady(landscape,expectedStill:expectedStill),
                          let current=cabin.mounted,current.aperture==exterior.aperture,
                          current.tone==exterior.tone,current.perspective==exterior.perspective,
                          !current.rainGlass,!current.readingLamp else {return false}
                    return landscape ? cabin.matches(tone:exterior.tone,aperture:exterior.aperture,landscape:true,
                                                       perspective:exterior.perspective):
                        cabin.captureStaticBaseline(current)
                }),let glassExterior=cabin.mounted else {
                    bridge.fail("actual original glass exterior or static decoded photo missing: "+glassPrefix,category:category);return false
                }
                @MainActor func glassMedia(_ on:Bool)->Bool {
                    if landscape {
                        return cabin.matches(tone:glassExterior.tone,aperture:glassExterior.aperture,landscape:true,
                                             perspective:glassExterior.perspective,rainGlass:on)
                    }
                    return cabin.matchesStatic(glassExterior,rainGlass:on)
                }
                @MainActor func glassReady(_ on:Bool)->Bool {
                    rainGlassActive==on && windowGlanceRequested && windowGlanceActive &&
                        unchanged(expectedStill:expectedStill) && native.singleTimeline(glance:true) &&
                        native.musicOwner==musicOwner && !previewFocusDockMounted && pureFocusMounted == .pause &&
                        compactLayoutReady(landscape) && glassMedia(on)
                }
                @MainActor func setGlass(from displayed:Bool) async->Bool {
                    guard ordinaryReady(landscape,expectedStill:expectedStill),rainGlassActive==displayed,
                          rainGlassAvailable,!showSceneGallery,glassProbe.absent,galleryCleared(),glassMedia(displayed) else {return false}
                    showSceneGallery=true
                    guard await bridge.wait(seconds:12,condition:{
                        showSceneGallery && unchanged(expectedStill:expectedStill) &&
                            WindowSourceStatusSmoke.shared.matches(expectedStill ? .stillPhoto:.bundledAdaptive,
                                videoSuppressed:expectedStill ? false:nil,animatedPhoto:!expectedStill,
                                titleIncludes:expectedStill ? "静景 · 内置照片":"摄影＋动态雨雾")
                    }),await bridge.wait(seconds:13,condition:{
                        showSceneGallery && unchanged(expectedStill:expectedStill) &&
                            glassProbe.reveal(on:displayed) && glassProbe.ready(on:displayed)
                    }),
                          rainGlassActive==displayed,unchanged(expectedStill:expectedStill),
                          (!expectedStill || displayed || bridge.publish("source-rain-static-portrait")),
                          glassProbe.choose(on:displayed),
                          await bridge.wait(seconds:30,condition:{
                              !showSceneGallery && glassProbe.absent && galleryCleared() &&
                                  ordinaryReady(landscape,expectedStill:expectedStill) &&
                                  rainGlassActive == !displayed && native.musicOwner==musicOwner && glassMedia(!displayed)
                          }) else {return false}
                    return true
                }
                @MainActor func captureGlass(_ suffix:String,on:Bool) async->Bool {
                    let stage=glassPrefix+suffix
                    guard requestWindowGlance(displayed:originalFocus),
                          await bridge.wait(seconds:30,condition:{glassReady(on)}),
                          bridge.publish(stage+"-ready"),
                          await bridge.wait(seconds:100,condition:{bridge.received(stage+"-captured")}),
                          glassReady(on),bridge.publish(stage+"-accepted") else {return false}
                    restoreWindowGlance()
                    return await bridge.wait(seconds:30,condition:{
                        ordinaryReady(landscape,expectedStill:expectedStill) && glassMedia(on)
                    })
                }
                if !landscape {
                    guard await captureGlass("-off",on:false) else {
                        bridge.fail("actual clear static portrait glass capture failed",category:category);return false
                    }
                }
                guard await setGlass(from:false),bridge.publish(glassPrefix+"-selected"),
                      await captureGlass("-on",on:true),
                      await setGlass(from:true),!rainGlassRequested,!rainGlassActive,glassMedia(false) else {
                    bridge.fail("actual glass toggle, compact clock, same exterior or capture failed: "+glassPrefix,category:category);return false
                }
                // Explicit off has already restored the SAME actual AV
                // identity. Only then test quiet with the option enabled:
                // actual cabin subtree/weak original video must disappear,
                // and the transient choice must not return on unquiet.
                if landscape {
                    guard await setGlass(from:false),glassMedia(true) else {
                        bridge.fail("actual glass choice before quiet release failed",category:category);return false
                    }
                    quiet=true
                    guard await bridge.wait(seconds:35,condition:{
                        quiet && !rainGlassAvailable && !rainGlassRequested && !rainGlassActive &&
                            cabin.measuredExteriorReleased && unchanged(expectedQuiet:true) &&
                            native.musicOwner==musicOwner
                    }),bridge.publish("glass-landscape-quiet-released") else {
                        bridge.fail("actual quiet did not clear glass and release original native exterior",category:category);return false
                    }
                    quiet=originalQuiet
                } else {
                    // Restore the ordinary portrait weather branch only
                    // after proving the same static photo in both captures.
                    still=originalStill
                }
                guard await bridge.wait(seconds:45,condition:{phase(landscape)}),
                      !rainGlassRequested,!rainGlassActive,unchanged(),bridge.publish(glassPrefix+"-restored") else {
                    bridge.fail("actual original dynamic exterior and state did not restore: "+glassPrefix,category:category);return false
                }
            }
            return true
        }
        guard await captureGlance(landscape:false) else {return false}
        if UIDevice.current.userInterfaceIdiom == .phone {
            guard requestOrientation(true),await captureGlance(landscape:true),
                  requestOrientation(false),await bridge.wait(seconds:45,condition:{phase(false)}),
                  bridge.publish("glance-portrait-returned") else {
                bridge.fail("actual glance landscape or exact normal portrait restoration absent",category:category);return false
            }
        }
        guard DepartureVisualRegistry.completed(shownPulse.id),!DepartureVisualRegistry.claimed(hiddenPulse.id),
              bridge.publish("departure-still-once-after-glance") else {
            bridge.fail("actual departure feedback replayed across glance or rotation",category:category);return false
        }
        if UIDevice.current.userInterfaceIdiom == .phone {
            let probe=DestinationOnlyNativeSmoke.shared
            @MainActor func nativeGalleryCleared()->Bool {
                guard let window=actionWindow.window,let cover=window.rootViewController?.presentedViewController,
                      cover.viewIfLoaded?.window===window else {return false}
                return cover.presentedViewController==nil && cover.transitionCoordinator==nil &&
                    !cover.isBeingDismissed && !cover.isBeingPresented
            }
            @MainActor func destinationDiagnostic(_ stage:String)->Bool {
                let detail="stage=\(stage) chrome=\(visibleChrome) gallery=\(showSceneGallery) available=\(destinationOnlyAvailable) requested=\(destinationOnlyRequested) active=\(destinationOnlyActive) galleryCleared=\(nativeGalleryCleared()) noTimeline=\(native.noTimeline) dock=\(previewFocusDockMounted) pauseMounted=\(pureFocusMounted == .pause) unchanged=\(unchanged()) probe=\(probe.diagnostic)"
                Logger(subsystem:"com.focushaven.study",category:category).error("destination-only native detail: \(detail,privacy:.public)")
                return false
            }
            @MainActor func chooseDestination(_ snapshot:FocusSession) async->Bool {
                guard visibleChrome,!showSceneGallery,cabinReadout==nil,destinationOnlyAvailable,
                      store.session==snapshot else {return destinationDiagnostic("before-gallery")}
                showSceneGallery=true
                // This real control follows several rows in a medium-height
                // scrolling gallery. Reveal it through the existing UIKit
                // ScrollView before demanding its full native hit geometry.
                guard await bridge.wait(seconds:25,condition:{
                    showSceneGallery && store.session==snapshot && probe.reveal() && probe.ready
                }) else {return destinationDiagnostic("gallery-visible")}
                guard probe.choose() else {return destinationDiagnostic("explicit-action")}
                guard await bridge.wait(seconds:25,condition:{
                    destinationOnlyActive && destinationOnlyRequested && probe.absent &&
                        nativeGalleryCleared() && native.noTimeline && !previewFocusDockMounted &&
                        pureFocusMounted == .pause
                }) else {return destinationDiagnostic("dismiss-and-zero-timeline")}
                guard store.session==snapshot else {return destinationDiagnostic("same-session")}
                return true
            }
            @MainActor func zeroClockLayout(_ landscape:Bool)->Bool {
                guard orientation(landscape),native.noTimeline,
                      !previewGlanceFrames.contains(where:{$0.area == .clock}),
                      let ticket=oneFrame(.ticket),let goal=oneFrame(.goal),let station=oneFrame(.station),
                      let restore=oneFrame(.restore),let control=oneFrame(.safeControl),let exit=oneFrame(.exit),
                      previewPlanFrames.filter({$0.area == .music}).count==1,
                      let music=previewPlanFrames.first(where:{$0.area == .music}),
                      !previewPlanFrames.contains(where:{$0.area == .panel}) else {return false}
                let journey=FocusJourney(session:store.session,intention:store.focusIntention,
                    taskTitle:store.selectedTask?.title,at:.now)
                let safe=previewPlanViewport.insetBy(dx:-2,dy:-2)
                let card=ticket.rect.insetBy(dx:-1,dy:-1)
                let controls=[restore.rect,control.rect,exit.rect]
                return ticket.rect.width>0 && ticket.rect.width<=246 && ticket.rect.height>0 &&
                    ticket.rect.height<=125 && ticket.rect.width<previewPlanViewport.width*0.72 &&
                    ticket.rect.midY>=previewPlanViewport.midY && ticket.rect.maxY<=music.rect.minY+2 &&
                    safe.contains(ticket.rect) && safe.contains(music.rect) &&
                    card.contains(goal.rect) && card.contains(station.rect) &&
                    goal.value==journey.destination && station.value==journey.routePresentation.glance?.compactCurrentTitle &&
                    controls.allSatisfy{safe.contains($0) && $0.width>=43.5 && $0.height>=43.5 && $0.maxY<=ticket.rect.minY+2} &&
                    restore.rect.intersection(control.rect).isEmpty && restore.rect.intersection(exit.rect).isEmpty &&
                    exit.rect.intersection(control.rect).isEmpty
            }
            @MainActor func captureDestination(_ landscape:Bool) async->Bool {
                let stage=landscape ? "destination-only-landscape":"destination-only-portrait"
                guard await bridge.wait(seconds:55,condition:{phase(landscape)}),
                      let exterior=cabin.mounted else {return destinationDiagnostic(stage+"-original")}
                guard await chooseDestination(originalFocus) else {return false}
                @MainActor func ready()->Bool {
                    destinationOnlyActive && unchanged() && native.musicOwner==musicOwner &&
                        native.noTimeline && !previewFocusDockMounted && pureFocusMounted == .pause &&
                        zeroClockLayout(landscape) &&
                        cabin.matches(tone:exterior.tone,aperture:exterior.aperture,landscape:landscape,perspective:exterior.perspective)
                }
                guard await bridge.wait(seconds:25,condition:{ready()}) else {
                    let layoutDetail="orientation=\(orientation(landscape)) layout=\(zeroClockLayout(landscape)) musicSame=\(native.musicOwner==musicOwner) cabinSame=\(cabin.matches(tone:exterior.tone,aperture:exterior.aperture,landscape:landscape,perspective:exterior.perspective)) glanceFrames=\(previewGlanceFrames.count) planFrames=\(previewPlanFrames.count)"
                    Logger(subsystem:"com.focushaven.study",category:category).error("destination-only layout detail: \(layoutDetail,privacy:.public)")
                    return destinationDiagnostic(stage+"-layout")
                }
                guard bridge.publish(stage+"-ready"),
                      await bridge.wait(seconds:100,condition:{bridge.received(stage+"-captured")}),
                      ready(),bridge.publish(stage+"-accepted") else {return destinationDiagnostic(stage+"-capture")}
                restoreWindowGlance()
                guard await bridge.wait(seconds:30,condition:{ordinaryReady(landscape) && native.musicOwner==musicOwner &&
                    cabin.matches(tone:exterior.tone,aperture:exterior.aperture,landscape:landscape,perspective:exterior.perspective)}) &&
                    bridge.publish(stage+"-restored") else {return destinationDiagnostic(stage+"-restore")}
                return true
            }
            guard await captureDestination(false),requestOrientation(true),await captureDestination(true),
                  requestOrientation(false),await bridge.wait(seconds:45,condition:{phase(false)}),
                  await chooseDestination(originalFocus),let pause=FocusPureControlIntent(session:store.session),
                  pause.action == .pause else {
                bridge.fail("actual destination-only gallery/zero timeline/two orientations/original restore missing",category:category);return false
            }
            let pausedAt=Date.now
            var expectedPaused=originalFocus
            expectedPaused.pause(at:pausedAt)
            @MainActor func otherStateSame()->Bool {
                store.tasks==originalTasks && store.selectedTask==originalTask && store.focusIntention==originalGoal &&
                    sound.sleepTimer==originalSleep && sound.sleepScheduleRevision==originalRevision &&
                    sound.previewSleepControlAudio()==originalAudio && sceneKey==originalScene &&
                    quiet==originalQuiet && still==originalStill && native.musicOwner==musicOwner &&
                    planPresentation==originalPlan && widePlanVisible==originalWide &&
                    coverIsPresented && actionWindow.foreground
            }
            guard store.performPureControl(pause,at:pausedAt),
                  await bridge.wait(seconds:25,condition:{
                      cabinReadout==nil && !destinationOnlyActive && !destinationOnlyAvailable &&
                          native.singleTimeline(glance:false) && previewFocusDockMounted && store.session==expectedPaused
                  }),otherStateSame(),!requestDestinationOnly(displayed:originalFocus),
                  bridge.publish("destination-only-pause-restored") else {
                bridge.fail("actual pause did not restore ordinary clock or stale destination was accepted",category:category);return false
            }
            // A separately and explicitly started REAL one-minute first leg.
            // Keep its natural deadline and history; no shortened clock or
            // injected tick. The old named-stage test is already accepted.
            store.resetTimer()
            guard let shortRoute=FocusRoutePlan(goal:originalGoal ?? "完成两组数学练习",studyMinutes:[1,1],
                        stopMinutes:0,stationNames:["基础题","错题复盘"]),
                  store.startRoute(shortRoute),let deadline=store.session.deadline else {
                bridge.fail("actual one-minute first leg missing",category:category);return false
            }
            let actualShort=store.session
            let oldHistory=actualShort.history ?? []
            guard await chooseDestination(actualShort),otherStateSame(),store.session.deadline==deadline,
                  bridge.publish("destination-only-natural-ready"),
                  await bridge.wait(seconds:85,condition:{
                      store.session.finishedCountdown && !store.session.isRunning &&
                          store.session.activeRoute?.segmentIndex==0 && Date.now>=deadline &&
                          cabinReadout==nil && !destinationOnlyActive && native.singleTimeline(glance:false) &&
                          previewFocusDockMounted
                  }),otherStateSame(),!requestDestinationOnly(displayed:actualShort),
                  let actualArrival=store.arrivalSnapshot,actualArrival.kind == .routeStudy,
                  actualArrival.completedAt==deadline,actualArrival.focusSeconds==60,
                  actualArrival.isCurrent(for:store.session),
                  let actualHistory=store.session.history,actualHistory.count==oldHistory.count+1,
                  Array(actualHistory.dropLast())==oldHistory,let recorded=actualHistory.last,
                  abs(recorded.end.timeIntervalSince(recorded.start)-60)<0.01,
                  abs(recorded.end.timeIntervalSince(deadline))<0.01,
                  bridge.publish("destination-only-natural-restored") else {
                bridge.fail("actual natural first-station receipt or ordinary clock restoration missing",category:category);return false
            }
        }
        Logger(subsystem:"com.focushaven.study",category:category)
            .notice("actual window glance retained original native exterior in each direction, one readout, real controls and independent states")
        return true
    }
    #endif

    @ViewBuilder private var continuationEditor:some View {
        if let request=continuationRequest {
            FocusContinuationEditor(request:request,onSave:{store.updateContinuationCue($0,ifUnchanged:$1)})
                #if DEBUG && targetEnvironment(simulator)
                .previewResize(onVerified:{previewContinuationEditorVerified=true})
                #endif
        }
    }

    private func continuationEditorDidVerify() {
        #if DEBUG && targetEnvironment(simulator)
        previewContinuationEditorVerified=true
        #endif
    }

    private func continuationDidDismiss() {
        #if DEBUG && targetEnvironment(simulator)
        if previewContinuationEditorVerified,
           previewContinuationPlanBaseline == continuationPlanBaseline {
            store.previewContinuationModalVerified=true
        }
        #endif
    }

    private var arrivalTicketOwnerValid:Bool {
        coverIsPresented && actionWindow.foreground && scenePhase != .background &&
            actionWindow.window?.isKeyWindow==true && actionWindow.window?.isHidden==false &&
            quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue && visibleChrome && !quiet &&
            !presetLibrary && !showSceneGallery && continuationRequest==nil && quickTaskDraft==nil &&
            remainingRouteRequest==nil
    }
    private var arrivalTaskOwnerValid:Bool {
        arrivalTicketOwnerValid && arrivalTicketRequest==nil && !seatAwayActive &&
            !destinationOnlyActive && !windowGlanceActive && actionWindow.currentCoverOwner() != nil
    }
    @discardableResult private func completeArrivalTask(_ displayed:FocusArrivalTaskCompletionIntent,
                                                         owner:ImmersiveActionWindow.CoverOwner?)->Bool {
        guard let owner,arrivalTaskOwnerValid,actionWindow.currentCoverOwner(requiresStable:true)==owner,
              store.arrivalTaskCompletion==displayed,
              (FocusWorkspaceMode(rawValue:UserDefaults.standard.string(forKey:"workspace.mode") ?? "") ?? .focus) == .focus,
              !UserDefaults.standard.bool(forKey:"focus.quietWindow") else {return false}
        return store.completeArrivalTask(displayed)
    }

    private var arrivalTicketCurrent:Bool {
        arrivalTicketOwnerValid &&
            arrivalTicketRequest?.matches(current:store.session,arrival:store.arrivalSnapshot)==true
    }
    @discardableResult private func requestArrivalTicket(_ receipt:FocusArrivalSnapshot,_ displayed:FocusSession)->Bool {
        guard arrivalTicketOwnerValid,arrivalTicketRequest==nil,displayed==store.session,
              store.arrivalSnapshot==receipt,let request=FocusArrivalTicketRequest(receipt:receipt,session:displayed),
              request.matches(current:store.session,arrival:store.arrivalSnapshot) else {return false}
        arrivalTicketRequest=request
        return true
    }

    private func canPrepareCompletedPlan(_ request:RouteRemainingRequest)->Bool {
        guard remainingRouteRequest?.id==request.id,request.snapshot.matches(current:store.session),
              let receipt=request.completed,receipt==store.currentCompletedRouteReceipt,
              store.routeTicketStorageMatchesCurrent() else {return false}
        return store.completedRoutePlanTicketIntent(receipt:receipt) != nil
    }
    private func completedPlanOwnerMatches(_ request:RouteRemainingRequest,lease:CompletedPlanSheetLease)->Bool {
        guard coverIsPresented,actionWindow.foreground,visibleChrome,!quiet,
              quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue,
              !UserDefaults.standard.bool(forKey:"focus.quietWindow"),
              (FocusWorkspaceMode(rawValue:UserDefaults.standard.string(forKey:"workspace.mode") ?? "") ?? .focus) == .focus,
              remainingRouteRequest?.id==request.id,request.snapshot.matches(current:store.session),
              let receipt=request.completed,receipt==store.currentCompletedRouteReceipt,
              let window=actionWindow.window,window.isKeyWindow,!window.isHidden,
              ObjectIdentifier(window)==lease.window,
              let cover=window.rootViewController?.presentedViewController,ObjectIdentifier(cover)==lease.cover,
              let sheet=cover.presentedViewController,ObjectIdentifier(sheet)==lease.sheet,
              sheet.viewIfLoaded?.window===window,sheet.presentedViewController==nil,
              !cover.isBeingDismissed,!sheet.isBeingPresented,!sheet.isBeingDismissed,
              sheet.transitionCoordinator==nil else {return false}
        return true
    }
    private func prepareCompletedPlan(_ request:RouteRemainingRequest,lease:CompletedPlanSheetLease)->CompletedRoutePlanTicketIntent? {
        guard completedPlanOwnerMatches(request,lease:lease),let receipt=request.completed else {return nil}
        return store.completedRoutePlanTicketIntent(receipt:receipt)
    }
    @discardableResult private func finishCompletedPlan(_ request:RouteRemainingRequest,lease:CompletedPlanSheetLease,
                                                         intent:CompletedRoutePlanTicketIntent,undoing:Bool)->Bool {
        guard completedPlanOwnerMatches(request,lease:lease) else {return false}
        return undoing ? store.undoCompletedRoutePlan(intent):store.saveCompletedRoutePlan(intent)
    }

    private func requestRemainingRoute(_ displayed:FocusSession) {
        guard coverIsPresented,actionWindow.foreground,
              quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue,visibleChrome,!quiet,
              !presetLibrary,!showSceneGallery,continuationRequest==nil,quickTaskDraft==nil,
              remainingRouteRequest==nil,arrivalTicketRequest==nil,displayed==store.session,
              let snapshot=FocusRouteRemainingSnapshot(session:store.session,at:.now) else {return}
        remainingRouteRequest=RouteRemainingRequest(snapshot:snapshot,completed:store.currentCompletedRouteReceipt)
    }

    private func requestContinuation(_ request:FocusSession) {
        guard visibleChrome,quickTaskDraft==nil,continuationRequest == nil,request == store.session,
              request.canEditContinuationCue else {return}
        continuationRequest=request
    }

    private var ownsVisibleQuickTask:Bool {
        coverIsPresented && actionWindow.foreground && quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue &&
        visibleChrome && planPresentation.requested==true && !presetLibrary && continuationRequest==nil && !showSceneGallery
    }

    private func requestQuickTask() {
        guard ownsVisibleQuickTask,quickTaskDraft==nil else {return}
        quickTaskDraft=ImmersiveQuickTaskDraft()
    }

    @discardableResult private func commitQuickTask(id:UUID)->Bool {
        guard ownsVisibleQuickTask,let draft=quickTaskDraft,draft.id==id,
              let task=draft.newTask(),!store.tasks.contains(where:{$0.id==id}) else {return false}
        // Only existing StudyStore's explicit task addition, never select,
        // rename an older task, change target, or run/reset either clock.
        store.addTask(task)
        guard store.tasks.contains(where:{$0.id==id && $0.title==task.title && !$0.isDone}) else {return false}
        quickTaskDraft=nil
        return true
    }

    private func cancelQuickTask(id:UUID) {
        if quickTaskDraft?.id==id {quickTaskDraft=nil}
    }

    @discardableResult private func requestWindowGlance(displayed:FocusSession,fromGallery:Bool=false)->Bool {
        guard cabinReadout==nil,windowGlanceAvailable,store.session==displayed,
              coverIsPresented,actionWindow.foreground,quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue,
              !presetLibrary,continuationRequest==nil,quickTaskDraft==nil,showSceneGallery==fromGallery else {return false}
        if fromGallery {showSceneGallery=false}
        cabinReadout = .clock
        armRouteGlance(displayed)
        return true
    }

    @discardableResult private func requestDestinationOnly(displayed:FocusSession,fromGallery:Bool=false)->Bool {
        guard cabinReadout==nil,destinationOnlyAvailable,store.session==displayed,
              showSceneGallery==fromGallery else {return false}
        if fromGallery {showSceneGallery=false}
        cabinReadout = .destination(displayed)
        return true
    }

    @discardableResult private func requestSeatAway(displayed:FocusSession)->Bool {
        guard cabinReadout==nil,seatAwayAvailable,store.session==displayed else {return false}
        cabinReadout = .away(displayed)
        return true
    }

    private func restoreWindowGlance() {cabinReadout=nil}

    private func toggleChrome() {
        guard !cabinTicketActive else {return}
        if showChrome {quickTaskDraft=nil}
        withAnimation(elaborateMotion ? .spring(response:0.40,dampingFraction:1.0):nil) {showChrome.toggle()}
    }

    private func togglePlan(wide:Bool) {
        guard visibleChrome else {return}
        if planPresentation.visibleChoice(wide:wide,widePreference:widePlanVisible) {quickTaskDraft=nil}
        withAnimation(elaborateMotion ? .spring(response:0.38,dampingFraction:0.92):nil) {
            if let choice=planPresentation.toggle(wide:wide,widePreference:widePlanVisible) {
                widePlanVisible=choice
            }
        }
    }
    private func planPanel(compact:Bool)->some View {
        ImmersivePlanPanel(store:store,accent:scene.accent,elaborate:elaborateMotion,
                           compact:compact,filter:$planPresentation.filter,onAdd:requestQuickTask)
    }
    private func snowCabinContent(_ bands:TrainJourneyPolicy.SnowCabinSideBands)->some View {
        GeometryReader {geometry in
            let available=geometry.size.height
            let leading=CGFloat(bands.left),trailing=CGFloat(bands.right)
            HStack(spacing:0) {
                // Preserve the original readable clock and real controls.
                // Both sides can scroll vertically without covering the
                // exterior, instead of reducing text or button sizes.
                ScrollView {
                    readout(size:CGSize(width:leading,height:available),tight:true)
                        .frame(minHeight:available)
                }.scrollIndicators(.hidden).frame(width:leading)
                #if DEBUG && targetEnvironment(simulator)
                .modifier(WindowGlanceFrameProbe(area:.snowReadout))
                #endif
                Spacer(minLength:0).accessibilityHidden(true)
                focusDock(maxHeight:available)
                    .frame(width:trailing).frame(maxHeight:.infinity)
                    #if DEBUG && targetEnvironment(simulator)
                    .modifier(WindowGlanceFrameProbe(area:.snowDock))
                    #endif
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
        }
    }

    private func studyDeskCabinContent(_ layout:TrainStudyDeskPolicy.CabinLayout)->some View {
        GeometryReader {geometry in
            // Keep the original header and MusicKit in their normal slots.
            // The same existing compact ticket and the entire original dock
            // live on the wall under the genuine table, not over the window.
            let top=max(0,CGFloat(layout.controlsTop)-geometry.frame(in:.global).minY)
            VStack(spacing:8) {
                Spacer(minLength:0)
                readout(size:geometry.size,tight:true,windowGlance:true,deskCabin:true)
                    .frame(maxWidth:380)
                focusDock(maxHeight:nil).frame(maxWidth:380)
            }
            .padding(.top,top)
            .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.bottom)
        }
    }

    private func immersiveContent(planVisible:Bool)->some View {
        GeometryReader { geometry in
            let size=geometry.size
            let horizontal=size.width>size.height*1.15
            let tight=size.height<415
            Group {
                if let reference=online {onlineLayout(reference,size:size,landscape:horizontal)}
                else {nativeLayout(size:size,landscape:horizontal,tight:tight,planVisible:planVisible)}
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
        }
        #if DEBUG && targetEnvironment(simulator)
        .modifier(PlanCaptureProbe(area:.stage))
        #endif
    }
    private var sceneTitle: some View {
        Label(quiet ? "静听":(still ? "静景":(snowWindowActive ? "雪夜侧窗":(coastalWindowActive ? "沿海车窗":(rainPaneActive ? "雨滴车窗":(online == nil ? scene.title : "B 站雨声"))))),
              systemImage: quiet ? "headphones":(still ? "photo":(online == nil ? scene.symbol:"play.rectangle")))
            .font(.subheadline.weight(.medium)).foregroundStyle(scene.accent)
            .lineLimit(dynamicType.isAccessibilitySize ? 3:2)
    }
    @discardableResult private func changeReadingLamp(displayed:Bool)->Bool {
        guard readingLampAvailable,readingLampRequested==displayed,showSceneGallery,coverIsPresented,
              actionWindow.foreground,visibleChrome,!presetLibrary,continuationRequest==nil,
              quickTaskDraft==nil,remainingRouteRequest==nil else {return false}
        readingLampRequested.toggle()
        // Reveal the actual interior immediately; never start or stop a
        // sound, change a stored scene/lights preference, or rebuild AV.
        showSceneGallery=false
        return true
    }
    @discardableResult private func changeRainGlass(displayed:Bool)->Bool {
        guard rainGlassAvailable,rainGlassRequested==displayed,showSceneGallery,coverIsPresented,
              actionWindow.foreground,visibleChrome,!presetLibrary,continuationRequest==nil,
              quickTaskDraft==nil,remainingRouteRequest==nil else {return false}
        rainGlassRequested.toggle()
        showSceneGallery=false
        return true
    }
    @discardableResult private func changeCoastalWindow(displayed:Bool)->Bool {
        guard coastalWindowAvailable,coastalWindowRequested==displayed,showSceneGallery,coverIsPresented,
              actionWindow.foreground,visibleChrome,!presetLibrary,continuationRequest==nil,
              quickTaskDraft==nil,remainingRouteRequest==nil,arrivalTicketRequest==nil else {return false}
        coastalWindowRequested.toggle()
        showSceneGallery=false
        return true
    }
    @discardableResult private func changeSnowWindow(displayed:Bool)->Bool {
        guard snowWindowAvailable,snowWindowRequested==displayed,showSceneGallery,coverIsPresented,
              actionWindow.foreground,visibleChrome,!presetLibrary,continuationRequest==nil,
              quickTaskDraft==nil,remainingRouteRequest==nil,arrivalTicketRequest==nil else {return false}
        snowWindowRequested.toggle()
        showSceneGallery=false
        return true
    }
    @discardableResult private func changeRainPane(displayed:Bool,generation:UUID,
                                                   owner:ImmersiveActionWindow.CoverOwner?)->Bool {
        guard rainPaneAvailable,rainPaneRequested==displayed,rainPaneGeneration==generation,
              let owner,actionWindow.currentCoverOwner()==owner,
              showSceneGallery,coverIsPresented,actionWindow.foreground,visibleChrome,!presetLibrary,
              continuationRequest==nil,quickTaskDraft==nil,remainingRouteRequest==nil,arrivalTicketRequest==nil,
              UserDefaults.standard.string(forKey:"scene.v1")==AmbientScene.window.rawValue,
              !UserDefaults.standard.bool(forKey:"focus.quietWindow"),
              !UserDefaults.standard.bool(forKey:"focus.stillScene"),
              (UserDefaults.standard.object(forKey:"appearance.trainJourney") as? Bool ?? true),
              (UserDefaults.standard.object(forKey:"appearance.photoScenes") as? Bool ?? true),
              (UserDefaults.standard.object(forKey:"appearance.liveSceneVideos") as? Bool ?? true),
              !UserDefaults.standard.bool(forKey:"rain.useVideo"),
              !UserDefaults.standard.bool(forKey:"rain.useBilibili") else {return false}
        rainPaneRequested.toggle();rainPaneGeneration=UUID()
        showSceneGallery=false
        return true
    }
    private var scenePicker: some View {
        let displayed=store.session
        let snowFraming=snowWindowAvailable,rainFraming=rainPaneAvailable
        let framingOn:Bool?=snowFraming ? snowWindowActive:(rainFraming ? rainPaneActive:(coastalWindowAvailable ? coastalWindowActive:nil))
        let rainGeneration=rainPaneGeneration
        let rainOwner=actionWindow.currentCoverOwner()
        let changeFraming:(Bool)->Bool = {displayed in
            if snowFraming {return changeSnowWindow(displayed:displayed)}
            if rainFraming {return changeRainPane(displayed:displayed,generation:rainGeneration,owner:rainOwner)}
            return changeCoastalWindow(displayed:displayed)
        }
        let glanceAction:(()->Void)?=windowGlanceAvailable ? {
            _=requestWindowGlance(displayed:displayed,fromGallery:true)
        }:nil
        let destinationAction:(()->Bool)?=destinationOnlyAvailable ? {
            requestDestinationOnly(displayed:displayed,fromGallery:true)
        }:nil
        return Button {
            showSceneGallery=true
        } label: {
            HStack(spacing: 4) {
                sceneTitle
                Image(systemName:"chevron.down").font(.caption2.weight(.semibold)).foregroundStyle(scene.accent)
            }.padding(.horizontal,4).frame(minHeight:44)
        }.buttonStyle(.plain)
            .accessibilityLabel("切换沉浸背景")
            .accessibilityValue(quiet ? "静听模式":(still ? "静态照片":(online == nil ? scene.title : "B 站雨声")))
            #if DEBUG && targetEnvironment(simulator)
            .modifier(WindowGlanceFrameProbe(area:.snowScene,enabled:ProcessInfo.processInfo.arguments.contains("--preview-snow-train-window")))
            .background {
                if SceneGalleryFirstLookSmoke.requested {
                    NativeControlMountProbe {id,view in
                        SceneGalleryFirstLookSmoke.shared.entry(id:id,view:view,action:{showSceneGallery=true})
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
            .popover(isPresented:$showSceneGallery,arrowEdge:.top) {
                SceneGalleryPicker(selected:scene,online:online != nil,
                    hasLocal:RainVideoStorage.url(for:rainVideoFilename) != nil,
                    hasBilibili:BilibiliVideoReference(bilibiliURL) != nil,motion:elaborateMotion,quiet:$quiet,still:$still,
                    select:selectScene,
                    offlineRain:{photoScenes=true;bundledVideo=true;useBilibili=false;useRainVideo=false;selectScene(.rain)},
                    highQualityRain:{hdScenes=true;photoScenes=true;bundledVideo=false;useBilibili=false;useRainVideo=false;selectScene(.rain)},
                    localRain:{useBilibili=false;useRainVideo=true;selectScene(.rain)},
                    bilibiliRain:{useRainVideo=false;useBilibili=true;selectScene(.rain)},showsTrainChoice:true,
                    visualOnlyMenu:VisualOnlyWindowMenu(sound:sound,sceneKey:$sceneKey,owner:.focus),
                    onWindowGlance:glanceAction,onDestinationOnly:destinationAction,
                    readingLampOn:readingLampAvailable ? readingLampActive:nil,
                    onReadingLamp:{displayed in _=changeReadingLamp(displayed:displayed)},
                    rainGlassOn:rainGlassAvailable ? rainGlassActive:nil,
                    onRainGlass:{displayed in changeRainGlass(displayed:displayed)},
                    coastalWindowOn:framingOn,onCoastalWindow:changeFraming)
                    .presentationCompactAdaptation(.sheet)
                    .presentationDetents([.medium,.large])
            }
    }
    private func selectScene(_ item: AmbientScene) {
        // Shared storage keeps the dashboard and cover in sync. Do not reset
        // either the focus timer or the sleep deadline when choosing a scene.
        guard item != scene else { return }
        // The temporary snow side pane belongs to the selected scene, not
        // to a later return after an explicit change of scenery.
        snowWindowRequested=false;invalidateRainPane()
        withAnimation(elaborateMotion ? .spring(response:0.40,dampingFraction:1.0) : nil) {
            sceneKey = item.rawValue
        }
        sound.changeScene(item)
    }

    @ViewBuilder private func nativeLayout(size:CGSize,landscape:Bool,tight:Bool,planVisible:Bool)->some View {
        if seatAwayActive {
            seatAwayTicket.frame(maxWidth:min(320,size.width*0.76))
                .frame(maxWidth:.infinity,maxHeight:.infinity)
        } else if arrivalWindowActive,let lease=arrivalWindowLease {
            // Terminal view is an explicit static moment, not another
            // timeline or an automatically completed station.
            let width=min(244,max(1,size.width*0.66))
            let right=TrainSeatPerspective(stored:seatPerspectiveKey) == .leftSeat
            VStack(alignment:.leading,spacing:5) {
                Label("旅途抵达",systemImage:"checkmark.seal")
                    .font(.subheadline.weight(.medium)).foregroundStyle(scene.accent)
                Text(lease.moment.caption).font(.system(.subheadline,design:.rounded))
                    .foregroundStyle(.white.opacity(0.86))
                Text("停一会儿，再出发").font(.caption2).foregroundStyle(.white.opacity(0.72))
            }.padding(11).frame(width:width,alignment:.leading)
                .background(.black.opacity(0.34),in:RoundedRectangle(cornerRadius:20))
                .glassEffect(.regular,in:RoundedRectangle(cornerRadius:20))
                #if DEBUG && targetEnvironment(simulator)
                .modifier(WindowGlanceFrameProbe(area:.ticket,value:lease.moment.caption))
                #endif
                .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:right ? .bottomTrailing:.bottomLeading)
        } else if destinationOnlyActive {
            // No TimelineView or periodic progress is in this branch.
            let width=min(244,max(1,size.width*0.66))
            let right=TrainSeatPerspective(stored:seatPerspectiveKey) == .leftSeat
            destinationTicket
                .frame(width:width)
                .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:right ? .bottomTrailing:.bottomLeading)
        } else if let waiting=routeGlanceWaiting {
            // A completed intermediate leg has no running clock. Keep the
            // existing compact composition, not a paused TimelineView.
            let width=min(244,max(1,size.width*0.66))
            let right=TrainSeatPerspective(stored:seatPerspectiveKey) == .leftSeat
            routeWaitingTicket(waiting).frame(width:width)
                .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:right ? .bottomTrailing:.bottomLeading)
        } else if windowGlanceActive {
            // Only the existing real readout changes its composition. The
            // window aperture remains full-size under this small cabin ticket.
            let width=min(244,max(1,size.width*0.66))
            let right=TrainSeatPerspective(stored:seatPerspectiveKey) == .leftSeat
            readout(size:CGSize(width:width,height:size.height),tight:true,windowGlance:true)
                .frame(width:width)
                .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:right ? .bottomTrailing:.bottomLeading)
        } else if landscape && tight && showChrome && !dynamicType.isAccessibilitySize {
            HStack(spacing:12) {
                readout(size:CGSize(width:size.width*0.54,height:size.height),tight:true)
                    .frame(maxWidth:.infinity)
                focusDock(maxHeight:size.height).frame(width:min(325,max(168,size.width*0.45)))
            }
        } else if showChrome {
            ViewThatFits(in:.vertical) {
                if let reserve=stopoverLoungeReserve(size:size,landscape:landscape,planVisible:planVisible) {
                    stopoverLounge(size:size,reserve:reserve)
                }
                VStack(spacing:tight ? 8:16) {
                    readout(size:size,tight:tight)
                    focusDock(maxHeight:nil).frame(maxWidth:440)
                }.frame(maxWidth:.infinity)
                ScrollView {
                    VStack(spacing:8) {
                        readout(size:size,tight:true)
                        focusDock(maxHeight:nil).frame(maxWidth:440)
                    }.frame(maxWidth:.infinity)
                }.scrollIndicators(.hidden)
            }
            #if DEBUG && targetEnvironment(simulator)
            .onChange(of:stopoverLoungeLayoutDiagnostic(size:size,landscape:landscape,planVisible:planVisible),initial:true) {_,value in
                if StopoverLoungeNativeSmoke.requested,!store.session.isStudyPhase,store.session.isRunning {
                    StopoverLoungeNativeSmoke.shared.observeLayout(value)
                }
            }
            #endif
        } else if dynamicType.isAccessibilitySize {
            ScrollView {
                readout(size:size,tight:tight)
            }.scrollIndicators(.hidden)
        } else {
            readout(size:size,tight:tight)
        }
    }

    // The official, interactive player lives in its own layout slot. Neither
    // timer controls, planning nor the music summary overlap its chrome.
    @ViewBuilder private func onlineLayout(_ reference:BilibiliVideoReference,size:CGSize,landscape:Bool)->some View {
        if landscape && size.width>=450 {
            HStack(spacing:10) {
                VStack(spacing:6) {
                    BilibiliVideoPanel(reference:reference,active:scenePhase == .active)
                    offlineButton
                }.frame(width:size.width*0.53)
                ScrollView {
                    VStack(spacing:8) {
                        readout(size:CGSize(width:size.width*0.43,height:size.height),tight:true)
                        if showChrome {focusDock(maxHeight:nil)}
                    }
                }.scrollIndicators(.hidden)
            }.frame(maxHeight:.infinity)
        } else {
            ScrollView {
                VStack(spacing:10) {
                    BilibiliVideoPanel(reference:reference,active:scenePhase == .active)
                        .frame(maxWidth:800)
                    offlineButton
                    readout(size:size,tight:size.height<440)
                    if showChrome {focusDock(maxHeight:nil).frame(maxWidth:440)}
                }.frame(maxWidth:.infinity)
            }.scrollIndicators(.hidden)
        }
    }

    private func stopoverLoungeReserve(size:CGSize,landscape:Bool,planVisible:Bool)->CGFloat? {
        let owner=coverIsPresented && visibleChrome && actionWindow.foreground && scenePhase == .active &&
            quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue &&
            actionWindow.window?.isKeyWindow==true && actionWindow.window?.isHidden==false &&
            !planVisible && !soundDetails && !presetLibrary && !showSceneGallery &&
            continuationRequest==nil && quickTaskDraft==nil && remainingRouteRequest==nil &&
            arrivalTicketRequest==nil && cabinReadout==nil
        // The saved wide-only preference is not an open plan on an
        // ordinary portrait layout. The parent passes the actual same
        // visibility decision used to place the real plan panel.
        guard !landscape,!dynamicType.isAccessibilitySize,!quiet,!still,
              scene == .rain,photoScenes,hdScenes,bundledVideo,!useRainVideo,!useBilibili,
              TrainSeatPerspective(stored:seatPerspectiveKey) != .studyDesk else {return nil}
        return FocusStopoverLoungePolicy.reservesWindow(session:store.session,at:.now,
            train:trainJourney,owner:owner,width:Double(size.width),height:Double(size.height)).map{CGFloat($0)}
    }
    private func stopoverLounge(size:CGSize,reserve:CGFloat)->some View {
        VStack(spacing:8) {
            Spacer(minLength:reserve).frame(maxWidth:.infinity)
                #if DEBUG && targetEnvironment(simulator)
                .background {stopoverLoungeProbe(.clear)}
                #endif
            readout(size:size,tight:true,stopoverLounge:true)
                .padding(10).frame(maxWidth:440)
                .background(.black.opacity(0.34),in:RoundedRectangle(cornerRadius:20))
                .glassEffect(.regular,in:RoundedRectangle(cornerRadius:20))
                #if DEBUG && targetEnvironment(simulator)
                .background {stopoverLoungeProbe(.ticket)}
                #endif
            // These are precisely the old actual dock and all its actions,
            // not a second timer or a reduced list of stopover controls.
            focusDock(maxHeight:nil).frame(maxWidth:440)
                #if DEBUG && targetEnvironment(simulator)
                .background {stopoverLoungeProbe(.dock)}
                #endif
        }.frame(maxWidth:.infinity)
    }

    #if DEBUG && targetEnvironment(simulator)
    /// Observe the actual existing layout offer and real current owner,
    /// not a guessed device size or a new preferred composition. The real
    /// mounted clear/ticket/dock/clock probes still decide native success.
    private func stopoverLoungeLayoutDiagnostic(size:CGSize,landscape:Bool,planVisible:Bool)->String {
        guard StopoverLoungeNativeSmoke.requested else {return ""}
        let offered=stopoverLoungeReserve(size:size,landscape:landscape,planVisible:planVisible)
        let ordinary=coverIsPresented && visibleChrome
        let foreground=actionWindow.foreground && scenePhase == .active
        let key=actionWindow.window?.isKeyWindow==true && actionWindow.window?.isHidden==false
        let modal=planVisible || soundDetails || presetLibrary || showSceneGallery ||
            continuationRequest != nil || quickTaskDraft != nil || remainingRouteRequest != nil ||
            arrivalTicketRequest != nil || cabinReadout != nil
        let modalDetail="planActual=\(planVisible) widePreference=\(widePlanVisible) details=\(soundDetails) preset=\(presetLibrary) gallery=\(showSceneGallery) continuation=\(continuationRequest != nil) quickTask=\(quickTaskDraft != nil) remainingRoute=\(remainingRouteRequest != nil) arrival=\(arrivalTicketRequest != nil) readout=\(cabinReadout != nil)"
        let route=store.session.activeRoute
        return "actual stop layout size=\(size) reserve=\(String(describing:offered)) landscape=\(landscape) ordinary=\(ordinary) foreground=\(foreground) phase=\(scenePhase) key=\(key) modal=\(modal) \(modalDetail) workspace=\(quickTaskWorkspaceKey) quiet=\(quiet) still=\(still) scene=\(scene.rawValue) photo=\(photoScenes) hd=\(hdScenes) bundled=\(bundledVideo) external=\(useRainVideo || useBilibili) train=\(trainJourney) desk=\(TrainSeatPerspective(stored:seatPerspectiveKey) == .studyDesk) accessibility=\(dynamicType.isAccessibilitySize) studyCount=\(route?.plan.studyMinutes.count ?? 0) segment=\(route?.segmentIndex ?? -1)"
    }
    @ViewBuilder private func stopoverLoungeProbe(_ part:StopoverLoungeNativeSmoke.Part)->some View {
        if StopoverLoungeNativeSmoke.requested {
            NativeControlMountProbe(minimum:1) {id,view in
                StopoverLoungeNativeSmoke.shared.observe(part,id:id,view:view,session:store.session)
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
    }
    #endif

    private func routeWaitingTicket(_ waiting:FocusGlanceRouteWaiting)->some View {
        VStack(alignment:.leading,spacing:5) {
            Text(waiting.arrival.kind.title+" · 待续程").font(.caption.weight(.medium))
                .foregroundStyle(.white.opacity(0.8)).accessibilityAddTraits(.isHeader)
            Text(waiting.nextTitle).font(.system(.subheadline,design:.rounded).weight(.medium))
                .lineLimit(2).accessibilityLabel(waiting.nextTitle)
            Text("计划 \(waiting.next.minutes) 分钟 · 尚未开始")
                .font(.caption2).foregroundStyle(.white.opacity(0.75))
        }.foregroundStyle(.white).padding(11).frame(maxWidth:.infinity,alignment:.leading)
            .background(.black.opacity(0.34),in:RoundedRectangle(cornerRadius:20))
            .glassEffect(.regular,in:RoundedRectangle(cornerRadius:20))
            #if DEBUG && targetEnvironment(simulator)
            .modifier(WindowGlanceFrameProbe(area:.ticket))
            .background {
                if RouteWaitingGlanceSmoke.requested {
                    NativeControlMountProbe(minimum:1) {id,view in
                        RouteWaitingGlanceSmoke.shared.ticket(id:id,view:view,waiting:waiting)
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
    }

    private var seatAwayTicket:some View {
        // This is an unattended-screen placard, not the goal card. Keep
        // private task, goal and continuation cue in the real session only.
        VStack(spacing:8) {
            Label("座位暂留 · 已暂停",systemImage:"pause.circle")
                .font(.system(.title3,design:.rounded).weight(.medium))
                .foregroundStyle(scene.accent)
                #if DEBUG && targetEnvironment(simulator)
                .modifier(WindowGlanceFrameProbe(area:.seatStatus,value:"已暂停"))
                #endif
            Text("本程为你保留").font(.system(.headline,design:.rounded))
            Text("计时已暂停 · 声音保持原样")
                .font(.caption).foregroundStyle(.white.opacity(0.68))
        }.multilineTextAlignment(.center).foregroundStyle(.white)
            .padding(12)
            #if DEBUG && targetEnvironment(simulator)
            .modifier(WindowGlanceFrameProbe(area:.ticket))
            #endif
    }

    private var destinationTicket:some View {
        let journey=FocusJourney(session:store.session,intention:store.focusIntention,
                                 taskTitle:store.selectedTask?.title,at:.now)
        return VStack(alignment:.leading,spacing:6) {
            Label("只看目的地",systemImage:"scope")
                .font(.caption.weight(.medium)).foregroundStyle(scene.accent)
            Text(journey.destination)
                .font(.system(.headline,design:.rounded)).lineLimit(2)
                .accessibilityLabel("目的地："+journey.destination)
                #if DEBUG && targetEnvironment(simulator)
                .modifier(WindowGlanceFrameProbe(area:.goal,value:journey.destination))
                #endif
            if let station=journey.routePresentation.glance?.compactCurrentTitle {
                Text(station).font(.caption2.weight(.medium)).lineLimit(2)
                    .foregroundStyle(.white.opacity(0.78)).accessibilityLabel(station)
                    #if DEBUG && targetEnvironment(simulator)
                    .modifier(WindowGlanceFrameProbe(area:.station,value:station))
                    #endif
            }
        }.foregroundStyle(.white).padding(11)
            .frame(maxWidth:.infinity,alignment:.leading)
            .background(.black.opacity(0.34),in:RoundedRectangle(cornerRadius:20))
            .glassEffect(.regular,in:RoundedRectangle(cornerRadius:20))
            #if DEBUG && targetEnvironment(simulator)
            .modifier(WindowGlanceFrameProbe(area:.ticket))
            #endif
    }

    private func readout(size:CGSize,tight:Bool,windowGlance:Bool=false,deskCabin:Bool=false,stopoverLounge:Bool=false)->some View {
        let taskOwner=actionWindow.currentCoverOwner()
        let taskOwnerRefresh=arrivalTaskOwnerRefresh
        let completionTask=arrivalTaskOwnerValid ? store.arrivalTaskCompletion:nil
        return WindowlineFocusReadout(session:store.session,intention:store.focusIntention,
            taskTitle:store.selectedTask?.title,accent:scene.accent,quiet:quiet,elaborate:elaborateMotion && !windowGlance,
            style:dialStyle,completion:store.completionMessage,arrival:store.arrivalSnapshot,
            sleepActive:sound.sleepTimer.isActive,onPrepareSleep:{receipt in
                guard arrivalTicketRequest==nil else {return}
                onPrepareSleep(receipt)
            },pulseID:store.completionPulseID,
            pulseAt:store.completionPulseAt,
            clockSize:windowGlance ? 38:(stopoverLounge ? 45:max(39,min(146,size.width*(showChrome ? 0.23:0.28),size.height*0.35))),
            tight:tight,contextVisible:showChrome && !windowGlance,immersiveSurface:true,onPrepareDestination:{intent in
                guard visibleChrome,!presetLibrary,continuationRequest==nil,arrivalTicketRequest==nil else {return}
                onPrepareDestination(intent)
            },onwardChoices:store.onwardDepartureOptions,onShortDeparture:{request in
                guard coverIsPresented,actionWindow.foreground,
                      quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue,
                      visibleChrome,!presetLibrary,!showSceneGallery,continuationRequest==nil,quickTaskDraft==nil,
                      arrivalTicketRequest==nil else {return}
                _=store.departAfterArrival(request)
            },windowGlance:windowGlance,deskCabin:deskCabin,stopoverLounge:stopoverLounge,departurePulse:store.departurePulse,
            departureOwnerVisible:coverIsPresented && actionWindow.foreground && !presetLibrary &&
                continuationRequest==nil && !showSceneGallery && quickTaskDraft==nil && remainingRouteRequest==nil &&
                arrivalTicketRequest==nil,
            onOpenRemaining:requestRemainingRoute,hasCompletedRouteReceipt:store.currentCompletedRouteReceipt != nil,
            arrivalRestChoices:availableArrivalRestChoices?() ?? [],
            onPrepareArrivalRest:{request in
                guard coverIsPresented,actionWindow.foreground,quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue,
                      visibleChrome,!presetLibrary,!showSceneGallery,continuationRequest==nil,quickTaskDraft==nil,
                      remainingRouteRequest==nil,arrivalTicketRequest==nil else {return}
                onPrepareArrivalRest?(request)
            },onOpenArrivalTicket:requestArrivalTicket,arrivalTask:completionTask,
            onCompleteArrivalTask:{request in
                guard taskOwnerRefresh==arrivalTaskOwnerRefresh else {return false}
                return completeArrivalTask(request,owner:taskOwner)
            },onOpenArrivalWindow:arrivalWindowEntry)
        .modifier(PanelReveal(visible:revealed,order:1,elaborate:elaborateMotion && !windowGlance))
    }

    private func focusDock(maxHeight:CGFloat?)->some View {
        Group {
            if let maxHeight {
                ScrollView {focusDockContents}
                    .scrollIndicators(.hidden).frame(maxHeight:maxHeight)
            } else {
                focusDockContents
            }
        }
        #if DEBUG && targetEnvironment(simulator)
        .modifier(PreviewVisibleDockMount { id, mounted in
            guard PureControlsCaptureBridge.requested || ProcessInfo.processInfo.arguments.contains("--preview-coastal-window") ||
                  ProcessInfo.processInfo.arguments.contains("--preview-snow-train-window") else {return}
            if mounted {previewFocusDockIDs.insert(id)}
            else {previewFocusDockIDs.remove(id)}
        })
        #endif
    }

    @MainActor private func performFocusCountdownExtension(_ request:FocusCountdownExtensionIntent, _ minutes:Int)->Bool {
        guard coverIsPresented,actionWindow.foreground,
              quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue,visibleChrome,
              !quiet,!presetLibrary,!showSceneGallery,continuationRequest==nil,
              (FocusWorkspaceMode(rawValue:UserDefaults.standard.string(forKey:"workspace.mode") ?? "") ?? .focus) == .focus,
              !UserDefaults.standard.bool(forKey:"focus.quietWindow"),
              quickTaskDraft==nil,remainingRouteRequest==nil,arrivalTicketRequest==nil else {return false}
        return store.extendCountdown(request,minutes:minutes)
    }

    @MainActor private func performCabinPrimary(_ displayed:FocusPrimaryControlIntent)->Bool {
        let arm=displayed.action == .pause && TrainPauseReflectionPolicy.canArm(session:store.session,at:.now,owner:pauseCabinOwner)
        let accepted=store.performPrimaryControl(displayed)
        if accepted {
            let current=store.session
            pausedCabinSession=arm && TrainPauseReflectionPolicy.visible(paused:current,current:current,owner:pauseCabinOwner) ? current:nil
        }
        return accepted
    }

    @MainActor private var upcomingStopAction:(@MainActor (FocusNextStopAdjustmentIntent,Int)->Bool)? {
        guard !quiet,let receipt=store.arrivalSnapshot,receipt.kind == .routeStudy,
              receipt.isCurrent(for:store.session),let owner=actionWindow.currentCoverOwner(requiresStable:true) else {return nil}
        let revision=store.nextStopRevision
        return {request,minutes in
            guard coverIsPresented,actionWindow.currentCoverOwner(requiresStable:true)==owner,
                  quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue,visibleChrome,!quiet,
                  !presetLibrary,!showSceneGallery,continuationRequest==nil,quickTaskDraft==nil,
                  remainingRouteRequest==nil,arrivalTicketRequest==nil,store.arrivalSnapshot==receipt,
                  !UserDefaults.standard.bool(forKey:"focus.quietWindow") else {return false}
            return store.adjustUpcomingStop(request,minutes:minutes,expectedRevision:revision)
        }
    }

    @MainActor private func currentStableContinuityOwner()->ImmersiveActionWindow.CoverOwner? {
        // Keep the genuine native-stability publication as an observation
        // dependency, but authorize only the currently attached key-window
        // cover and exact live lease. A stale publication cannot authorize
        // an action, nor can it hide a subsequently proven current owner.
        _=pausedRestStableOwner
        return actionWindow.currentCoverOwner(requiresStable:true)
    }

    @MainActor private var stopwatchNextAction:(@MainActor (FocusStopwatchNextJourneyIntent,UUID)->Bool)? {
        guard !quiet,FocusStopwatchNextJourneyIntent(session:store.session) != nil,
              let owner=currentStableContinuityOwner() else {return nil}
        let revision=store.nextStopRevision,task=store.selectedTask,intention=store.focusIntention
        return {request,displayedRevision in
            guard displayedRevision==revision,coverIsPresented,actionWindow.currentCoverOwner(requiresStable:true)==owner,
                  quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue,visibleChrome,!quiet,
                  !presetLibrary,!showSceneGallery,continuationRequest==nil,quickTaskDraft==nil,
                  remainingRouteRequest==nil,arrivalTicketRequest==nil,
                  !UserDefaults.standard.bool(forKey:"focus.quietWindow") else {return false}
            return store.prepareNextJourneyFromStopwatch(request,expectedRevision:revision,
                expectedTask:task,expectedIntention:intention)
        }
    }

    @MainActor private var pausedAdjustmentAction:(@MainActor (FocusPausedCountdownOffer,Int)->Bool)? {
        // The child owns the actual top native entry and later review. A
        // stable underlying cover must survive its own sheet presentation.
        guard !quiet,FocusPausedCountdownAdjustmentIntent(session:store.session,at:.now) != nil,
              let owner=actionWindow.currentCoverOwner() else {return nil}
        let context=FocusPausedCountdownContext(revision:store.nextStopRevision,task:store.selectedTask,intention:store.focusIntention)
        return {request,delta in
            guard request.context==context,coverIsPresented,actionWindow.currentCoverOwner()==owner,
                  quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue,visibleChrome,!quiet,
                  !presetLibrary,!showSceneGallery,continuationRequest==nil,quickTaskDraft==nil,
                  remainingRouteRequest==nil,arrivalTicketRequest==nil,!soundDetails,
                  actionWindow.window?.rootViewController?.presentedViewController?.presentedViewController != nil,
                  !UserDefaults.standard.bool(forKey:"focus.quietWindow"),
                  (FocusWorkspaceMode(rawValue:UserDefaults.standard.string(forKey:"workspace.mode") ?? "") ?? .focus) == .focus else {return false}
            return store.adjustPausedCountdown(request.intent,delta:delta,expectedRevision:context.revision,
                expectedTask:context.task,expectedIntention:context.intention)
        }
    }

    @MainActor private var upcomingStationSwapAction:(@MainActor (FocusUpcomingStationSwapIntent,UUID)->Bool)? {
        guard !quiet,store.upcomingStationSwapAvailable,
              let owner=actionWindow.currentCoverOwner(requiresStable:true) else {return nil}
        let revision=store.nextStopRevision
        return {request,displayedRevision in
            guard displayedRevision==revision,coverIsPresented,actionWindow.currentCoverOwner(requiresStable:true)==owner,
                  quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue,visibleChrome,!quiet,
                  !presetLibrary,!showSceneGallery,continuationRequest==nil,quickTaskDraft==nil,
                  remainingRouteRequest==nil,arrivalTicketRequest==nil,
                  !UserDefaults.standard.bool(forKey:"focus.quietWindow") else {return false}
            return store.swapUpcomingStations(request,expectedRevision:revision)
        }
    }

    @MainActor private var focusDockActions:WindowlineFocusActions {
        let extensionAction:(@MainActor (FocusCountdownExtensionIntent,Int)->Bool)?
        if quiet {extensionAction=nil} else {extensionAction=performFocusCountdownExtension}
        return WindowlineFocusActions(session:store.session,accent:scene.accent,elaborate:elaborateMotion,
            onPrimary:{request in performCabinPrimary(request)},onReset:{store.resetTimer(ifUnchanged:$0,confirmed:$1)},onSkipRest:{store.performRestSkip($0)},
            onAdvanceStop:{store.endStopoverEarly(ifUnchanged:$0,confirmed:$1)},
            onAdjustUpcomingStudy:{request,minutes in
                guard coverIsPresented,actionWindow.foreground,
                      quickTaskWorkspaceKey==FocusWorkspaceMode.focus.rawValue,visibleChrome,
                      !presetLibrary,!showSceneGallery,continuationRequest==nil,quickTaskDraft==nil else {return false}
                return store.adjustUpcomingStudy(request,minutes:minutes)
            },
            onEditContinuation:requestContinuation,
            onContinuationMounted:{ displayed in
                #if DEBUG
                store.reportPreviewContinuationMounted(displayed)
                #if targetEnvironment(simulator)
                if ProcessInfo.processInfo.arguments.contains("--preview-continuation-resize"),
                   previewContinuationPlanBaseline == nil,displayed == store.session,
                   displayed.canEditContinuationCue,displayed.finishedCountdown,
                   displayed.activeRoute?.segmentIndex == 0 {
                    previewContinuationPlanBaseline=continuationPlanBaseline
                    Task { @MainActor in
                        await Task.yield()
                        guard !Task.isCancelled else {return}
                        requestContinuation(displayed)
                    }
                }
                #endif
                #endif
            },previewUpcomingStudyMount:true,
            onExtendCountdown:extensionAction,previewPauseCabinMount:true,
            onAdjustUpcomingStop:upcomingStopAction,
            upcomingSwapRevision:store.upcomingStationSwapAvailable ? store.nextStopRevision:nil,
            onSwapUpcomingStations:upcomingStationSwapAction,
            stopwatchNextRevision:store.nextStopRevision,onPrepareStopwatchNext:stopwatchNextAction,
            pausedAdjustmentContext:FocusPausedCountdownContext(revision:store.nextStopRevision,task:store.selectedTask,intention:store.focusIntention),
                            onAdjustPausedCountdown:pausedAdjustmentAction)
    }

    private var pausedStudyRestEntry:(@MainActor ()->Bool)? {
        guard visibleChrome,!quiet,!presetLibrary,!showSceneGallery,continuationRequest==nil,quickTaskDraft==nil,
              remainingRouteRequest==nil,arrivalTicketRequest==nil,!soundDetails,
              let owner=currentStableContinuityOwner(),
              let request=availablePausedStudyRest?(),let onPreparePausedStudyRest,
              request.intent.session==store.session else {return nil}
        return {
            guard visibleChrome,!quiet,!presetLibrary,!showSceneGallery,continuationRequest==nil,quickTaskDraft==nil,
                  remainingRouteRequest==nil,arrivalTicketRequest==nil,!soundDetails,
                  actionWindow.currentCoverOwner(requiresStable:true)==owner,
                  availablePausedStudyRest?()==request else {return false}
            return onPreparePausedStudyRest(request,owner.cover)
        }
    }
    private func pausedStudyRestButton(_ action:@escaping @MainActor ()->Bool)->some View {
        Button {_=action()} label: {
            Label("歇 5 分钟",systemImage:"moon.stars")
                .font(.caption.weight(.medium)).frame(minWidth:44,minHeight:44)
        }.buttonStyle(.glass)
            .accessibilityHint("保留本段真实暂停，打开本次短休准备。只有明确开始才启动助眠")
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if PausedStudyRestNativeSmoke.requested {
                    NativeScrollableControlProbe {id,view in
                        PausedStudyRestNativeSmoke.shared.observe(id:id,view:view,part:.entry,action:action)
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
    }
    private var focusDockContents:some View {
        let displayedPlayback = sound.playbackControlIntent
        return VStack(spacing:8) {
            focusDockActions
            if let action=pausedStudyRestEntry {pausedStudyRestButton(action)}
            if seatAwayAvailable {
                let displayed=store.session
                Button { _=requestSeatAway(displayed:displayed) } label: {
                    Label("暂离座位",systemImage:"figure.walk.departure")
                        .font(.caption.weight(.medium)).frame(minWidth:44,minHeight:44)
                }.buttonStyle(.glass)
                    .accessibilityHint("保留原真实暂停、目标和声音，暂时关闭窗景与数字；回来可以恢复或明确继续")
                    #if DEBUG && targetEnvironment(simulator)
                    .background {
                        if ProcessInfo.processInfo.arguments.contains("--preview-window-glance") {
                            NativeControlMountProbe {id,view in
                                SeatAwayNativeSmoke.shared.observe(id:id,view:view) {requestSeatAway(displayed:displayed)}
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
            }
            HStack(spacing:8) {
                Button {_ = sound.performPlaybackControl(displayedPlayback,scene:scene)} label: {
                    Image(systemName:displayedPlayback.action == .cancelResume ? "speaker.badge.exclamationmark" :
                            (displayedPlayback.action == .stop ? "speaker.wave.2.fill":"speaker.slash.fill"))
                        .frame(width:44,height:44)
                }.buttonStyle(.glass).accessibilityLabel(displayedPlayback.action.label)
                Button {
                    withAnimation(elaborateMotion ? .spring(response:0.30,dampingFraction:0.94):nil) {soundDetails.toggle()}
                } label: {
                    Label("音景",systemImage:soundDetails ? "chevron.up":"waveform")
                        .font(.caption.weight(.semibold)).frame(minHeight:44)
                }.buttonStyle(.glass).accessibilityValue(soundDetails ? "已展开":"已折叠")
                Button {presetLibrary=true} label: {
                    Image(systemName:"bookmark").frame(width:44,height:44)
                }.buttonStyle(.glass).accessibilityLabel("音景收藏")
            }
            if soundDetails {
                VStack(spacing:8) {
                    Slider(value:$sound.volume).tint(scene.accent)
                        .accessibilityLabel("环境音设定音量").accessibilityValue(sound.masterLevel.percentageLabel)
                    ScrollView(.horizontal) {
                        HStack(spacing:7) {
                            AmbientSourceControl(sound:sound,scene:scene)
                            SleepTimerControl(sound:sound,scene:scene)
                            Menu {
                                Picker("计时盘样式",selection:$dialStyleKey) {
                                    ForEach(ImmersiveDialStyle.allCases) {style in
                                        Label(style.title,systemImage:style.symbol).tag(style.rawValue)
                                    }
                                }
                            } label: {
                                Image(systemName:dialStyle.symbol).frame(width:44,height:44)
                                    .glassEffect(.regular.interactive(),in:Capsule())
                            }.buttonStyle(.plain)
                                .accessibilityLabel("全屏计时盘样式").accessibilityValue(dialStyle.title)
                        }
                    }.scrollIndicators(.hidden)
                }.padding(10).background(.black.opacity(0.34),in:RoundedRectangle(cornerRadius:18))
            }
            if sound.isAwaitingResume {
                Text("环境音暂停 · 点击扬声器可取消恢复").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var offlineButton: some View {
        Button {photoScenes=true;bundledVideo=true;useBilibili=false;useRainVideo=false} label: {
            Label("切回离线雨林",systemImage:"leaf").font(.caption.weight(.medium))
        }.buttonStyle(.glass)
    }

}

/// Shares the exact planner data with the dashboard; no duplicate task state.
private struct ImmersivePlanPanel:View {
    @Bindable var store:StudyStore
    let accent:Color
    let elaborate:Bool
    let compact:Bool
    @Binding var filter:TaskFilter
    let onAdd:()->Void
    @AppStorage("tasks.sort") private var taskSortKey=StudyTaskSort.manual.rawValue
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private var tasks:[StudyTask] {
        (StudyTaskSort(rawValue:taskSortKey) ?? .manual).ordered(store.visibleTasks(filter))
    }
    var body:some View {
        let tasks=self.tasks
        let checked=tasks.filter(\.isDone).count
        VStack(alignment:.leading,spacing:compact ? 6:10) {
            HStack(spacing:8) {
                Image(systemName:"list.bullet.clipboard").foregroundStyle(accent)
                Text("学习计划").font(.headline)
                Spacer(minLength:0)
                Text("\(checked)/\(tasks.count)").font(.caption.monospacedDigit().weight(.medium)).foregroundStyle(accent)
                Button(action:onAdd) {
                    Image(systemName:"plus").font(.headline)
                        .frame(width:44,height:44).contentShape(Rectangle())
                }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle())
                    .accessibilityLabel("添加作业")
            }
            if !compact {
                ProgressView(value:tasks.isEmpty ? 0:Double(checked)/Double(tasks.count))
                    .tint(accent).accessibilityLabel("学习任务完成进度")
                    .accessibilityValue("\(checked)项，共\(tasks.count)项")
            }
            Picker("学习计划范围",selection:$filter) {
                Text("今日").tag(TaskFilter.today)
                Text("未来").tag(TaskFilter.upcoming)
                Text("全部").tag(TaskFilter.all)
            }.pickerStyle(.segmented)
            if tasks.isEmpty {
                VStack(spacing:8) {
                    Image(systemName:"checklist").font(.title2).foregroundStyle(accent)
                    Text("暂无\(filter.rawValue)任务").font(.subheadline.weight(.medium))
                    if !compact {
                        Text("添加一项，继续原来的旅途。")
                            .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                    if filter != .all {
                        Button("查看全部") { filter = .all }
                            .font(.caption.weight(.medium)).buttonStyle(.glass)
                    }
                }.frame(maxWidth:.infinity).padding(.vertical,10)
            } else {
                ScrollView {
                    LazyVStack(spacing:4) {
                        ForEach(tasks) {task in row(task)}
                    }
                }.scrollIndicators(.hidden)
                    // A flexible upper bound keeps the new 44pt action
                    // from pushing task rows outside a short real window.
                    .frame(maxHeight:min(compact ? 142:310,CGFloat(tasks.count)*52))
            }
        }.padding(compact ? 8:14)
            .frame(maxWidth:.infinity,alignment:.topLeading)
            .foregroundStyle(.white)
            .background {
                RoundedRectangle(cornerRadius:26)
                    .fill(reduceTransparency ? Color(white:0.10):Color.black.opacity(0.32))
                    .background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:26))
            }
            .overlay {RoundedRectangle(cornerRadius:26).strokeBorder(.white.opacity(0.13),lineWidth:0.7)}
            .clipShape(RoundedRectangle(cornerRadius:26))
            .accessibilityElement(children:.contain)
            #if DEBUG && targetEnvironment(simulator)
            .modifier(PlanCaptureProbe(area:.panel,filter:filter,completed:Set(tasks.filter(\.isDone).map(\.id))))
            #endif
    }
    private func row(_ task:StudyTask)->some View {
        Button {
            withAnimation(elaborate ? .snappy(duration:0.26):nil) {
                store.toggle(task.id)
            }
        } label: {
            HStack(alignment:.center,spacing:8) {
                Image(systemName:task.isDone ? "checkmark.circle.fill":"circle")
                    .font(.title3.weight(.medium))
                    .foregroundStyle(task.isDone ? accent:.white.opacity(0.64))
                    .contentTransition(elaborate ? .symbolEffect(.replace):.identity)
                    .frame(width:32,height:44)
                VStack(alignment:.leading,spacing:3) {
                    Text(task.title).font(.subheadline.weight(.medium))
                        .strikethrough(task.isDone)
                        .foregroundStyle(task.isDone ? .secondary:.primary).lineLimit(2)
                    HStack(spacing:5) {
                        if let subject=task.subject {Text(subject.rawValue)}
                        if task.important == true && !task.isDone {
                            Image(systemName:"flag.fill").foregroundStyle(.orange)
                        }
                        if task.id==store.session.selectedTaskID && !task.isDone {
                            Image(systemName:"scope").foregroundStyle(accent)
                        }
                    }.font(.caption2).foregroundStyle(.secondary)
                }.frame(maxWidth:.infinity,alignment:.leading)
                Spacer(minLength:0)
            }.padding(.horizontal,5)
                .frame(minHeight:44)
                .background(.white.opacity(task.isDone ? 0.025:0.055),in:RoundedRectangle(cornerRadius:12))
                .contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityLabel(task.title)
            .accessibilityValue(task.isDone ? "已完成":"未完成")
            .accessibilityHint(task.isDone ? "轻点撤销完成":"轻点标记完成")
    }
}


#if DEBUG && targetEnvironment(simulator)
private enum ImmersiveQuickTaskSmokeAction:Equatable {
    case cancel,save
    var title:String {self == .cancel ? "不要保存这项测试作业":"沉浸计划新增测试"}
    var typedPhase:String {self == .cancel ? "plan-task-cancel-typed":"plan-task-save-typed"}
}
@MainActor private final class QuickTaskEditorMount {
    weak var view:UIView?
}
@MainActor private struct QuickTaskEditorAnchor:UIViewRepresentable {
    let mount:QuickTaskEditorMount
    func makeUIView(context:Context)->UIView {
        let view=UIView(frame:.zero);view.isUserInteractionEnabled=false;mount.view=view
        return view
    }
    func updateUIView(_ view:UIView,context:Context) {mount.view=view}
}
#endif

/// One native field; the actual draft belongs to the stable fullscreen
/// owner, not to this adaptive sheet or the plan panel.
private struct ImmersiveQuickTaskEditor:View {
    @Binding var title:String
    let filter:TaskFilter
    let accent:Color
    let onSave:()->Bool
    let onCancel:()->Void
    @FocusState private var focused:Bool
    @State private var rejected=false
    #if DEBUG && targetEnvironment(simulator)
    @State private var mount=QuickTaskEditorMount()
    @State private var ranPreview=false
    private var previewAction:ImmersiveQuickTaskSmokeAction?
    func preview(action:ImmersiveQuickTaskSmokeAction?)->Self {
        var copy=self;copy.previewAction=action;return copy
    }
    #endif
    init(title:Binding<String>,filter:TaskFilter,accent:Color,onSave:@escaping ()->Bool,onCancel:@escaping ()->Void) {
        _title=title;self.filter=filter;self.accent=accent
        self.onSave=onSave;self.onCancel=onCancel
    }
    private var titleCount:Int {title.trimmingCharacters(in:.whitespacesAndNewlines).count}
    private var valid:Bool {
        StudyTask.cleanedTitle(title) != nil && titleCount<=StudyTask.titleLimit
    }
    var body:some View {
        NavigationStack {
            Form {
                Section("随手记下作业") {
                    TextField("例如：完成物理练习册",text:$title)
                        .focused($focused).submitLabel(.done)
                        .onSubmit {if valid {submit()}}
                        .accessibilityLabel("新作业名称")
                    Text("\(titleCount)/\(StudyTask.titleLimit) 字").font(.caption)
                        .foregroundStyle(valid || title.isEmpty ? Color.secondary:Color.red)
                    Text(filter == .upcoming ? "新作业不设截止日期，可在今日或全部查看；当前筛选不变。" :
                        "只添加到学习计划，不改变当前目的地、计时或声音。")
                        .font(.caption).foregroundStyle(.secondary)
                    if rejected {Text("当前旅途或草稿已变化，未添加。请取消后重试。").font(.caption).foregroundStyle(.secondary)}
                }
            }
            .navigationTitle("添加作业").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) {Button("取消") {onCancel()}}
                ToolbarItem(placement:.confirmationAction) {
                    Button("添加") {submit()}.disabled(!valid || rejected).tint(accent)
                }
            }
        }
        #if DEBUG && targetEnvironment(simulator)
        .background {
            if previewAction != nil {QuickTaskEditorAnchor(mount:mount)}
        }
        #endif
        .task {
            // Real user focus, no artificial task or timer startup.
            focused=true
            #if DEBUG && targetEnvironment(simulator)
            await verifyNativeInput()
            #endif
        }
    }
    private func submit() {
        guard valid,!rejected else {return}
        if !onSave() {rejected=true}
    }

    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func modalRoot()->UIView? {
        guard let anchor=mount.view,let window=anchor.window,
              let root=window.rootViewController else {return nil}
        var top=root
        while let next=top.presentedViewController {top=next}
        guard top !== root,let view=top.viewIfLoaded,view.window===window,
              anchor.isDescendant(of:view) else {return nil}
        return view
    }
    @MainActor private func realInput()->(any UITextInput)? {
        guard let view=modalRoot() else {return nil}
        func search(_ element:UIView)->(any UITextInput)? {
            if element.isFirstResponder,let input=element as? any UITextInput {return input}
            for child in element.subviews {if let match=search(child) {return match}}
            return nil
        }
        return search(view)
    }
    @MainActor private func actualText()->String? {
        guard let input=realInput() else {return nil}
        let start=input.beginningOfDocument,end=input.endOfDocument
        if input.offset(from:start,to:end)==0 {return ""}
        guard let range=input.textRange(from:start,to:end) else {return nil}
        return input.text(in:range)
    }
    @MainActor private func focusActualEmptyInput()->Bool {
        if actualText()=="" {return true}
        guard let root=modalRoot() else {return false}
        var matches:[UIView]=[]
        func collect(_ view:UIView) {
            guard !view.isHidden,view.alpha>0,view.window != nil else {return}
            if view.canBecomeFirstResponder,view.isUserInteractionEnabled,
               let input=view as? any UITextInput,
               input.offset(from:input.beginningOfDocument,to:input.endOfDocument)==0 {matches.append(view)}
            for child in view.subviews {collect(child)}
        }
        collect(root)
        // Request focus only on the unique actual empty field, never set
        // its text or pretend a mounted native responder exists.
        if matches.count==1 {_=matches[0].becomeFirstResponder()}
        return actualText()==""
    }
    @MainActor private func verifyNativeInput() async {
        guard let action=previewAction,!ranPreview,
              let bridge=PureControlsCaptureBridge(argument:"--immersive-plan-resize-token",directoryPrefix:"immersive-plan-") else {return}
        ranPreview=true
        let category="ImmersivePlanSmoke"
        guard await bridge.wait(seconds:20,condition:{title.isEmpty && self.focusActualEmptyInput()}),
              let input=realInput() else {
            bridge.fail("actual native quick task input did not mount or receive focus",category:category);return
        }
        // Same native input method as real typing, never directly assign
        // the bound draft for this fixture.
        input.insertText(action.title)
        guard await bridge.wait(seconds:15,condition:{
            self.actualText()==action.title && title==action.title && valid && !rejected
        }),bridge.publish(action.typedPhase) else {
            bridge.fail("actual quick task input text or validated binding missing",category:category);return
        }
        focused=false
        switch action {
        case .cancel:onCancel()
        case .save:submit()
        }
    }
    #endif
}

/// A real full-window UIKit presentation for the phone's native draft
/// editor. The previous nested SwiftUI cover exposed an inner adapted
/// controller whose mask was not the scene's effective orientation mask.
/// Hold one hosting controller and one original request until real dismissal.
@MainActor private final class PhoneContinuationHost:UIHostingController<AnyView> {
    override var supportedInterfaceOrientations:UIInterfaceOrientationMask {.allButUpsideDown}
    override var shouldAutorotate:Bool {true}
}

@MainActor private final class PhoneContinuationPresenter:UIViewController {
    private var request:FocusSession?
    private var hosted:PhoneContinuationHost?
    private var closing=false
    private var onSave:((String?,FocusSession)->Bool)?
    private var onVerified:(()->Void)?
    private var onDismiss:(()->Void)?

    override func loadView() {
        view=UIView(frame:.zero)
        view.backgroundColor = .clear
        view.isUserInteractionEnabled=false
    }

    override func viewDidAppear(_ animated:Bool) {
        super.viewDidAppear(animated)
        reconcile()
    }

    func update(request:FocusSession?,onSave:@escaping (String?,FocusSession)->Bool,
                onVerified:@escaping ()->Void,onDismiss:@escaping ()->Void) {
        self.request=request;self.onSave=onSave;self.onVerified=onVerified;self.onDismiss=onDismiss
        // Avoid UIKit presentation while SwiftUI is updating this anchor.
        // Reconcile the latest value, never a captured obsolete request.
        Task { @MainActor [weak self] in
            await Task.yield()
            self?.reconcile()
        }
    }

    private func reconcile() {
        if request==nil {
            if hosted != nil {close()}
            return
        }
        guard hosted==nil,!closing,let request,onSave != nil,
              let anchor=viewIfLoaded,let window=anchor.window,
              var presenter=window.rootViewController else {return}
        while let next=presenter.presentedViewController {presenter=next}
        guard let visible=presenter.viewIfLoaded,visible.window===window,
              anchor.isDescendant(of:visible),!presenter.isBeingDismissed else {return}
        if presenter.isBeingPresented,let transition=presenter.transitionCoordinator {
            transition.animate(alongsideTransition:nil) { [weak self] _ in
                Task { @MainActor in self?.reconcile() }
            }
            return
        }
        let editor=FocusContinuationEditor(request:request,onSave:{ [weak self] text,snapshot in
            guard let self,self.request==snapshot,!self.closing,self.hosted != nil,
                  let action=self.onSave else {return false}
            return action(text,snapshot)
        },onClose:{ [weak self] in self?.close() })
        #if DEBUG && targetEnvironment(simulator)
        let content=AnyView(editor.previewResize(onVerified:{ [weak self] in self?.onVerified?() }))
        #else
        let content=AnyView(editor)
        #endif
        let controller=PhoneContinuationHost(rootView:content)
        controller.modalPresentationStyle = .fullScreen
        // Match the existing Dashboard's explicit dark appearance; native
        // UIKit presentation does not necessarily inherit SwiftUI's scheme.
        controller.overrideUserInterfaceStyle = .dark
        // Actual visible presentation, native form/keyboard, same request.
        // No system orientation lock or forced change in the user build.
        hosted=controller
        presenter.present(controller,animated:true)
    }

    private func close() {
        guard let controller=hosted,!closing else {return}
        closing=true
        controller.dismiss(animated:true) { [weak self,weak controller] in
            Task { @MainActor in
                guard let self,let controller,self.hosted===controller else {return}
                self.hosted=nil;self.request=nil;self.closing=false
                self.onDismiss?()
            }
        }
    }

    func abandon() {
        request=nil;onSave=nil;onVerified=nil;onDismiss=nil
        if hosted != nil {close()}
    }
}

@MainActor private struct PhoneContinuationPresentation:UIViewControllerRepresentable {
    let request:FocusSession?
    let onSave:(String?,FocusSession)->Bool
    let onVerified:()->Void
    let onDismiss:()->Void

    func makeUIViewController(context:Context)->PhoneContinuationPresenter {
        PhoneContinuationPresenter()
    }
    func updateUIViewController(_ controller:PhoneContinuationPresenter,context:Context) {
        controller.update(request:request,onSave:onSave,onVerified:onVerified,onDismiss:onDismiss)
    }
    static func dismantleUIViewController(_ controller:PhoneContinuationPresenter,coordinator:()) {
        controller.abandon()
    }
}
