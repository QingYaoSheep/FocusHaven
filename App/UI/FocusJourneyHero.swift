import SwiftUI
import UIKit
#if DEBUG
import OSLog
#endif

#if DEBUG
#if targetEnvironment(simulator)
/// Exactly one genuine immersive native early-stop button may drive the
/// existing confirmation fixture. The Dashboard is also laid out under the
/// cover; its hidden button must never drive the same UIKit dialog.
@MainActor private final class EarlyStopoverConfirmationSmoke {
    static let shared=EarlyStopoverConfirmationSmoke()
    private var claimed=false
    func claim()->Bool {
        guard !claimed else {return false}
        claimed=true
        return true
    }
}
@MainActor final class UpcomingStopMenuEvidence {
    static let shared=UpcomingStopMenuEvidence()
    private struct Mount {
        let request:FocusNextStopAdjustmentIntent
        weak var view:UIView?
        let action:@MainActor (Int)->Bool
    }
    private var mounts:[UUID:Mount]=[:]
    func observe(id:UUID,request:FocusNextStopAdjustmentIntent,view:UIView?,action:@escaping @MainActor (Int)->Bool) {
        if let view {mounts[id]=Mount(request:request,view:view,action:action)} else {mounts[id]=nil}
    }
    func mounted(_ request:FocusNextStopAdjustmentIntent,window:UIWindow,cover:UIViewController)->Bool {
        let live=mounts.values.filter {$0.view?.window != nil}
        guard live.count==1,let mount=live.first,mount.request==request,let view=mount.view,
              view.window===window,window.isKeyWindow,!window.isHidden,
              window.rootViewController?.presentedViewController===cover,
              let root=cover.viewIfLoaded,view.isDescendant(of:root) else {return false}
        return NativeSmokeScrollVisibility.reveal(view) && NativeSmokeScrollVisibility.visible(view)
    }
    func choose(_ request:FocusNextStopAdjustmentIntent,minutes:Int,window:UIWindow,cover:UIViewController)->Bool {
        guard mounted(request,window:window,cover:cover),request.choices.contains(minutes),
              let action=mounts.values.first(where:{$0.request==request && $0.view?.window===window})?.action else {return false}
        return action(minutes)
    }
}
/// Native rendered controls for the separate exact station swap. The
/// hidden Dashboard never qualifies for this real fullscreen stop.
@MainActor final class UpcomingStationSwapEvidence {
    static let shared=UpcomingStationSwapEvidence()
    enum Part:Hashable {case ask,preview,confirm,cancel}
    private struct Mount {
        weak var view:UIView?
        let intent:FocusUpcomingStationSwapIntent
        let revision:UUID
        let preview:UUID?
        let action:@MainActor ()->Bool
    }
    private var mounts:[Part:[UUID:Mount]]=[:]
    func observe(_ part:Part,id:UUID,view:UIView?,intent:FocusUpcomingStationSwapIntent,
                 revision:UUID,preview:UUID?=nil,action:@escaping @MainActor ()->Bool) {
        if let view {mounts[part,default:[:]][id]=Mount(view:view,intent:intent,revision:revision,preview:preview,action:action)}
        else {mounts[part]?[id]=nil}
    }
    typealias Action = @MainActor ()->Bool
    func mounted(_ part:Part,intent:FocusUpcomingStationSwapIntent,revision:UUID,
                 window:UIWindow,cover:UIViewController)->(UUID?,Action)? {
        let live=(mounts[part] ?? [:]).values.filter{$0.view?.window != nil}
        guard live.count==1,let mount=live.first,mount.intent==intent,mount.revision==revision,
              let view=mount.view,view.window===window,window.isKeyWindow,!window.isHidden,
              window.windowScene?.activationState == .foregroundActive,
              window.rootViewController?.presentedViewController===cover,
              let root=cover.viewIfLoaded,view.isDescendant(of:root),cover.presentedViewController==nil,
              !cover.isBeingPresented,!cover.isBeingDismissed,
              NativeSmokeScrollVisibility.reveal(view),NativeSmokeScrollVisibility.visible(view) else {return nil}
        return (mount.preview,mount.action)
    }
    var previewAbsent:Bool {
        [Part.preview,.confirm,.cancel].allSatisfy {part in
            (mounts[part] ?? [:]).values.allSatisfy{$0.view?.window==nil}
        }
    }
    var diagnostic:String {
        [Part.ask,.preview,.confirm,.cancel].map {part in
            "\(part):\(mounts[part]?.count ?? 0) "+NativeSmokeScrollVisibility.describe(mounts[part]?.values.first?.view)
        }.joined(separator:"; ")
    }
}

/// The existing route fixture invokes the same action captured by the actual
/// fullscreen Menu. It cannot substitute a model-only mutation for mounting.
@MainActor final class UpcomingStudyMenuEvidence {
    static let shared=UpcomingStudyMenuEvidence()
    private struct Mount {
        let request:FocusNextStudyAdjustmentIntent
        let action:@MainActor (Int)->Bool
    }
    private var mounts:[UUID:Mount]=[:]
    func observe(id:UUID,request:FocusNextStudyAdjustmentIntent,mounted:Bool,
                 action:@escaping @MainActor (Int)->Bool) {
        mounts[id]=mounted ? Mount(request:request,action:action):nil
    }
    func mounted(_ expected:FocusNextStudyAdjustmentIntent)->Bool {
        mounts.count==1 && mounts.values.first?.request==expected
    }
    func choose(_ expected:FocusNextStudyAdjustmentIntent,minutes:Int)->Bool {
        guard mounted(expected),expected.choices.contains(minutes),let action=mounts.values.first?.action else {return false}
        return action(minutes)
    }
    func diagnostics(_ expected:FocusNextStudyAdjustmentIntent)->String {
        "nativeMenus=\(mounts.count) matching=\(mounts.values.filter{$0.request==expected}.count)"
    }
}
#endif
/// Only observe the actual rendered Pause for the pre-existing completion
/// case. The fixture must not substitute its model for a mounted button.
@MainActor final class CompletionPrimaryControlEvidence {
    static let shared=CompletionPrimaryControlEvidence()
    private var expected:FocusPrimaryControlIntent?
    private(set) var observed:FocusPrimaryControlIntent?
    func begin(_ intent:FocusPrimaryControlIntent) {expected=intent;observed=nil}
    func mounted(_ intent:FocusPrimaryControlIntent) {
        guard expected==intent,intent.action == .pause else {return}
        observed=intent
    }
}
#endif

/// Stable actual mounted control and its one local confirmation. The old
/// closure cannot authorize a newer sheet, a disappeared responsive layout
/// or another native window, even if timer values happen to be identical.
@MainActor private final class FocusExtensionControlOwner {
    private var id:UUID?
    private weak var view:UIView?
    private var sheetMount:UUID?
    private var sheetRequest:UUID?
    private weak var sheetView:UIView?
    func observe(id:UUID,view:UIView?) {
        if let view {self.id=id;self.view=view}
        else if self.id==id {clear()}
    }
    func clear() {id=nil;view=nil;sheetMount=nil;sheetRequest=nil;sheetView=nil}
    func observeSheet(id:UUID,request:UUID,view:UIView?) {
        if let view {sheetMount=id;sheetRequest=request;sheetView=view}
        else if sheetMount==id {sheetMount=nil;sheetRequest=nil;sheetView=nil}
    }
    func sheetActive(_ request:UUID)->Bool {
        guard sheetRequest==request,let sheetView,let window=sheetView.window,
              view?.window===window,window.isKeyWindow,!window.isHidden,
              let root=window.rootViewController,root.presentedViewController != nil else {return false}
        var top=root
        while let child=top.presentedViewController {top=child}
        guard let content=top.viewIfLoaded,content.window===window,sheetView.isDescendant(of:content),
              !top.isBeingDismissed,!top.isBeingPresented else {return false}
        return UIApplication.shared.applicationState == .active &&
            window.windowScene?.activationState == .foregroundActive
    }
    /// A new review may open only from the actual currently top-mounted
    /// control. The existing sheetActive check separately authorizes its
    /// later explicit confirmation while that sheet is the real top owner.
    func entryActive(_ expected:UUID)->Bool {
        guard lease==expected,let view,let window=view.window,let root=window.rootViewController else {return false}
        var top=root
        while let child=top.presentedViewController {top=child}
        guard let content=top.viewIfLoaded,content.window===window,view.isDescendant(of:content),
              !top.isBeingPresented,!top.isBeingDismissed,top.transitionCoordinator==nil else {return false}
        return true
    }
    var lease:UUID? {
        guard let id,let view,let window=view.window,window.isKeyWindow,!window.isHidden,
              window.windowScene?.activationState == .foregroundActive,
              UIApplication.shared.applicationState == .active else {return nil}
        return id
    }
}
struct FocusExtensionSheetRequest:Identifiable,Equatable {
    let id=UUID()
    let owner:UUID
    let intent:FocusCountdownExtensionIntent
}
#if DEBUG && targetEnvironment(simulator)
/// The actual visible entry, native confirmation choices and real readout.
@MainActor final class FocusCountdownExtensionNativeSmoke {
    static let shared=FocusCountdownExtensionNativeSmoke()
    private struct Entry {
        let intent:FocusCountdownExtensionIntent
        weak var view:UIView?
        let action:@MainActor ()->Bool
    }
    private struct Option {
        let request:FocusExtensionSheetRequest
        let minutes:Int
        weak var view:UIView?
        let action:@MainActor ()->Bool
    }
    private struct Clock {
        let session:FocusSession
        let seconds:Int
        let text:String
        weak var view:UIView?
    }
    private var entries:[UUID:Entry]=[:]
    private var options:[UUID:Option]=[:]
    private var clocks:[UUID:Clock]=[:]
    static var requested:Bool {ProcessInfo.processInfo.arguments.contains("--completion-task-token")}
    func entry(id:UUID,view:UIView?,intent:FocusCountdownExtensionIntent,action:@escaping @MainActor ()->Bool) {
        if let view {entries[id]=Entry(intent:intent,view:view,action:action)}
        else {entries[id]=nil}
    }
    func option(id:UUID,view:UIView?,request:FocusExtensionSheetRequest,minutes:Int,action:@escaping @MainActor ()->Bool) {
        if let view {options[id]=Option(request:request,minutes:minutes,view:view,action:action)}
        else {options[id]=nil}
    }
    func clock(id:UUID,view:UIView?,session:FocusSession,seconds:Int,text:String) {
        if let view {clocks[id]=Clock(session:session,seconds:seconds,text:text,view:view)}
        else {clocks[id]=nil}
    }
    private func entry(_ intent:FocusCountdownExtensionIntent)->Entry? {
        guard entries.count==1,let item=entries.values.first,item.intent==intent,let view=item.view,
              NativeSmokeScrollVisibility.visible(view) else {return nil}
        return item
    }
    func canOpen(_ intent:FocusCountdownExtensionIntent)->Bool {entry(intent) != nil}
    func open(_ intent:FocusCountdownExtensionIntent)->Bool {entry(intent)?.action() ?? false}
    func request(_ intent:FocusCountdownExtensionIntent)->FocusExtensionSheetRequest? {
        guard let request=options.values.first?.request,request.intent==intent,
              options.count==intent.choices.count+1,
              options.values.allSatisfy({$0.request==request}),
              Set(options.values.map(\.minutes))==Set(intent.choices+[0]) else {return nil}
        return request
    }
    func action(_ request:FocusExtensionSheetRequest,minutes:Int)->(@MainActor ()->Bool)? {
        let matching=options.values.filter{$0.request==request && $0.minutes==minutes}
        guard matching.count==1,let item=matching.first,let view=item.view,
              NativeSmokeScrollVisibility.reveal(view),NativeSmokeScrollVisibility.visible(view) else {return nil}
        return item.action
    }
    var closed:Bool {options.isEmpty}
    func clockMatches(_ session:FocusSession)->Bool {
        guard clocks.count==1,let clock=clocks.values.first,clock.session==session,let view=clock.view,
              NativeSmokeScrollVisibility.visible(view),
              abs(clock.seconds-session.displaySeconds(at:.now))<=1 else {return false}
        return clock.text==JourneyClockLabel.format(seconds:clock.seconds)
    }
    var diagnostics:String {"entries=\(entries.count) options=\(options.count) clocks=\(clocks.count)"}
}
#endif

/// One small secondary control on a normal running single countdown. Its
/// confirmation explains the existing same-length Repeat semantics, never
/// creates a second timer and never silently applies the choice.
private struct FocusCountdownExtensionControl:View {
    let session:FocusSession
    let intent:FocusCountdownExtensionIntent
    let onExtend:@MainActor (FocusCountdownExtensionIntent,Int)->Bool
    @State private var owner=FocusExtensionControlOwner()
    @State private var pending:FocusExtensionSheetRequest?
    @State private var rejected=false
    @discardableResult private func open()->Bool {
        guard pending==nil,let lease=owner.lease,
              let first=intent.choices.first,intent.permits(current:session,minutes:first,at:.now) else {return false}
        rejected=false;pending=FocusExtensionSheetRequest(owner:lease,intent:intent)
        return true
    }
    @discardableResult private func choose(_ request:FocusExtensionSheetRequest,minutes:Int)->Bool {
        guard pending==request else {return false}
        if minutes==0 {pending=nil;return true}
        guard owner.lease==request.owner,owner.sheetActive(request.id),
              request.intent.choices.contains(minutes) else {return false}
        let accepted=onExtend(request.intent,minutes)
        pending=nil;rejected = !accepted
        return accepted
    }
    private func option(_ request:FocusExtensionSheetRequest,minutes:Int)->some View {
        Button {
            _=choose(request,minutes:minutes)
        } label: {
            Text(minutes==0 ? "取消":"再加 \(minutes) 分钟 · 共 \(request.intent.originalMinutes+minutes) 分钟")
                .frame(maxWidth:.infinity,minHeight:44)
                .multilineTextAlignment(.center)
        }.buttonStyle(.glass)
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if FocusCountdownExtensionNativeSmoke.requested {
                    NativeScrollableControlProbe {id,view in
                        FocusCountdownExtensionNativeSmoke.shared.option(id:id,view:view,request:request,minutes:minutes) {
                            choose(request,minutes:minutes)
                        }
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
    }
    var body:some View {
        Button {
            _=open()
        } label: {
            VStack(spacing:2) {
                Image(systemName:"plus.circle").font(.body)
                Text("加时").font(.caption2.weight(.medium))
            }.frame(width:44,height:44)
        }.buttonStyle(.glass)
            .accessibilityLabel("延长当前一程")
            .accessibilityHint("选择并确认新的总时长，再次出发沿用调整后的时长")
            .background {
                NativeControlMountProbe {id,view in
                    owner.observe(id:id,view:view)
                    #if DEBUG && targetEnvironment(simulator)
                    if FocusCountdownExtensionNativeSmoke.requested {
                        FocusCountdownExtensionNativeSmoke.shared.entry(id:id,view:view,intent:intent,action:open)
                    }
                    #endif
                }.allowsHitTesting(false).accessibilityHidden(true)
            }
            .sheet(item:$pending) {request in
                ScrollView {
                    VStack(spacing:14) {
                        Text("延长当前一程").font(.title2.weight(.semibold))
                        Text("当前总时长 \(request.intent.originalMinutes) 分钟").font(.headline)
                        Text("仅移动本程实际截止，已专注时间、任务和声音不变。再次出发会沿用调整后的总时长。")
                            .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        ForEach(request.intent.choices,id:\.self) {minutes in option(request,minutes:minutes)}
                        option(request,minutes:0)
                    }.padding(24).frame(maxWidth:420)
                }
                    .background {
                        NativeControlMountProbe(minimum:1) {id,view in
                            owner.observeSheet(id:id,request:request.id,view:view)
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                    .presentationDetents([.medium,.large])
            }
            .onChange(of:session) {_,current in
                if let pending,let first=pending.intent.choices.first,
                   !pending.intent.permits(current:current,minutes:first,at:.now) {self.pending=nil}
            }
            .onDisappear {pending=nil;owner.clear()}
            .onReceive(NotificationCenter.default.publisher(for:UIWindow.didResignKeyNotification)) {_ in
                if owner.lease==nil {pending=nil}
            }
            .alert("当前旅途已变化，未加时",isPresented:$rejected) {
                Button("好",role:.cancel) {}
            }
    }
}

/// The same small timer adjustment slot, but only for a real paused
/// single countdown. Each presentation is a one-time review of this
/// exact session/revision, not a second timer, preset or departure.
struct FocusPausedCountdownContext:Equatable {
    let revision:UUID
    let task:StudyTask?
    let intention:String?
}
struct FocusPausedCountdownOffer:Equatable {
    let intent:FocusPausedCountdownAdjustmentIntent
    let context:FocusPausedCountdownContext
    var summary:String {
        "已专注 \(JourneyClockLabel.format(seconds:intent.elapsedSeconds)) · 当前计划 \(intent.originalMinutes) 分钟"
    }
    func choiceTitle(_ delta:Int)->String {
        delta==0 ? "取消":(delta<0 ? "缩短 \(-delta) 分钟":"增加 \(delta) 分钟")
    }
    func choiceDetail(_ delta:Int)->String? {
        guard let remaining=intent.remainingSeconds(delta:delta) else {return nil}
        return "共 \(intent.originalMinutes+delta) 分钟 · 剩余 \(JourneyClockLabel.format(seconds:remaining))"
    }
}
struct FocusPausedCountdownSheetRequest:Identifiable,Equatable {
    let id=UUID()
    let owner:UUID
    let offer:FocusPausedCountdownOffer
}
#if DEBUG && targetEnvironment(simulator)
/// Evidence comes only from the actual foreground entry, review Text and
/// mounted real choice buttons. No model-only action stands in for a view.
@MainActor final class FocusPausedCountdownNativeSmoke {
    static let shared=FocusPausedCountdownNativeSmoke()
    static var requested:Bool {ProcessInfo.processInfo.arguments.contains("--completion-task-token")}
    typealias Action=@MainActor ()->Bool
    private struct Entry {
        let offer:FocusPausedCountdownOffer
        weak var view:UIView?
        let action:Action
    }
    private struct Option {
        let request:FocusPausedCountdownSheetRequest
        let delta:Int
        let title:String
        let detail:String?
        weak var view:UIView?
        let action:Action
    }
    private struct Summary {
        let request:FocusPausedCountdownSheetRequest
        let text:String
        weak var view:UIView?
    }
    private var entries:[UUID:Entry]=[:]
    private var options:[UUID:Option]=[:]
    private var summaries:[UUID:Summary]=[:]
    func entry(id:UUID,view:UIView?,offer:FocusPausedCountdownOffer,action:@escaping Action) {
        if let view {entries[id]=Entry(offer:offer,view:view,action:action)} else {entries[id]=nil}
    }
    func option(id:UUID,view:UIView?,request:FocusPausedCountdownSheetRequest,delta:Int,
                title:String,detail:String?,action:@escaping Action) {
        if let view {options[id]=Option(request:request,delta:delta,title:title,detail:detail,view:view,action:action)}
        else {options[id]=nil}
    }
    func summary(id:UUID,view:UIView?,request:FocusPausedCountdownSheetRequest,text:String) {
        if let view {summaries[id]=Summary(request:request,text:text,view:view)} else {summaries[id]=nil}
    }
    private func currentCover(_ window:UIWindow,_ cover:UIViewController)->Bool {
        window.isKeyWindow && !window.isHidden &&
            UIApplication.shared.applicationState == .active &&
            window.windowScene?.activationState == .foregroundActive &&
            window.rootViewController?.presentedViewController===cover &&
            cover.viewIfLoaded?.window===window && !cover.isBeingPresented && !cover.isBeingDismissed
    }
    private func reviewRoot(window:UIWindow,cover:UIViewController)->UIView? {
        guard currentCover(window,cover),let sheet=cover.presentedViewController,
              sheet.presentedViewController==nil,!sheet.isBeingPresented,!sheet.isBeingDismissed,
              sheet.transitionCoordinator==nil,let view=sheet.viewIfLoaded,view.window===window else {return nil}
        return view
    }
    private func visibleSummary(_ view:UIView,window:UIWindow)->Bool {
        guard view.window===window,view.bounds.width>=80,view.bounds.height>=12,
              !view.isHidden,view.alpha>0.01 else {return false}
        let rect=view.convert(view.bounds,to:window)
        guard window.bounds.insetBy(dx:-1,dy:-1).contains(rect) else {return false}
        var parent=view.superview
        while let ancestor=parent {
            guard !ancestor.isHidden,ancestor.alpha>0.01 else {return false}
            if ancestor.clipsToBounds && !ancestor.convert(ancestor.bounds,to:window).insetBy(dx:-1,dy:-1).contains(rect) {return false}
            parent=ancestor.superview
        }
        return true
    }
    func entry(_ offer:FocusPausedCountdownOffer,window:UIWindow,cover:UIViewController)->Action? {
        guard currentCover(window,cover),cover.presentedViewController==nil,cover.transitionCoordinator==nil,
              let root=cover.viewIfLoaded else {return nil}
        let matches=entries.values.filter{$0.view?.window===window && $0.view?.isDescendant(of:root)==true}
        guard matches.count==1,let entry=matches.first,entry.offer==offer,let view=entry.view,
              NativeSmokeScrollVisibility.reveal(view),NativeSmokeScrollVisibility.visible(view) else {return nil}
        return entry.action
    }
    func request(_ offer:FocusPausedCountdownOffer,window:UIWindow,cover:UIViewController)->FocusPausedCountdownSheetRequest? {
        guard let root=reviewRoot(window:window,cover:cover) else {return nil}
        let nativeOptions=options.values.filter{$0.view?.window===window && $0.view?.isDescendant(of:root)==true}
        let nativeSummaries=summaries.values.filter{$0.view?.window===window && $0.view?.isDescendant(of:root)==true}
        guard nativeSummaries.count==1,let summary=nativeSummaries.first,let summaryView=summary.view,
              summary.request.offer==offer,summary.text==offer.summary,visibleSummary(summaryView,window:window),
              nativeOptions.count==offer.intent.choices.count+1,
              Set(nativeOptions.map(\.delta))==Set(offer.intent.choices+[0]),
              nativeOptions.allSatisfy({$0.request==summary.request &&
                  $0.title==offer.choiceTitle($0.delta) && $0.detail==offer.choiceDetail($0.delta)}) else {return nil}
        return summary.request
    }
    func action(_ request:FocusPausedCountdownSheetRequest,delta:Int,window:UIWindow,cover:UIViewController)->Action? {
        guard let root=reviewRoot(window:window,cover:cover) else {return nil}
        let matches=options.values.filter{$0.request==request && $0.delta==delta &&
            $0.view?.window===window && $0.view?.isDescendant(of:root)==true}
        guard matches.count==1,let option=matches.first,let view=option.view,
              option.title==request.offer.choiceTitle(delta),option.detail==request.offer.choiceDetail(delta),
              NativeSmokeScrollVisibility.reveal(view),NativeSmokeScrollVisibility.visible(view) else {return nil}
        return option.action
    }
    var closed:Bool {options.isEmpty && summaries.isEmpty}
    var diagnostic:String {
        "entries=\(entries.count) options=\(options.count) summaries=\(summaries.count) " +
            entries.values.map{NativeSmokeScrollVisibility.describe($0.view)}.joined(separator:"; ")
    }
}
#endif

private struct FocusPausedCountdownAdjustmentControl:View {
    let session:FocusSession
    let offer:FocusPausedCountdownOffer
    let onAdjust:@MainActor (FocusPausedCountdownOffer,Int)->Bool
    var nativeEvidence=false
    @State private var owner=FocusExtensionControlOwner()
    @State private var pending:FocusPausedCountdownSheetRequest?
    @State private var rejected=false
    @discardableResult private func open()->Bool {
        guard pending==nil,let lease=owner.lease,owner.entryActive(lease),
              let first=offer.intent.choices.first,offer.intent.permits(current:session,delta:first,at:.now) else {return false}
        rejected=false;pending=FocusPausedCountdownSheetRequest(owner:lease,offer:offer)
        return true
    }
    @discardableResult private func choose(_ request:FocusPausedCountdownSheetRequest,delta:Int)->Bool {
        guard pending==request else {return false}
        if delta==0 {pending=nil;return true}
        guard request.offer==offer,owner.lease==request.owner,owner.sheetActive(request.id),
              request.offer.intent.choices.contains(delta) else {return false}
        let accepted=onAdjust(request.offer,delta)
        pending=nil;rejected = !accepted
        return accepted
    }
    private func option(_ request:FocusPausedCountdownSheetRequest,delta:Int)->some View {
        Button {_=choose(request,delta:delta)} label: {
            VStack(spacing:3) {
                Text(request.offer.choiceTitle(delta)).font(.subheadline.weight(.medium))
                if let detail=request.offer.choiceDetail(delta) {
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }.multilineTextAlignment(.center).frame(maxWidth:.infinity,minHeight:44)
        }.buttonStyle(.glass)
        #if DEBUG && targetEnvironment(simulator)
        .background {
            if nativeEvidence,FocusPausedCountdownNativeSmoke.requested {
                NativeScrollableControlProbe {id,view in
                    FocusPausedCountdownNativeSmoke.shared.option(id:id,view:view,request:request,delta:delta,
                        title:request.offer.choiceTitle(delta),detail:request.offer.choiceDetail(delta)) {
                        choose(request,delta:delta)
                    }
                }.allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        #endif
    }
    private func review(_ request:FocusPausedCountdownSheetRequest)->some View {
        ScrollView {
            VStack(spacing:14) {
                Text("调整暂停的这一程").font(.title2.weight(.semibold))
                Text(request.offer.summary).font(.headline).multilineTextAlignment(.center).monospacedDigit()
                    #if DEBUG && targetEnvironment(simulator)
                    .background {
                        if nativeEvidence,FocusPausedCountdownNativeSmoke.requested {
                            NativeControlMountProbe(minimum:1) {id,view in
                                FocusPausedCountdownNativeSmoke.shared.summary(id:id,view:view,
                                    request:request,text:request.offer.summary)
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
                Text("保留已专注时间、任务和声音；保持暂停，只有你继续才开始计时。再次出发沿用调整后的总时长。")
                    .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                ForEach(request.offer.intent.choices,id:\.self) {delta in option(request,delta:delta)}
                option(request,delta:0)
            }.padding(24).frame(maxWidth:420)
        }
        .background {
            NativeControlMountProbe(minimum:1) {id,view in
                owner.observeSheet(id:id,request:request.id,view:view)
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
        .presentationDetents([.medium,.large])
    }
    var body:some View {
        Button {_=open()} label: {
            VStack(spacing:2) {
                Image(systemName:"clock.arrow.circlepath").font(.body)
                Text("调整").font(.caption2.weight(.medium))
            }.frame(width:44,height:44)
        }.buttonStyle(.glass).accessibilityLabel("调整已暂停的当前一程")
            .accessibilityHint("查看已专注与新的剩余时长，确认后仍保持暂停")
            .background {
                NativeControlMountProbe {id,view in
                    owner.observe(id:id,view:view)
                    #if DEBUG && targetEnvironment(simulator)
                    if nativeEvidence,FocusPausedCountdownNativeSmoke.requested {
                        FocusPausedCountdownNativeSmoke.shared.entry(id:id,view:view,offer:offer,action:open)
                    }
                    #endif
                }.allowsHitTesting(false).accessibilityHidden(true)
            }
            .sheet(item:$pending) {request in review(request)}
            .onChange(of:offer) {_,current in
                if let pending,pending.offer != current {self.pending=nil}
            }
            .onDisappear {pending=nil;owner.clear()}
            .onReceive(NotificationCenter.default.publisher(for:UIWindow.didResignKeyNotification)) {_ in
                if owner.lease==nil {pending=nil}
            }
            .alert("当前旅途已变化，未调整",isPresented:$rejected) {
                Button("好",role:.cancel) {}
            }
    }
}

/// SF Pro Rounded is a system design, not a bundled font. A readable weight
/// and tabular digits preserve a calm, stable timer on every surface.
enum JourneyClockStyle {
    static func font(size:CGFloat,compact:Bool)->Font {
        .system(size:size,weight:compact ? .medium:.regular,design:.rounded)
    }
}

/// The rendered menu request has no timer or media ownership of its own.
/// A fresh accepted preparation gets a new identity so an old Start cannot
/// consume a later identical choice after the user cancels or leaves.
struct ArrivalRestRequest:Equatable {
    let intent:FocusArrivalRestIntent
    let audio:AmbientSound.ArrivalRestAudioSnapshot
}
struct ArrivalRestPreparation:Equatable {
    let id=UUID()
    let request:ArrivalRestRequest
    var minutes:Int {request.intent.minutes}
}

/// Independent paused-study preparation; no synthetic arrival or saved
/// preference. The root is the current actual Dashboard presenter.
struct PausedStudyRestRequest:Equatable {
    let intent:PausedStudyRestIntent
    let audio:AmbientSound.ArrivalRestAudioSnapshot
    let goal:String?
    let task:StudyTask?
    let generation:UUID
}
struct PausedStudyRestPreparation:Equatable {
    let id=UUID()
    let request:PausedStudyRestRequest
    let root:ObjectIdentifier
    var minutes:Int {PausedStudyRestIntent.minutes}
}

#if DEBUG && targetEnvironment(simulator)
@MainActor final class PausedStudyRestNativeSmoke {
    static let shared=PausedStudyRestNativeSmoke()
    static var requested:Bool {ProcessInfo.processInfo.arguments.contains("--preview-arrival-rest")}
    enum Part:Equatable {case pause,entry,cancel,start,returnFocus}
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
    func action(_ part:Part,window:UIWindow,cover:UIViewController?=nil,reveal:Bool=false)->(@MainActor ()->Bool)? {
        let matching=mounts.values.filter {$0.part==part && $0.view?.window != nil}
        guard matching.count==1,let mount=matching.first,let view=mount.view,view.window===window,
              window.isKeyWindow,!window.isHidden,window.windowScene?.activationState == .foregroundActive else {return nil}
        if let cover {
            guard window.rootViewController?.presentedViewController===cover,
                  let root=cover.viewIfLoaded,view.isDescendant(of:root) else {return nil}
        } else {guard window.rootViewController?.presentedViewController==nil else {return nil}}
        if reveal,!NativeSmokeScrollVisibility.reveal(view) {return nil}
        guard NativeSmokeScrollVisibility.visible(view) else {return nil}
        return mount.action
    }
    func absent(_ part:Part)->Bool {!mounts.values.contains {$0.part==part && $0.view?.window != nil}}
    func diagnostic(_ part:Part,window:UIWindow,cover:UIViewController?)->String {
        let live=mounts.values.filter {$0.part==part && $0.view?.window != nil}
        let owned=live.filter {mount in
            guard let view=mount.view,view.window===window else {return false}
            if let cover {return cover.viewIfLoaded.map {view.isDescendant(of:$0)}==true}
            return window.rootViewController?.presentedViewController==nil
        }
        let visible=owned.filter {mount in
            guard let view=mount.view else {return false}
            return NativeSmokeScrollVisibility.visible(view)
        }
        return "live=\(live.count) owned=\(owned.count) visible=\(visible.count)"
    }
}

#endif

#if DEBUG && targetEnvironment(simulator)
/// Same actual mounted menu, idle readout, cancel and Start controls used by
/// production. The driver never writes the rendered preparation value.
@MainActor final class ArrivalRestNativeSmoke {
    static let shared=ArrivalRestNativeSmoke()
    private struct MenuEntry {
        let choices:[ArrivalRestRequest]
        let action:@MainActor (ArrivalRestRequest)->Void
    }
    private struct Control {
        let preparation:ArrivalRestPreparation
        let action:@MainActor ()->Void
    }
    private var menus:[UUID:MenuEntry]=[:]
    private var clocks:[UUID:Int]=[:]
    private var cancels:[UUID:Control]=[:]
    private var starts:[UUID:Control]=[:]
    static var requested:Bool {ProcessInfo.processInfo.arguments.contains("--preview-arrival-rest")}
    func menu(id:UUID,choices:[ArrivalRestRequest],mounted:Bool,
              action:@escaping @MainActor (ArrivalRestRequest)->Void) {
        menus[id]=mounted ? MenuEntry(choices:choices,action:action):nil
    }
    func canChoose(receipt:FocusArrivalSnapshot,session:FocusSession)->Bool {
        guard menus.count==1,let entry=menus.values.first else {return false}
        return entry.choices.map{$0.intent.minutes}==FocusArrivalRestIntent.choices &&
            entry.choices.allSatisfy{$0.intent.receipt==receipt && $0.intent.session==session}
    }
    func choose(minutes:Int,receipt:FocusArrivalSnapshot,session:FocusSession)->Bool {
        guard canChoose(receipt:receipt,session:session),let entry=menus.values.first,
              let request=entry.choices.first(where:{$0.intent.minutes==minutes}) else {return false}
        entry.action(request);return true
    }
    func clock(id:UUID,seconds:Int?) {clocks[id]=seconds}
    func cancelControl(id:UUID,preparation:ArrivalRestPreparation,mounted:Bool,action:@escaping @MainActor ()->Void) {
        cancels[id]=mounted ? Control(preparation:preparation,action:action):nil
    }
    func startControl(id:UUID,preparation:ArrivalRestPreparation,mounted:Bool,action:@escaping @MainActor ()->Void) {
        starts[id]=mounted ? Control(preparation:preparation,action:action):nil
    }
    func ready(_ preparation:ArrivalRestPreparation)->Bool {
        clocks.count==1 && clocks.values.first==preparation.minutes*60 &&
            cancels.count==1 && cancels.values.first?.preparation==preparation &&
            starts.count==1 && starts.values.first?.preparation==preparation
    }
    func startAction(_ preparation:ArrivalRestPreparation)->(@MainActor ()->Void)? {
        guard ready(preparation) else {return nil}
        return starts.values.first?.action
    }
    func cancel(_ preparation:ArrivalRestPreparation)->Bool {
        guard ready(preparation),let action=cancels.values.first?.action else {return false}
        action();return true
    }
    func defaultRestored(minutes:Int)->Bool {
        clocks.count==1 && clocks.values.first==minutes*60 && cancels.isEmpty && starts.isEmpty
    }
    var controlsAbsent:Bool {cancels.isEmpty && starts.isEmpty}
    var diagnostics:String {
        "menus=\(menus.count) clocks=\(clocks.values.sorted()) cancels=\(cancels.count) starts=\(starts.count)"
    }
}
#endif

/// Static existing label/rail tint. No second clock or animation schedule.
enum FocusArrivalApproachAppearance {
    static var tint:Color {Color(red:1,green:0.78,blue:0.48)}
}

#if DEBUG && targetEnvironment(simulator)
/// Records the actual two mounted presentation parts during the already
/// existing natural one-minute linked task fixture. No extra wait or clock.
@MainActor final class FocusArrivalApproachNativeSmoke {
    static let shared=FocusArrivalApproachNativeSmoke()
    enum Part:Equatable {case status,lamp}
    private struct Mount {
        let part:Part
        let phase:FocusArrivalApproachPhase
        let label:String?
        weak var view:UIView?
    }
    private var mounts:[UUID:Mount]=[:]
    private var running:FocusSession?
    private weak var window:UIWindow?
    private weak var cover:UIViewController?
    private var bridge:PureControlsCaptureBridge?
    private var ordinary=false,approaching=false
    private var terminalDiagnostic="not checked"
    static var requested:Bool {ProcessInfo.processInfo.arguments.contains("--completion-task-token")}
    func begin(session:FocusSession,window:UIWindow,cover:UIViewController,bridge:PureControlsCaptureBridge) {
        mounts.removeAll();ordinary=false;approaching=false;terminalDiagnostic="not checked"
        running=session;self.window=window;self.cover=cover;self.bridge=bridge
    }
    private func visible(_ view:UIView)->Bool {
        guard let window,let cover,let coverView=cover.viewIfLoaded,
              view.window===window,window.isKeyWindow,!window.isHidden,
              window.windowScene?.activationState == .foregroundActive,
              window.rootViewController?.presentedViewController===cover,
              coverView.window===window,view.isDescendant(of:coverView),
              !cover.isBeingDismissed,!view.isHidden,view.alpha>0.01,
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
    // A layout-invalid nil report can precede actual window removal.
    // Retain the previously observed weak UIView while truly attached;
    // stale bookkeeping is retired only on real detachment/release.
    private func retireDetachedMounts() {
        mounts=mounts.filter {$0.value.view?.window != nil}
    }
    func observe(id:UUID,view:UIView?,part:Part,session:FocusSession,phase:FocusArrivalApproachPhase,label:String?=nil) {
        retireDetachedMounts()
        guard let running,let view,running==session,phase != .hidden else {return}
        mounts[id]=Mount(part:part,phase:phase,label:label,view:view)
        let now=Date.now
        guard let bridge,FocusArrivalApproachPhase.resolve(session:running,at:now,eligible:true)==phase,
              mounts.count==2,let status=mounts.values.first(where:{$0.part == .status}),
              let lamp=mounts.values.first(where:{$0.part == .lamp}),
              status.phase==phase,lamp.phase==phase,let statusView=status.view,let lampView=lamp.view,
              visible(statusView),visible(lampView),statusView !== lampView else {return}
        if phase == .ordinary,!ordinary,
           status.label==FocusJourney(session:running,intention:nil,taskTitle:nil,at:now).momentTitle,
           bridge.publish("approach-ordinary") {ordinary=true}
        if phase == .approaching,ordinary,!approaching,status.label=="即将抵达",
           bridge.publish("approach-lit") {approaching=true}
    }
    func finish(receipt:FocusArrivalSnapshot,terminal:FocusSession)->Bool {
        retireDetachedMounts()
        let receiptSame=running?.deadline==receipt.completedAt && receipt.kind == .countdown &&
            receipt.isCurrent(for:terminal) && terminal.finishedCountdown && !terminal.isRunning
        let ownerSame:Bool
        if let window,let cover {
            ownerSame=window.isKeyWindow && !window.isHidden &&
                window.windowScene?.activationState == .foregroundActive &&
                window.rootViewController?.presentedViewController===cover &&
                cover.viewIfLoaded?.window===window && !cover.isBeingDismissed
        } else {ownerSame=false}
        let attached=mounts.values.map {
            "\($0.part):\($0.phase) alive=\($0.view != nil) window=\($0.view?.window != nil)"
        }.joined(separator:",")
        terminalDiagnostic="receiptSame=\(receiptSame) ownerSame=\(ownerSame) bridge=\(bridge != nil) attached=[\(attached)]"
        guard running?.deadline != nil,let bridge,ordinary,approaching,mounts.isEmpty,
              receiptSame,ownerSame else {return false}
        return bridge.publish("approach-terminal")
    }
    var diagnostic:String {"ordinary=\(ordinary) lit=\(approaching) mounts=\(mounts.count) "+terminalDiagnostic}
}
#endif

/// The exact user-requested view snapshot belongs to the stable presentation
/// owner, not the TimelineView or a responsive ViewThatFits alternative.
struct RouteRemainingRequest:Identifiable {
    let id=UUID()
    let snapshot:FocusRouteRemainingSnapshot
    var completed:FocusCompletedRouteReceipt?=nil
}

#if DEBUG && targetEnvironment(simulator)
@MainActor final class RouteRemainingNativeSmoke {
    static let shared=RouteRemainingNativeSmoke()
    private struct Entry {let session:FocusSession;let action:@MainActor ()->Void}
    private struct Close {let request:RouteRemainingRequest;let action:@MainActor ()->Void}
    private var entries:[UUID:Entry]=[:]
    private var summaries:[UUID:RouteRemainingRequest]=[:]
    private var rows:[UUID:(requestID:UUID,legID:Int)]=[:]
    private var closes:[UUID:Close]=[:]
    func entry(id:UUID,session:FocusSession,mounted:Bool,action:@escaping @MainActor ()->Void) {
        entries[id]=mounted ? Entry(session:session,action:action):nil
    }
    func canOpen(_ session:FocusSession)->Bool {
        entries.count==1 && entries.values.first?.session==session
    }
    func open(_ session:FocusSession)->Bool {
        guard canOpen(session),let action=entries.values.first?.action else {return false}
        action();return true
    }
    func summary(id:UUID,request:RouteRemainingRequest,mounted:Bool) {summaries[id]=mounted ? request:nil}
    func row(id:UUID,requestID:UUID,legID:Int,mounted:Bool) {
        rows[id]=mounted ? (requestID,legID):nil
    }
    func closeControl(id:UUID,request:RouteRemainingRequest,mounted:Bool,action:@escaping @MainActor ()->Void) {
        closes[id]=mounted ? Close(request:request,action:action):nil
    }
    var mountedSnapshot:RouteRemainingRequest? {
        guard summaries.count==1,let request=summaries.values.first,closes.count==1,
              closes.values.first?.request.id==request.id,
              rows.count==request.snapshot.legs.count,
              rows.values.allSatisfy({$0.requestID==request.id}),
              Set(rows.values.map{$0.legID})==Set(request.snapshot.legs.map{$0.id}) else {return nil}
        return request
    }
    func close(_ request:RouteRemainingRequest)->Bool {
        guard mountedSnapshot?.id==request.id,let action=closes.values.first?.action else {return false}
        action();return true
    }
    var summaryRequest:RouteRemainingRequest? {summaries.count==1 ? summaries.values.first:nil}
    var diagnostics:String {
        let request=summaryRequest
        let expected=request?.snapshot.legs.map{$0.id}.sorted() ?? []
        let actual=rows.values.map{$0.legID}.sorted()
        let rowIDs=request.map {value in rows.values.allSatisfy{$0.requestID==value.id}} ?? false
        let closeID=request.map {value in closes.values.first?.request.id==value.id} ?? false
        return "entries=\(entries.count) summaries=\(summaries.count) rows=\(actual)/\(expected) rowIDs=\(rowIDs) closes=\(closes.count) closeID=\(closeID) completed=\(request?.completed != nil) mountedSnapshot=\(mountedSnapshot != nil)"
    }
    var absent:Bool {summaries.isEmpty && rows.isEmpty && closes.isEmpty}
}
#endif

/// Calm, static journey ticket. The timestamp is explicit; an old snapshot
/// never masquerades as a second live countdown or an updated estimate.
/// The save preview and undo own this exact mounted native sheet, not
/// simply a view that still happens to reference the same receipt.
struct CompletedPlanSheetLease:Equatable {
    let generation:UUID
    let window:ObjectIdentifier
    let cover:ObjectIdentifier
    let sheet:ObjectIdentifier
}

@MainActor final class CompletedPlanSheetOwner {
    private weak var view:UIView?
    private var probeID:UUID?
    private var generation=UUID()
    func report(id:UUID,view:UIView?) {
        if let view,view.window != nil {
            if probeID != id || self.view !== view {generation=UUID()}
            probeID=id;self.view=view
        } else if probeID==id {clear()}
    }
    func clear() {generation=UUID();view=nil;probeID=nil}
    func ownsWindow(_ window:UIWindow)->Bool {view?.window===window}
    var lease:CompletedPlanSheetLease? {
        guard let view,let window=view.window,window.isKeyWindow,!window.isHidden,
              UIApplication.shared.applicationState == .active,
              window.windowScene?.activationState == .foregroundActive,
              let cover=window.rootViewController?.presentedViewController,
              let sheet=cover.presentedViewController,
              let root=sheet.viewIfLoaded,root.window===window,view.isDescendant(of:root),
              !cover.isBeingDismissed,!sheet.isBeingDismissed,!sheet.isBeingPresented,
              sheet.presentedViewController==nil,sheet.transitionCoordinator==nil else {return nil}
        return CompletedPlanSheetLease(generation:generation,window:ObjectIdentifier(window),
            cover:ObjectIdentifier(cover),sheet:ObjectIdentifier(sheet))
    }
}

#if DEBUG && targetEnvironment(simulator)
@MainActor final class CompletedPlanTicketNativeSmoke {
    static let shared=CompletedPlanTicketNativeSmoke()
    static var requested:Bool {ProcessInfo.processInfo.arguments.contains("--completed-route-token")}
    enum Part:Equatable {case entry,save,undo}
    private struct Mount {
        weak var view:UIView?
        let part:Part
        let action:@MainActor ()->Bool
    }
    private struct Preview {
        weak var view:UIView?
        let intent:CompletedRoutePlanTicketIntent
        let captions:[String]
    }
    private var mounts:[UUID:Mount]=[:]
    private var previews:[UUID:Preview]=[:]
    private struct SummaryMount {weak var view:UIView?}
    private var summaries:[UUID:SummaryMount]=[:]
    func summary(id:UUID,view:UIView?) {
        if let view {summaries[id]=SummaryMount(view:view)} else {summaries[id]=nil}
    }
    func revealSummary(window:UIWindow,sheet:UIViewController)->Bool {
        let live=summaries.values.filter {$0.view?.window != nil}
        guard live.count==1,let view=live.first?.view,owns(view,window:window,sheet:sheet) else {return false}
        return NativeSmokeScrollVisibility.reveal(view) && NativeSmokeScrollVisibility.visible(view)
    }
    func observe(id:UUID,view:UIView?,part:Part,action:@escaping @MainActor ()->Bool) {
        if let view {mounts[id]=Mount(view:view,part:part,action:action)}
        else {mounts[id]=nil}
    }
    func preview(id:UUID,view:UIView?,intent:CompletedRoutePlanTicketIntent,captions:[String]) {
        if let view {previews[id]=Preview(view:view,intent:intent,captions:captions)}
        else {previews[id]=nil}
    }
    private func owns(_ view:UIView,window:UIWindow,sheet:UIViewController)->Bool {
        guard view.window===window,window.isKeyWindow,!window.isHidden,
              window.windowScene?.activationState == .foregroundActive,
              window.rootViewController?.presentedViewController?.presentedViewController===sheet,
              let root=sheet.viewIfLoaded,view.isDescendant(of:root) else {return false}
        return true
    }
    func action(_ part:Part,window:UIWindow,sheet:UIViewController,reveal:Bool=false)->(@MainActor ()->Bool)? {
        let live=mounts.values.filter {$0.part==part && $0.view?.window != nil}
        guard live.count==1,let mount=live.first,let view=mount.view,owns(view,window:window,sheet:sheet) else {return nil}
        if reveal,!NativeSmokeScrollVisibility.reveal(view) {return nil}
        guard NativeSmokeScrollVisibility.visible(view) else {return nil}
        return mount.action
    }
    func visiblePreview(window:UIWindow,sheet:UIViewController)->(CompletedRoutePlanTicketIntent,[String])? {
        let live=previews.values.filter {$0.view?.window != nil}
        guard live.count==1,let preview=live.first,let view=preview.view,owns(view,window:window,sheet:sheet),
              NativeSmokeScrollVisibility.visible(view) else {return nil}
        return (preview.intent,preview.captions)
    }
    var absent:Bool {
        !mounts.values.contains {$0.view?.window != nil} && !previews.values.contains {$0.view?.window != nil} &&
            !summaries.values.contains {$0.view?.window != nil}
    }
}
#endif

/// A real plan preview and an exact, optional one-time undo live inside
/// the existing factual receipt; no planner page or new stored collection.
private struct CompletedPlanSaveSection:View {
    let canPrepare:@MainActor ()->Bool
    let owner:CompletedPlanSheetOwner
    let prepare:@MainActor (CompletedPlanSheetLease)->CompletedRoutePlanTicketIntent?
    let save:@MainActor (CompletedPlanSheetLease,CompletedRoutePlanTicketIntent)->Bool
    let undo:@MainActor (CompletedPlanSheetLease,CompletedRoutePlanTicketIntent)->Bool
    @State private var ownerLease:CompletedPlanSheetLease?
    @State private var preview:CompletedRoutePlanTicketIntent?
    @State private var generation=UUID()
    @State private var saved=false
    @State private var rejected=false

    private func clear() {
        ownerLease=nil;preview=nil;generation=UUID();saved=false;rejected=false
    }
    @discardableResult private func begin(generation displayed:UUID)->Bool {
        guard generation==displayed,preview==nil else {return false}
        guard canPrepare(),let lease=owner.lease,let intent=prepare(lease) else {rejected=true;return false}
        ownerLease=lease;preview=intent;generation=UUID();saved=false;rejected=false
        return true
    }
    @discardableResult private func finish(_ intent:CompletedRoutePlanTicketIntent,lease:CompletedPlanSheetLease,
                                          generation displayed:UUID,undoing:Bool)->Bool {
        guard preview==intent,ownerLease==lease,owner.lease==lease,generation==displayed,saved==undoing else {return false}
        let accepted=undoing ? undo(lease,intent):save(lease,intent)
        guard accepted else {rejected=true;return false}
        generation=UUID();rejected=false
        if undoing {clear()} else {saved=true}
        return true
    }
    private func captions(_ plan:FocusRoutePlan)->[String] {
        plan.studyMinutes.enumerated().map {index,minutes in
            "第 \(index+1) 站"+(plan.stationName(at:index+1).map {" · "+$0} ?? "")+" · 计划 \(minutes) 分钟"
        }+["每次计划停靠 \(plan.stopMinutes) 分钟","计划合计 \(plan.totalMinutes) 分钟"]
    }
    private func planPreview(_ intent:CompletedRoutePlanTicketIntent)->some View {
        let labels=captions(intent.plan)
        return VStack(alignment:.leading,spacing:5) {
            Label("下次按原计划",systemImage:"ticket").font(.subheadline.weight(.medium))
            Text("票名：\(intent.ticket.title)").font(.caption)
            ForEach(Array(labels.enumerated()),id:\.offset) {_,caption in
                Text(caption).font(.caption).foregroundStyle(.secondary)
            }
            Text("不复制本程实际停靠、学习历史、关联任务或声音。").font(.caption2).foregroundStyle(.secondary)
                .fixedSize(horizontal:false,vertical:true)
        }.frame(maxWidth:.infinity,alignment:.leading)
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if CompletedPlanTicketNativeSmoke.requested {
                    NativeScrollableControlProbe {id,view in
                        CompletedPlanTicketNativeSmoke.shared.preview(id:id,view:view,intent:intent,captions:labels)
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
    }
    @ViewBuilder private func actionButton(_ intent:CompletedRoutePlanTicketIntent,lease:CompletedPlanSheetLease)->some View {
        let displayed=generation,undoing=saved
        Button {_=finish(intent,lease:lease,generation:displayed,undoing:undoing)} label: {
            Label(undoing ? "撤销刚保存":"保存原计划",systemImage:undoing ? "arrow.uturn.backward":"bookmark")
                .font(.subheadline.weight(.medium)).frame(minWidth:44,minHeight:44)
        }.buttonStyle(.glass).accessibilityHint(undoing ? "仅移除刚才明确保存的这一张票":"仅收藏计划，不开始专注或声音")
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if CompletedPlanTicketNativeSmoke.requested {
                    NativeScrollableControlProbe {id,view in
                        CompletedPlanTicketNativeSmoke.shared.observe(id:id,view:view,part:undoing ? .undo:.save) {
                            finish(intent,lease:lease,generation:displayed,undoing:undoing)
                        }
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
    }
    var body:some View {
        VStack(alignment:.leading,spacing:8) {
            if let preview,let ownerLease {
                if saved {
                    Label("已收藏 · \(preview.ticket.title)",systemImage:"checkmark.circle")
                        .font(.subheadline.weight(.medium))
                } else {planPreview(preview)}
                actionButton(preview,lease:ownerLease)
                if !saved {
                    let displayed=generation
                    Button("取消预览") {if generation==displayed {clear()}}
                        .font(.caption.weight(.medium)).frame(minWidth:44,minHeight:44)
                }
            } else if canPrepare() {
                let displayed=generation
                Button {_=begin(generation:displayed)} label: {
                    Label("收藏原计划",systemImage:"bookmark").font(.subheadline.weight(.medium))
                        .frame(minWidth:44,minHeight:44)
                }.buttonStyle(.glass)
                    .accessibilityHint("先查看计划时长，再明确收藏为下次旅票")
                    #if DEBUG && targetEnvironment(simulator)
                    .background {
                        if CompletedPlanTicketNativeSmoke.requested {
                            NativeScrollableControlProbe {id,view in
                                CompletedPlanTicketNativeSmoke.shared.observe(id:id,view:view,part:.entry) {
                                    begin(generation:displayed)
                                }
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
            }
            if rejected {
                Text("旅途或收藏已变化，未修改。").font(.caption).foregroundStyle(.secondary)
            }
        }.frame(maxWidth:.infinity,alignment:.leading)
            .onDisappear {clear()}
            .onReceive(NotificationCenter.default.publisher(for:UIApplication.willResignActiveNotification)) {_ in clear()}
            .onReceive(NotificationCenter.default.publisher(for:UIWindow.didResignKeyNotification)) {note in
                if let window=note.object as? UIWindow,owner.ownsWindow(window) {clear()}
            }
    }
}

struct RouteRemainingSheet:View {
    let request:RouteRemainingRequest
    let accent:Color
    let current:@MainActor ()->FocusSession
    var canPrepareCompletedPlan:(@MainActor ()->Bool)?=nil
    var prepareCompletedPlan:(@MainActor (CompletedPlanSheetLease)->CompletedRoutePlanTicketIntent?)?=nil
    var saveCompletedPlan:(@MainActor (CompletedPlanSheetLease,CompletedRoutePlanTicketIntent)->Bool)?=nil
    var undoCompletedPlan:(@MainActor (CompletedPlanSheetLease,CompletedRoutePlanTicketIntent)->Bool)?=nil
    @State private var completedPlanOwner=CompletedPlanSheetOwner()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicType
    private var snapshot:FocusRouteRemainingSnapshot {request.snapshot}
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:18) {
                    if let receipt=request.completed {
                        completedSummary(receipt)
                        Divider().overlay(.white.opacity(0.1))
                        Text("本程实际站段").font(.headline)
                        VStack(alignment:.leading,spacing:13) {
                            ForEach(receipt.legs) {leg in completedRow(leg)}
                        }
                        Text("仅本程真正完成的计时片段；停靠、暂停及等待不计入专注。实际专注时长不代表作业已完成。")
                            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                        if let canPrepareCompletedPlan,let prepareCompletedPlan,let saveCompletedPlan,let undoCompletedPlan {
                            CompletedPlanSaveSection(canPrepare:canPrepareCompletedPlan,owner:completedPlanOwner,
                                prepare:prepareCompletedPlan,save:saveCompletedPlan,undo:undoCompletedPlan)
                        }
                    } else {
                        summary
                        Divider().overlay(.white.opacity(0.1))
                        Text("沿途站点").font(.headline)
                        VStack(alignment:.leading,spacing:13) {
                            ForEach(snapshot.legs) {leg in row(leg)}
                        }
                        Text("已完成的学习站仅列原计划；提前停靠另标实际时长。每一段结束仍须手动续程，停靠不计学习。")
                            .font(.caption).foregroundStyle(.secondary)
                            .fixedSize(horizontal:false,vertical:true)
                    }
                }.padding(22).frame(maxWidth:560)
                    .frame(maxWidth:.infinity)
            }.scrollIndicators(.hidden)
            .safeAreaInset(edge:.top,spacing:0) {ticketHeader}
            .toolbar(.hidden,for:.navigationBar)
        }
    }

    // Both genuine route projection and completed receipt have the same
    // stable explicit 44pt Close; not a compressed toolbar surrogate.
    private var ticketHeader:some View {
        HStack(spacing:12) {
            Text(request.completed == nil ? "看看余程":"本程行车回执")
                .font(.headline).fixedSize(horizontal:false,vertical:true).accessibilityAddTraits(.isHeader)
            Spacer(minLength:4)
            Button {dismiss()} label: {
                Text("完成").font(.subheadline.weight(.medium))
                    .frame(minWidth:44,minHeight:44).contentShape(Rectangle())
            }.buttonStyle(.glass)
                .accessibilityLabel(request.completed == nil ? "关闭余程快照":"关闭本程行车回执")
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if ProcessInfo.processInfo.arguments.contains("--preview-route-ticket") {
                        NativeControlMountProbe {id,view in
                            RouteRemainingNativeSmoke.shared.closeControl(id:id,request:request,mounted:view != nil,action:{dismiss()})
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
        }.padding(.horizontal,22).padding(.vertical,3).frame(maxWidth:560)
            .frame(maxWidth:.infinity).background(.regularMaterial)
            .background {
                if request.completed != nil,prepareCompletedPlan != nil {
                    NativeControlMountProbe(minimum:1) {id,view in completedPlanOwner.report(id:id,view:view)}
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .onDisappear {completedPlanOwner.clear()}
    }

    private func completedSummary(_ receipt:FocusCompletedRouteReceipt)->some View {
        VStack(alignment:.leading,spacing:8) {
            Label("已抵达 · 本程实际完成",systemImage:"checkmark.seal")
                .font(.caption.weight(.medium)).foregroundStyle(accent)
            Text(receipt.goal.isEmpty ? "本次旅途":receipt.goal)
                .font(.system(.title,design:.rounded).weight(.medium)).accessibilityAddTraits(.isHeader)
            Text("本程实际专注").font(.caption.weight(.medium)).foregroundStyle(.secondary)
            Text(FocusDayTrace.duration(receipt.studySeconds))
                .font(.system(.largeTitle,design:.rounded).weight(.medium)).monospacedDigit()
                .foregroundStyle(accent)
            Text("完成 \(receipt.stations) 站 · 实际停靠 "+FocusDayTrace.duration(receipt.stopSeconds))
                .font(.subheadline.weight(.medium))
            let departedText=receipt.departedAt.formatted(.dateTime.month().day().hour().minute())
            let arrivedText=receipt.arrival.completedAt.formatted(.dateTime.month().day().hour().minute())
            Text("\(departedText) 出发 · \(arrivedText) 抵达")
                .font(.caption).foregroundStyle(.secondary)
            if !snapshot.matches(current:current()) {
                Label("当前旅途已变化；这是先前打开的真实回执。",systemImage:"info.circle")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }.frame(maxWidth:.infinity,alignment:.leading)
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if ProcessInfo.processInfo.arguments.contains("--preview-route-ticket") {
                    NativeControlMountProbe(minimum:1) {id,view in
                        RouteRemainingNativeSmoke.shared.summary(id:id,request:request,mounted:view != nil)
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .background {
                if CompletedPlanTicketNativeSmoke.requested,prepareCompletedPlan != nil {
                    NativeScrollableControlProbe {id,view in
                        CompletedPlanTicketNativeSmoke.shared.summary(id:id,view:view)
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
    }

    private func completedRow(_ leg:FocusCompletedRouteReceipt.Leg)->some View {
        HStack(alignment:.top,spacing:12) {
            Image(systemName:leg.kind == .study ? "checkmark.circle.fill":(leg.kind == .stop ? "cup.and.saucer":"clock.badge.checkmark"))
                .foregroundStyle(leg.kind == .study ? accent:Color.secondary).frame(width:24,height:26).accessibilityHidden(true)
            VStack(alignment:.leading,spacing:4) {
                Text(leg.title).font(.subheadline.weight(.medium))
                Text(leg.status+" "+FocusDayTrace.duration(leg.seconds))
                    .font(.caption).monospacedDigit().foregroundStyle(.secondary)
            }.fixedSize(horizontal:false,vertical:true)
            Spacer(minLength:0)
        }.frame(maxWidth:.infinity,alignment:.leading)
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if ProcessInfo.processInfo.arguments.contains("--preview-route-ticket") {
                    NativeControlMountProbe(minimum:1) {id,view in
                        RouteRemainingNativeSmoke.shared.row(id:id,requestID:request.id,legID:leg.id,mounted:view != nil)
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
            .accessibilityElement(children:.combine)
    }

    private var summary:some View {
        VStack(alignment:.leading,spacing:9) {
            Text(snapshot.goal.isEmpty ? "本次旅途":snapshot.goal)
                .font(.system(.title,design:.rounded).weight(.medium)).accessibilityAddTraits(.isHeader)
            Text(snapshot.phase.title).font(.caption.weight(.medium)).foregroundStyle(accent)
            Text("查看于 "+snapshot.reference.formatted(.dateTime.month().day().hour().minute().second())+" · 非实时")
                .font(.caption).foregroundStyle(.secondary)
            if !snapshot.matches(current:current()) {
                Label("旅途已有变化，关闭后可重新查看。",systemImage:"info.circle")
                    .font(.caption.weight(.medium)).foregroundStyle(.secondary)
            }
            Text("当前段剩余 "+FocusRouteRemainingSnapshot.duration(snapshot.currentRemaining))
                .font(.subheadline.weight(.medium))
            let layout=dynamicType.isAccessibilitySize ? AnyLayout(VStackLayout(alignment:.leading,spacing:8)):
                AnyLayout(HStackLayout(alignment:.top,spacing:18))
            layout {
                timeValue("余下学习",seconds:snapshot.studyRemaining)
                timeValue("余下停靠",seconds:snapshot.stopRemaining)
            }
            if let label=snapshot.conditionalArrivalLabel() {
                Text(label).font(.caption.weight(.medium)).foregroundStyle(accent)
                    .fixedSize(horizontal:false,vertical:true)
            } else if snapshot.phase == .paused || snapshot.phase == .waiting {
                Text("继续时刻尚不确定，不显示绝对抵达时间。")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }.frame(maxWidth:.infinity,alignment:.leading)
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if ProcessInfo.processInfo.arguments.contains("--preview-route-ticket") {
                    LocalMovieRenderMount {id,mounted in
                        RouteRemainingNativeSmoke.shared.summary(id:id,request:request,mounted:mounted)
                    }
                }
            }
            #endif
    }

    private func timeValue(_ title:String,seconds:TimeInterval)->some View {
        VStack(alignment:.leading,spacing:4) {
            Text(title).font(.caption.weight(.medium)).foregroundStyle(.secondary)
            Text(FocusRouteRemainingSnapshot.duration(seconds))
                .font(.system(.title3,design:.rounded).weight(.medium)).monospacedDigit()
                .fixedSize(horizontal:false,vertical:true)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }

    private func row(_ leg:FocusRoutePresentation.Leg)->some View {
        let current=leg.id==snapshot.currentIndex && leg.state == .current
        let title=leg.state == .current ? (snapshot.phase == .paused ? "暂停":"正在进行"):leg.state.accessibleTitle
        return HStack(alignment:.top,spacing:12) {
            Image(systemName:leg.state == .completed ? "checkmark.circle.fill":
                  (leg.state == .shortened ? "clock.badge.checkmark":(current ? "tram.fill":
                    (leg.kind == .stop ? "cup.and.saucer":"circle"))))
                .foregroundStyle(current ? accent:Color.secondary)
                .frame(width:24,height:26).accessibilityHidden(true)
            VStack(alignment:.leading,spacing:4) {
                Text(leg.fullTitle).font(.subheadline.weight(current ? .semibold:.regular))
                Text(title+" · "+leg.plannedLabel).font(.caption).foregroundStyle(.secondary)
                if let actual=leg.shortenedSeconds {
                    Text("实际停靠 "+TimerAccessibilityText.duration(seconds:Int(actual.rounded(.down))))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }.fixedSize(horizontal:false,vertical:true)
            Spacer(minLength:0)
        }.frame(maxWidth:.infinity,alignment:.leading)
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if ProcessInfo.processInfo.arguments.contains("--preview-route-ticket") {
                    LocalMovieRenderMount {id,mounted in
                        RouteRemainingNativeSmoke.shared.row(id:id,requestID:request.id,legID:leg.id,mounted:mounted)
                    }
                }
            }
            #endif
            .accessibilityElement(children:.combine)
    }
}

#if DEBUG && targetEnvironment(simulator)
/// Actual receipt entry, anonymous visible ticket and Close. Never install a
/// replacement timer or accept a screenshot of an unmounted design fixture.
@MainActor final class FocusArrivalTaskNativeSmoke {
    static let shared=FocusArrivalTaskNativeSmoke()
    static var requested:Bool {ProcessInfo.processInfo.arguments.contains("--completion-task-token")}
    private struct Mount {
        weak var view:UIView?
        let request:FocusArrivalTaskCompletionIntent
        let action:@MainActor ()->Bool
    }
    private var mounts:[UUID:Mount]=[:]
    func observe(id:UUID,view:UIView?,request:FocusArrivalTaskCompletionIntent,action:@escaping @MainActor ()->Bool) {
        if let view {mounts[id]=Mount(view:view,request:request,action:action)} else {mounts[id]=nil}
    }
    func action(_ request:FocusArrivalTaskCompletionIntent,window:UIWindow)->(@MainActor ()->Bool)? {
        guard mounts.count==1,let entry=mounts.values.first,entry.request==request,
              let view=entry.view,view.window===window,window.isKeyWindow,
              NativeSmokeScrollVisibility.reveal(view),NativeSmokeScrollVisibility.visible(view) else {return nil}
        return entry.action
    }
    var absent:Bool {mounts.isEmpty}
    var diagnostic:String {
        "mounts=\(mounts.count) ["+mounts.values.map{NativeSmokeScrollVisibility.describe($0.view)}.joined(separator:" | ")+"]"
    }
}

@MainActor final class FocusArrivalTicketNativeSmoke {
    static let shared=FocusArrivalTicketNativeSmoke()
    private struct Entry {
        let receipt:FocusArrivalSnapshot
        let session:FocusSession
        weak var view:UIView?
        let action:@MainActor ()->Bool
    }
    private struct Summary {
        let requestID:UUID
        let ticket:FocusArrivalTicket
        weak var view:UIView?
    }
    private struct Close {
        let requestID:UUID
        weak var view:UIView?
        let action:@MainActor ()->Void
    }
    private var entries:[UUID:Entry]=[:]
    private var summaries:[UUID:Summary]=[:]
    private var closes:[UUID:Close]=[:]
    func entry(id:UUID,receipt:FocusArrivalSnapshot,session:FocusSession,view:UIView?,action:@escaping @MainActor ()->Bool) {
        if let view {entries[id]=Entry(receipt:receipt,session:session,view:view,action:action)}
        else {entries[id]=nil}
    }
    func summary(id:UUID,requestID:UUID,ticket:FocusArrivalTicket,view:UIView?) {
        if let view {summaries[id]=Summary(requestID:requestID,ticket:ticket,view:view)}
        else {summaries[id]=nil}
    }
    func closeControl(id:UUID,requestID:UUID,view:UIView?,action:@escaping @MainActor ()->Void) {
        if let view {closes[id]=Close(requestID:requestID,view:view,action:action)}
        else {closes[id]=nil}
    }
    func openAction(receipt:FocusArrivalSnapshot,session:FocusSession)->(@MainActor ()->Bool)? {
        guard entries.count==1,let entry=entries.values.first,
              entry.receipt==receipt,entry.session==session,let view=entry.view,
              NativeSmokeScrollVisibility.visible(view) else {return nil}
        return entry.action
    }
    func mounted(_ ticket:FocusArrivalTicket)->UUID? {
        guard summaries.count==1,closes.count==1,let summary=summaries.values.first,
              let close=closes.values.first,summary.requestID==close.requestID,summary.ticket==ticket,
              let summaryView=summary.view,let closeView=close.view,let window=summaryView.window,
              window.windowScene?.activationState == .foregroundActive,window===closeView.window,
              !window.isHidden,summaryView.bounds.width>0,summaryView.bounds.height>0,
              window.bounds.insetBy(dx:-1,dy:-1).contains(summaryView.convert(summaryView.bounds,to:window)),
              NativeSmokeScrollVisibility.visible(closeView) else {return nil}
        return summary.requestID
    }
    func close(_ ticket:FocusArrivalTicket,requestID:UUID)->Bool {
        guard mounted(ticket)==requestID,let action=closes.values.first?.action else {return false}
        action();return true
    }
    var absent:Bool {summaries.isEmpty && closes.isEmpty}
    var diagnostic:String {"entries=\(entries.count) summaries=\(summaries.count) closes=\(closes.count)"}
}
#endif

/// Original static receipt artwork, derived solely from actual completed
/// countdown minutes. No live media, title, date, user data or time reader.
struct FocusArrivalTicketSheet:View {
    let ticket:FocusArrivalTicket
    let requestID:UUID
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicType
    @ScaledMetric(relativeTo:.largeTitle) private var numberSize:CGFloat=68
    private let backdrop=Color(red:0.035,green:0.09,blue:0.10)
    private let paper=Color(red:0.96,green:0.95,blue:0.89)
    private let ink=Color(red:0.08,green:0.19,blue:0.18)
    private let secondaryInk=Color(red:0.30,green:0.38,blue:0.35)

    var body:some View {
        GeometryReader {geometry in
            ScrollView {
                VStack(spacing:18) {
                    // One real summary subtree, selected from actual sheet
                    // width. Never mount a hidden alternative for measurement.
                    if dynamicType.isAccessibilitySize || geometry.size.width<520 {
                        verticalTicket
                    } else {
                        horizontalTicket
                    }
                    Text("仅显示本段自然抵达的专注时长，不显示任务或目标，也不代表作业已经完成。")
                        .font(.footnote).foregroundStyle(.white.opacity(0.72))
                        .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
                }
                .padding(22).frame(maxWidth:650).frame(maxWidth:.infinity)
                .padding(.top,14)
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge:.top,spacing:0) {header}
        }
        .background(backdrop.ignoresSafeArea())
    }

    private var header:some View {
        HStack(spacing:10) {
            Text("到站纪念票").font(.system(.headline,design:.rounded))
                .foregroundStyle(.white).accessibilityAddTraits(.isHeader)
            Spacer(minLength:4)
            Button {dismiss()} label: {
                Text("完成").font(.subheadline.weight(.medium))
                    .frame(minWidth:44,minHeight:44).contentShape(Rectangle())
            }.buttonStyle(.glass).foregroundStyle(.white)
                .accessibilityLabel("关闭到站纪念票")
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if ProcessInfo.processInfo.arguments.contains("--completion-task-token") {
                        NativeControlMountProbe {id,view in
                            FocusArrivalTicketNativeSmoke.shared.closeControl(id:id,requestID:requestID,view:view,action:{dismiss()})
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
        }.padding(.horizontal,22).padding(.vertical,5).frame(maxWidth:650)
            .frame(maxWidth:.infinity).background(backdrop)
    }

    private var horizontalTicket:some View {
        HStack(spacing:20) {
            ArrivalTicketWindowArt().frame(width:174,height:218)
            Rectangle().fill(secondaryInk.opacity(0.25)).frame(width:1,height:190).accessibilityHidden(true)
            summary.fixedSize(horizontal:true,vertical:false)
        }
        .padding(19).frame(minWidth:460)
        .background(paper,in:RoundedRectangle(cornerRadius:26))
    }
    private var verticalTicket:some View {
        VStack(alignment:.leading,spacing:17) {
            ArrivalTicketWindowArt().frame(height:150)
            summary
            Rectangle().fill(secondaryInk.opacity(0.25)).frame(height:1).accessibilityHidden(true)
            Text("WINDOWLINE · 静屿").font(.system(.caption2,design:.rounded).weight(.semibold))
                .tracking(1.5).foregroundStyle(secondaryInk).accessibilityHidden(true)
        }
        .padding(18).frame(maxWidth:360,alignment:.leading)
        .background(paper,in:RoundedRectangle(cornerRadius:26))
    }
    private var summary:some View {
        VStack(alignment:.leading,spacing:10) {
            Text("一段专注，抵达。").font(.system(.headline,design:.rounded))
                .foregroundStyle(ink).fixedSize(horizontal:false,vertical:true)
            VStack(alignment:.leading,spacing:0) {
                Text(ticket.minutes.formatted())
                    .font(.system(size:numberSize,weight:.medium,design:.rounded))
                    .monospacedDigit().foregroundStyle(ink)
                    .minimumScaleFactor(0.75)
                Text("分钟 · 专注").font(.system(.subheadline,design:.rounded).weight(.medium))
                    .foregroundStyle(secondaryInk)
            }
            .accessibilityElement(children:.ignore)
            .accessibilityLabel("本段完成 \(ticket.minutes) 分钟专注")
            Label("自然到站",systemImage:"checkmark.circle.fill")
                .font(.system(.subheadline,design:.rounded).weight(.semibold))
                .foregroundStyle(ink)
        }
        .frame(maxWidth:.infinity,alignment:.leading)
        #if DEBUG && targetEnvironment(simulator)
        .background {
            if ProcessInfo.processInfo.arguments.contains("--completion-task-token") {
                NativeControlMountProbe(minimum:1) {id,view in
                    FocusArrivalTicketNativeSmoke.shared.summary(id:id,requestID:requestID,ticket:ticket,view:view)
                }.allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        #endif
    }
}

/// Static illustrative train window in the ticket, not the selected live
/// scene and never a second Canvas, media asset, player or animation.
private struct ArrivalTicketWindowArt:View {
    var body:some View {
        GeometryReader {proxy in
            let width=proxy.size.width,height=proxy.size.height
            ZStack {
                RoundedRectangle(cornerRadius:20).fill(Color(red:0.12,green:0.22,blue:0.21))
                ZStack {
                    LinearGradient(colors:[Color(red:0.10,green:0.27,blue:0.28),
                                           Color(red:0.40,green:0.57,blue:0.46)],
                                   startPoint:.topLeading,endPoint:.bottomTrailing)
                    hills(width:width,height:height,levels:[0.52,0.42,0.55,0.33,0.49],
                          color:Color(red:0.25,green:0.43,blue:0.38))
                    hills(width:width,height:height,levels:[0.68,0.56,0.70,0.53,0.61],
                          color:Color(red:0.13,green:0.30,blue:0.28))
                    Path {path in
                        let positions:[CGFloat]=[0.23,0.40,0.57,0.73]
                        for fraction in positions {
                            path.move(to:CGPoint(x:width*fraction,y:height*0.19))
                            path.addLine(to:CGPoint(x:width*(fraction-0.12),y:height*0.46))
                        }
                    }.stroke(Color.white.opacity(0.18),style:StrokeStyle(lineWidth:1,lineCap:.round))
                }.clipShape(RoundedRectangle(cornerRadius:14)).padding(10)
                Path {path in
                    path.move(to:CGPoint(x:width*0.17,y:height*0.78))
                    path.addLine(to:CGPoint(x:width*0.83,y:height*0.78))
                }.stroke(Color.white.opacity(0.72),style:StrokeStyle(lineWidth:1,lineCap:.round))
                Circle().fill(Color.white.opacity(0.85)).frame(width:6,height:6)
                    .position(x:width*0.17,y:height*0.78)
                Circle().fill(Color(red:0.83,green:0.95,blue:0.78)).frame(width:12,height:12)
                    .overlay {Circle().strokeBorder(.white,lineWidth:1)}
                    .position(x:width*0.83,y:height*0.78)
            }
        }.accessibilityHidden(true)
    }
    private func hills(width:CGFloat,height:CGFloat,levels:[CGFloat],color:Color)->some View {
        Path {path in
            path.move(to:CGPoint(x:0,y:height))
            for (index,level) in levels.enumerated() {
                path.addLine(to:CGPoint(x:width*CGFloat(index)/CGFloat(levels.count-1),y:height*level))
            }
            path.addLine(to:CGPoint(x:width,y:height));path.closeSubpath()
        }.fill(color)
    }
}

/// The homepage composes the same pure readout and actions used in fullscreen.
struct WindowlineFocusHero: View {
    let session: FocusSession
    let intention: String?
    let taskTitle: String?
    let accent: Color
    let wide: Bool
    let quiet: Bool
    let elaborate: Bool
    let style: ImmersiveDialStyle
    let completion: String?
    let arrival: FocusArrivalSnapshot?
    let sleepActive: Bool
    let onPrepareSleep: (FocusArrivalSnapshot)->Void
    let pulseID: UUID?
    let pulseAt: Date?
    let onPrimary: (FocusPrimaryControlIntent) -> Bool
    let onReset: (FocusResetIntent,Bool)->Bool
    let onSkipRest: (FocusRestSkipIntent) -> Bool
    let onAdvanceStop:(FocusStopoverAdvanceIntent,Bool)->Bool
    let onAdjustUpcomingStudy:(FocusNextStudyAdjustmentIntent,Int)->Bool
    let onEditContinuation:(FocusSession)->Void
    var short=false
    var resetPreviewDeadline:Date?=nil
    var departurePulse:FocusDeparturePulse?=nil
    var departureOwnerVisible=true
    var onOpenRemaining:(@MainActor (FocusSession)->Void)?=nil
    var hasCompletedRouteReceipt=false
    var arrivalRestChoices:[ArrivalRestRequest]=[]
    var onPrepareArrivalRest:(@MainActor (ArrivalRestRequest)->Void)?=nil
    var onExtendCountdown:(@MainActor (FocusCountdownExtensionIntent,Int)->Bool)?=nil
    var onAdjustUpcomingStop:(@MainActor (FocusNextStopAdjustmentIntent,Int)->Bool)?=nil
    var upcomingSwapRevision:UUID?=nil
    var onSwapUpcomingStations:(@MainActor (FocusUpcomingStationSwapIntent,UUID)->Bool)?=nil
    var stopwatchNextRevision:UUID?=nil
    var onPrepareStopwatchNext:(@MainActor (FocusStopwatchNextJourneyIntent,UUID)->Bool)?=nil
    var pausedAdjustmentContext:FocusPausedCountdownContext?=nil
    var onAdjustPausedCountdown:(@MainActor (FocusPausedCountdownOffer,Int)->Bool)?=nil

    var body: some View {
        VStack(alignment:.center,spacing:short ? 7:(wide ? 25:18)) {
            WindowlineFocusReadout(session:session,intention:intention,taskTitle:taskTitle,
                                   accent:accent,quiet:quiet,elaborate:elaborate,style:style,
                                   completion:completion,arrival:arrival,sleepActive:sleepActive,
                                   onPrepareSleep:onPrepareSleep,pulseID:pulseID,pulseAt:pulseAt,
                                   clockSize:short ? 72:(wide ? 124:86),tight:short,contextVisible:true,immersiveSurface:false,
                                   departurePulse:departurePulse,departureOwnerVisible:departureOwnerVisible,
                                   onOpenRemaining:onOpenRemaining,hasCompletedRouteReceipt:hasCompletedRouteReceipt,
                                   arrivalRestChoices:arrivalRestChoices,
                                   onPrepareArrivalRest:onPrepareArrivalRest)
            focusActions
        }
        .padding(.horizontal,short ? 4:(wide ? 24:10))
        .padding(.vertical,short ? 2:(wide ? 24:12))
        .frame(maxWidth:700)
    }

    @MainActor private var focusActions:WindowlineFocusActions {
        let extensionAction:(@MainActor (FocusCountdownExtensionIntent,Int)->Bool)?
        if quiet {extensionAction=nil} else {extensionAction=onExtendCountdown}
        return WindowlineFocusActions(session:session,accent:accent,elaborate:elaborate,
                                      onPrimary:onPrimary,onReset:onReset,onSkipRest:onSkipRest,onAdvanceStop:onAdvanceStop,
                                      onAdjustUpcomingStudy:onAdjustUpcomingStudy,onEditContinuation:onEditContinuation,
                                      resetPreviewDeadline:resetPreviewDeadline,onExtendCountdown:extensionAction,
                                      onAdjustUpcomingStop:quiet ? nil:onAdjustUpcomingStop,
                                      upcomingSwapRevision:quiet ? nil:upcomingSwapRevision,
                                      onSwapUpcomingStations:quiet ? nil:onSwapUpcomingStations,
                                      stopwatchNextRevision:quiet ? nil:stopwatchNextRevision,
                                      onPrepareStopwatchNext:quiet ? nil:onPrepareStopwatchNext,
                                      pausedAdjustmentContext:quiet ? nil:pausedAdjustmentContext,
                                      onAdjustPausedCountdown:quiet ? nil:onAdjustPausedCountdown)
    }
}

/// A single low-frequency timeline for the real FocusSession. Configuration is
/// read-only; the view never owns a store, deadline, scene or playback request.
struct WindowlineFocusReadout: View {
    let session: FocusSession
    let intention: String?
    let taskTitle: String?
    let accent: Color
    let quiet: Bool
    let elaborate: Bool
    let style: ImmersiveDialStyle
    let completion: String?
    let arrival: FocusArrivalSnapshot?
    let sleepActive: Bool
    let onPrepareSleep: (FocusArrivalSnapshot)->Void
    let pulseID: UUID?
    let pulseAt: Date?
    let clockSize: CGFloat
    let tight: Bool
    let contextVisible: Bool
    let immersiveSurface: Bool
    var onPrepareDestination:((FocusDestinationNavigationIntent)->Void)?=nil
    var onwardChoices:[FocusOnwardDepartureIntent]=[]
    var onShortDeparture:((FocusOnwardDepartureIntent)->Void)?=nil
    var windowGlance=false
    var deskCabin=false
    var stopoverLounge=false
    var departurePulse:FocusDeparturePulse?=nil
    var departureOwnerVisible=true
    var onOpenRemaining:(@MainActor (FocusSession)->Void)?=nil
    var hasCompletedRouteReceipt=false
    var arrivalRestChoices:[ArrivalRestRequest]=[]
    var onPrepareArrivalRest:(@MainActor (ArrivalRestRequest)->Void)?=nil
    var onOpenArrivalTicket:(@MainActor (FocusArrivalSnapshot,FocusSession)->Bool)?=nil
    var arrivalTask:FocusArrivalTaskCompletionIntent?=nil
    var onCompleteArrivalTask:(@MainActor (FocusArrivalTaskCompletionIntent)->Bool)?=nil
    var onOpenArrivalWindow:(@MainActor ()->Bool)?=nil
    @Environment(\.scenePhase) private var phase
    @Environment(\.workspaceReadoutVisible) private var readoutVisible
    @Environment(\.dynamicTypeSize) private var dynamicType
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @AppStorage("appearance.trainJourney") private var trainJourney=true
    @ScaledMetric(relativeTo:.largeTitle) private var scale:CGFloat=1
    @State private var elapsedPerspective:FocusElapsedPerspective?
    #if DEBUG
    @State private var didInvokeHomewardPreview=false
    #endif

    private var effectiveStyle:ImmersiveDialStyle {
        if quiet || session.activeRoute != nil {return .journey}
        if !contextVisible && style == .orbit {return .minimal}
        return style
    }

    private func remainingAction(at now:Date)->(@MainActor ()->Void)? {
        guard (contextVisible || deskCabin),!quiet,(!windowGlance || deskCabin),readoutVisible,
              let action=onOpenRemaining,FocusRouteRemainingSnapshot.canOpen(session:session,at:now) else {return nil}
        return {action(session)}
    }

    private var refreshesClock:Bool {
        ReadoutRefreshPolicy.allowsPeriodicUpdates(visible:readoutVisible,foreground:phase == .active,needsTime:session.isRunning)
    }
    private var readoutMotion:Bool {
        ReadoutRefreshPolicy.animatesReadout(elaborate:elaborate,quiet:quiet,pure:!contextVisible)
    }
    // Actual rest/stopover digits are still a real deadline display, but
    // no repeated rolling/blur during the quieter interval. Normal focus
    // keeps its rail/dial motion and one bounded phase transition.
    private var dialMotion:Bool {readoutMotion && session.isStudyPhase}
    private var updateInterval:TimeInterval {
        ReadoutRefreshPolicy.focusInterval(elaborate:elaborate && session.isStudyPhase,quiet:quiet,pure:!contextVisible)
    }

    var body:some View {
        TimelineView(.animation(minimumInterval:updateInterval,paused:!refreshesClock)) { context in
            let now=refreshesClock ? context.date:.now
            let journey=FocusJourney(session:session,intention:intention,taskTitle:taskTitle,at:now)
            let progress=session.mode == .stopwatch
                ? session.elapsedAt(now).truncatingRemainder(dividingBy:60)/60
                : session.progress(at:now)
            let sideRail=TrainJourneyPolicy.verticalRail(enabled:trainJourney,quiet:quiet,
                journeyStyle:effectiveStyle == .journey,hasProgress:journey.progress != nil,largeAccessibility:dynamicType.isAccessibilitySize)
            let approach=FocusArrivalApproachPhase.resolve(session:session,at:now,
                eligible:immersiveSurface && contextVisible && readoutVisible && departureOwnerVisible &&
                    phase == .active && !quiet && !windowGlance && sideRail)
            let approaching=approach == .approaching
            if windowGlance {
                glanceTicket(journey:journey,seconds:session.displaySeconds(at:now),at:now)
            } else {
            HStack(alignment:.center,spacing:tight ? 8:14) {
            if sideRail {
                VerticalJourneyRail(journey:journey,accent:accent,tight:tight,elaborate:readoutMotion,
                                     approach:approach,approachSession:approach == .hidden ? nil:session)
                    .frame(width:tight ? 52:(clockSize>=94 ? 72:58))
                    .landscapeEvidence(.rail)
            }
            VStack(alignment:.center,spacing:tight ? 6:14) {
                if (contextVisible && effectiveStyle != .minimal) || effectiveStyle == .journey {
                    let statusTitle=approaching ? "即将抵达":journey.momentTitle
                    Label(statusTitle,systemImage:journey.statusSymbol)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(approaching ? FocusArrivalApproachAppearance.tint:
                            FocusJourneyMomentStyle.tint(journey.signal,accent:accent))
                        #if DEBUG && targetEnvironment(simulator)
                        .background {
                            if approach != .hidden,FocusArrivalApproachNativeSmoke.requested {
                                NativeControlMountProbe(minimum:1) {id,view in
                                    FocusArrivalApproachNativeSmoke.shared.observe(id:id,view:view,part:.status,
                                        session:session,phase:approach,label:statusTitle)
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        #endif
                        .contentTransition(readoutMotion ? .opacity:.identity)
                        .animation(readoutMotion ? .easeOut(duration:0.22):nil,value:journey.signal)
                        .modifier(DepartureMomentFeedback(pulse:departurePulse,session:session,
                            eligible:FocusDeparturePulse.allowsMotion(elaborate:elaborate,quiet:quiet,
                                visible:readoutVisible && departureOwnerVisible,foreground:phase == .active,context:contextVisible,
                                glance:windowGlance,accessibility:dynamicType.isAccessibilitySize),
                            accent:accent,immersive:immersiveSurface))
                        #if DEBUG
                        .onChange(of:journey.signal,initial:true) {_,signal in
                            let args=ProcessInfo.processInfo.arguments
                            if immersiveSurface,readoutVisible,
                               signal == .waiting,journey.routePresentation.hasStations,
                               journey.routePresentation.isFinished,journey.endpoint==nil,
                               journey.momentTitle.contains("待续程"),args.contains("--preview-multi-route") {
                                Logger(subsystem:"com.focushaven.study",category:"MultiRouteSmoke")
                                    .notice("actual completed intermediate station presents explicit waiting for continuation")
                                    #if targetEnvironment(simulator)
                                    _=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-")?.publish("route-wait-mounted")
                                    #endif
                            }
                            if immersiveSurface,readoutVisible,signal == .resting,
                               journey.endpoint?.kind == .stopover,session.isRunning,
                               !dialMotion,updateInterval==1,args.contains("--preview-multi-route") {
                                Logger(subsystem:"com.focushaven.study",category:"MultiRouteSmoke")
                                    .notice("actual timed stopover presents calm one second clock with original cutoff")
                                    #if targetEnvironment(simulator)
                                    _=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-")?.publish("route-stop-clock")
                                    #endif
                            }
                            if immersiveSurface,readoutVisible,signal == .paused,!session.isRunning,
                               journey.endpoint==nil,args.contains("--pure-controls-token") {
                                Logger(subsystem:"com.focushaven.study",category:"FocusStageSmoke")
                                    .notice("actual paused journey presents distinct pause signal with no running cutoff")
                                    #if targetEnvironment(simulator)
                                    Task { @MainActor in
                                        if let bridge=PureControlsCaptureBridge() {_=bridge.publish("focus-paused-readout")}
                                    }
                                    #endif
                            }
                        }
                        #endif
                    Text(arrival?.kind.isTerminal == true && arrival?.isCurrent(for:session) == true
                         ? (arrival?.destination ?? journey.destination):journey.destination)
                        .font(dynamicType.isAccessibilitySize
                              ? .system(.title2,design:.rounded).weight(.medium)
                              : .system(size:tight ? 17:(clockSize >= 94 ? 30:24),weight:.medium,design:.rounded))
                        .multilineTextAlignment(.center).lineLimit(dynamicType.isAccessibilitySize ? nil:(tight ? 1:2))
                        .accessibilityAddTraits(.isHeader)
                        #if DEBUG && targetEnvironment(simulator)
                        .modifier(WindowGlanceFrameProbe(area:.snowGoal,
                            enabled:immersiveSurface && ProcessInfo.processInfo.arguments.contains("--preview-snow-train-window")))
                        #endif
                    // Compact JourneyRoute already owns the current and next
                    // station summaries. Keep only the actual goal above the
                    // time, avoiding a second copy of the station index.
                    let compactRoute=tight || clockSize<94 || horizontalSizeClass == .compact ||
                        dynamicType.isAccessibilitySize || journey.signal.prefersStationGlance || journey.routePresentation.hasNamedStations
                    if !tight,!(effectiveStyle == .journey && compactRoute),let route=session.activeRoute {
                        Text(route.stationLabel).font(.caption.weight(.medium).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.82))
                    }
                }
                journeyClock(at:now,progress:progress)
                switch effectiveStyle {
                case .journey:
                    let open=remainingAction(at:now)
                    JourneyRoute(journey:journey,accent:accent,compact:tight || clockSize < 94,
                                 showsHeader:false,trackWidth:clockSize >= 94 ? 480:340,
                                 elaborate:readoutMotion,showsHorizontalRail:!sideRail,
                                 openRemaining:open,
                                 remainingSession:open != nil ? session:nil,immersiveRemainingEvidence:immersiveSurface,
                                 completedReceiptAvailable:hasCompletedRouteReceipt)
                        .frame(maxWidth:.infinity,alignment:.center)
                case .line:
                    if session.mode != .stopwatch {
                        GeometryReader {geometry in
                            Capsule().fill(.white.opacity(0.14))
                                .overlay(alignment:.leading) {
                                    Capsule().fill(accent)
                                        .frame(width:geometry.size.width*min(1,max(0,progress)))
                                }
                        }.frame(maxWidth:300).frame(height:4).frame(maxWidth:.infinity)
                            .accessibilityLabel("计时进度")
                            .accessibilityValue(progress.formatted(.percent.precision(.fractionLength(0))))
                    }
                case .orbit,.minimal:
                    EmptyView()
                }
                if contextVisible {
                    if let arrival,arrival.isCurrent(for:session) {
                        if immersiveSurface,readoutVisible,!quiet,!windowGlance,
                           let onOpenArrivalWindow {
                            HStack(spacing:8) {
                                arrivalReceipt(arrival)
                                Button {_=onOpenArrivalWindow()} label: {
                                    Label("望窗",systemImage:"window.vertical")
                                        .font(.caption.weight(.medium))
                                        .padding(.horizontal,4).frame(minWidth:44,minHeight:44)
                                }.buttonStyle(.glass)
                                    .accessibilityLabel("到站后再看一眼窗外")
                                    .accessibilityHint("保留本次真实抵达，随时返回原回执，不开始下一段")
                                    #if DEBUG && targetEnvironment(simulator)
                                    .background {
                                        if ArrivalWindowNativeSmoke.requested {
                                            NativeScrollableControlProbe {id,view in
                                                ArrivalWindowNativeSmoke.shared.observe(id:id,view:view,part:.entry,
                                                    action:onOpenArrivalWindow)
                                            }.allowsHitTesting(false).accessibilityHidden(true)
                                        }
                                    }
                                    #endif
                            }
                        } else {arrivalReceipt(arrival)}
                        if arrival.permitsHomeward(for:session) {
                            terminalActions(arrival)
                            linkedArrivalTaskAction(arrival)
                        }
                    } else if let completion {
                        Text(completion).font(.caption.weight(.medium)).foregroundStyle(accent)
                            .lineLimit(tight ? 1:2)
                    }
                }
            }.frame(maxWidth:.infinity,alignment:.center)
            }.frame(maxWidth:.infinity,alignment:.center)
            }
        }
        .onChange(of:session) {_,_ in elapsedPerspective=nil}
        .onChange(of:elapsedPerspectiveAvailable) {_,available in if !available {elapsedPerspective=nil}}
        .onDisappear {elapsedPerspective=nil}
        #if DEBUG && targetEnvironment(simulator)
        .modifier(WindowGlanceTimelineMount(enabled:immersiveSurface,glance:windowGlance))
        #endif
        #if DEBUG
        .onChange(of:immersiveSurface && refreshesClock,initial:true) { _, visibleRunning in
            #if targetEnvironment(simulator)
            if visibleRunning,session.mode == .countdown,session.countdownMinutes==37,
               ProcessInfo.processInfo.arguments.contains("--preview-focus-ticket-run") {
                Task { @MainActor in
                    if let bridge=PureControlsCaptureBridge(argument:"--ticket-token",directoryPrefix:"ticket-capture-") {
                        _=bridge.publish("ticket-visible-clock")
                    }
                }
            }
            #endif
            if visibleRunning,ProcessInfo.processInfo.arguments.contains("--preview-clean-stage") {
                Logger(subsystem:"com.focushaven.study",category:"FocusStageSmoke")
                    .notice("visible immersive focus readout using real running session")
                    #if targetEnvironment(simulator)
                    Task { @MainActor in
                        if let bridge=PureControlsCaptureBridge() {_=bridge.publish("focus-visible-clock")}
                    }
                    #endif
            }
        }
        .onChange(of:immersiveSurface && refreshesClock && !contextVisible && !readoutMotion && updateInterval == 1,initial:true) { _, calmRunning in
            if calmRunning,ProcessInfo.processInfo.arguments.contains("--pure-controls-token") {
                Logger(subsystem:"com.focushaven.study",category:"FocusStageSmoke")
                    .notice("actual pure running focus readout requests one second with continuous motion disabled")
                #if targetEnvironment(simulator)
                if let startedAt=session.startedAt {
                    let phase="calm-focus-\(startedAt.timeIntervalSinceReferenceDate)"
                    Task { @MainActor in
                        if let bridge=PureControlsCaptureBridge() {
                            if bridge.publish(phase) {_=bridge.publish("focus-calm-readout")}
                        }
                    }
                }
                #endif
            }
        }
        .onChange(of:!immersiveSurface && !readoutVisible && session.isRunning && !refreshesClock,initial:true) { _, coveredRunning in
            if coveredRunning,ProcessInfo.processInfo.arguments.contains("--preview-clean-stage") {
                Logger(subsystem:"com.focushaven.study",category:"FocusStageSmoke")
                    .notice("covered home focus readout has periodic schedule paused")
                    #if targetEnvironment(simulator)
                    Task { @MainActor in
                        if let bridge=PureControlsCaptureBridge() {_=bridge.publish("focus-covered-clock")}
                    }
                    #endif
            }
        }
        #endif
    }

    /// This compact cabin ticket is a second *layout* of the same existing
    /// TimelineView value, never an additional clock, progress or decoder.
    private func glanceTicket(journey:FocusJourney,seconds:Int,at now:Date)->some View {
        VStack(alignment:.leading,spacing:4) {
            HStack(alignment:.firstTextBaseline,spacing:6) {
                Text(Self.label(seconds))
                    .font(JourneyClockStyle.font(size:min(42,max(28,clockSize*scale)),compact:true))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.60)
                    .accessibilityLabel(session.mode == .stopwatch ? "已计时":(session.isStudyPhase ? "专注剩余时间":"休息剩余时间"))
                    .accessibilityValue(TimerAccessibilityText.duration(seconds:seconds))
                    #if DEBUG && targetEnvironment(simulator)
                    .modifier(WindowGlanceFrameProbe(area:.clock,seconds:seconds))
                    .background {
                        if deskCabin,StudyDeskPerspectiveNativeSmoke.requested {
                            NativeControlMountProbe(minimum:1) {id,view in
                                StudyDeskPerspectiveNativeSmoke.shared.observe(.clock,id:id,view:view,
                                    text:Self.label(seconds),seconds:seconds,action:{false})
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
                Spacer(minLength:4)
                Text(journey.momentTitle)
                    .font(.caption.weight(.medium)).foregroundStyle(FocusJourneyMomentStyle.tint(journey.signal,accent:accent))
                    .lineLimit(1)
                if deskCabin,let open=remainingAction(at:now) {
                    Button(action:open) {
                        Label("余程",systemImage:"chevron.down")
                            .font(.caption.weight(.medium)).frame(minWidth:44,minHeight:44)
                    }.buttonStyle(.plain).accessibilityLabel("看看余程")
                    #if DEBUG && targetEnvironment(simulator)
                    .background {
                        if StudyDeskPerspectiveNativeSmoke.requested {
                            NativeControlMountProbe {id,view in
                                StudyDeskPerspectiveNativeSmoke.shared.observe(.remaining,id:id,view:view,action:{open();return true})
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
                }
            }
            Text(journey.destination).font(.system(.subheadline,design:.rounded).weight(.medium))
                .lineLimit(1).accessibilityLabel("目的地："+journey.destination)
                #if DEBUG && targetEnvironment(simulator)
                .modifier(WindowGlanceFrameProbe(area:.goal,value:journey.destination))
                .background {
                    if deskCabin,StudyDeskPerspectiveNativeSmoke.requested {
                        NativeControlMountProbe(minimum:1) {id,view in
                            StudyDeskPerspectiveNativeSmoke.shared.observe(.goal,id:id,view:view,text:journey.destination,action:{false})
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
            if let route=journey.routePresentation.glance {
                let station=route.compactCurrentTitle
                Text(station).font(.caption2.weight(.medium)).foregroundStyle(.white.opacity(0.78))
                    .lineLimit(1).accessibilityLabel(station)
                    #if DEBUG && targetEnvironment(simulator)
                    .modifier(WindowGlanceFrameProbe(area:.station,value:station))
                    .background {
                        if deskCabin,StudyDeskPerspectiveNativeSmoke.requested {
                            NativeControlMountProbe(minimum:1) {id,view in
                                StudyDeskPerspectiveNativeSmoke.shared.observe(.current,id:id,view:view,text:station,action:{false})
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
                if deskCabin,let next=route.compactNextTitle {
                    let detail=[next,route.compactNextDetail].compactMap{$0}.joined(separator:" · ")
                    Text(detail).font(.caption2).foregroundStyle(.white.opacity(0.72))
                        .lineLimit(1).accessibilityLabel(detail)
                        #if DEBUG && targetEnvironment(simulator)
                        .background {
                            if StudyDeskPerspectiveNativeSmoke.requested {
                                NativeControlMountProbe(minimum:1) {id,view in
                                    StudyDeskPerspectiveNativeSmoke.shared.observe(.next,id:id,view:view,text:detail,action:{false})
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        #endif
                }
            }
        }.foregroundStyle(.white).padding(11)
            .frame(maxWidth:.infinity,alignment:.leading)
            .background(.black.opacity(0.34),in:RoundedRectangle(cornerRadius:20))
            .glassEffect(.regular,in:RoundedRectangle(cornerRadius:20))
            #if DEBUG && targetEnvironment(simulator)
            .modifier(WindowGlanceFrameProbe(area:.ticket))
            #endif
    }

    /// Occupies the old completion text slot only. No new card or recurring motion.
    private func arrivalReceipt(_ result:FocusArrivalSnapshot)->some View {
        let time=result.completedAt.formatted(date:Calendar.current.isDateInToday(result.completedAt) ? .omitted:.abbreviated,
                                              time:.shortened)
        let credit=result.durationScopeTitle
        let caption="\(result.displayTitle) · \(credit) \(result.durationSeconds/60) 分钟 · \(time)"
        let spoken="\(result.displayTitle)，\(credit) \(TimerAccessibilityText.duration(seconds:result.durationSeconds))，完成于 \(time)"
        let displayed=session
        return Group {
            if immersiveSurface,readoutVisible,contextVisible,!quiet,!windowGlance,
               FocusArrivalTicket(receipt:result,session:displayed) != nil,let onOpenArrivalTicket {
                Button {_=onOpenArrivalTicket(result,displayed)} label: {
                    Label(caption,systemImage:"ticket")
                        .font(.caption.weight(.medium)).foregroundStyle(accent)
                        .multilineTextAlignment(.center).lineLimit(dynamicType.isAccessibilitySize ? nil:2)
                        .frame(minWidth:44,minHeight:44).contentShape(Rectangle())
                }.buttonStyle(.plain)
                    .accessibilityLabel(spoken)
                    .accessibilityHint("查看本段匿名到站纪念票，不改变计时或声音")
                    #if DEBUG && targetEnvironment(simulator)
                    .background {
                        if ProcessInfo.processInfo.arguments.contains("--completion-task-token") {
                            NativeControlMountProbe {id,view in
                                FocusArrivalTicketNativeSmoke.shared.entry(id:id,receipt:result,session:displayed,view:view) {
                                    onOpenArrivalTicket(result,displayed)
                                }
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
            } else {
                Text(caption).font(.caption.weight(.medium)).foregroundStyle(accent)
                    .multilineTextAlignment(.center).lineLimit(dynamicType.isAccessibilitySize ? nil:2)
                    .accessibilityLabel(spoken)
            }
        }.onAppear {
                #if DEBUG
                if immersiveSurface,ProcessInfo.processInfo.arguments.contains("--preview-completion"),
                   result.kind == .countdown,result.isCurrent(for:session),session.finishedCountdown,
                   result.focusSeconds == 60 {
                    Logger(subsystem:"com.focushaven.study",category:"CompletionSmoke")
                        .notice("arrival receipt mounted; kind=countdown focusSeconds=60")
                }
                #endif
            }
    }

    /// Only the full-screen terminal surface lacks the existing
    /// preparation entry. Keep both optional next actions beside one
    /// another; the original primary "再次出发" remains unchanged.
    @ViewBuilder private func terminalActions(_ result:FocusArrivalSnapshot)->some View {
        if immersiveSurface,let onPrepareDestination,
           let intent=FocusDestinationNavigationIntent(receipt:result,session:session) {
            let layout=dynamicType.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing:0)):AnyLayout(HStackLayout(spacing:4))
            layout {
                homewardAction(result)
                Button {onPrepareDestination(intent)} label: {
                    Label("换目的地",systemImage:"scope")
                        .font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.78))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal,8).frame(minHeight:44).contentShape(Rectangle())
                }.buttonStyle(.plain)
                    .accessibilityHint("只打开新的出发准备，保留本次到站记录与声音")
                    #if DEBUG && targetEnvironment(simulator)
                    .onAppear {
                        guard readoutVisible,contextVisible else {return}
                        Task { @MainActor in
                            guard let bridge=PureControlsCaptureBridge(argument:"--completion-task-token",directoryPrefix:"completion-task-"),
                                  !bridge.received("destination-action-mounted"),
                                  bridge.publish("destination-action-mounted"),
                                  await bridge.wait(seconds:300,condition:{bridge.received("destination-proceed")}) else {return}
                            onPrepareDestination(intent)
                        }
                    }
                    #endif
                if let onShortDeparture,!onwardChoices.isEmpty {
                    shortDepartureMenu(onShortDeparture)
                }
            }
        } else {
            homewardAction(result)
        }
    }

    /// One calm explicit checkoff, separate from the elapsed-time receipt.
    /// No task title or note is duplicated; the original goal remains in
    /// its existing readout and the normal task panel remains the undo path.
    @ViewBuilder private func linkedArrivalTaskAction(_ result:FocusArrivalSnapshot)->some View {
        if immersiveSurface,readoutVisible,contextVisible,!quiet,!windowGlance,
           let request=arrivalTask,request.receipt==result,request.session==session,let onCompleteArrivalTask {
            Button {_=onCompleteArrivalTask(request)} label: {
                Label("完成关联任务",systemImage:"circle")
                    .font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal,8).frame(minWidth:44,minHeight:44)
                    .contentShape(Rectangle())
            }.buttonStyle(.plain)
                .accessibilityHint("仅在这项学习任务确实完成时使用；到站不会自动完成任务。")
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if FocusArrivalTaskNativeSmoke.requested {
                        NativeScrollableControlProbe {id,view in
                            FocusArrivalTaskNativeSmoke.shared.observe(id:id,view:view,request:request) {
                                onCompleteArrivalTask(request)
                            }
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
        }
    }

    /// Menu choices are the explicit Start action. Opening it does not
    /// dismiss the terminal receipt, start audio or create a new timer.
    private func shortDepartureMenu(_ action:@escaping (FocusOnwardDepartureIntent)->Void)->some View {
        Menu {
            ForEach(onwardChoices,id:\.minutes) {request in
                Button("开始 \(request.minutes) 分钟") {action(request)}
            }
        } label: {
            Label("再专注",systemImage:"plus.circle")
                .font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.78))
                .multilineTextAlignment(.center).padding(.horizontal,5)
                .frame(minWidth:44,minHeight:44).contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityLabel("再专注一小段")
            .accessibilityHint("同一实际目标，选择5、10或15分钟才会开始，不改变声音")
            #if DEBUG && targetEnvironment(simulator)
            .onAppear {
                guard immersiveSurface,readoutVisible,contextVisible,
                      onwardChoices.map(\.minutes)==FocusOnwardDepartureIntent.choices,
                      let request=onwardChoices.first(where:{$0.minutes==5}),
                      let bridge=PureControlsCaptureBridge(argument:"--completion-task-token",directoryPrefix:"completion-task-"),
                      bridge.received("onward-fixture-prepared"),!bridge.received("onward-menu-mounted"),
                      bridge.publish("onward-menu-mounted") else {return}
                Task { @MainActor in
                    guard await bridge.wait(seconds:45,condition:{bridge.received("onward-proceed")}) else {return}
                    action(request)
                }
            }
            #endif
    }

    /// A quiet secondary action only after a genuine terminal arrival.
    @ViewBuilder private func homewardAction(_ result:FocusArrivalSnapshot)->some View {
        if let prepare=onPrepareArrivalRest,!arrivalRestChoices.isEmpty {
            Menu {
                Button(FocusHomewardNavigation.title(sleepActive:false),systemImage:"moon.stars") {onPrepareSleep(result)}
                Section("到站歇一会儿 · 仅本次") {
                    ForEach(arrivalRestChoices,id:\.intent.minutes) {request in
                        Button("准备 \(request.intent.minutes) 分钟") {prepare(request)}
                    }
                }
            } label: {
                Label(FocusHomewardNavigation.title(sleepActive:false),systemImage:"moon.stars")
                    .font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.78))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal,10).frame(minWidth:44,minHeight:44).contentShape(Rectangle())
            }.buttonStyle(.plain)
                .accessibilityHint("选择本次短休只准备时长，仍须进入助眠后明确开始")
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if immersiveSurface,readoutVisible,contextVisible,ArrivalRestNativeSmoke.requested {
                        NativeControlMountProbe {id,view in
                            ArrivalRestNativeSmoke.shared.menu(id:id,choices:arrivalRestChoices,mounted:view != nil,action:prepare)
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
        } else {
        Button {onPrepareSleep(result)} label: {
            Label(FocusHomewardNavigation.title(sleepActive:sleepActive),systemImage:"moon.stars")
                .font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.78))
                .multilineTextAlignment(.center)
                .padding(.horizontal,10).frame(minHeight:44).contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityHint(sleepActive ? "保留现有助眠截止":"只进入助眠准备，不会自动播放声音")
            .onAppear {
                #if DEBUG
                if immersiveSurface,ProcessInfo.processInfo.arguments.contains("--preview-homeward"),
                   !didInvokeHomewardPreview,result.permitsHomeward(for:session),sleepActive {
                    didInvokeHomewardPreview=true
                    // Invoke exactly the visible button's callback, after the
                    // real terminal receipt and actual action have mounted.
                    Logger(subsystem:"com.focushaven.study",category:"HomewardSmoke")
                        .notice("terminal homeward action mounted in focus cover")
                    #if targetEnvironment(simulator)
                    guard let bridge=PureControlsCaptureBridge(argument:"--homeward-token",directoryPrefix:"homeward-"),
                          bridge.publish("homeward-action-mounted") else {return}
                    #endif
                    Task { @MainActor in
                        await Task.yield()
                        onPrepareSleep(result)
                    }
                }
                #endif
            }
        }
    }

    // A generous existing clock hit area, not a second clock or mode.
    // Keep the smallest responsive layout and pure readout unchanged.
    private var elapsedPerspectiveAvailable:Bool {
        contextVisible && readoutVisible && phase == .active && !quiet && !windowGlance &&
            !tight && effectiveStyle == .journey
    }

    private func selectElapsedPerspective(_ displayed:FocusElapsedPerspective,wasElapsed:Bool)->Bool {
        guard elapsedPerspectiveAvailable,displayed.seconds(current:session,at:.now) != nil,
              (elapsedPerspective==displayed)==wasElapsed else {return false}
        elapsedPerspective=wasElapsed ? nil:displayed
        return true
    }

    @ViewBuilder private func journeyClock(at now:Date,progress:Double)->some View {
        if elapsedPerspectiveAvailable,let displayed=FocusElapsedPerspective(session:session,at:now),
           let studied=displayed.seconds(current:session,at:now) {
            let elapsed=elapsedPerspective==displayed
            let seconds=elapsed ? studied:session.displaySeconds(at:now)
            Button {
                _=selectElapsedPerspective(displayed,wasElapsed:elapsed)
            } label: {
                VStack(spacing:1) {
                    clock(seconds:seconds,progress:progress,showsElapsed:elapsed)
                    Label(elapsed ? "已专注 · 查看剩余":"剩余 · 查看已专注",systemImage:"arrow.left.arrow.right")
                        .font(.caption2.weight(.medium)).foregroundStyle(.white.opacity(0.74))
                        .multilineTextAlignment(.center)
                }.frame(minWidth:44,minHeight:44).contentShape(Rectangle())
            }.buttonStyle(.plain)
                .accessibilityElement(children:.ignore)
                .accessibilityLabel(elapsed ? "本段已专注时间":"专注剩余时间")
                .accessibilityValue(TimerAccessibilityText.duration(seconds:seconds))
                .accessibilityHint(elapsed ? "点按恢复剩余时间":"点按查看本段已专注时间，倒计时继续")
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if FocusElapsedPerspectiveNativeSmoke.requested,!immersiveSurface {
                        NativeControlMountProbe {id,view in
                            FocusElapsedPerspectiveNativeSmoke.shared.control(id:id,view:view,displayed:displayed,elapsed:elapsed) {
                                selectElapsedPerspective(displayed,wasElapsed:elapsed)
                            }
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
        } else {
            clock(seconds:session.displaySeconds(at:now),progress:progress)
        }
    }

    private func clock(seconds:Int,progress:Double,showsElapsed:Bool=false) -> some View {
        let time=Self.label(seconds)
        let orbit=effectiveStyle == .orbit
        let ringSize=min(tight ? 106:202,max(82,clockSize*1.95))
        let requested=clockSize*scale
        let fontSize=max(28,orbit ? min(requested,ringSize*0.40):requested)
        return ZStack {
            if orbit {
                FocusDial(progress:progress,accent:accent,active:session.isRunning,elaborate:dialMotion)
                    .frame(width:ringSize,height:ringSize)
                    .accessibilityHidden(true)
            }
            Text(time)
                .font(JourneyClockStyle.font(size:fontSize,compact:tight || orbit))
                .monospacedDigit()
                // Keep all digits visible together, including when the
                // enclosing journey animates. Never roll individual glyphs.
                .contentTransition(.identity)
                .transaction { transaction in
                    transaction.animation=nil
                    transaction.disablesAnimations=true
                }
                // Numeric time must remain on one line even at the largest
                // accessibility size or after a stopwatch passes an hour.
                .lineLimit(1).minimumScaleFactor(dynamicType.isAccessibilitySize ? 0.22:(orbit ? 0.32:0.43))
                #if DEBUG && targetEnvironment(simulator)
                .modifier(WindowGlanceFrameProbe(area:.snowClock,
                    enabled:immersiveSurface && ProcessInfo.processInfo.arguments.contains("--preview-snow-train-window"),
                    value:"\(fontSize)",seconds:seconds))
                #endif
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if stopoverLounge,immersiveSurface,StopoverLoungeNativeSmoke.requested {
                        NativeControlMountProbe(minimum:1) {id,view in
                            StopoverLoungeNativeSmoke.shared.observe(.clock,id:id,view:view,session:session,seconds:seconds)
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                .background {
                    if !showsElapsed,FocusClockFrameSmoke.requested,!immersiveSurface,readoutVisible,
                       contextVisible,!quiet,phase == .active {
                        NativeControlMountProbe(minimum:1) {id,view in
                            FocusClockFrameSmoke.shared.observe(id:id,view:view,session:session,
                                                               seconds:seconds,label:time)
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                .background {
                    if !showsElapsed,FocusCountdownExtensionNativeSmoke.requested,immersiveSurface,readoutVisible,contextVisible,!quiet {
                        NativeControlMountProbe(minimum:1) {id,view in
                            FocusCountdownExtensionNativeSmoke.shared.clock(id:id,view:view,session:session,seconds:seconds,text:time)
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if FocusElapsedPerspectiveNativeSmoke.requested,showsElapsed,!immersiveSurface {
                        NativeControlMountProbe(minimum:1) {id,view in
                            FocusElapsedPerspectiveNativeSmoke.shared.readout(id:id,view:view,session:session,seconds:seconds,text:time)
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
                .frame(maxWidth:orbit ? ringSize*0.75:.infinity)
                .landscapeEvidence(.clock)
                .accessibilityLabel(showsElapsed ? "本段已专注时间":(session.mode == .stopwatch ? "已计时":(session.isStudyPhase ? "专注剩余时间":"休息剩余时间")))
                 .accessibilityValue(TimerAccessibilityText.duration(seconds:seconds))
        }
        .frame(maxWidth:.infinity,minHeight:orbit ? ringSize:max(40,clockSize*0.88))
        .overlay {
            let halo=min(210,max(100,clockSize*1.8))
            CompletionHalo(token:pulseID,occurredAt:pulseAt,accent:accent,enabled:elaborate)
                .frame(width:halo,height:halo)
        }
    }

    static func label(_ seconds:Int) -> String {
        JourneyClockLabel.format(seconds:seconds)
    }
}

#if DEBUG && targetEnvironment(simulator)
/// Real paused-stopwatch preparation controls. The old ticket case is
/// already archived; no hidden dashboard or synthetic screen is accepted.
@MainActor final class StopwatchNextNativeSmoke {
    static let shared=StopwatchNextNativeSmoke()
    static var requested:Bool {
        UIDevice.current.userInterfaceIdiom == .phone && ProcessInfo.processInfo.arguments.contains("--ticket-token")
    }
    enum Part:Hashable {case ask,cancel,confirm,warning,primary}
    private struct Entry {
        weak var view:UIView?
        let intent:FocusStopwatchNextJourneyIntent?
        let revision:UUID?
        let preview:UUID?
        let text:String?
        let primary:FocusPrimaryControlIntent?
        let action:@MainActor ()->Bool
    }
    private var entries:[Part:[UUID:Entry]]=[:]
    private var offerContext="no actual paused stopwatch offer observation"
    func observeOffer(_ detail:String) {offerContext=detail}
    func observe(_ part:Part,id:UUID,view:UIView?,intent:FocusStopwatchNextJourneyIntent?=nil,
                 revision:UUID?=nil,preview:UUID?=nil,text:String?=nil,primary:FocusPrimaryControlIntent?=nil,
                 action:@escaping @MainActor ()->Bool) {
        if let view {entries[part,default:[:]][id]=Entry(view:view,intent:intent,revision:revision,preview:preview,
            text:text,primary:primary,action:action)}
        else {entries[part]?[id]=nil}
    }
    struct Mount {
        let id:UUID
        let preview:UUID?
        let text:String?
        let frame:CGRect
        let action:@MainActor ()->Bool
    }
    func mount(_ part:Part,window:UIWindow,cover:UIViewController,intent:FocusStopwatchNextJourneyIntent?=nil,
               revision:UUID?=nil,primary:FocusPrimaryControlIntent?=nil,reveal:Bool=false)->Mount? {
        guard window.isKeyWindow,!window.isHidden,window.windowScene?.activationState == .foregroundActive,
              window.rootViewController?.presentedViewController===cover,cover.presentedViewController==nil,
              !cover.isBeingPresented,!cover.isBeingDismissed,let root=cover.viewIfLoaded else {return nil}
        let owned=(entries[part] ?? [:]).filter{_,entry in
            guard let view=entry.view else {return false}
            return view.window===window && view.isDescendant(of:root)
        }
        guard owned.count==1,let item=owned.first,item.value.intent==intent,item.value.revision==revision,
              item.value.primary==primary,let view=item.value.view else {return nil}
        if part != .warning {
            if reveal,!NativeSmokeScrollVisibility.reveal(view) {return nil}
            guard NativeSmokeScrollVisibility.visible(view) else {return nil}
        } else {
            let actual=view.convert(view.bounds,to:window)
            guard actual.width>=150,actual.height>=30,!view.isHidden,view.alpha>0.01,
                  window.bounds.contains(actual) else {return nil}
            var parent=view.superview
            while let item=parent {
                guard !item.isHidden,item.alpha>0.01 else {return nil}
                if item.clipsToBounds,!item.convert(item.bounds,to:window).contains(actual) {return nil}
                parent=item.superview
            }
        }
        return Mount(id:item.key,preview:item.value.preview,text:item.value.text,
                     frame:view.convert(view.bounds,to:window),action:item.value.action)
    }
    var previewAbsent:Bool {
        [.cancel,.confirm,.warning].allSatisfy {entries[$0]?.isEmpty != false}
    }
    var diagnostic:String {
        let mounts=[Part.ask,.cancel,.confirm,.warning,.primary].map{part in
            "\(part):\(entries[part]?.count ?? 0) "+NativeSmokeScrollVisibility.describe(entries[part]?.values.first?.view)
        }.joined(separator:"; ")
        return offerContext+"; "+mounts
    }
}

/// Only the actual existing visible immersive primary button supplies
/// this intent, never the dashboard underneath the full-screen cover.
@MainActor final class PauseCabinPrimarySmoke {
    static let shared=PauseCabinPrimarySmoke()
    static var requested:Bool {ProcessInfo.processInfo.arguments.contains("--preview-pause-cabin")}
    private struct Mount {
        weak var view:UIView?
        let intent:FocusPrimaryControlIntent
        let invoke:@MainActor ()->Bool
    }
    private var mounts:[UUID:Mount]=[:]
    func observe(id:UUID,view:UIView?,intent:FocusPrimaryControlIntent,invoke:@escaping @MainActor ()->Bool) {
        if let view {mounts[id]=Mount(view:view,intent:intent,invoke:invoke)} else {mounts[id]=nil}
    }
    func action(_ intent:FocusPrimaryControlIntent)->(@MainActor ()->Bool)? {
        guard mounts.count==1,let item=mounts.values.first,item.intent==intent,let view=item.view,
              view.window?.isKeyWindow==true else {return nil}
        if ProcessInfo.processInfo.arguments.contains("--preview-snow-train-window"),
           !NativeSmokeScrollVisibility.reveal(view) {return nil}
        guard NativeSmokeScrollVisibility.visible(view) else {return nil}
        return item.invoke
    }
    func visibleRect(_ intent:FocusPrimaryControlIntent,window:UIWindow)->CGRect? {
        guard mounts.count==1,let item=mounts.values.first,item.intent==intent,let view=item.view,
              view.window===window,NativeSmokeScrollVisibility.visible(view) else {return nil}
        return view.convert(view.bounds,to:window)
    }
}
#endif

private struct StopwatchNextOffer:Equatable {
    let intent:FocusStopwatchNextJourneyIntent
    let revision:UUID
}
private struct StopwatchNextPreview:Equatable {
    let offer:StopwatchNextOffer
    let id=UUID()
}
private struct FocusStationSwapOffer:Equatable {
    let intent:FocusUpcomingStationSwapIntent
    let revision:UUID
}
private struct FocusStationSwapPreview:Equatable {
    let offer:FocusStationSwapOffer
    let identity=UUID()
}

/// These callbacks go back to the same StudyStore from either workspace.
struct WindowlineFocusActions:View {
    let session:FocusSession
    let accent:Color
    let elaborate:Bool
    let onPrimary:(FocusPrimaryControlIntent)->Bool
    let onReset:(FocusResetIntent,Bool)->Bool
    let onSkipRest:(FocusRestSkipIntent)->Bool
    let onAdvanceStop:(FocusStopoverAdvanceIntent,Bool)->Bool
    let onAdjustUpcomingStudy:(FocusNextStudyAdjustmentIntent,Int)->Bool
    let onEditContinuation:(FocusSession)->Void
    var onContinuationMounted:((FocusSession)->Void)?=nil
    var previewUpcomingStudyMount=false
    var resetPreviewDeadline:Date?=nil
    var onExtendCountdown:(@MainActor (FocusCountdownExtensionIntent,Int)->Bool)?=nil
    var previewPauseCabinMount=false
    var onAdjustUpcomingStop:(@MainActor (FocusNextStopAdjustmentIntent,Int)->Bool)?=nil
    var upcomingSwapRevision:UUID?=nil
    var onSwapUpcomingStations:(@MainActor (FocusUpcomingStationSwapIntent,UUID)->Bool)?=nil
    var stopwatchNextRevision:UUID?=nil
    var onPrepareStopwatchNext:(@MainActor (FocusStopwatchNextJourneyIntent,UUID)->Bool)?=nil
    var pausedAdjustmentContext:FocusPausedCountdownContext?=nil
    var onAdjustPausedCountdown:(@MainActor (FocusPausedCountdownOffer,Int)->Bool)?=nil
    @Environment(\.dynamicTypeSize) private var dynamicType
    @State private var pendingReset:FocusResetIntent?
    @State private var resetRejected=false
    @State private var pendingEarlyStop:FocusStopoverAdvanceIntent?
    @State private var earlyStopRejected=false
    @State private var upcomingStudyRejected=false
    @State private var pendingStationSwap:FocusStationSwapPreview?
    @State private var pendingStopwatchNext:StopwatchNextPreview?
    #if DEBUG
    @State private var didPreviewResetProtection=false
    #endif

    var body:some View {
        VStack(spacing:4) {
            GlassEffectContainer(spacing:10) {
                // Large text must not compete with two fixed-size icon buttons.
                if dynamicType.isAccessibilitySize {
                    VStack(spacing:8) {
                        primaryAction
                        HStack(spacing:10) {secondaryActions}
                    }.frame(maxWidth:380).frame(maxWidth:.infinity)
                } else {
                    HStack(spacing:10) {
                        primaryAction
                        secondaryActions
                    }.frame(maxWidth:380).frame(maxWidth:.infinity)
                }
            }
            if session.canEditContinuationCue {
                continuationAction
            }
            if let request=FocusNextStudyAdjustmentIntent(session:session) {
                upcomingStudyMenu(request)
            } else if let request=FocusNextStopAdjustmentIntent(session:session),let onAdjustUpcomingStop {
                upcomingStopMenu(request,apply:onAdjustUpcomingStop)
            }
            upcomingStationSwapControls
            stopwatchNextControl
            if upcomingStudyRejected {
                Text("当前旅途已变化，未调整下一站。").font(.caption2)
                    .foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            if resetRejected {
                Text("当前旅途已变化，未重置。")
                    .font(.caption2).foregroundStyle(.white.opacity(0.86))
                    .multilineTextAlignment(.center)
                    .accessibilityLabel("当前旅途已变化，重置未执行")
            }
            if earlyStopRejected {
                Text("停靠已变化，未提前续程。")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .onChange(of:session) { _, current in
            if let request=pendingEarlyStop,!request.permits(current:current,confirmed:true,at:.now) {
                // The same real stop no longer exists. In particular, a
                // natural cutoff removes its old native confirmation before
                // a later station can display it.
                pendingEarlyStop=nil
                earlyStopRejected=true
            }
        }
        .onChange(of:stationSwapOffer) {_,current in
            if let pendingStationSwap,pendingStationSwap.offer != current {self.pendingStationSwap=nil}
        }
        .onChange(of:stopwatchNextOffer) {_,offer in
            if pendingStopwatchNext?.offer != offer {pendingStopwatchNext=nil}
        }
        .onDisappear {pendingEarlyStop=nil;pendingStationSwap=nil;pendingStopwatchNext=nil}
        #if DEBUG && targetEnvironment(simulator)
        .onChange(of:stopwatchOfferDiagnostic,initial:true) {_,detail in
            if !detail.isEmpty {StopwatchNextNativeSmoke.shared.observeOffer(detail)}
        }
        #endif
        #if DEBUG
        .onChange(of:resetPreviewDeadline,initial:true) { _, deadline in
            if let deadline,deadline == session.deadline,session.isRunning,!didPreviewResetProtection,
               ProcessInfo.processInfo.arguments.contains("--preview-reset-protection") {
                didPreviewResetProtection=true
                requestReset()
                verifyResetDialog()
            }
        }
        #endif
    }

    private func upcomingStopMenu(_ request:FocusNextStopAdjustmentIntent,
                                  apply:@escaping @MainActor (FocusNextStopAdjustmentIntent,Int)->Bool)->some View {
        Menu {
            Section("仅本程停靠 · 当前 \(request.minutes) 分钟") {
                ForEach(request.choices,id:\.self) {minutes in
                    Button("\(minutes) 分钟停靠 · 本程计划 \(request.totalMinutes-request.minutes+minutes) 分钟") {
                        upcomingStudyRejected = !apply(request,minutes)
                    }
                }
            }
        } label: {
            Label("中途停靠 \(request.minutes) 分钟 · 调整",systemImage:"clock.arrow.circlepath")
                .font(.caption.weight(.medium)).frame(minWidth:44,minHeight:44).contentShape(Rectangle())
        }.tint(accent).frame(minWidth:44,minHeight:44)
            .accessibilityHint("只修改本程唯一尚未开始的停靠，不改变学习时长、不自动开始")
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if previewUpcomingStudyMount,ProcessInfo.processInfo.arguments.contains("--stopover-token") {
                    NativeScrollableControlProbe {id,view in
                        UpcomingStopMenuEvidence.shared.observe(id:id,request:request,view:view) {minutes in
                            let accepted=apply(request,minutes)
                            upcomingStudyRejected = !accepted
                            return accepted
                        }
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
    }

    private var stopwatchNextOffer:StopwatchNextOffer? {
        guard onPrepareStopwatchNext != nil,let revision=stopwatchNextRevision,
              let intent=FocusStopwatchNextJourneyIntent(session:session) else {return nil}
        return StopwatchNextOffer(intent:intent,revision:revision)
    }
    @discardableResult private func showStopwatchNext(_ offer:StopwatchNextOffer)->Bool {
        guard stopwatchNextOffer==offer,pendingStopwatchNext==nil else {return false}
        pendingStopwatchNext=StopwatchNextPreview(offer:offer);return true
    }
    @discardableResult private func cancelStopwatchNext(_ preview:StopwatchNextPreview)->Bool {
        guard pendingStopwatchNext==preview else {return false}
        pendingStopwatchNext=nil;return true
    }
    @discardableResult private func confirmStopwatchNext(_ preview:StopwatchNextPreview)->Bool {
        guard pendingStopwatchNext==preview,stopwatchNextOffer==preview.offer,
              let apply=onPrepareStopwatchNext else {return false}
        let accepted=apply(preview.offer.intent,preview.offer.revision)
        pendingStopwatchNext=nil
        return accepted
    }
    @ViewBuilder private var stopwatchNextControl:some View {
        if let offer=stopwatchNextOffer {
            if let preview=pendingStopwatchNext,preview.offer==offer {
                VStack(alignment:.leading,spacing:6) {
                    Text("下一程准备 · \(offer.intent.minutes) 分钟").font(.subheadline.weight(.semibold))
                        .foregroundStyle(accent)
                    Text(offer.intent.confirmationText).font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal:false,vertical:true)
                        #if DEBUG && targetEnvironment(simulator)
                        .background {
                            if StopwatchNextNativeSmoke.requested,previewPauseCabinMount {
                                NativeControlMountProbe(minimum:15) {id,view in
                                    StopwatchNextNativeSmoke.shared.observe(.warning,id:id,view:view,intent:offer.intent,
                                        revision:offer.revision,preview:preview.id,text:offer.intent.confirmationText,action:{false})
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        #endif
                    let layout=dynamicType.isAccessibilitySize ? AnyLayout(VStackLayout(spacing:4)):AnyLayout(HStackLayout(spacing:8))
                    layout {
                        Button("保留正计时") {_=cancelStopwatchNext(preview)}
                            .frame(minWidth:44,minHeight:44)
                            #if DEBUG && targetEnvironment(simulator)
                            .background {stopwatchNextProbe(.cancel,offer:offer,preview:preview.id) {cancelStopwatchNext(preview)}}
                            #endif
                        Button("结束并准备") {_=confirmStopwatchNext(preview)}
                            .frame(minWidth:44,minHeight:44).buttonStyle(.glass)
                            #if DEBUG && targetEnvironment(simulator)
                            .background {stopwatchNextProbe(.confirm,offer:offer,preview:preview.id) {confirmStopwatchNext(preview)}}
                            #endif
                    }
                }.padding(8).frame(maxWidth:380,alignment:.leading)
            } else {
                Button {_=showStopwatchNext(offer)} label: {
                    Label("按本段时长准备下一程",systemImage:"ticket")
                        .font(.caption.weight(.medium)).frame(minWidth:44,minHeight:44)
                }.tint(accent).accessibilityHint("结束已暂停的正计时前，先确认下一程时长；不自动出发")
                #if DEBUG && targetEnvironment(simulator)
                .background {stopwatchNextProbe(.ask,offer:offer) {showStopwatchNext(offer)}}
                #endif
            }
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    private var stopwatchOfferDiagnostic:String {
        guard StopwatchNextNativeSmoke.requested,previewPauseCabinMount,session.mode == .stopwatch,!session.isRunning else {return ""}
        return "actual paused offer=\(stopwatchNextOffer != nil) intent=\(FocusStopwatchNextJourneyIntent(session:session) != nil) action=\(onPrepareStopwatchNext != nil) revision=\(stopwatchNextRevision != nil) preview=\(pendingStopwatchNext != nil)"
    }
    @ViewBuilder private func stopwatchNextProbe(_ part:StopwatchNextNativeSmoke.Part,offer:StopwatchNextOffer,
              preview:UUID?=nil,action:@escaping @MainActor ()->Bool)->some View {
        if StopwatchNextNativeSmoke.requested,previewPauseCabinMount {
            // Attached raw diagnostics only; the existing actual viewport,
            // owner, exact intent and full 44pt visibility still gate action.
            NativeScrollableControlProbe(minimum:1) {id,view in
                StopwatchNextNativeSmoke.shared.observe(part,id:id,view:view,intent:offer.intent,
                    revision:offer.revision,preview:preview,action:action)
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
    }
    #endif

    private var stationSwapOffer:FocusStationSwapOffer? {
        guard onSwapUpcomingStations != nil,let revision=upcomingSwapRevision,
              let intent=FocusUpcomingStationSwapIntent(session:session) else {return nil}
        return FocusStationSwapOffer(intent:intent,revision:revision)
    }
    @discardableResult private func requestStationSwap(_ offer:FocusStationSwapOffer)->Bool {
        guard stationSwapOffer==offer,pendingStationSwap==nil else {return false}
        pendingStationSwap=FocusStationSwapPreview(offer:offer)
        return true
    }
    @discardableResult private func cancelStationSwap(_ shown:FocusStationSwapPreview)->Bool {
        guard pendingStationSwap==shown else {return false}
        pendingStationSwap=nil
        return true
    }
    @discardableResult private func confirmStationSwap(_ shown:FocusStationSwapPreview)->Bool {
        guard stationSwapOffer==shown.offer,pendingStationSwap==shown,
              let apply=onSwapUpcomingStations else {return false}
        let accepted=apply(shown.offer.intent,shown.offer.revision)
        pendingStationSwap=nil
        upcomingStudyRejected = !accepted
        return accepted
    }
    @ViewBuilder private var upcomingStationSwapControls:some View {
        if let offer=stationSwapOffer {
            if let shown=pendingStationSwap,shown.offer==offer {
                VStack(alignment:.leading,spacing:4) {
                    Text("调整后的两站").font(.caption.weight(.semibold))
                    Text("第2站 · "+offer.intent.laterName+" · "+String(offer.intent.laterMinutes)+"分钟")
                    Text("第3站 · "+offer.intent.nextName+" · "+String(offer.intent.nextMinutes)+"分钟")
                    Text("本次停靠与已完成的学习不变。").foregroundStyle(.secondary)
                    let confirmationLayout=dynamicType.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment:.leading,spacing:4)):AnyLayout(HStackLayout(spacing:8))
                    confirmationLayout {
                        Button("保持原顺序") {_=cancelStationSwap(shown)}
                            .frame(minWidth:44,minHeight:44)
                            #if DEBUG && targetEnvironment(simulator)
                            .background {stationSwapNativeControl(.cancel,offer:offer,preview:shown.identity) {cancelStationSwap(shown)}}
                            #endif
                        Button("确认调换") {_=confirmStationSwap(shown)}
                            .frame(minWidth:44,minHeight:44).buttonStyle(.glass)
                            #if DEBUG && targetEnvironment(simulator)
                            .background {stationSwapNativeControl(.confirm,offer:offer,preview:shown.identity) {confirmStationSwap(shown)}}
                            #endif
                    }
                }.font(.caption).multilineTextAlignment(.leading)
                    .fixedSize(horizontal:false,vertical:true).padding(8)
                    #if DEBUG && targetEnvironment(simulator)
                    .background {stationSwapNativeControl(.preview,offer:offer,preview:shown.identity) {false}}
                    #endif
            } else {
                Button {_=requestStationSwap(offer)} label: {
                    Label("调换后两站",systemImage:"arrow.up.arrow.down")
                        .font(.caption.weight(.medium)).frame(minWidth:44,minHeight:44).contentShape(Rectangle())
                }.tint(accent).accessibilityHint("先查看调整后的两个未开始站，再明确确认；本次停靠不变")
                    #if DEBUG && targetEnvironment(simulator)
                    .background {stationSwapNativeControl(.ask,offer:offer) {requestStationSwap(offer)}}
                    #endif
            }
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    @ViewBuilder private func stationSwapNativeControl(_ part:UpcomingStationSwapEvidence.Part,offer:FocusStationSwapOffer,
                                                       preview:UUID?=nil,action:@escaping @MainActor ()->Bool)->some View {
        if previewUpcomingStudyMount,ProcessInfo.processInfo.arguments.contains("--stopover-token") {
            NativeScrollableControlProbe {id,view in
                UpcomingStationSwapEvidence.shared.observe(part,id:id,view:view,intent:offer.intent,
                    revision:offer.revision,preview:preview,action:action)
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
    }
    #endif

    private func upcomingStudyMenu(_ request:FocusNextStudyAdjustmentIntent)->some View {
        Menu {
            Section("第\(request.station)站 · 当前\(request.minutes)分钟") {
                ForEach(request.choices,id:\.self) {minutes in
                    Button("改为 \(minutes) 分钟") {
                        _=applyUpcomingStudy(request,minutes:minutes)
                    }
                }
            }
        } label: {
            Label("调整下一站时长",systemImage:"clock.arrow.circlepath")
                .font(.caption.weight(.medium)).frame(minWidth:44,minHeight:44).contentShape(Rectangle())
        }.tint(accent).frame(minWidth:44,minHeight:44)
            .accessibilityValue("第\(request.station)站，\(request.minutes)分钟")
            .accessibilityHint("仅改变当前旅途未开始的下一站计划时间；保留所有实际记录，不结束停靠、不启动计时")
            #if DEBUG && targetEnvironment(simulator)
            .background {stopoverControlEvidence(.adjust)}
            .background {
                if previewUpcomingStudyMount,ProcessInfo.processInfo.arguments.contains("--stopover-token") {
                    NativeControlMountProbe {id,view in
                        UpcomingStudyMenuEvidence.shared.observe(id:id,request:request,mounted:view != nil) {minutes in
                            applyUpcomingStudy(request,minutes:minutes)
                        }
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
    }

    private func applyUpcomingStudy(_ request:FocusNextStudyAdjustmentIntent,minutes:Int)->Bool {
        let accepted=onAdjustUpcomingStudy(request,minutes)
        upcomingStudyRejected = !accepted
        return accepted
    }

    private var continuationAction:some View {
        Button {onEditContinuation(session)} label: {
            HStack(spacing:6) {
                Image(systemName:session.continuationCue == nil ? "bookmark":"bookmark.fill")
                    .foregroundStyle(accent)
                Text(session.continuationCue.map {"下一步："+$0} ?? "留个停靠书签")
                    .foregroundStyle(session.continuationCue == nil ? .white.opacity(0.73):.white)
                    .lineLimit(dynamicType.isAccessibilitySize ? nil:1)
                    .multilineTextAlignment(.center)
            }.font(.caption.weight(.medium))
                .frame(maxWidth:340,minHeight:44)
                .contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityLabel("停靠书签")
            .accessibilityValue(session.continuationCue ?? "未填写")
            .accessibilityHint("编辑下一步，仅本次停靠使用；继续后清除")
            #if DEBUG
            .onChange(of:session.continuationCue,initial:true) { _, cue in
                if cue != nil {onContinuationMounted?(session)}
            }
            #endif
    }

    @discardableResult private func applyDisplayedPrimary(_ displayed:FocusPrimaryControlIntent)->Bool {
        resetRejected=false
        return onPrimary(displayed)
    }

    private var primaryAction:some View {
        let displayed=FocusPrimaryControlIntent(session:session)
        return Button {_=applyDisplayedPrimary(displayed)} label: {
            FocusMomentLabel(title:displayed.action.title,symbol:displayed.action.symbol,elaborate:elaborate)
                .font(.headline).lineLimit(dynamicType.isAccessibilitySize ? nil:1)
                .minimumScaleFactor(dynamicType.isAccessibilitySize ? 1:0.72)
                .multilineTextAlignment(.center)
                .frame(maxWidth:.infinity,minHeight:50)
        }.buttonStyle(.glassProminent)
            .tint(FocusJourneyMomentStyle.tint(FocusJourney(session:session,intention:nil,taskTitle:nil,at:.now).signal,accent:accent))
            .foregroundStyle(.black)
            .landscapeEvidence(.primary)
            #if DEBUG && targetEnvironment(simulator)
            .background {stopoverControlEvidence(.primary)}
            .background {
                if StopwatchNextNativeSmoke.requested,previewPauseCabinMount {
                    NativeScrollableControlProbe {id,view in
                        StopwatchNextNativeSmoke.shared.observe(.primary,id:id,view:view,primary:displayed,
                            action:{applyDisplayedPrimary(displayed)})
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
                if StudyDeskPerspectiveNativeSmoke.requested,previewPauseCabinMount,displayed.action == .pause {
                    NativeControlMountProbe {id,view in
                        StudyDeskPerspectiveNativeSmoke.shared.observe(.pause,id:id,view:view,intent:displayed,
                            action:{applyDisplayedPrimary(displayed)})
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .background {
                if previewPauseCabinMount,PausedStudyRestNativeSmoke.requested,displayed.action == .pause,
                   session.mode == .countdown,session.activeRoute==nil {
                    NativeScrollableControlProbe {id,view in
                        PausedStudyRestNativeSmoke.shared.observe(id:id,view:view,part:.pause) {
                            applyDisplayedPrimary(displayed)
                        }
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .background {
                if previewPauseCabinMount,ProcessInfo.processInfo.arguments.contains("--preview-snow-train-window") {
                    NativeScrollableControlProbe {id,view in
                        PauseCabinPrimarySmoke.shared.observe(id:id,view:view,intent:displayed) {
                            applyDisplayedPrimary(displayed)
                        }
                    }.allowsHitTesting(false).accessibilityHidden(true)
                } else if previewPauseCabinMount,PauseCabinPrimarySmoke.requested {
                    NativeControlMountProbe {id,view in
                        PauseCabinPrimarySmoke.shared.observe(id:id,view:view,intent:displayed) {
                            applyDisplayedPrimary(displayed)
                        }
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
            #if DEBUG
            .onChange(of:displayed,initial:true) {_,actual in
                if ProcessInfo.processInfo.arguments.contains("--completion-task-token") {
                    CompletionPrimaryControlEvidence.shared.mounted(actual)
                }
            }
            #endif
    }

    @ViewBuilder private var secondaryActions:some View {
        Button(action:requestReset) {
            Image(systemName:"arrow.counterclockwise").frame(width:46,height:46)
        }.buttonStyle(.glass)
            .accessibilityLabel(session.activeRoute != nil ? "结束当前旅途":"重置")
            .accessibilityHint(FocusResetIntent(session:session).requiresConfirmation ? "需要确认，取消可保留当前进度":"重置当前空闲计时")
            #if DEBUG && targetEnvironment(simulator)
            .background {stopoverControlEvidence(.reset)}
            #endif
            .confirmationDialog(pendingReset?.title ?? "重置本段计时？",isPresented:Binding(
                get:{pendingReset != nil},set:{if !$0 {pendingReset=nil}}),titleVisibility:.visible,presenting:pendingReset) { request in
                    Button(request.actionTitle,role:.destructive) {applyReset(request,confirmed:true)}
                    Button("取消",role:.cancel) {pendingReset=nil}
            } message: { request in Text(request.message) }
        if let onExtendCountdown,let intent=FocusCountdownExtensionIntent(session:session,at:.now) {
            FocusCountdownExtensionControl(session:session,intent:intent,onExtend:onExtendCountdown)
        } else if let context=pausedAdjustmentContext,let onAdjustPausedCountdown,
                  let intent=FocusPausedCountdownAdjustmentIntent(session:session,at:.now) {
            FocusPausedCountdownAdjustmentControl(session:session,
                offer:FocusPausedCountdownOffer(intent:intent,context:context),onAdjust:onAdjustPausedCountdown,
                nativeEvidence:previewPauseCabinMount)
        }
        if let displayed=FocusRestSkipIntent(session:session) {
            Button {resetRejected=false;_ = onSkipRest(displayed)} label: {
                Image(systemName:"forward.end.fill").frame(width:44,height:44)
            }.buttonStyle(.glass).accessibilityLabel("跳过休息")
        } else if FocusStopoverAdvanceIntent(session:session) != nil {
            Button {
                earlyStopRejected=false
                pendingEarlyStop=FocusStopoverAdvanceIntent(session:session)
            } label: {
                Image(systemName:"forward.end.fill").frame(width:44,height:44)
            }.buttonStyle(.glass)
                .accessibilityLabel("提前结束停靠")
                .accessibilityHint("需要确认，开始下一实际学习站；停靠时间不计学习。")
                #if DEBUG && targetEnvironment(simulator)
                .background {stopoverControlEvidence(.advance)}
                #endif
                .confirmationDialog("提前结束停靠？",isPresented:Binding(
                    get:{pendingEarlyStop?.permits(current:session,confirmed:true,at:.now) == true},
                    set:{if !$0 {pendingEarlyStop=nil}}),
                    titleVisibility:.visible,presenting:pendingEarlyStop) {request in
                        Button("提前离站，开始下一站") {applyEarlyStop(request,confirmed:true)}
                        Button("取消",role:.cancel) {pendingEarlyStop=nil}
                } message: { _ in
                    Text("立即开始下一段专注。未使用的停靠时间不会算作已完成的休息或学习，之前实际学习记录不变。")
                }
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    // Both the Dashboard underneath and adaptive dock
                    // candidates can construct this SwiftUI button. Only
                    // the actual foreground immersive native instance may
                    // request the existing confirmation dialog, exactly once.
                    if previewUpcomingStudyMount,ProcessInfo.processInfo.arguments.contains("--stopover-token"),
                       session.activeRoute?.plan.stopMinutes == 3,
                       let request=FocusStopoverAdvanceIntent(session:session) {
                        NativeControlMountProbe {_,view in
                            guard let view else {return}
                            Task { @MainActor in
                                guard let window=view.window,
                                      window.windowScene?.activationState == .foregroundActive,
                                      let root=window.rootViewController,let cover=root.presentedViewController,
                                      let content=cover.viewIfLoaded,content.window===window,
                                      view.isDescendant(of:content),cover.presentedViewController==nil,
                                      !cover.isBeingDismissed,
                                      request.permits(current:session,confirmed:true,at:.now),
                                      EarlyStopoverConfirmationSmoke.shared.claim(),
                                      let bridge=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-") else {return}
                                Logger(subsystem:"com.focushaven.study",category:"MultiRouteSmoke")
                                    .notice("actual early stopover secondary action mounted")
                                guard bridge.publish("route-early-action") else {return}
                                pendingEarlyStop=request
                                verifyEarlyStopDialog(request,root:root,cover:cover,window:window,bridge:bridge)
                            }
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    @ViewBuilder private func stopoverControlEvidence(_ part:StopoverLoungeNativeSmoke.Part)->some View {
        if previewUpcomingStudyMount,StopoverLoungeNativeSmoke.requested,
           session.activeRoute?.current?.isStop==true {
            NativeControlMountProbe {id,view in
                StopoverLoungeNativeSmoke.shared.observe(part,id:id,view:view,session:session)
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
    }
    #endif

    private func requestReset() {
        resetRejected=false
        let request=FocusResetIntent(session:session)
        if request.requiresConfirmation {pendingReset=request}
        else {applyReset(request,confirmed:false)}
    }

    private func applyReset(_ request:FocusResetIntent,confirmed:Bool) {
        pendingReset=nil
        resetRejected = !onReset(request,confirmed)
    }

    private func applyEarlyStop(_ request:FocusStopoverAdvanceIntent,confirmed:Bool) {
        pendingEarlyStop=nil
        earlyStopRejected = !onAdvanceStop(request,confirmed)
    }

    #if DEBUG
    #if targetEnvironment(simulator)
    private func verifyEarlyStopDialog(_ request:FocusStopoverAdvanceIntent,root:UIViewController,
                                       cover:UIViewController,window:UIWindow,bridge:PureControlsCaptureBridge) {
        let category="MultiRouteSmoke"
        let log=Logger(subsystem:"com.focushaven.study",category:category)
        Task { @MainActor in
            for _ in 0..<80 {
                guard !Task.isCancelled,pendingEarlyStop == request,
                      root.presentedViewController===cover,cover.viewIfLoaded?.window===window,
                      window.windowScene?.activationState == .foregroundActive else {return}
                // Require the real native dialog ABOVE the exact original
                // immersive owner, never the underlying Dashboard's dialog.
                var top=cover
                while let child=top.presentedViewController {top=child}
                if let alert=top as? UIAlertController,
                   alert.title == "提前结束停靠？",alert.viewIfLoaded?.window===window,
                   !alert.isBeingDismissed {
                    log.notice("actual early stopover native confirmation presented")
                    guard bridge.publish("route-early-confirmation"),!onAdvanceStop(request,false) else {
                        bridge.fail("unconfirmed early stop unexpectedly accepted or receipt missing",category:category);return
                    }
                    applyEarlyStop(request,confirmed:true)
                    guard await bridge.wait(seconds:20,condition:{
                        root.presentedViewController===cover && cover.viewIfLoaded?.window===window &&
                            !cover.isBeingDismissed && cover.presentedViewController==nil &&
                            cover.transitionCoordinator==nil
                    }),bridge.publish("route-early-modal-restored") else {
                        bridge.fail("actual original immersive cover did not survive the one native confirmation",category:category);return
                    }
                    return
                }
                do {try await Task.sleep(for:.milliseconds(250))} catch {return}
            }
            bridge.fail("early stop native confirmation was not observed",category:category)
        }
    }
    #endif
    private func verifyResetDialog() {
        // Confirm an actual system presentation, not merely a changed binding.
        guard let request=pendingReset,request.requiresConfirmation,session.isRunning,
              request.permitsReset(current:session,confirmed:true),
              !request.permitsReset(current:session,confirmed:false) else {return}
        let log=Logger(subsystem:"com.focushaven.study",category:"ResetProtectionSmoke")
        Task { @MainActor in
            for _ in 0..<40 {
                guard !Task.isCancelled,pendingReset == request else {return}
                if let scene=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                    .first(where:{$0.activationState == .foregroundActive}),
                   let root=scene.windows.first(where:{$0.isKeyWindow})?.rootViewController,
                   let presented=root.presentedViewController,presented.viewIfLoaded?.window != nil {
                    log.notice("protected reset confirmation actually presented without confirming reset")
                    return
                }
                try? await Task.sleep(for:.milliseconds(250))
            }
            log.error("protected reset confirmation presentation was not observed")
        }
    }
    #endif


}

#if DEBUG && targetEnvironment(simulator)
/// Identify the actual presented editor by a view inside it, not an
/// assumed UIKit root -> fullscreen -> sheet controller hierarchy.
private final class ContinuationEditorMount {
    weak var view:UIView?
}
private struct ContinuationEditorAnchor:UIViewRepresentable {
    let mount:ContinuationEditorMount
    func makeUIView(context:Context)->UIView {
        let view=UIView(frame:.zero)
        view.isUserInteractionEnabled=false
        view.accessibilityElementsHidden=true
        mount.view=view
        return view
    }
    func updateUIView(_ view:UIView,context:Context) {mount.view=view}
}
#endif

/// A single optional note for the next real action, never an automatic
/// interruption prompt or another task list.
/// One draft lives in the stable surface's sheet, never in a reflowing
/// toolbar or duplicated focus dock.
struct FocusContinuationEditor:View {
    let request:FocusSession
    let onSave:(String?,FocusSession)->Bool
    private let onClose:(()->Void)?
    @State private var draft:String
    @State private var rejected=false
    @Environment(\.dismiss) private var dismiss
    #if DEBUG && targetEnvironment(simulator)
    @FocusState private var previewFocused:Bool
    @State private var previewEditorMount=ContinuationEditorMount()
    private var previewResizeVerified:(()->Void)?
    func previewResize(onVerified:@escaping ()->Void)->Self {
        var copy=self;copy.previewResizeVerified=onVerified;return copy
    }
    #endif

    init(request:FocusSession,onSave:@escaping (String?,FocusSession)->Bool,onClose:(()->Void)?=nil) {
        self.request=request;self.onSave=onSave;self.onClose=onClose
        _draft=State(initialValue:request.continuationCue ?? "")
    }

    var body:some View {
        NavigationStack {
            Form {
                Section("回来先做什么？") {
                    TextField("例如：继续第14题第二问",text:$draft,axis:.vertical)
                        .lineLimit(2...4)
                        .accessibilityLabel("本次停靠的下一步")
                        #if DEBUG && targetEnvironment(simulator)
                        .focused($previewFocused)
                        #endif
                    Text("\(draft.count)/\(FocusSession.continuationCueLimit) 字")
                        .font(.caption).foregroundStyle(draft.count>FocusSession.continuationCueLimit ? Color.red:Color.secondary)
                    Text("只保存在当前停靠，不新建计划；继续、换目标或结束后清除，不随学习备份导出。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if request.continuationCue != nil {
                    Button("清除书签",role:.destructive) {submit(nil)}
                        .disabled(rejected)
                }
                if rejected {
                    Text("当前旅途已变化，未保存。请关闭后再查看当前旅途。")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("停靠书签").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) {Button("取消") {closeEditor()}}
                ToolbarItem(placement:.confirmationAction) {
                    Button("保存") {submit(draft)}
                        .disabled(rejected || draft.count>FocusSession.continuationCueLimit || FocusSession.cleanedContinuationCue(draft) == nil)
                }
            }
        }
        #if DEBUG && targetEnvironment(simulator)
        .background {
            if previewResizeVerified != nil,
               ProcessInfo.processInfo.arguments.contains("--preview-continuation-resize") {
                ContinuationEditorAnchor(mount:previewEditorMount)
            }
        }
        .task {await verifyContinuationResize()}
        #endif
    }

    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func modalScene()->(UIWindowScene,UIWindow,UIViewController)? {
        guard let anchor=previewEditorMount.view,let window=anchor.window,
              let scene=window.windowScene,scene.activationState == .foregroundActive else {return nil}
        // Resolve the controller the window actually presents, not an
        // inner navigation/SwiftUI adaptation wrapper with its own mask.
        guard var top=window.rootViewController else {return nil}
        while let next=top.presentedViewController {top=next}
        guard top.presentingViewController != nil,
              top.modalPresentationStyle == .fullScreen,
              let view=top.viewIfLoaded,view.window === window,
              anchor.isDescendant(of:view) else {return nil}
        return (scene,window,top)
    }
    @MainActor private func focusedTextInput(_ view:UIView)->(any UITextInput)? {
        if view.isFirstResponder,let input=view as? any UITextInput {return input}
        for child in view.subviews {
            if let input=focusedTextInput(child) {return input}
        }
        return nil
    }
    @MainActor private func modalInput()->(any UITextInput)? {
        guard let top=modalScene()?.2,let view=top.viewIfLoaded else {return nil}
        return focusedTextInput(view)
    }
    @MainActor private func nativeText(_ input:any UITextInput)->String? {
        guard let range=input.textRange(from:input.beginningOfDocument,to:input.endOfDocument) else {return nil}
        return input.text(in:range)
    }
    @MainActor private func modalText()->String? {
        guard let input=modalInput() else {return nil}
        return nativeText(input)
    }
    @MainActor private func focusActualCue(expected:String)->Bool {
        if modalText()==expected {return true}
        guard let controller=modalScene()?.2,let root=controller.viewIfLoaded else {return false}
        var matches:[UIView]=[]
        func collect(_ view:UIView) {
            guard !view.isHidden,view.alpha>0,view.window != nil else {return}
            if view.canBecomeFirstResponder,view.isUserInteractionEnabled,
               let input=view as? any UITextInput,nativeText(input)==expected {
                matches.append(view)
            }
            for child in view.subviews {collect(child)}
        }
        collect(root)
        // A multiline SwiftUI field may be wrapped in UIKit. Focus the
        // unique real editable input only, never set its text or the draft.
        if matches.count==1 { _=matches[0].becomeFirstResponder() }
        return modalText()==expected
    }
    @MainActor private func actualOrientation(landscape:Bool)->Bool {
        guard let (scene,window,_)=modalScene() else {return false}
        let size=window.bounds.size
        let orientation=scene.effectiveGeometry.interfaceOrientation
        if landscape {return orientation.isLandscape && size.width>size.height}
        return orientation.isPortrait && size.height>size.width
    }
    @MainActor private func continuationKeyboardClear()->Bool {
        guard let top=modalScene()?.2,let view=top.viewIfLoaded,
              modalInput()==nil,top.transitionCoordinator==nil else {return false}
        // Resigning first responder precedes the actual keyboard animation.
        // Wait for the keyboard's real native layout guide at the bottom
        // before asking UIKit to rotate the same mounted presenter.
        let keyboard=view.keyboardLayoutGuide.layoutFrame
        return keyboard.isEmpty || keyboard.minY >= view.bounds.maxY-view.safeAreaInsets.bottom-1
    }
    @MainActor private func continuationGeometry(expected:String,originalController:UIViewController?)->String {
        let anchor=previewEditorMount.view
        let window=anchor?.window
        let scene=window?.windowScene
        var top=window?.rootViewController
        while let next=top?.presentedViewController {top=next}
        let topView=top?.viewIfLoaded
        let sameController=originalController.map {top === $0} ?? false
        let descendant:Bool
        if let anchor,let topView {descendant=anchor.isDescendant(of:topView)}
        else {descendant=false}
        let orientation=scene?.effectiveGeometry.interfaceOrientation.rawValue ?? -1
        let size=window?.bounds.size ?? .zero
        let topSize=topView?.bounds.size ?? .zero
        let mask=top?.supportedInterfaceOrientations.rawValue ?? 0
        let full=top?.modalPresentationStyle == .fullScreen
        let active=scene?.activationState == .foregroundActive
        let draftMatches=draft==expected
        let inputMatches=modalText()==expected
        let hasInput=modalInput() != nil
        let keyboard=topView?.keyboardLayoutGuide.layoutFrame ?? .zero
        let transition=top?.transitionCoordinator != nil
        // Never include the cue, edited text, private task, or screen address.
        return "orientation=\(orientation) window=\(size.width)x\(size.height) topView=\(topSize.width)x\(topSize.height) mask=\(mask) fullScreen=\(full) active=\(active) sameController=\(sameController) anchorInside=\(descendant) modalValid=\(modalScene() != nil) draftMatches=\(draftMatches) hasInput=\(hasInput) inputMatches=\(inputMatches) keyboardTop=\(keyboard.minY) keyboardHeight=\(keyboard.height) transition=\(transition)"
    }
    @MainActor private func requestOrientation(landscape:Bool,bridge:PureControlsCaptureBridge,
                                               expected:String,originalController:UIViewController) {
        let stage=landscape ? "landscape":"portrait-return"
        bridge.diagnostic(stage+"-request",continuationGeometry(expected:expected,originalController:originalController))
        guard let (scene,window,top)=modalScene() else {return}
        window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
        top.presentingViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
        top.setNeedsUpdateOfSupportedInterfaceOrientations()
        Logger(subsystem:"com.focushaven.study",category:"MultiRouteSmoke")
            .notice("actual continuation orientation request mask=\(top.supportedInterfaceOrientations.rawValue) fullScreen=\(top.modalPresentationStyle == .fullScreen)")
        scene.requestGeometryUpdate(.iOS(interfaceOrientations:landscape ? .landscape:.portrait)) {error in
            Logger(subsystem:"com.focushaven.study",category:"MultiRouteSmoke")
                .error("continuation modal real geometry request denied: \(error.localizedDescription,privacy:.public)")
            let failure=error as NSError
            let details="domain=\(failure.domain) code=\(failure.code)"
            Task { @MainActor in bridge.diagnostic(stage+"-denied",details) }
        }
    }
    @MainActor private func verifyContinuationResize() async {
        guard ProcessInfo.processInfo.arguments.contains("--preview-continuation-resize"),
              let onVerified=previewResizeVerified,
              let bridge=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-") else {return}
        let category="MultiRouteSmoke"
        let log=Logger(subsystem:"com.focushaven.study",category:category)
        // A recreated editor must never manufacture a fresh test draft after
        // the original was lost. The per-launch latch remains outside it.
        guard !bridge.received("continuation-started"),bridge.publish("continuation-started"),
              let original=request.continuationCue,draft==original,
              await bridge.wait(seconds:25,condition:{self.actualOrientation(landscape:false)}),
              let originalController=modalScene()?.2 else {
            bridge.fail("original native portrait editor missing or recreated",category:category);return
        }
        bridge.diagnostic("portrait-mounted",continuationGeometry(expected:original,originalController:originalController))
        previewFocused=true
        guard await bridge.wait(seconds:25,condition:{self.focusActualCue(expected:original)}),
              let input=modalInput(),nativeText(input)==original,
              let insertion=input.textRange(from:input.endOfDocument,to:input.endOfDocument) else {
            bridge.fail("actual native editor original text or input responder missing",category:category);return
        }
        bridge.diagnostic("portrait-input",continuationGeometry(expected:original,originalController:originalController))
        log.notice("actual continuation native text input focused in real sheet")
        #if targetEnvironment(simulator)
        _=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-")?.publish("route-editor-focused")
        #endif
        let suffix="，未保存草稿"
        let edited=original+suffix
        guard edited.count<=FocusSession.continuationCueLimit else {
            bridge.fail("fixture draft exceeds local cue limit",category:category);return
        }
        // Public UIKit insertion, not an assignment to the test's SwiftUI
        // state. Both actual field text and binding must receive the edit.
        input.selectedTextRange=insertion
        input.insertText(suffix)
        guard await bridge.wait(seconds:15,condition:{self.modalText()==edited && draft==edited}) else {
            bridge.fail("real native insertion did not update the original draft binding",category:category);return
        }
        bridge.diagnostic("portrait-edited",continuationGeometry(expected:edited,originalController:originalController))
        log.notice("actual continuation native text insertion matched draft binding")
        #if targetEnvironment(simulator)
        _=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-")?.publish("route-editor-inserted")
        #endif
        // Dismiss the real software keyboard before asking the scene to
        // rotate; keep the same actual presented editor and draft. Refocus
        // and verify the native field in the new orientation afterwards.
        previewFocused=false
        _=modalScene()?.1.endEditing(true)
        guard await bridge.wait(seconds:15,condition:{self.continuationKeyboardClear()}),
              draft==edited else {
            bridge.fail("actual keyboard did not dismiss with original draft intact",category:category);return
        }
        requestOrientation(landscape:true,bridge:bridge,expected:edited,originalController:originalController)
        let landscapeReady=await bridge.wait(seconds:30,condition:{
            self.actualOrientation(landscape:true) && self.modalScene()?.2 === originalController &&
                originalController.transitionCoordinator==nil
        })
        let landscapeDetails=continuationGeometry(expected:edited,originalController:originalController)
        bridge.diagnostic("landscape-result",landscapeDetails)
        guard landscapeReady,draft==edited else {
            bridge.fail("native landscape lost continuation modal or unsaved draft: "+landscapeDetails,category:category);return
        }
        // UIKit may move keyboard focus during adaptive presentation. If
        // needed, refocus the same preserved field; no fake keyboard pixels.
        if modalInput() == nil {
            previewFocused=false
            do {try await Task.sleep(for:.milliseconds(150))} catch {return}
            previewFocused=true
        }
        guard await bridge.wait(seconds:25,condition:{self.actualOrientation(landscape:true) && self.focusActualCue(expected:edited)}),
              draft==edited,bridge.publish("continuation-ready"),
              await bridge.wait(seconds:120,condition:{bridge.received("continuation-captured")}),
              actualOrientation(landscape:true),modalScene()?.2 === originalController,
              modalText()==edited,draft==edited else {
            bridge.fail("landscape native editor capture did not retain unsaved focused draft",category:category);return
        }
        bridge.diagnostic("landscape-focused",continuationGeometry(expected:edited,originalController:originalController))
        log.notice("actual continuation draft persisted in native landscape sheet")
        #if targetEnvironment(simulator)
        _=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-")?.publish("route-editor-landscape")
        #endif
        previewFocused=false
        _=modalScene()?.1.endEditing(true)
        guard await bridge.wait(seconds:15,condition:{self.continuationKeyboardClear()}),
              draft==edited else {
            bridge.fail("actual landscape keyboard did not dismiss with original draft intact",category:category);return
        }
        requestOrientation(landscape:false,bridge:bridge,expected:edited,originalController:originalController)
        let portraitReady=await bridge.wait(seconds:30,condition:{
            self.actualOrientation(landscape:false) && self.modalScene()?.2 === originalController &&
                originalController.transitionCoordinator==nil
        })
        let portraitDetails=continuationGeometry(expected:edited,originalController:originalController)
        bridge.diagnostic("portrait-return-result",portraitDetails)
        guard portraitReady,draft==edited else {
            bridge.fail("portrait return lost unsaved continuation draft: "+portraitDetails,category:category);return
        }
        previewFocused=true
        guard await bridge.wait(seconds:25,condition:{self.actualOrientation(landscape:false) && self.focusActualCue(expected:edited)}),
              modalScene()?.2 === originalController,draft==edited else {
            bridge.fail("portrait native field did not retain actual edited text",category:category);return
        }
        bridge.diagnostic("portrait-return-focused",continuationGeometry(expected:edited,originalController:originalController))
        previewFocused=false
        log.notice("actual continuation unsaved draft survived native portrait return")
        #if targetEnvironment(simulator)
        _=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-")?.publish("route-editor-portrait")
        #endif
        // The exact real Cancel action, never Save, then the parent waits for
        // actual onDismiss and unchanged stored session before proceeding.
        onVerified()
        closeEditor()
    }
    #endif

    private func closeEditor() {
        if let onClose {onClose()} else {dismiss()}
    }

    private func submit(_ text:String?) {
        if onSave(text,request) {closeEditor()}
        else {rejected=true}
    }
}

/// Collapsible preparation retains every existing route, mode and preset entry.
struct WindowlineFocusPreparation: View {
    let session: FocusSession
    let task: StudyTask?
    let accent: Color
    let elaborate: Bool
    let onRoutine: () -> Void
    let arrival:FocusArrivalSnapshot?
    let onConfiguration:(TimerQuickConfigurationIntent)->Void
    let onCustom:(TimerQuickConfigurationContext)->Void
    let onClearTask: () -> Void
    @Namespace private var presetSelection
    @Environment(\.dynamicTypeSize) private var dynamicType

    var body: some View {
        WindowlineFold(title:"旅程准备",summary:session.activeRoute?.stationLabel ?? session.mode.title,
                       symbol:"slider.horizontal.3",accent:accent,elaborate:elaborate,initiallyExpanded:true) {
            VStack(alignment:.leading,spacing:12) {
                HStack {
                    Button(action:onRoutine) {Label("规划旅途与旅票",systemImage:"ticket")}
                        .buttonStyle(.glass).tint(accent)
                    Spacer(minLength:0)
                }
                if let task {
                    HStack(spacing:8) {
                        Label(task.title,systemImage:"scope")
                            .font(.caption.weight(.medium)).lineLimit(1)
                        Spacer(minLength:0)
                        Button(action:onClearTask) {
                            Image(systemName:"xmark.circle.fill").foregroundStyle(.secondary)
                                .frame(width:44,height:44)
                        }.buttonStyle(.plain).accessibilityLabel("取消关联任务")
                    }
                }
                if session.activeRoute == nil {
                    if dynamicType.isAccessibilitySize {
                        modePicker.pickerStyle(.menu)
                    } else {
                        modePicker.pickerStyle(.segmented)
                    }
                    if session.mode != .stopwatch {
                        if dynamicType.isAccessibilitySize { accessiblePresetMenu }
                        else {presetRow}
                    }
                    if session.mode == .pomodoro { pomodoroProgress }
                } else {
                    Text("每一站结束后，由你决定何时继续。重置可结束当前路线。")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var configurationContext:TimerQuickConfigurationContext {
        TimerQuickConfigurationContext(session:session,arrival:arrival)
    }

    private var modePicker:some View {
        let displayed=configurationContext
        return Picker("计时模式",selection:Binding(get:{displayed.session.mode},set:{mode in
            if let intent=TimerQuickConfigurationIntent(context:displayed,change:.mode(mode)) {onConfiguration(intent)}
        })) {
            ForEach(TimerMode.allCases) {mode in Text(mode.title).tag(mode)}
        }.disabled(session.isRunning)
            .accessibilityHint(session.isRunning ? "暂停计时后可切换模式":"")
    }

    private var accessiblePresetMenu:some View {
        let displayed=configurationContext
        return Menu {
            ForEach(Array(Set(session.quickPresetMinutes+session.additionalPresetMinutes)).sorted(),id:\.self) { minutes in
                Button("\(minutes) 分钟") {
                    if let intent=TimerQuickConfigurationIntent(context:displayed,change:.duration(minutes)) {onConfiguration(intent)}
                }
            }
            Button("自定义分钟数…",systemImage:"slider.horizontal.3") {onCustom(displayed)}
        } label: {
            Label("\(Int(session.duration/60)) 分钟",systemImage:"timer")
                .font(.body).frame(maxWidth:.infinity,minHeight:44)
        }.buttonStyle(.glass).disabled(session.isRunning)
            .accessibilityLabel("计时时长").accessibilityValue("\(Int(session.duration/60)) 分钟")
    }

    private var presetRow: some View {
        let displayed=configurationContext
        return HStack(spacing:6) {
            ForEach(session.quickPresetMinutes,id:\.self) { minutes in
                let selected = Int(session.duration/60) == minutes
                Button {
                    if let intent=TimerQuickConfigurationIntent(context:displayed,change:.duration(minutes)) {onConfiguration(intent)}
                } label: {
                    Text("\(minutes)m").font(.caption.monospacedDigit().weight(.medium))
                        .frame(maxWidth:.infinity,minHeight:44)
                        .foregroundStyle(selected ? accent:.white.opacity(0.75))
                        .background {
                            if selected {
                                if elaborate {
                                    Capsule().fill(accent.opacity(0.20))
                                        .matchedGeometryEffect(id:"windowline-preset",in:presetSelection)
                                } else {Capsule().fill(accent.opacity(0.20))}
                            } else {Capsule().fill(.white.opacity(0.055))}
                        }
                }.buttonStyle(.plain).accessibilityLabel("\(minutes) 分钟")
                    .accessibilityAddTraits(selected ? .isSelected:[])
            }
            Menu {
                ForEach(session.additionalPresetMinutes,id:\.self) { minutes in
                    Button("\(minutes) 分钟") {
                    if let intent=TimerQuickConfigurationIntent(context:displayed,change:.duration(minutes)) {onConfiguration(intent)}
                }
                }
                Button("自定义分钟数…",systemImage:"slider.horizontal.3") {onCustom(displayed)}
            } label: {
                Image(systemName:"ellipsis").font(.caption.weight(.semibold))
                    .frame(width:44,height:44).background(.white.opacity(0.055),in:Capsule())
                    .foregroundStyle(accent)
            }.accessibilityLabel("更多计时预设")
        }.disabled(session.isRunning).opacity(session.isRunning ? 0.55:1)
    }

    private var pomodoroProgress: some View {
        HStack(spacing:6) {
            ForEach(0..<session.rules.roundsPerLongBreak,id:\.self) { i in
                Capsule().fill(i < session.cycleProgress ? accent:.white.opacity(0.14)).frame(height:3)
            }
            Text("\(session.cycleProgress)/\(session.rules.roundsPerLongBreak)")
                .font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
        }.accessibilityLabel("当前番茄组进度")
    }
}
