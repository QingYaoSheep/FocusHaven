import SwiftUI
import UIKit
#if DEBUG && targetEnvironment(simulator)
import OSLog

private enum DepartureBoardPart:Hashable {case goal,attribution,summary,custom,action}
private struct DepartureBoardBounds:PreferenceKey {
    static let defaultValue:[DepartureBoardPart:CGRect]=[:]
    static func reduce(value:inout [DepartureBoardPart:CGRect],nextValue:()->[DepartureBoardPart:CGRect]) {
        value.merge(nextValue(),uniquingKeysWith:{_,new in new})
    }
}
private struct DepartureBoardEvidence:ViewModifier {
    let part:DepartureBoardPart
    func body(content:Content)->some View {
        content.background {
            if (ProcessInfo.processInfo.arguments.contains("--departure-board-token") ||
                ProcessInfo.processInfo.arguments.contains("--completion-task-token")) {
                GeometryReader {geometry in
                    Color.clear.preference(key:DepartureBoardBounds.self,value:[part:geometry.frame(in:.global)])
                }.allowsHitTesting(false).accessibilityHidden(true)
            }
        }
    }
}
#endif

private struct RoutineSingleDurationRequest:Identifiable {
    let id=UUID()
    let minutes:Int
    let originalDraft:FocusDepartureDraft?
    let session:FocusSession
    let arrival:FocusArrivalSnapshot?
    #if DEBUG && targetEnvironment(simulator)
    var preview:RoutineDurationSmokeRequest?=nil
    #endif
}

private struct RoutineRouteEditorRequest:Identifiable {
    let id=UUID()
    let plan:FocusRoutePlan?
    let goal:String
    #if DEBUG && targetEnvironment(simulator)
    var preview:RouteNameSmokeRequest?=nil
    #endif
}

private struct RoutineBudgetRouteRequest:Identifiable {
    let id=UUID()
    let intent:FocusBudgetRouteIntent
    let owner:UUID
    let generation:UUID
}

#if DEBUG && targetEnvironment(simulator)
@MainActor final class RoutineDepartureWindowNativeSmoke {
    static let shared=RoutineDepartureWindowNativeSmoke()
    private struct Entry {
        let scene:AmbientScene
        weak var view:UIView?
        let action:@MainActor ()->Bool
    }
    private struct Photo {
        let scene:AmbientScene
        let size:CGSize
        weak var view:UIView?
    }
    private var entries:[UUID:Entry]=[:]
    private var photos:[UUID:Photo]=[:]
    func photo(id:UUID,view:UIView?,scene:AmbientScene,size:CGSize) {
        if let view {photos[id]=Photo(scene:scene,size:size,view:view)}
        else {photos[id]=nil}
    }
    func observe(id:UUID,view:UIView?,scene:AmbientScene,action:@escaping @MainActor ()->Bool) {
        if let view {entries[id]=Entry(scene:scene,view:view,action:action)}
        else {entries[id]=nil}
    }
    func entry(scene:AmbientScene,board:UIViewController)->(@MainActor ()->Bool)? {
        guard entries.count==1,let entry=entries.values.first,entry.scene==scene,
              let view=entry.view,let root=board.viewIfLoaded,let window=root.window,
              view.window===window,view.isDescendant(of:root),window.isKeyWindow,!window.isHidden,
              window.windowScene?.activationState == .foregroundActive,board.presentedViewController==nil,
              !board.isBeingDismissed,!board.isBeingPresented,board.transitionCoordinator==nil,
              NativeSmokeScrollVisibility.reveal(view),NativeSmokeScrollVisibility.visible(view),
              photos.count==1,let photo=photos.values.first,photo.scene==scene,
              photo.size.width>0,photo.size.height>0,let image=photo.view,image.window===window,
              image.isDescendant(of:root),NativeSmokeScrollVisibility.visible(image),
              view.convert(view.bounds,to:window).insetBy(dx:-1,dy:-1).contains(image.convert(image.bounds,to:window)) else {return nil}
        return entry.action
    }
}
@MainActor private final class RoutineBudgetRouteNativeSmoke {
    static let shared=RoutineBudgetRouteNativeSmoke()
    enum Part:Equatable {case entry,preview,cancel,adopt,restore}
    private struct Mount {
        let part:Part
        let requestID:UUID?
        let plan:FocusRoutePlan
        let label:String?
        weak var view:UIView?
        let action:(@MainActor ()->Bool)?
    }
    private var mounts:[UUID:Mount]=[:]
    static var requested:Bool {ProcessInfo.processInfo.arguments.contains("--departure-board-token")}
    func observe(id:UUID,view:UIView?,part:Part,request:RoutineBudgetRouteRequest?,
                 plan:FocusRoutePlan,label:String?,action:(@MainActor ()->Bool)?) {
        if let view {mounts[id]=Mount(part:part,requestID:request?.id,plan:plan,label:label,view:view,action:action)}
        else {mounts[id]=nil}
    }
    private func visibleMount(_ part:Part,request:RoutineBudgetRouteRequest?,plan:FocusRoutePlan,board:UIViewController)->Mount? {
        let matches=mounts.values.filter{$0.part==part}
        guard matches.count==1,let mount=matches.first,mount.requestID==request?.id,mount.plan==plan,
              let view=mount.view,let boardView=board.viewIfLoaded,let window=boardView.window,
              view.window===window,view.isDescendant(of:boardView),window.isKeyWindow,!window.isHidden,
              window.windowScene?.activationState == .foregroundActive,board.presentedViewController==nil,
              !board.isBeingDismissed,!board.isBeingPresented,board.transitionCoordinator==nil,
              NativeSmokeScrollVisibility.reveal(view),NativeSmokeScrollVisibility.visible(view) else {return nil}
        return mount
    }
    func action(_ part:Part,request:RoutineBudgetRouteRequest?,plan:FocusRoutePlan,board:UIViewController)->(@MainActor ()->Bool)? {
        visibleMount(part,request:request,plan:plan,board:board)?.action
    }
    func preview(_ request:RoutineBudgetRouteRequest,board:UIViewController)->Bool {
        visibleMount(.preview,request:request,plan:request.intent.plan,board:board)?.label==request.intent.reviewLabel
    }
    var diagnostic:String {"entry=\(mounts.values.filter{$0.part == .entry}.count) preview=\(mounts.values.filter{$0.part == .preview}.count) adopt=\(mounts.values.filter{$0.part == .adopt}.count) restore=\(mounts.values.filter{$0.part == .restore}.count)"}
}
#endif

private struct RoutineDepartureWindowRequest:Identifiable {
    let id=UUID()
    let board:UUID
    let draft:FocusDepartureDraft
    let session:FocusSession
    let arrival:FocusArrivalSnapshot?
    let scene:AmbientScene
    let audio:AmbientSound.ArrivalRestAudioSnapshot
}

private struct RoutinePendingDeparture {
    let intent:FocusDepartureIntent
    let scene:AmbientScene
    let sceneRevision:UUID
}

private struct RoutineRouteTicketRequest:Identifiable {
    let id=UUID()
    let intent:FocusRouteTicketIntent
    var plan:FocusRoutePlan {intent.plan}
}

/// The actual still-attached board, not merely its stored workspace key.
@MainActor private final class RoutineRouteTicketOwner {
    private weak var view:UIView?
    private weak var window:UIWindow?
    private var id:UUID?
    func report(id:UUID,view:UIView?) {
        if let view,let window=view.window {self.id=id;self.view=view;self.window=window}
        else if self.id==id {clear()}
    }
    func clear() {id=nil;view=nil;window=nil}
    var lease:UUID? {active ? id:nil}
    var topLease:UUID? {
        guard let lease,let view,let window,let root=window.rootViewController else {return nil}
        var top=root
        while let next=top.presentedViewController {top=next}
        guard !top.isBeingPresented,!top.isBeingDismissed,top.transitionCoordinator==nil,
              let presented=top.viewIfLoaded,view.isDescendant(of:presented) else {return nil}
        return lease
    }
    var active:Bool {
        guard let view,let window,view.window===window,window.isKeyWindow,!window.isHidden else {return false}
        return UIApplication.shared.applicationState == .active &&
            window.windowScene?.activationState == .foregroundActive
    }
}

/// A deliberate, one-tap start ritual using the existing absolute timer.
struct FocusRoutineSheet:View {
    @Bindable var store:StudyStore
    @Bindable var sound:AmbientSound
    let scene:AmbientScene
    let elaborate:Bool
    let onStarted:(Bool)->Void
    @Environment(\.dismiss) private var dismiss
    @State private var selected:FocusProgram = .classic
    @State private var intention=""
    // nil follows the actual existing association; a menu selection is
    // local to this draft until the exact departure is successfully applied.
    @State private var chosenTask:FocusDepartureTaskSelection?
    @State private var ticketID: UUID?
    @State private var routeDraft: FocusRoutePlan?
    @State private var singlePlan:FocusSingleDeparture?
    @State private var singleDurationRequest:RoutineSingleDurationRequest?
    // In-memory original owner/session/receipt for the local-time preparation.
    @State private var timeOrigin:RoutineSingleDurationRequest?
    // Only the reference at selection/edit, no ticking or future schedule.
    @State private var routeReference=Date.now
    @State private var routeEditorRequest:RoutineRouteEditorRequest?
    private var showRouteEditor:Bool {routeEditorRequest != nil}
    @State private var editor: FocusTicketEditorRequest?
    @State private var pendingDeletion: FocusTicket?
    @State private var routeTicketRequest:RoutineRouteTicketRequest?
    @State private var budgetRequest:RoutineBudgetRouteRequest?
    @State private var budgetAdoption:RoutineBudgetRouteRequest?
    @State private var budgetGeneration=UUID()
    @State private var routeTicketOwner=RoutineRouteTicketOwner()
    @State private var departureWindowOwner=RoutineRouteTicketOwner()
    @State private var departureWindowRequest:RoutineDepartureWindowRequest?
    // The presenting view's scene value may remain its original snapshot
    // while this same board stays open. Only the user's accepted window
    // selection changes the board-local displayed scene.
    @State private var selectedDepartureScene:AmbientScene?
    @State private var departureSceneRevision=UUID()
    @AppStorage("scene.v1") private var departureVisualKey=AmbientScene.rain.rawValue
    private var departureScene:AmbientScene {selectedDepartureScene ?? scene}
    private var actualDepartureScene:AmbientScene {
        AmbientScene(rawValue:UserDefaults.standard.string(forKey:"scene.v1") ?? "") ?? .rain
    }
    @AppStorage("workspace.mode") private var routeTicketWorkspace=FocusWorkspaceMode.focus.rawValue
    private var selectedTicket: FocusTicket? { store.focusTickets.first { $0.id == ticketID } }
    private var departureMinutes:Int {routeDraft?.totalMinutes ?? selectedTicket?.minutes ?? singlePlan?.minutes ?? selected.minutes}
    @AppStorage("focus.routineImmersive") private var enterImmersive=true
    @AppStorage("focus.routineSound") private var withSound=false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicType
    @State private var journeyOptions=false
    @State private var departureOptions=false
    @State private var pendingDeparture:RoutinePendingDeparture?
    @State private var departureRejected=false
    @Namespace private var selection
    #if DEBUG && targetEnvironment(simulator)
    @State private var boardFrames:[DepartureBoardPart:CGRect]=[:]
    @State private var boardViewport:CGRect = .zero
    @State private var boardRenderedTask:FocusDepartureTaskSelection?
    @State private var boardRenderedPlan:FocusDepartureDraft.Destination?
    @State private var boardRenderedActionMinutes:Int?
    @State private var customSmokeChoice:RoutineDurationSmokeChoice?
    @State private var customSmokeVerified:RoutineDurationSmokeChoice?
    @State private var customSmokeDismissed=false
    @State private var customSmokeApplyDetails="not-attempted"
    @State private var routeNameSmokeDismissed=false
    @State private var routeTicketScrollTarget:String?
    @State private var routeTicketHorizontalTarget:UUID?
    @State private var departureWindowSmokeLimit:ContinuousClock.Instant?
    #endif
    private var taskSelection:FocusDepartureTaskSelection {
        if let chosenTask {return chosenTask}
        if let current=store.selectedTask,let linked=FocusDepartureTaskSelection(task:current) {return linked}
        return .unlinked
    }
    private var availableTasks:[StudyTask] {store.tasks.filter{!$0.isDone}}
    private var departureDraft:FocusDepartureDraft? {
        let choice=taskSelection
        guard choice.permits(tasks:store.tasks) else {return nil}
        let destination:FocusDepartureDraft.Destination
        if let routeDraft {
            guard let plan=FocusRoutePlan(goal:intention,studyMinutes:routeDraft.studyMinutes,
                                          stopMinutes:routeDraft.stopMinutes,stationNames:routeDraft.stationNames) else {return nil}
            destination = .route(plan)
        } else if ticketID != nil {
            guard let selectedTicket else {return nil}
            destination = .ticket(selectedTicket)
        } else if let singlePlan {destination = .single(singlePlan)}
        else {destination = .program(selected)}
        return FocusDepartureDraft(destination:destination,intention:intention,
                                   withSound:withSound,enterImmersive:enterImmersive,taskSelection:choice)
    }
    var body:some View {
        let displayedDeparture=departureDraft.map {FocusDepartureIntent(session:store.session,draft:$0)}
        NavigationStack {
            GeometryReader { viewport in
                // A normal tall window keeps the real departure in reach.
                // AX and short/keyboard-reduced windows scroll the same
                // controls, rather than compressing text or hiding inputs.
                let inlineAction=dynamicType.isAccessibilitySize || viewport.size.height<370
                ScrollViewReader {boardScroll in
                ScrollView {
                    VStack(alignment:.leading,spacing:16) {
                        goalEntry.id("route-ticket-board-top")
                        VStack(alignment:.leading,spacing:10) {
                            Text("这一段旅途").font(.headline)
                            departureSummary
                            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:8),
                                count:dynamicType.isAccessibilitySize ? 1:(viewport.size.width>=740 ? 4:2)),spacing:8) {
                                ForEach(FocusProgram.allCases) {program in programTile(program)}
                            }
                        }
                        DisclosureGroup(isExpanded:$journeyOptions) {
                            VStack(alignment:.leading,spacing:14) {
                                routeChoice
                                budgetRouteChoice
                                ticketShelf
                            }.padding(.top,10)
                        } label: {
                            Label("多站与我的旅途",systemImage:"ticket")
                                .font(.subheadline.weight(.semibold)).frame(minHeight:44)
                        }.tint(departureScene.accent)
                        DisclosureGroup(isExpanded:$departureOptions) {
                            VStack(spacing:10) {
                                Toggle("开始后进入沉浸全屏",isOn:$enterImmersive).tint(departureScene.accent)
                                Toggle("同时播放当前环境音",isOn:$withSound).tint(departureScene.accent)
                                departureWindowChoice
                            }.padding(.top,8)
                        } label: {
                            VStack(alignment:.leading,spacing:4) {
                                Label("出发选项",systemImage:"slider.horizontal.3").font(.subheadline.weight(.semibold))
                                Text((enterImmersive ? "沉浸全屏":"保留当前界面")+" · "+(withSound ? "同时播放环境音":"不主动播放环境音"))
                                    .font(.caption2).foregroundStyle(.secondary)
                            }.frame(minHeight:44)
                        }.tint(departureScene.accent)
                        if inlineAction {departureAction(displayedDeparture)}
                    }.padding(16).frame(maxWidth:680)
                        .frame(maxWidth:.infinity)
                }.scrollDismissesKeyboard(.interactively)
                    .safeAreaInset(edge:.bottom,spacing:0) {
                        if !inlineAction {
                            departureAction(displayedDeparture)
                                .padding(.horizontal,16).padding(.vertical,8)
                                .frame(maxWidth:680)
                                .frame(maxWidth:.infinity)
                                .background(.regularMaterial)
                        }
                    }
                #if DEBUG && targetEnvironment(simulator)
                .onPreferenceChange(DepartureBoardBounds.self) {value in
                    if (ProcessInfo.processInfo.arguments.contains("--departure-board-token") ||
                ProcessInfo.processInfo.arguments.contains("--completion-task-token")) {boardFrames=value}
                }
                .onChange(of:viewport.frame(in:.global),initial:true) {_,value in
                    if (ProcessInfo.processInfo.arguments.contains("--departure-board-token") ||
                ProcessInfo.processInfo.arguments.contains("--completion-task-token")) {boardViewport=value}
                }
                .onChange(of:routeTicketScrollTarget) {_,target in
                    if let target {boardScroll.scrollTo(target,anchor:.center)}
                }
                #endif
                }
            }
            .navigationTitle("规划旅途").navigationBarTitleDisplayMode(.inline)
            .toolbar {ToolbarItem(placement:.cancellationAction) {Button("取消") {dismiss()}}}
        }.allowsHitTesting(departureWindowRequest==nil)
            .accessibilityHidden(departureWindowRequest != nil)
            .overlay {
                if let request=departureWindowRequest {
                    departureWindowGallery(request)
                }
            }
            .presentationDetents([.large])
            .background(alignment:.topLeading) {
                NativeControlMountProbe(minimum:1) {id,view in routeTicketOwner.report(id:id,view:view)}
                    .frame(width:1,height:1).allowsHitTesting(false).accessibilityHidden(true)
            }
            .onDisappear {
                routeTicketOwner.clear();routeTicketRequest=nil;clearBudgetRoute()
                departureWindowOwner.clear();departureWindowRequest=nil
            }
            #if DEBUG && targetEnvironment(simulator)
            .task {await verifyDepartureBoard()}
            .task {await verifyDestinationCancellation()}
            #endif
            .confirmationDialog("替换当前专注旅途？",
                isPresented:Binding(get:{pendingDeparture != nil},set:{if !$0 {pendingDeparture=nil}}),
                titleVisibility:.visible,presenting:pendingDeparture) { pending in
                    Button("重新开始专注",role:.destructive) {start(pending.intent,displayedScene:pending.scene,sceneRevision:pending.sceneRevision,confirmed:true)}
                    Button("保持当前计时",role:.cancel) {pendingDeparture=nil}
                } message: { _ in Text("已记录的专注时长会保留，但当前暂停的计时或尚未走完的路线将重置。") }
            .onChange(of:scenePhase) {_,value in
                if value == .background {
                    pendingDeparture=nil;singleDurationRequest=nil;timeOrigin=nil;routeTicketRequest=nil;clearBudgetRoute()
                    departureWindowOwner.clear();departureWindowRequest=nil
                }
            }
            .onChange(of:routeTicketWorkspace) {_,value in
                if value != FocusWorkspaceMode.focus.rawValue {
                    routeTicketRequest=nil;clearBudgetRoute();departureWindowOwner.clear();departureWindowRequest=nil
                }
            }
            .onChange(of:routeTicketCurrent) {_,valid in
                if !valid {routeTicketRequest=nil}
            }
            .onChange(of:journeyOptions) {_,visible in
                if !visible,budgetRequest != nil {clearBudgetRoute()}
            }
            .onChange(of:store.session) {_,_ in
                clearBudgetRoute()
                if let request=departureWindowRequest {closeDepartureWindow(request)}
            }
            .onChange(of:store.arrivalSnapshot) {_,_ in
                clearBudgetRoute()
                if let request=departureWindowRequest {closeDepartureWindow(request)}
            }
            .onChange(of:departureDraft) {_,current in
                if let budgetRequest,current != budgetRequest.intent.draft {clearBudgetRoute()}
                if let budgetAdoption,current != budgetAdoption.intent.preparedDraft {clearBudgetRoute()}
                if let request=departureWindowRequest,current != request.draft {closeDepartureWindow(request)}
            }
            .onChange(of:departureWindowAudio) {_,audio in
                if let request=departureWindowRequest,audio != request.audio {closeDepartureWindow(request)}
            }
            .onReceive(NotificationCenter.default.publisher(for:UIApplication.willResignActiveNotification)) {_ in
                routeTicketRequest=nil;clearBudgetRoute()
                departureWindowOwner.clear();departureWindowRequest=nil
            }
            .sheet(item:$routeTicketRequest) {request in
                if request.intent.matches(current:store.session,arrival:store.arrivalSnapshot,
                    draft:departureDraft,tickets:store.focusRouteTickets) {
                    FocusRouteTicketSheet(request:request,accent:departureScene.accent,
                        onPrimary:{title in applyRouteTicket(request,title:title)},
                        onCancel:{cancelRouteTicket(request.id)},
                        onRemove:{removeRouteTicket(request)})
                        .presentationDetents([.large])
                }
            }
            .sheet(item:$singleDurationRequest,onDismiss:{
                #if DEBUG && targetEnvironment(simulator)
                customSmokeDismissed=true
                #endif
            }) {request in
                let editor=TimerDurationEditor(minutes:request.minutes,range:1...240,purpose:.departureDraft,
                    initialArrival:singlePlan?.arrivalReference?.target,
                    saveArrival:{reference in
                        applySinglePlan(FocusSingleDeparture(reference:reference),request:request)
                    }) {minutes in
                    applySingleDuration(minutes,request:request)
                }
                #if DEBUG && targetEnvironment(simulator)
                editor.previewDepartureChoice(request.preview) {actual in customSmokeVerified=actual}
                    .id(request.id)
                    .presentationDetents([.large])
                #else
                editor.presentationDetents([.large])
                #endif
            }
            .sheet(item:$routeEditorRequest,onDismiss:{
                #if DEBUG && targetEnvironment(simulator)
                routeNameSmokeDismissed=true
                #endif
            }) {request in
                let routeEditor=FocusRouteEditor(plan:request.plan,goal:request.goal,accent:departureScene.accent) {route in
                    guard routeEditorRequest?.id==request.id else {return}
                    clearBudgetRoute()
                    routeDraft = route
                    routeReference = .now
                    ticketID = nil
                    singlePlan=nil
                    intention = route.goal
                    store.rememberRoute(route)
                }
                #if DEBUG && targetEnvironment(simulator)
                routeEditor.previewNames(request.preview).id(request.id)
                #else
                routeEditor.id(request.id)
                #endif
            }
            .sheet(item: $editor) { request in
                FocusTicketEditor(ticket: request.ticket, accent: departureScene.accent) { ticket in
                    guard store.saveTicket(ticket) else { return false }
                    selectTicket(ticket)
                    return true
                }
            }
            .confirmationDialog("删除这张旅途票卡？",
                                isPresented: Binding(get: {pendingDeletion != nil}, set: {if !$0 {pendingDeletion=nil}}),
                                titleVisibility: .visible, presenting: pendingDeletion) { ticket in
                Button("删除票卡", role: .destructive) {
                    store.deleteTicket(ticket.id)
                    if ticketID == ticket.id { ticketID = nil }
                    pendingDeletion = nil
                }
                Button("取消", role: .cancel) { pendingDeletion = nil }
            } message: { ticket in
                Text("「\(ticket.title)」不会再出现在收藏中，正在进行的专注不受影响。")
            }
    }

    private var goalEntry:some View {
        VStack(alignment:.leading,spacing:8) {
            Text("目的地 · 本次目标")
                .font(.system(.title2,design:.rounded).weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            TextField(goalPlaceholder,text:$intention,axis:.vertical)
                .lineLimit(2...3).padding(12)
                .background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:16))
                .accessibilityLabel("本次专注目标")
                #if DEBUG && targetEnvironment(simulator)
                .modifier(DepartureBoardEvidence(part:.goal))
                #endif
                .onChange(of:intention) {_,value in if value.count>80 {intention=String(value.prefix(80))}}
            Text("可留空 · 不显示在锁屏、通知或灵动岛。")
                .font(.caption2).foregroundStyle(.secondary)
            attributionRow
        }
    }

    private var goalPlaceholder:String {
        if case .linked(_,let title)=taskSelection,taskSelection.permits(tasks:store.tasks) {return title}
        return "例如：完成数学练习册这一页"
    }

    private var attributionTitle:String {
        switch taskSelection {
        case .preserve,.unlinked:return "记录到：不关联待办"
        case .linked(_,let title):
            return taskSelection.permits(tasks:store.tasks) ? "记录到："+title:"关联待办已变化，请重新选择"
        }
    }

    private func chooseTask(_ choice:FocusDepartureTaskSelection) {
        guard choice.permits(tasks:store.tasks) else {return}
        clearBudgetRoute()
        chosenTask=choice
    }

    private var planRemainingSuggestion:FocusTaskPlanRemainingSuggestion? {
        guard case .linked(let id,_)=taskSelection,
              let task=store.tasks.first(where:{$0.id==id}),
              let suggestion=FocusTaskPlanRemainingSuggestion(task:task,session:store.session,at:.now),
              suggestion.selection==taskSelection else {return nil}
        return suggestion
    }

    @discardableResult private func choosePlanRemaining(_ suggestion:FocusTaskPlanRemainingSuggestion,
                    from shownDraft:FocusDepartureDraft?,arrival shownArrival:FocusArrivalSnapshot?)->Bool {
        guard routineOwnerIsCurrent(),pendingDeparture==nil,singleDurationRequest==nil,
              suggestion.selection==taskSelection,shownDraft==departureDraft,shownArrival==store.arrivalSnapshot,
              case .linked(let id,_)=suggestion.selection,
              let current=store.tasks.first(where:{$0.id==id}),
              suggestion.matches(task:current,session:store.session,at:.now),
              let plan=FocusSingleDeparture(minutes:suggestion.minutes) else {
            departureRejected=true;return false
        }
        withAnimation(elaborate ? .spring(response:0.35,dampingFraction:0.88):nil) {
            clearBudgetRoute()
            singlePlan=plan;ticketID=nil;routeDraft=nil
        }
        departureRejected=false
        return true
    }

    private var attributionRow:some View {
        let displayedDraft=departureDraft,displayedArrival=store.arrivalSnapshot
        let suggested=planRemainingSuggestion
        return Group {
            if !availableTasks.isEmpty || !taskSelection.permits(tasks:store.tasks) {
                Menu {
                    Button {
                        chooseTask(.unlinked)
                    } label: {
                        if taskSelection == .unlinked {Label("不关联待办",systemImage:"checkmark")}
                        else {Text("不关联待办")}
                    }
                    ForEach(availableTasks) {task in
                        if let choice=FocusDepartureTaskSelection(task:task) {
                            Button {chooseTask(choice)} label: {
                                if taskSelection==choice {Label(task.title,systemImage:"checkmark")}
                                else {Text(task.title)}
                            }
                        }
                    }
                    if let suggested {
                        Section("按已记录的专注时间参考，不表示待办完成") {
                            Button("按计划剩余 \(suggested.minutes) 分钟准备",systemImage:"timer") {
                                choosePlanRemaining(suggested,from:displayedDraft,arrival:displayedArrival)
                            }
                        }
                    }
                } label: {
                    HStack(spacing:7) {
                        Image(systemName:"scope")
                        Text(attributionTitle).lineLimit(dynamicType.isAccessibilitySize ? nil:2)
                        Spacer(minLength:4)
                        Image(systemName:"chevron.up.chevron.down").font(.caption2)
                    }
                    .font(.caption.weight(.medium))
                    .frame(minHeight:44).contentShape(Rectangle())
                    .foregroundStyle(departureScene.accent)
                }
                .accessibilityLabel("本次学习时间归属")
                .accessibilityValue(attributionTitle)
                .accessibilityHint("选择待办或不关联，仅在实际出发时应用；自填目标独立保留")
            } else {
                Text(attributionTitle)
                    .font(.caption2).foregroundStyle(.secondary)
                    .frame(minHeight:20,alignment:.leading)
                    .frame(maxWidth:.infinity,alignment:.leading)
            }
        }
        #if DEBUG && targetEnvironment(simulator)
        .modifier(DepartureBoardEvidence(part:.attribution))
        .onChange(of:taskSelection,initial:true) {_,actual in
            if (ProcessInfo.processInfo.arguments.contains("--departure-board-token") ||
                ProcessInfo.processInfo.arguments.contains("--completion-task-token")) {boardRenderedTask=actual}
        }
        #endif
    }

    // Existing built-in visual and truly silent preparation only. A held
    // request, quiet window, local/online source, active timer or actual
    // playback (including retiring players) stays on its original path.
    private var departureWindowAudio:AmbientSound.ArrivalRestAudioSnapshot? {
        let defaults=UserDefaults.standard
        guard scenePhase == .active,routeTicketWorkspace==FocusWorkspaceMode.focus.rawValue,
              (defaults.string(forKey:"scene.v1") ?? AmbientScene.rain.rawValue)==departureScene.rawValue,
              !store.session.isRunning,!sound.hasPlaybackRequest,
              sound.playbackControlIntent.action == .start,sound.sleepTimer.deadline==nil,
              !defaults.bool(forKey:"focus.quietWindow"),!defaults.bool(forKey:"focus.stillScene"),
              (defaults.object(forKey:"appearance.photoScenes") as? Bool ?? true),
              !defaults.bool(forKey:"rain.useVideo"),!defaults.bool(forKey:"rain.useBilibili"),
              routeTicketRequest==nil,routeEditorRequest==nil,singleDurationRequest==nil,
              editor==nil,pendingDeparture==nil,budgetRequest==nil else {return nil}
        return sound.arrivalRestAudioSnapshot(visual:departureScene)
    }
    @discardableResult private func requestDepartureWindow(displayedScene:AmbientScene,sceneRevision:UUID)->Bool {
        guard departureWindowRequest==nil,departureOptions,sceneRevision==departureSceneRevision,
              displayedScene==departureScene,actualDepartureScene==displayedScene,
              let board=routeTicketOwner.topLease,let draft=departureDraft,let audio=departureWindowAudio else {return false}
        departureWindowRequest=RoutineDepartureWindowRequest(board:board,draft:draft,session:store.session,
            arrival:store.arrivalSnapshot,scene:displayedScene,audio:audio)
        return true
    }
    private func closeDepartureWindow(_ request:RoutineDepartureWindowRequest) {
        guard departureWindowRequest?.id==request.id else {return}
        departureWindowOwner.clear();departureWindowRequest=nil
    }
    @discardableResult private func useDepartureWindow(_ request:RoutineDepartureWindowRequest,scene wanted:AmbientScene)->Bool {
        guard departureWindowRequest?.id==request.id,routeTicketOwner.topLease==request.board,
              departureWindowOwner.topLease != nil,departureDraft==request.draft,store.session==request.session,
              store.arrivalSnapshot==request.arrival,departureScene==request.scene,
              actualDepartureScene==request.scene,departureWindowAudio==request.audio else {return false}
        closeDepartureWindow(request)
        // Existing shared visual selection and idle changeScene behavior.
        // No departure/start command is part of the gallery.
        if wanted != request.scene {
            departureVisualKey=wanted.rawValue
            // The actual shared preference must agree before the same
            // board advertises a new window.
            guard actualDepartureScene==wanted else {return false}
            selectedDepartureScene=wanted
            departureSceneRevision=UUID()
            sound.changeScene(wanted)
        }
        return true
    }
    @ViewBuilder private var departureWindowChoice:some View {
        if departureWindowAudio != nil,departureDraft != nil {
            let displayedScene=departureScene,sceneRevision=departureSceneRevision
            Button {_=requestDepartureWindow(displayedScene:displayedScene,sceneRevision:sceneRevision)} label: {
                let layout=dynamicType.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment:.leading,spacing:6))
                    : AnyLayout(HStackLayout(spacing:10))
                layout {
                    SceneThumbnailTile(scene:displayedScene,selected:true,compact:true,motion:false,departureEntryEvidence:true)
                        .frame(width:126)
                    VStack(alignment:.leading,spacing:3) {
                        Text("出发窗景").font(.subheadline.weight(.medium))
                        Text("先看原画幅 · 保留旅途准备").font(.caption2).foregroundStyle(.secondary)
                    }
                    if !dynamicType.isAccessibilitySize {Spacer(minLength:0)}
                    Image(systemName:"chevron.right").font(.caption)
                }.frame(maxWidth:.infinity,minHeight:52,alignment:.leading)
            }.buttonStyle(.plain)
                .accessibilityLabel("出发窗景，当前"+displayedScene.title)
                .accessibilityHint("先查看内置摄影原画幅，明确选择才更换窗景，保留已准备的旅途")
                .id("departure-window-entry")
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if ProcessInfo.processInfo.arguments.contains("--departure-board-token") {
                        NativeScrollableControlProbe {id,view in
                            RoutineDepartureWindowNativeSmoke.shared.observe(id:id,view:view,scene:displayedScene) {
                                requestDepartureWindow(displayedScene:displayedScene,sceneRevision:sceneRevision)
                            }
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
        }
    }
    private func departureWindowGallery(_ request:RoutineDepartureWindowRequest)->some View {
        SceneGalleryPicker(selected:request.scene,online:false,hasLocal:false,hasBilibili:false,
            motion:false,quiet:.constant(false),still:.constant(false),select:{_ in},
            offlineRain:{},highQualityRain:{},localRain:{},bilibiliRain:{},
            sleepIdleUse:{wanted in useDepartureWindow(request,scene:wanted)},
            departureInspection:true,onInspectionClose:{closeDepartureWindow(request)})
            .id(request.id)
            .background {
                NativeControlMountProbe(minimum:1) {id,view in departureWindowOwner.report(id:id,view:view)}
                    .frame(width:1,height:1).allowsHitTesting(false).accessibilityHidden(true)
            }
            .background(Color(uiColor:.systemBackground))
    }

    private var departureSummary:some View {
        let title:String
        let subtitle:String
        let symbol:String
        if let route=routeDraft {
            title="多站旅途"
            let study=route.studyMinutes.reduce(0,+)
            subtitle="\(route.studyMinutes.count) 站 · 专注 \(study) 分钟 · 停靠 \(route.totalMinutes-study) 分钟"
            symbol="tram.fill"
        } else if let ticket=selectedTicket {
            title=ticket.title
            subtitle="独立倒计时 · 已选旅途票卡"
            symbol="ticket"
        } else if ticketID != nil {
            title="票卡已不存在"
            subtitle="请选择现有票卡或任一专注方案"
            symbol="exclamationmark.circle"
        } else if let singlePlan {
            title="自己的这段旅途"
            if let reference=singlePlan.arrivalReference {
                subtitle="今日 "+reference.target.formatted(date:.omitted,time:.shortened)+" 前 · 整分钟参考"
            } else {subtitle="一次性倒计时 · 不保存为旅票"}
            symbol="timer"
        } else {
            title=selected.title
            subtitle=selected.mode == .pomodoro ? "\(selected.minutes) 分钟专注 · \(selected.shortRest) 分钟休息":selected.subtitle
            symbol=selected.symbol
        }
        let layout=dynamicType.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment:.leading,spacing:6))
            : AnyLayout(HStackLayout(alignment:.firstTextBaseline,spacing:8))
        return VStack(alignment:.leading,spacing:8) {
            layout {
                Image(systemName:symbol).foregroundStyle(departureScene.accent)
                if ticketID == nil || selectedTicket != nil {
                    HStack(alignment:.firstTextBaseline,spacing:4) {
                        Text("\(departureMinutes)").font(.system(.largeTitle,design:.rounded).weight(.light))
                            .monospacedDigit()
                        Text(routeDraft == nil ? "分钟":"分钟计划").font(.caption).foregroundStyle(.secondary)
                    }
                }
                if !dynamicType.isAccessibilitySize {Spacer(minLength:0)}
                Text(title).font(.subheadline.weight(.medium))
                    .multilineTextAlignment(dynamicType.isAccessibilitySize ? .leading:.trailing)
            }
            layout {
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
                if !dynamicType.isAccessibilitySize {Spacer(minLength:4)}
                Button {requestSingleDuration()} label: {
                    Label("自定义单段",systemImage:"slider.horizontal.3")
                        .font(.caption.weight(.medium)).frame(minHeight:44)
                        .foregroundStyle(departureScene.accent)
                }.buttonStyle(.plain)
                    .accessibilityHint("只安排本次时长，不保存票卡或开始计时")
                    #if DEBUG && targetEnvironment(simulator)
                    .modifier(DepartureBoardEvidence(part:.custom))
                    #endif
            }
        }.padding(12).frame(maxWidth:.infinity,alignment:.leading)
            .background(.white.opacity(0.05),in:RoundedRectangle(cornerRadius:18))
            .accessibilityElement(children:.contain)
            #if DEBUG && targetEnvironment(simulator)
            .modifier(DepartureBoardEvidence(part:.summary))
            .onChange(of:departureDraft?.destination,initial:true) {_,actual in
                if (ProcessInfo.processInfo.arguments.contains("--departure-board-token") ||
                ProcessInfo.processInfo.arguments.contains("--completion-task-token")) {boardRenderedPlan=actual}
            }
            #endif
    }

    private func departureAction(_ displayed:FocusDepartureIntent?)->some View {
        let displayedScene=departureScene,sceneRevision=departureSceneRevision
        return VStack(spacing:6) {
            if store.session.isRunning {
                Text("已有专注正在进行。先暂停当前计时才能开始新方案。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if departureRejected || (ticketID != nil && selectedTicket == nil) {
                Text(singlePlan?.arrivalReference != nil ?
                     "可用时间或当前旅途已变化。请重新打开自定义单段并应用新的时长。" :
                     "当前旅途或方案已变化。请确认当前内容后再出发。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Button {
                guard let displayed else {return}
                requestDeparture(displayed,displayedScene:displayedScene,sceneRevision:sceneRevision)
            } label: {
                Label(displayed == nil ? "重新选择旅途":"出发 · \(departureMinutes) 分钟",systemImage:"tram.fill")
                    .font(.headline).frame(maxWidth:.infinity,minHeight:44).padding(.vertical,5)
            }.buttonStyle(.glassProminent).tint(departureScene.accent).foregroundStyle(.black)
                .disabled(store.session.isRunning || displayed == nil || budgetRequest != nil)
                #if DEBUG && targetEnvironment(simulator)
                .modifier(DepartureBoardEvidence(part:.action))
                .onChange(of:displayed.map {_ in departureMinutes},initial:true) {_,actual in
                    if (ProcessInfo.processInfo.arguments.contains("--departure-board-token") ||
                ProcessInfo.processInfo.arguments.contains("--completion-task-token")) {boardRenderedActionMinutes=actual}
                }
                #endif
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func verifyDestinationCancellation() async {
        guard let bridge=PureControlsCaptureBridge(argument:"--completion-task-token",directoryPrefix:"completion-task-"),
              bridge.received("destination-cover-cleared"),
              let receipt=store.arrivalSnapshot,
              let original=FocusDestinationNavigationIntent(receipt:receipt,session:store.session) else {return}
        guard await bridge.wait(seconds:35,condition:{
            guard original.matches(current:store.session,arrival:store.arrivalSnapshot),
                  boardViewport.height>=370,boardViewport.width>0,
                  let goal=boardFrames[.goal],let summary=boardFrames[.summary],let action=boardFrames[.action],
                  let attribution=boardFrames[.attribution],let custom=boardFrames[.custom],
                  let scene=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                    .first(where:{$0.activationState == .foregroundActive}),
                  let root=scene.windows.first(where:{$0.isKeyWindow})?.rootViewController,
                  root.presentedViewController?.viewIfLoaded?.window != nil else {return false}
            let safe=boardViewport.insetBy(dx:-1,dy:-1)
            return safe.contains(goal) && safe.contains(attribution) && safe.contains(summary) &&
                safe.contains(custom) && safe.contains(action) && action.height>=44 && custom.height>=44 &&
                goal.maxY<=action.minY && summary.maxY<=action.minY
        }),bridge.publish("destination-board-mounted") else {
            bridge.fail("actual departure board was not mounted with original terminal receipt and controls visible",category:"TaskBoundarySmoke");return
        }
        // The original native Cancel action, never the Start callback.
        dismiss()
    }

    @MainActor private func verifyDepartureBoard() async {
        guard let bridge=PureControlsCaptureBridge(argument:"--departure-board-token",directoryPrefix:"departure-board-") else {return}
        let category="DepartureBoardSmoke"
        let log=Logger(subsystem:"com.focushaven.study",category:category)
        guard let originalDraft=departureDraft,originalDraft.destination == .program(.classic),
              selected.minutes==25,!store.session.isRunning else {
            bridge.fail("original idle 25 minute departure draft missing",category:category);return
        }
        let originalSession=store.session,originalSleep=sound.sleepTimer,originalAudio=sound.hasPlaybackRequest
        let originalPlayback=sound.playbackControlIntent,originalChoice=chosenTask
        let originalTickets=store.focusTickets
        @MainActor func unchanged()->Bool {
            originalSession==store.session && originalSleep==sound.sleepTimer &&
                originalAudio==sound.hasPlaybackRequest && originalPlayback==sound.playbackControlIntent &&
                originalTickets==store.focusTickets
        }
        @MainActor func ready()->Bool {
            guard scenePhase == .active,!dynamicType.isAccessibilitySize,
                  boardViewport.height>=370,boardViewport.width>0,
                  let goal=boardFrames[.goal],let attribution=boardFrames[.attribution],
                  let summary=boardFrames[.summary],let custom=boardFrames[.custom],let action=boardFrames[.action],
                  unchanged(),originalDraft==departureDraft,boardRenderedTask==originalDraft.taskSelection,
                  boardRenderedPlan==originalDraft.destination,boardRenderedActionMinutes==25,
                  !journeyOptions,!departureOptions else {return false}
            let safe=boardViewport.insetBy(dx:-1,dy:-1)
            return safe.contains(goal) && safe.contains(attribution) && safe.contains(summary) && safe.contains(action) &&
                summary.insetBy(dx:-1,dy:-1).contains(custom) && custom.height>=44 &&
                goal.height>=44 && attribution.height>0 && action.height>=44 && goal.maxY<=attribution.minY &&
                attribution.maxY<=summary.minY && summary.maxY<=action.minY && !goal.intersects(action)
        }
        guard await bridge.wait(seconds:35,condition:{ready()}),
              bridge.publish("departure-ready"),
              await bridge.wait(seconds:120,condition:{bridge.received("departure-captured")}),
              ready() else {
            bridge.fail("actual first viewport goal summary or safe departure action missing",category:category);return
        }
        @MainActor func visibleBoardOwner()->UIViewController? {
            guard let windowScene=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                    .first(where:{$0.activationState == .foregroundActive}),
                  let root=windowScene.windows.first(where:{$0.isKeyWindow})?.rootViewController else {return nil}
            var top=root
            while let next=top.presentedViewController {top=next}
            guard top !== root,top.viewIfLoaded?.window != nil,top.transitionCoordinator==nil,
                  !top.isBeingDismissed,!top.isBeingPresented else {return nil}
            return top
        }
        guard await bridge.wait(seconds:15,condition:{visibleBoardOwner() != nil}),
              let boardOwner=visibleBoardOwner() else {
            bridge.fail("actual original native departure board presenter missing",category:category);return
        }
        log.notice("actual departure goal 25 minute selection and action remained together in the first safe viewport without starting time or audio")
        // The captured first viewport must remain the original draft. Only
        // then exercise the same real menu selection method without a start.
        var fixture=StudyTask(title:"测试本次待办")
        fixture.estimatedMinutes=37
        store.addTask(fixture)
        defer {
            chosenTask=originalChoice
            if store.tasks.contains(where:{$0.id==fixture.id}) {store.delete(fixture.id)}
        }
        guard let linked=FocusDepartureTaskSelection(task:fixture),
              store.tasks.contains(where:{$0.id==fixture.id}),unchanged() else {
            bridge.fail("actual task attribution fixture setup failed",category:category);return
        }
        chooseTask(linked)
        guard await bridge.wait(seconds:15,condition:{
            boardRenderedTask==linked && departureDraft?.taskSelection==linked &&
                (boardFrames[.attribution]?.height ?? 0)>=44 && unchanged()
        }) else {
            bridge.fail("actual local task choice did not render or changed original timer/audio",category:category);return
        }
        // The selected task has an actual user-style estimate. Its existing
        // recorded total is zero in this isolated fixture; Core tests cover
        // genuine attributed study records and non-study exclusion.
        guard let staleSuggestion=planRemainingSuggestion,staleSuggestion.minutes==37,
              staleSuggestion.recordedSeconds==0,unchanged() else {
            bridge.fail("actual selected task plan reference missing",category:category);return
        }
        let displayed=departureDraft,arrival=store.arrivalSnapshot
        var edited=fixture;edited.estimatedMinutes=40
        store.edit(edited)
        guard !choosePlanRemaining(staleSuggestion,from:displayed,arrival:arrival),
              departureDraft?.destination == .program(.classic),unchanged(),
              let fresh=planRemainingSuggestion,fresh.minutes==40,
              let single=FocusSingleDeparture(minutes:40),
              choosePlanRemaining(fresh,from:departureDraft,arrival:store.arrivalSnapshot),
              await bridge.wait(seconds:15,condition:{
                  boardRenderedPlan == .single(single) && boardRenderedActionMinutes==40 &&
                      departureDraft?.taskSelection==linked && intention==originalDraft.intention && unchanged()
              }) else {
            bridge.fail("actual stale estimate or fresh only-preparation choice changed real timer or goal",category:category);return
        }
        selectProgram(.classic)
        guard await bridge.wait(seconds:15,condition:{
            boardRenderedPlan == .program(.classic) && boardRenderedActionMinutes==25 && unchanged()
        }),bridge.publish("departure-remaining-verified") else {
            bridge.fail("actual original departure options did not return after plan reference",category:category);return
        }
        log.notice("actual selected task plan reference rejected stale changed estimate, set only the fresh 40 minute draft and restored original without changing goal timer audio or record")
        chooseTask(.unlinked)
        guard await bridge.wait(seconds:15,condition:{
            boardRenderedTask == FocusDepartureTaskSelection.unlinked &&
                departureDraft?.taskSelection == FocusDepartureTaskSelection.unlinked &&
                intention==originalDraft.intention && unchanged()
        }) else {
            bridge.fail("actual local unlink did not render or changed original goal/timer/audio",category:category);return
        }
        chosenTask=originalChoice
        store.delete(fixture.id)
        guard await bridge.wait(seconds:15,condition:{ready()}) else {
            bridge.fail("restored original departure attribution viewport or state missing",category:category);return
        }
        log.notice("actual departure attribution menu choice and unlink mounted, left real original goal timer and sound unchanged, then restored")

        // Open the same real native editor and edit its actual value Text.
        // Neither a local Apply nor a later Cancel can depart or save a ticket.
        @MainActor func actualDurationBoard()->UIViewController? {
            guard let scene=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
                    .first(where:{$0.activationState == .foregroundActive}),
                  let root=scene.windows.first(where:{$0.isKeyWindow})?.rootViewController,
                  let board=root.presentedViewController,board.presentedViewController==nil,
                  board.viewIfLoaded?.window != nil,board.transitionCoordinator==nil,
                  !board.isBeingDismissed,!board.isBeingPresented else {return nil}
            return board
        }
        guard let custom=FocusSingleDeparture(minutes:35),
              await bridge.wait(seconds:15,condition:{actualDurationBoard() != nil && unchanged()}),
              let originalDurationBoard=actualDurationBoard() else {
            bridge.fail("actual original board presenter not ready before custom duration",category:category);return
        }
        customSmokeChoice = .apply(35)
        customSmokeDismissed=false;customSmokeVerified=nil;customSmokeApplyDetails="not-attempted"
        requestSingleDuration()
        guard singleDurationRequest?.minutes==25,
              await bridge.wait(seconds:20,condition:{
                  singleDurationRequest==nil && customSmokeDismissed && customSmokeVerified == .apply(35) &&
                      actualDurationBoard()===originalDurationBoard &&
                      boardRenderedPlan == .single(custom) && boardRenderedActionMinutes==35 &&
                      departureDraft?.destination == .single(custom) && intention==originalDraft.intention &&
                      departureDraft?.taskSelection==originalDraft.taskSelection && unchanged()
              }) else {
            let details="requestMinutes=\(singleDurationRequest?.minutes ?? -1) dismissed=\(customSmokeDismissed) editorVerified=\(customSmokeVerified == .apply(35)) boardSame=\(actualDurationBoard()===originalDurationBoard) renderedPlan=\(boardRenderedPlan == .single(custom)) renderedMinutes=\(boardRenderedActionMinutes ?? -1) actualDraft=\(departureDraft?.destination == .single(custom)) originalGoal=\(intention==originalDraft.intention) originalTask=\(departureDraft?.taskSelection==originalDraft.taskSelection) unchanged=\(unchanged()) apply=\(customSmokeApplyDetails) child=\(singleDurationRequest?.preview?.diagnostic ?? "no immutable preview request")"
            bridge.fail("actual custom duration editor or 35-minute local board did not update: "+details,category:category);return
        }
        customSmokeChoice = .cancelAfterEdit(40)
        customSmokeDismissed=false;customSmokeVerified=nil
        let sharedBudgetLimit=ContinuousClock().now.advanced(by:.seconds(20))
        requestSingleDuration()
        guard singleDurationRequest?.minutes==35,
              await bridge.wait(seconds:20,condition:{
                  singleDurationRequest==nil && customSmokeDismissed && customSmokeVerified == .cancelAfterEdit(40) &&
                      actualDurationBoard()===originalDurationBoard &&
                      boardRenderedPlan == .single(custom) && boardRenderedActionMinutes==35 &&
                      departureDraft?.destination == .single(custom) && unchanged()
              }) else {
            let details="requestClear=\(singleDurationRequest==nil) dismissed=\(customSmokeDismissed) verified=\(customSmokeVerified == .cancelAfterEdit(40)) renderedPlan=\(boardRenderedPlan == .single(custom)) renderedMinutes=\(boardRenderedActionMinutes==35) actualDraft=\(departureDraft?.destination == .single(custom)) unchanged=\(unchanged())"
            bridge.fail("actual native custom cancel did not prove the existing one-off draft: "+details,category:category);return
        }
        // This new native subcase shares the remainder of the original
        // twenty-second custom-cancel window. It cannot change real time
        // or promote a failed preview, nor weaken the later original case.
        guard await verifyBudgetRoute(bridge:bridge,board:originalDurationBoard,limit:sharedBudgetLimit) else {
            bridge.fail("actual fixed budget subcase failed to preserve or safely restore the original 35 minute draft",category:category);return
        }
        // Try the real local-time option while the older 35-minute draft is
        // still present. Near midnight or a clock transition the honest
        // unavailable branch must render instead of inventing tomorrow.
        let clockNow=Date.now
        let suggested=FocusArrivalTimeReference.suggested(at:clockNow)
        let wallChoice:RoutineDurationSmokeChoice
        if let suggested {wallChoice = .applyArrivalTime(suggested)}
        else {wallChoice = .rejectArrivalTime(clockNow)}
        customSmokeChoice=wallChoice;customSmokeDismissed=false;customSmokeVerified=nil
        requestSingleDuration()
        guard await bridge.wait(seconds:25,condition:{
            guard singleDurationRequest==nil,customSmokeDismissed,customSmokeVerified==wallChoice,
                  actualDurationBoard()===originalDurationBoard,unchanged(),
                  departureDraft?.taskSelection==originalDraft.taskSelection,
                  intention==originalDraft.intention else {return false}
            if let suggested {
                guard let plan=singlePlan,let reference=plan.arrivalReference,
                      reference.target==suggested,boardRenderedPlan == .single(plan),
                      boardRenderedActionMinutes==plan.minutes else {return false}
                return (1...240).contains(plan.minutes)
            }
            return boardRenderedPlan == .single(custom) && boardRenderedActionMinutes==35
        }),bridge.publish("departure-local-time-verified") else {
            bridge.fail("actual local-time duration reference failed or changed original time/audio",category:category);return
        }
        customSmokeChoice=nil
        customSmokeVerified=nil
        selectProgram(.classic)
        guard await bridge.wait(seconds:15,condition:{ready()}) else {
            bridge.fail("original program did not return after custom draft",category:category);return
        }
        log.notice("actual native one-off editor applied 35 minute draft then cancelled edited 40 and restored original board without modifying time audio or tickets")
        let oldRoute=store.lastRoutePlan,oldTasks=store.tasks,oldArrival=store.arrivalSnapshot
        let actualGoal=store.focusIntention
        // Do not ask SwiftUI to present another nested native editor while
        // the prior one is still dismissing. Compare the original real owner.
        guard await bridge.wait(seconds:20,condition:{visibleBoardOwner()===boardOwner && ready()}),
              boardOwner.presentedViewController==nil else {
            bridge.fail("original departure presenter still occupied after previous native duration editor",category:category);return
        }
        var cancelRouteRequest=makeRouteEditorRequest()
        let cancelRouteSmoke=RouteNameSmokeRequest(action:.cancel,board:boardOwner)
        cancelRouteRequest.preview=cancelRouteSmoke
        routeNameSmokeDismissed=false
        routeEditorRequest=cancelRouteRequest
        guard await bridge.wait(seconds:40,condition:{
            bridge.received("route-name-cancelled") && !showRouteEditor && routeNameSmokeDismissed &&
                visibleBoardOwner()===boardOwner && boardOwner.presentedViewController==nil && routeDraft==nil && unchanged()
        }),store.lastRoutePlan==oldRoute,store.tasks==oldTasks,store.arrivalSnapshot==oldArrival,
              store.focusIntention==actualGoal,bridge.publish("route-name-cancel-dismissed") else {
            if !bridge.received("failure") {
                let details="childMounted=\(bridge.received("route-name-cancel-mounted")) inputVerified=\(bridge.received("route-name-cancelled")) dismissed=\(routeNameSmokeDismissed) sameOwner=\(visibleBoardOwner()===boardOwner) binding=\(showRouteEditor) noDraft=\(routeDraft==nil) unchanged=\(unchanged()) child=\(cancelRouteSmoke.diagnostic)"
                bridge.fail("actual named route cancel changed original preparation or state: "+details,category:category)
            }
            return
        }
        var saveRouteRequest=makeRouteEditorRequest()
        let saveRouteSmoke=RouteNameSmokeRequest(action:.save,board:boardOwner)
        saveRouteRequest.preview=saveRouteSmoke
        routeNameSmokeDismissed=false
        routeEditorRequest=saveRouteRequest
        guard await bridge.wait(seconds:40,condition:{
            guard let route=routeDraft else {return false}
            return bridge.received("route-name-saved") && !showRouteEditor && routeNameSmokeDismissed &&
                visibleBoardOwner()===boardOwner && boardOwner.presentedViewController==nil &&
                route.stationName(at:1)==RouteNameSmokeAction.example &&
                departureDraft?.destination == .route(route) && boardRenderedPlan == .route(route) && unchanged()
        }),let route=routeDraft,store.lastRoutePlan==route,store.tasks==oldTasks,store.arrivalSnapshot==oldArrival,
              store.focusIntention==actualGoal,departureDraft?.taskSelection==originalDraft.taskSelection,
              bridge.publish("route-name-save-dismissed"),bridge.publish("departure-named-route-verified") else {
            let details="mounted=\(bridge.received("route-name-save-mounted")) input=\(bridge.received("route-name-saved")) dismissed=\(routeNameSmokeDismissed) originalBoard=\(visibleBoardOwner()===boardOwner) sameState=\(unchanged()) child=\(saveRouteSmoke.diagnostic)"
            bridge.fail("actual named route save or protected departure state missing: "+details,category:category);return
        }
        guard await verifyRouteTicket(bridge:bridge,plan:route,board:boardOwner) else {return}
        intention=originalDraft.intention
        chosenTask=originalChoice
        selectProgram(.classic)
        journeyOptions=false
        routeTicketScrollTarget="route-ticket-board-top"
        guard await bridge.wait(seconds:20,condition:{ready()}) else {
            bridge.fail("original departure board did not restore after named route and saved route ticket",category:category);return
        }
        guard bridge.publish("departure-complete") else {return}
        if let limit=departureWindowSmokeLimit {
            await verifyDepartureWindow(bridge:bridge,board:boardOwner,limit:limit)
        }
    }

    /// Only the old post-capture absolute remainder, after original proof.
    @MainActor private func verifyDepartureWindow(bridge:PureControlsCaptureBridge,board:UIViewController,
                                                  limit:ContinuousClock.Instant) async {
        let clock=ContinuousClock(),native=RoutineDepartureWindowNativeSmoke.shared
        let artwork=GalleryArtworkSmoke.shared,gallery=SceneGalleryFirstLookSmoke.shared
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
                    bridge.diagnostic("departure-window-pending","pending at source line \(line) board=\(routeTicketOwner.topLease != nil) request=\(departureWindowRequest != nil) silent=\(sound.previewSleepControlStopped()) displayed=\(departureScene.rawValue) stored=\(actualDepartureScene.rawValue) "+gallery.diagnostic)
                    if firstPending==nil {firstPending=clock.now} else {refreshed=true}
                }
                return false
            })
        }
        @MainActor func reject(_ stage:String) {
            bridge.diagnostic("departure-window-rejected","stage=\(stage) board=\(routeTicketOwner.topLease != nil) request=\(departureWindowRequest != nil) audioSilent=\(sound.previewSleepControlStopped()) \(gallery.diagnostic)")
        }
        guard await within({bridge.received("departure-window-start")}),
              let draft=departureDraft,
              let original=AmbientScene(rawValue:UserDefaults.standard.string(forKey:"scene.v1") ?? AmbientScene.rain.rawValue),
              let audio=departureWindowAudio,let boardLease=routeTicketOwner.topLease,
              let window=board.viewIfLoaded?.window,board.presentedViewController==nil,
              sound.previewSleepControlStopped() else {reject("original actual preparation unavailable");return}
        let focus=store.session,arrival=store.arrivalSnapshot,sleep=sound.sleepTimer
        let revision=sound.sleepScheduleRevision,playback=sound.playbackControlIntent
        let tasks=store.tasks,tickets=store.focusTickets,routes=store.focusRouteTickets,last=store.lastRoutePlan
        let intention=store.focusIntention
        let wanted:AmbientScene=original == .window ? .rain:.window
        @MainActor func same(_ visual:AmbientScene)->Bool {
            routeTicketOwner.topLease==boardLease && board.viewIfLoaded?.window===window &&
                board.presentedViewController==nil && window.isKeyWindow && !window.isHidden &&
                departureDraft==draft && store.session==focus && store.arrivalSnapshot==arrival &&
                store.tasks==tasks && store.focusTickets==tickets && store.focusRouteTickets==routes &&
                store.lastRoutePlan==last && store.focusIntention==intention &&
                departureScene==visual &&
                (UserDefaults.standard.string(forKey:"scene.v1") ?? AmbientScene.rain.rawValue)==visual.rawValue &&
                sound.sleepTimer==sleep && sound.sleepScheduleRevision==revision &&
                sound.playbackControlIntent==playback && sound.previewSleepControlStopped() &&
                sound.previewDepartureWindowAudioUnchanged(audio,visual:visual)
        }
        @MainActor func boardReady(_ visual:AmbientScene)->Bool {
            same(visual) && departureWindowRequest==nil && artwork.previewAbsent && gallery.dismissed &&
                departureWindowOwner.topLease==nil && native.entry(scene:visual,board:board) != nil
        }
        @MainActor func open(_ visual:AmbientScene)->Bool {
            guard boardReady(visual),let entry=native.entry(scene:visual,board:board) else {return false}
            return entry()
        }
        @MainActor func inspecting(_ visual:AmbientScene)->Bool {
            same(visual) && departureWindowRequest?.scene==visual && departureWindowOwner.topLease != nil
        }
        departureOptions=true
        routeTicketScrollTarget=nil
        await Task.yield()
        routeTicketScrollTarget="departure-window-entry"
        guard await within({boardReady(original)}),open(original),
              await within({inspecting(original) && artwork.action(.inspect,scene:wanted,window:window) != nil}),
              let inspect=artwork.action(.inspect,scene:wanted,window:window) else {reject("actual entry or original card");return}
        inspect()
        guard await within({inspecting(original) && artwork.ready(scene:wanted,aspect:.portrait,window:window) != nil}),
              let first=artwork.ready(scene:wanted,aspect:.portrait,window:window),
              let oldUse=artwork.action(.select,scene:wanted,window:window,snapshot:first),
              let wide=artwork.action(.landscape,scene:wanted,window:window,snapshot:first) else {reject("actual portrait source fit");return}
        wide()
        guard await within({inspecting(original) && artwork.ready(scene:wanted,aspect:.landscape,window:window) != nil}),
              let second=artwork.ready(scene:wanted,aspect:.landscape,window:window),second != first,
              let back=artwork.action(.back,scene:wanted,window:window,snapshot:second),
              bridge.publish("departure-window-previewed") else {reject("actual wide source fit");return}
        back()
        guard await within({inspecting(original) && artwork.previewAbsent && gallery.closeAction != nil}),
              let dismissGallery=gallery.closeAction else {reject("actual harmless artwork return");return}
        dismissGallery()
        guard await within({boardReady(original)}) else {reject("actual cancelled board");return}
        oldUse()
        guard boardReady(original),bridge.publish("departure-window-cancelled"),open(original),
              await within({inspecting(original) && artwork.action(.inspect,scene:wanted,window:window) != nil}),
              let freshInspect=artwork.action(.inspect,scene:wanted,window:window) else {reject("actual old action or renewed entry");return}
        freshInspect()
        guard await within({inspecting(original) && artwork.ready(scene:wanted,aspect:.portrait,window:window) != nil}),
              let fresh=artwork.ready(scene:wanted,aspect:.portrait,window:window),fresh != first,
              let use=artwork.action(.select,scene:wanted,window:window,snapshot:fresh) else {reject("actual renewed artwork");return}
        use()
        guard await within({boardReady(wanted)}),bridge.publish("departure-window-ready"),
              await within({bridge.received("departure-window-captured")}),
              boardReady(wanted) else {reject("actual selected thumbnail and preserved board");return}
        use()
        guard boardReady(wanted),bridge.publish("departure-window-accepted"),open(wanted),
              await within({inspecting(wanted) && artwork.action(.inspect,scene:original,window:window) != nil}),
              let inspectOriginal=artwork.action(.inspect,scene:original,window:window) else {reject("actual current new board or stale use");return}
        inspectOriginal()
        guard await within({inspecting(wanted) && artwork.ready(scene:original,aspect:.portrait,window:window) != nil}),
              let restoreID=artwork.ready(scene:original,aspect:.portrait,window:window),
              let restore=artwork.action(.select,scene:original,window:window,snapshot:restoreID) else {reject("actual original artwork restore");return}
        restore()
        guard await within({boardReady(original)}) else {reject("actual original scene and draft restoration");return}
        restore()
        guard boardReady(original) else {reject("actual stale restore");return}
        departureOptions=false
        routeTicketScrollTarget="route-ticket-board-top"
        guard await within({same(original) && departureWindowRequest==nil && !departureOptions}),
              bridge.publish("departure-window-complete") else {reject("actual collapse and completion");return}
    }

    /// Independent real actions on the existing fixed 35-minute local
    /// draft. Only the remaining original cancel budget is available.
    @MainActor private func verifyBudgetRoute(bridge:PureControlsCaptureBridge,board:UIViewController,
                                               limit:ContinuousClock.Instant) async->Bool {
        let probe=RoutineBudgetRouteNativeSmoke.shared
        guard let intent=availableBudgetRoute,intent.plan.studyMinutes==[16,16],
              intent.plan.stopMinutes==3,intent.plan.totalMinutes==35 else {return false}
        let original=LiveActivityReturnSmokeSnapshot.capture(store:store,sound:sound)
        let audio=sound.previewSleepControlAudio(),silent=sound.previewSleepControlStopped()
        let revision=sound.sleepScheduleRevision,playback=sound.playbackControlIntent
        let tasks=store.tasks,goal=store.focusIntention,last=store.lastRoutePlan
        let singles=store.focusTickets,routes=store.focusRouteTickets,arrival=store.arrivalSnapshot
        @MainActor func unchanged()->Bool {
            LiveActivityReturnSmokeSnapshot.capture(store:store,sound:sound)==original &&
                sound.previewSleepControlAudio()==audio && sound.previewSleepControlStopped()==silent &&
                sound.sleepScheduleRevision==revision && sound.playbackControlIntent==playback &&
                store.tasks==tasks && store.focusIntention==goal && store.lastRoutePlan==last &&
                store.focusTickets==singles && store.focusRouteTickets==routes && store.arrivalSnapshot==arrival
        }
        @MainActor func within(_ condition:()->Bool) async->Bool {
            let components=ContinuousClock().now.duration(to:limit).components
            let remaining=Double(components.seconds)+Double(components.attoseconds)/1e18
            guard remaining>0 else {return false}
            return await bridge.wait(seconds:remaining,condition:condition)
        }
        @MainActor func safeOriginal()->Bool {
            budgetRequest==nil && budgetAdoption==nil && departureDraft==intent.draft && unchanged()
        }
        @MainActor func rejected(_ stage:String)->Bool {
            bridge.diagnostic("budget-rejected","stage=\(stage) same=\(unchanged()) original=\(departureDraft==intent.draft) "+probe.diagnostic)
            _=bridge.publish("budget-rejected")
            // Cancel a local preview without changing its still-original
            // draft. If it was adopted, only the real mounted restore
            // action may return that exact source draft.
            if departureDraft==intent.draft {clearBudgetRoute()}
            else if let request=budgetAdoption,
                    let restore=probe.action(.restore,request:request,plan:intent.plan,board:board) {_=restore()}
            journeyOptions=false
            routeTicketScrollTarget="route-ticket-board-top"
            return safeOriginal()
        }
        journeyOptions=true
        routeTicketScrollTarget=nil
        await Task.yield()
        routeTicketScrollTarget="time-budget-route"
        guard await within({probe.action(.entry,request:nil,plan:intent.plan,board:board) != nil && unchanged()}),
              let firstEntry=probe.action(.entry,request:nil,plan:intent.plan,board:board),firstEntry(),
              let first=budgetRequest,
              await within({probe.preview(first,board:board) && unchanged()}),
              bridge.publish("budget-preview"),
              await within({probe.action(.adopt,request:first,plan:intent.plan,board:board) != nil}),
              let staleAdopt=probe.action(.adopt,request:first,plan:intent.plan,board:board),
              await within({probe.action(.cancel,request:first,plan:intent.plan,board:board) != nil}),
              let cancel=probe.action(.cancel,request:first,plan:intent.plan,board:board),cancel(),safeOriginal(),
              !staleAdopt(),!firstEntry(),safeOriginal(),
              bridge.publish("budget-cancelled") else {return rejected("preview-cancel")}
        guard await within({probe.action(.entry,request:nil,plan:intent.plan,board:board) != nil}),
              let fresh=probe.action(.entry,request:nil,plan:intent.plan,board:board),fresh(),
              let second=budgetRequest,second.id != first.id,
              await within({probe.preview(second,board:board) && unchanged()}),
              await within({probe.action(.adopt,request:second,plan:intent.plan,board:board) != nil}),
              let adopt=probe.action(.adopt,request:second,plan:intent.plan,board:board),adopt(),
              await within({departureDraft==intent.preparedDraft && boardRenderedPlan == .route(intent.plan) &&
                  boardRenderedActionMinutes==35 && unchanged()}),
              !adopt(),!staleAdopt(),bridge.publish("budget-adopted"),
              await within({probe.action(.restore,request:second,plan:intent.plan,board:board) != nil}),
              let restore=probe.action(.restore,request:second,plan:intent.plan,board:board),
              restore(),safeOriginal(),!restore(),await within({
                  boardRenderedPlan==intent.draft.destination && boardRenderedActionMinutes==35 && safeOriginal()
              }),bridge.publish("budget-restored") else {return rejected("adopt-restore")}
        journeyOptions=false
        routeTicketScrollTarget="route-ticket-board-top"
        return safeOriginal()
    }

    /// The already proven native named-route editor remains the original
    /// gate. Only afterwards exercise real native Save/Cancel/Preview/Use
    /// and the local collection, without starting a clock or audio.
    @MainActor private func verifyRouteTicket(bridge:PureControlsCaptureBridge,plan:FocusRoutePlan,
                                              board:UIViewController) async->Bool {
        let category="DepartureBoardSmoke",probe=RoutineRouteTicketNativeSmoke.shared
        let originalTickets=store.focusRouteTickets,originalSingles=store.focusTickets
        let original=LiveActivityReturnSmokeSnapshot.capture(store:store,sound:sound)
        let originalAudio=sound.previewSleepControlAudio(),originalSilent=sound.previewSleepControlStopped()
        let originalRevision=sound.sleepScheduleRevision,originalPlayback=sound.playbackControlIntent
        let originalTasks=store.tasks,originalArrival=store.arrivalSnapshot,originalGoal=store.focusIntention
        let originalLast=store.lastRoutePlan,originalMessage=store.completionMessage,originalPulse=store.completionPulseID
        let originalPulseAt=store.completionPulseAt
        let defaults=UserDefaults.standard
        let originalBytes=defaults.data(forKey:FocusRouteTicket.storageKey)
        var fixture:FocusRouteTicket?
        @MainActor func unchanged()->Bool {
            LiveActivityReturnSmokeSnapshot.capture(store:store,sound:sound)==original &&
                sound.previewSleepControlAudio()==originalAudio && sound.previewSleepControlStopped()==originalSilent &&
                sound.sleepScheduleRevision==originalRevision && sound.playbackControlIntent==originalPlayback &&
                store.tasks==originalTasks && store.arrivalSnapshot==originalArrival && store.focusIntention==originalGoal &&
                store.lastRoutePlan==originalLast && store.focusTickets==originalSingles &&
                store.completionMessage==originalMessage && store.completionPulseID==originalPulse &&
                store.completionPulseAt==originalPulseAt
        }
        @MainActor func boardReady()->Bool {
            guard routeTicketOwner.active,routeTicketRequest==nil,probe.absent,
                  let window=board.viewIfLoaded?.window,window.isKeyWindow,
                  window.windowScene?.activationState == .foregroundActive,
                  let root=window.rootViewController else {return false}
            var top=root
            while let next=top.presentedViewController {top=next}
            return top===board && board.presentedViewController==nil && board.transitionCoordinator==nil &&
                !board.isBeingDismissed && !board.isBeingPresented
        }
        @MainActor func failure(_ stage:String)->Bool {
            let detail="stage=\(stage) board=\(boardReady()) owner=\(routeTicketOwner.active) sameState=\(unchanged()) storage=\(store.routeTicketStorageMatchesCurrent()) \(probe.diagnostic)"
            Logger(subsystem:"com.focushaven.study",category:category).error("route ticket native detail: \(detail,privacy:.public)")
            bridge.fail("actual route ticket rejected: "+stage,category:category)
            return false
        }
        // Only remove the exact newly-created fixture from this isolated
        // simulator. Never delete, replace or rewrite a pre-existing ticket.
        defer {
            if let fixture,store.focusRouteTickets==originalTickets+[fixture],
               let draft=departureDraft,
               let cleanup=FocusRouteTicketIntent(choice:.reuse(fixture),session:store.session,
                   arrival:store.arrivalSnapshot,draft:draft,tickets:store.focusRouteTickets),
               store.removeRouteTicket(request:cleanup,currentDraft:draft),
               let data=defaults.data(forKey:FocusRouteTicket.storageKey),
               FocusRouteTicket.decodedStorage(data)==originalTickets {
                // Restore the exact pre-fixture bytes only after proving
                // the newly-created ticket was the sole change.
                if let originalBytes {defaults.set(originalBytes,forKey:FocusRouteTicket.storageKey)}
                else if originalTickets.isEmpty {defaults.removeObject(forKey:FocusRouteTicket.storageKey)}
            }
        }
        guard unchanged(),boardReady(),store.routeTicketStorageMatchesCurrent(),
              originalTickets.count<FocusRouteTicket.maximumCount,
              !originalTickets.contains(where:{$0.plan==plan}) else {return failure("original-library")}
        journeyOptions=true
        routeTicketScrollTarget=nil
        await Task.yield()
        routeTicketScrollTarget="route-ticket-save"
        guard await bridge.wait(seconds:25,condition:{
                  probe.action(.saveEntry,plan:plan) != nil && unchanged()
              }),let openSave=probe.action(.saveEntry,plan:plan),openSave(),
              let cancelRequest=routeTicketRequest,
              await bridge.wait(seconds:25,condition:{probe.mounted(cancelRequest,board:board) && unchanged()}),
              let oldSave=probe.action(.primary,requestID:cancelRequest.id,plan:plan),
              let cancel=probe.action(.close,requestID:cancelRequest.id,plan:plan),
              bridge.publish("route-ticket-save-open"),cancel(),
              await bridge.wait(seconds:25,condition:{boardReady() && unchanged()}),
              !oldSave(),store.focusRouteTickets==originalTickets,
              defaults.data(forKey:FocusRouteTicket.storageKey)==originalBytes,
              bridge.publish("route-ticket-cancelled") else {return failure("native-cancel")}
        guard await bridge.wait(seconds:20,condition:{probe.action(.saveEntry,plan:plan) != nil}),
              let freshSave=probe.action(.saveEntry,plan:plan),freshSave(),let saveRequest=routeTicketRequest,
              await bridge.wait(seconds:25,condition:{probe.mounted(saveRequest,board:board) && unchanged()}),
              let save=probe.action(.primary,requestID:saveRequest.id,plan:plan),save(),
              store.focusRouteTickets.count==originalTickets.count+1,
              let saved=store.focusRouteTickets.last,saved.plan==plan,saved.title=="多站旅途",
              store.focusRouteTickets==originalTickets+[saved] else {return failure("native-save")}
        fixture=saved
        guard await bridge.wait(seconds:25,condition:{boardReady() && unchanged()}),
              let bytes=defaults.data(forKey:FocusRouteTicket.storageKey),
              FocusRouteTicket.decodedStorage(bytes)==originalTickets+[saved],
              store.routeTicketStorageMatchesCurrent(),bridge.publish("route-ticket-saved") else {
            return failure("persisted-exact-library")
        }

        // Change only the board's local draft before previewing the saved
        // route. A valid current selected task may be chosen locally, but
        // the recalled copy must be explicitly unlinked.
        selectProgram(.classic)
        if let task=store.selectedTask,let linked=FocusDepartureTaskSelection(task:task) {chosenTask=linked}
        routeTicketScrollTarget=nil
        routeTicketHorizontalTarget=nil
        await Task.yield()
        routeTicketScrollTarget="route-ticket-library"
        routeTicketHorizontalTarget=saved.id
        guard await bridge.wait(seconds:25,condition:{
                  probe.action(.reuseEntry,ticketID:saved.id,plan:plan) != nil && unchanged()
              }),let open=probe.action(.reuseEntry,ticketID:saved.id,plan:plan),open(),
              let preview=routeTicketRequest,
              await bridge.wait(seconds:25,condition:{probe.mounted(preview,board:board) && unchanged()}),
              let use=probe.action(.primary,requestID:preview.id,plan:plan),
              bridge.publish("route-ticket-preview-ready"),
              await bridge.wait(seconds:100,condition:{
                   guard bridge.received("route-ticket-preview-captured") else {return false}
                   if departureWindowSmokeLimit==nil {departureWindowSmokeLimit=ContinuousClock().now.advanced(by:.seconds(100))}
                   return true
               }),
              probe.mounted(preview,board:board),unchanged(),store.focusRouteTickets==originalTickets+[saved],
              use(),await bridge.wait(seconds:25,condition:{
                  boardReady() && unchanged() && routeDraft==plan && intention==plan.goal &&
                      chosenTask == .unlinked && departureDraft?.destination == .route(plan) &&
                      departureDraft?.taskSelection == .unlinked && boardRenderedPlan == .route(plan) &&
                      boardRenderedTask == .unlinked && boardRenderedActionMinutes==plan.totalMinutes
              }),!use(),store.focusRouteTickets==originalTickets+[saved],
              bridge.publish("route-ticket-prepared") else {return failure("native-preview-or-prepare")}

        guard let currentDraft=departureDraft,
              let cleanup=FocusRouteTicketIntent(choice:.reuse(saved),session:store.session,
                  arrival:store.arrivalSnapshot,draft:currentDraft,tickets:store.focusRouteTickets),
              store.focusRouteTickets==originalTickets+[saved],
              store.removeRouteTicket(request:cleanup,currentDraft:currentDraft),
              store.focusRouteTickets==originalTickets,unchanged() else {return failure("exact-fixture-cleanup")}
        if let data=defaults.data(forKey:FocusRouteTicket.storageKey),
           FocusRouteTicket.decodedStorage(data)==originalTickets {
            if let originalBytes {defaults.set(originalBytes,forKey:FocusRouteTicket.storageKey)}
            else if originalTickets.isEmpty {defaults.removeObject(forKey:FocusRouteTicket.storageKey)}
        }
        fixture=nil
        guard store.routeTicketStorageMatchesCurrent(),bridge.publish("route-ticket-complete") else {
            return failure("original-library-restored")
        }
        return true
    }
    #endif

    private func makeRouteEditorRequest()->RoutineRouteEditorRequest {
        RoutineRouteEditorRequest(plan:routeDraft ?? store.lastRoutePlan,
                                  goal:intention.isEmpty ? (store.lastRoutePlan?.goal ?? ""):intention)
    }

    private var routeChoice: some View {
        Button {
            if routeEditorRequest==nil,routeTicketRequest==nil {
                if budgetRequest != nil {clearBudgetRoute()}
                routeEditorRequest=makeRouteEditorRequest()
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "tram.fill")
                    .font(.title2).foregroundStyle(departureScene.accent)
                VStack(alignment: .leading, spacing: 5) {
                    Text(routeDraft == nil ? "规划多站旅途" : "已选择多站旅途")
                        .font(.headline)
                    if let route=routeDraft,let summary=FocusRoutePlanningSummary(plan:route,referenceDeparture:routeReference) {
                        Text("\(route.studyMinutes.count) 站 · 专注 \(summary.studyMinutes) 分钟 · 停靠 \(summary.stopMinutes) 分钟")
                            .font(.caption).foregroundStyle(.secondary)
                        Text(summary.conditionalArrivalLabel())
                            .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                    } else if let recent = store.lastRoutePlan {
                        Text("上次路线 · \(recent.studyMinutes.count) 站 · \(recent.totalMinutes) 分钟，可重新规划")
                            .font(.caption).foregroundStyle(.secondary)
                    } else {
                        Text("自定每站时长，途中停靠，准备好再出发")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 4)
                Image(systemName: routeDraft == nil ? "chevron.right" : "checkmark.circle.fill")
                    .foregroundStyle(departureScene.accent)
            }.padding(14).frame(maxWidth: .infinity, alignment: .leading)
                .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 20))
                .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(routeDraft != nil ? departureScene.accent : .white.opacity(0.10), lineWidth: routeDraft != nil ? 1.5 : 0.75) }
        }.buttonStyle(.plain)
            .accessibilityAddTraits(routeDraft != nil ? .isSelected : [])
    }

    private func clearBudgetRoute() {
        budgetRequest=nil;budgetAdoption=nil;budgetGeneration=UUID()
    }

    private var budgetOwnerReady:Bool {
        routineOwnerIsCurrent() && routeTicketOwner.active && journeyOptions &&
            pendingDeparture==nil && singleDurationRequest==nil && routeEditorRequest==nil &&
            routeTicketRequest==nil && editor==nil && pendingDeletion==nil
    }

    private var availableBudgetRoute:FocusBudgetRouteIntent? {
        guard let draft=departureDraft else {return nil}
        return FocusBudgetRouteIntent(session:store.session,arrival:store.arrivalSnapshot,draft:draft)
    }

    @discardableResult private func reviewBudgetRoute(_ intent:FocusBudgetRouteIntent,generation:UUID)->Bool {
        guard budgetOwnerReady,budgetRequest==nil,budgetAdoption==nil,budgetGeneration==generation,
              let owner=routeTicketOwner.lease,
              intent.mayAdopt(current:store.session,arrival:store.arrivalSnapshot,draft:departureDraft,tasks:store.tasks) else {return false}
        budgetRequest=RoutineBudgetRouteRequest(intent:intent,owner:owner,generation:generation)
        return true
    }

    @discardableResult private func cancelBudgetRoute(_ request:RoutineBudgetRouteRequest)->Bool {
        guard budgetRequest?.id==request.id,budgetGeneration==request.generation,
              budgetOwnerReady,routeTicketOwner.lease==request.owner else {return false}
        clearBudgetRoute();return true
    }

    @discardableResult private func adoptBudgetRoute(_ request:RoutineBudgetRouteRequest)->Bool {
        let intent=request.intent
        guard budgetRequest?.id==request.id,budgetGeneration==request.generation,
              budgetOwnerReady,routeTicketOwner.lease==request.owner,
              intent.mayAdopt(current:store.session,arrival:store.arrivalSnapshot,draft:departureDraft,tasks:store.tasks) else {return false}
        budgetRequest=nil;budgetAdoption=request
        routeDraft=intent.plan;routeReference = .now;ticketID=nil;singlePlan=nil;timeOrigin=nil
        departureRejected=false
        return true
    }

    @discardableResult private func restoreBudgetRoute(_ request:RoutineBudgetRouteRequest)->Bool {
        let intent=request.intent
        guard budgetAdoption?.id==request.id,budgetGeneration==request.generation,
              budgetOwnerReady,routeTicketOwner.lease==request.owner,
              intent.mayRestore(current:store.session,arrival:store.arrivalSnapshot,draft:departureDraft,tasks:store.tasks),
              case .single(let original)=intent.draft.destination else {return false}
        clearBudgetRoute();routeDraft=nil;ticketID=nil;singlePlan=original;timeOrigin=nil
        departureRejected=false
        return true
    }

    @ViewBuilder private var budgetRouteChoice:some View {
        if let request=budgetRequest {
            let plan=request.intent.plan
            VStack(alignment:.leading,spacing:8) {
                VStack(alignment:.leading,spacing:6) {
                    Text("本次时段 · \(plan.totalMinutes) 分钟").font(.headline)
                    Text(request.intent.reviewLabel).font(.subheadline.weight(.medium))
                    Text("专注 \(plan.studyMinutes.reduce(0,+)) 分钟，停靠 \(plan.totalMinutes-plan.studyMinutes.reduce(0,+)) 分钟。每站结束后需主动继续；额外等待会延后抵达。")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                }
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if RoutineBudgetRouteNativeSmoke.requested {
                        NativeScrollableControlProbe {id,view in
                            RoutineBudgetRouteNativeSmoke.shared.observe(id:id,view:view,part:.preview,request:request,
                                plan:plan,label:request.intent.reviewLabel,action:nil)
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
                let layout=dynamicType.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment:.leading,spacing:4)):AnyLayout(HStackLayout(spacing:8))
                layout {
                    Button {_=cancelBudgetRoute(request)} label: {
                        Text("取消").frame(minWidth:44,minHeight:44)
                    }.buttonStyle(.glass)
                    #if DEBUG && targetEnvironment(simulator)
                    .background {
                        if RoutineBudgetRouteNativeSmoke.requested {
                            NativeScrollableControlProbe {id,view in
                                RoutineBudgetRouteNativeSmoke.shared.observe(id:id,view:view,part:.cancel,request:request,
                                    plan:plan,label:nil,action:{cancelBudgetRoute(request)})
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
                    Button {_=adoptBudgetRoute(request)} label: {
                        Label("采用这份安排",systemImage:"checkmark").frame(minWidth:44,minHeight:44)
                    }.buttonStyle(.glassProminent).tint(departureScene.accent)
                    #if DEBUG && targetEnvironment(simulator)
                    .background {
                        if RoutineBudgetRouteNativeSmoke.requested {
                            NativeScrollableControlProbe {id,view in
                                RoutineBudgetRouteNativeSmoke.shared.observe(id:id,view:view,part:.adopt,request:request,
                                    plan:plan,label:nil,action:{adoptBudgetRoute(request)})
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
                }
            }.padding(12).frame(maxWidth:.infinity,alignment:.leading)
                .background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:18))
                .id("time-budget-route")
        } else if let request=budgetAdoption {
            Button {_=restoreBudgetRoute(request)} label: {
                Label("恢复原 \(request.intent.plan.totalMinutes) 分钟单段",systemImage:"arrow.uturn.backward")
                    .font(.caption.weight(.medium)).frame(minWidth:44,minHeight:44)
            }.buttonStyle(.glass).tint(departureScene.accent)
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if RoutineBudgetRouteNativeSmoke.requested {
                    NativeScrollableControlProbe {id,view in
                        RoutineBudgetRouteNativeSmoke.shared.observe(id:id,view:view,part:.restore,request:request,
                            plan:request.intent.plan,label:nil,action:{restoreBudgetRoute(request)})
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
            .id("time-budget-route")
        } else if let intent=availableBudgetRoute {
            let generation=budgetGeneration
            Button {_=reviewBudgetRoute(intent,generation:generation)} label: {
                Label("把这 \(intent.plan.totalMinutes) 分钟分成 \(intent.plan.studyMinutes.count) 站",systemImage:"tram.fill")
                    .font(.caption.weight(.medium)).frame(minWidth:44,minHeight:44)
            }.buttonStyle(.glass).tint(departureScene.accent)
                .accessibilityHint("先查看每站与停靠安排，不自动出发")
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if RoutineBudgetRouteNativeSmoke.requested {
                    NativeScrollableControlProbe {id,view in
                        RoutineBudgetRouteNativeSmoke.shared.observe(id:id,view:view,part:.entry,request:nil,
                            plan:intent.plan,label:nil,action:{reviewBudgetRoute(intent,generation:generation)})
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
            .id("time-budget-route")
        }
    }

    private var preparedRouteForTicket:FocusRoutePlan? {
        guard let draft=departureDraft,case .route(let plan)=draft.destination,plan.isValid else {return nil}
        return plan
    }
    private var routeTicketCurrent:Bool {
        guard let request=routeTicketRequest else {return false}
        return routineOwnerIsCurrent() && routeTicketOwner.active && store.routeTicketStorageMatchesCurrent() &&
            request.intent.matches(current:store.session,arrival:store.arrivalSnapshot,
                draft:departureDraft,tickets:store.focusRouteTickets)
    }
    @discardableResult private func openRouteTicket(_ choice:FocusRouteTicketIntent.Choice)->Bool {
        guard routineOwnerIsCurrent(),routeTicketOwner.active,routeTicketRequest==nil,
              pendingDeparture==nil,singleDurationRequest==nil,routeEditorRequest==nil,editor==nil,budgetRequest==nil,
              pendingDeletion==nil,store.routeTicketStorageMatchesCurrent(),let draft=departureDraft,
              let intent=FocusRouteTicketIntent(choice:choice,session:store.session,arrival:store.arrivalSnapshot,
                draft:draft,tickets:store.focusRouteTickets) else {departureRejected=true;return false}
        routeTicketRequest=RoutineRouteTicketRequest(intent:intent)
        departureRejected=false
        return true
    }
    private func cancelRouteTicket(_ id:UUID)->Bool {
        guard routeTicketRequest?.id==id else {return false}
        routeTicketRequest=nil
        return true
    }
    @discardableResult private func applyRouteTicket(_ request:RoutineRouteTicketRequest,title:String)->Bool {
        guard routeTicketRequest?.id==request.id,routeTicketCurrent else {return false}
        switch request.intent.choice {
        case .save:
            guard store.saveRouteTicket(title:title,request:request.intent,currentDraft:departureDraft) else {return false}
        case .reuse:
            guard let next=request.intent.recalledDraft(),case .route(let plan)=next.destination else {return false}
            // An independent draft, never an automatic start or old task link.
            clearBudgetRoute()
            routeDraft=plan;routeReference = .now;ticketID=nil;singlePlan=nil;timeOrigin=nil
            intention=next.intention;chosenTask = .unlinked
        }
        routeTicketRequest=nil
        departureRejected=false
        return true
    }
    @discardableResult private func removeRouteTicket(_ request:RoutineRouteTicketRequest)->Bool {
        guard routeTicketRequest?.id==request.id,routeTicketCurrent,
              store.removeRouteTicket(request:request.intent,currentDraft:departureDraft) else {return false}
        routeTicketRequest=nil
        return true
    }

    private var routeTicketShelf:some View {
        VStack(alignment:.leading,spacing:8) {
            if let plan=preparedRouteForTicket {
                let duplicate=store.focusRouteTickets.contains(where:{$0.plan==plan})
                Button {_=openRouteTicket(.save(plan))} label: {
                    Label(duplicate ? "这份多站路线已收藏":"收藏这份多站路线",systemImage:"bookmark")
                        .font(.caption.weight(.medium)).frame(minWidth:44,minHeight:44)
                }.buttonStyle(.glass).tint(departureScene.accent)
                    .disabled(duplicate || store.focusRouteTickets.count>=FocusRouteTicket.maximumCount ||
                              !store.routeTicketStorageAvailable || store.session.isRunning)
                    .accessibilityHint("只保存路线设定，不保存任务关联或开始专注")
                    .id("route-ticket-save")
                    #if DEBUG && targetEnvironment(simulator)
                    .background {
                        if ProcessInfo.processInfo.arguments.contains("--departure-board-token") {
                            NativeControlMountProbe {id,view in
                                RoutineRouteTicketNativeSmoke.shared.observe(id:id,part:.saveEntry,requestID:nil,
                                    ticketID:nil,plan:plan,view:view,action:{openRouteTicket(.save(plan))})
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
            }
            if !store.routeTicketStorageAvailable {
                Text("多站收藏暂不可读取，原数据未改。").font(.caption).foregroundStyle(.secondary)
            } else if !store.focusRouteTickets.isEmpty {
                Text("多站旅票").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                ScrollViewReader {shelfScroll in
                    ScrollView(.horizontal) {
                        HStack(spacing:10) {
                            ForEach(store.focusRouteTickets) {ticket in routeTicketTile(ticket).id(ticket.id)}
                        }.padding(.vertical,2)
                    }.scrollIndicators(.hidden)
                    #if DEBUG && targetEnvironment(simulator)
                    .onChange(of:routeTicketHorizontalTarget) {_,target in
                        if let target {shelfScroll.scrollTo(target,anchor:.center)}
                    }
                    #endif
                }
            }
            if store.focusRouteTickets.count>=FocusRouteTicket.maximumCount {
                Text("多站收藏已满（3张），可在旅票预览中删除。")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }.id("route-ticket-library")
    }

    private func routeTicketTile(_ ticket:FocusRouteTicket)->some View {
        let plan=ticket.plan
        let names=plan.studyMinutes.indices.map{plan.stationName(at:$0+1) ?? "第\($0+1)站"}.joined(separator:" · ")
        return Button {_=openRouteTicket(.reuse(ticket))} label: {
            VStack(alignment:.leading,spacing:5) {
                Label(ticket.title,systemImage:"tram.fill").font(.subheadline.weight(.medium))
                    .lineLimit(1).foregroundStyle(departureScene.accent)
                HStack(alignment:.firstTextBaseline,spacing:4) {
                    Text("\(plan.totalMinutes)").font(.system(size:28,weight:.light,design:.rounded)).monospacedDigit()
                    Text("分钟计划").font(.caption).foregroundStyle(.secondary)
                }
                Text(names).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                Text("预览各站").font(.caption.weight(.medium)).foregroundStyle(departureScene.accent)
            }.frame(width:174,alignment:.leading).frame(minHeight:96,alignment:.leading).padding(12)
                .background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:20))
                .overlay {RoundedRectangle(cornerRadius:20).strokeBorder(.white.opacity(0.10),lineWidth:0.75)}
        }.buttonStyle(.plain).disabled(store.session.isRunning)
            .accessibilityLabel("\(ticket.title)，\(plan.studyMinutes.count)站，计划\(plan.totalMinutes)分钟，预览")
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if ProcessInfo.processInfo.arguments.contains("--departure-board-token") {
                    NativeControlMountProbe {id,view in
                        RoutineRouteTicketNativeSmoke.shared.observe(id:id,part:.reuseEntry,requestID:nil,
                            ticketID:ticket.id,plan:plan,view:view,action:{openRouteTicket(.reuse(ticket))})
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
    }

    private var ticketShelf: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label("我的旅途", systemImage: "ticket").font(.headline)
                Spacer()
                Button {
                    editor = FocusTicketEditorRequest(ticket: nil)
                } label: {
                    Label("新建票卡", systemImage: "plus").font(.subheadline.weight(.medium))
                }
                .buttonStyle(.glass).tint(departureScene.accent)
                .disabled(store.focusTickets.count >= FocusTicket.maximumCount)
            }
            if store.focusTickets.isEmpty {
                Text("将经常学习的目标和时长保存为票卡，下次直接出发。")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(store.focusTickets) { ticket in
                            ticketTile(ticket)
                        }
                    }.padding(.vertical, 2)
                }.scrollIndicators(.hidden)
            }
            if store.focusTickets.count >= FocusTicket.maximumCount {
                Text("已保存 6 张票卡，编辑或删除后可新建。")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            routeTicketShelf
        }
    }

    private func selectTicket(_ ticket: FocusTicket) {
        withAnimation(elaborate ? .spring(response:0.35,dampingFraction:0.88) : nil) {
            clearBudgetRoute()
            ticketID = ticket.id
            routeDraft = nil
            singlePlan=nil
            intention = ticket.goal
        }
    }

    private func ticketTile(_ ticket: FocusTicket) -> some View {
        let active = ticketID == ticket.id
        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Image(systemName: active ? "checkmark.circle.fill" : "ticket")
                    .foregroundStyle(departureScene.accent)
                Text(ticket.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                Spacer(minLength: 4)
                Menu {
                    Button("编辑", systemImage: "pencil") { editor = FocusTicketEditorRequest(ticket: ticket) }
                    Button(role: .destructive) { pendingDeletion = ticket } label: { Label("删除", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis.circle").font(.title3).foregroundStyle(.secondary)
                }.accessibilityLabel("管理\(ticket.title)票卡")
            }
            Button {
                selectTicket(ticket)
            } label: {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(ticket.minutes)").font(.system(size: 30, weight: .light, design: .rounded)).monospacedDigit()
                        Text("分钟").font(.caption).foregroundStyle(.secondary)
                    }
                    Text(ticket.goal.isEmpty ? "自由设定本次目标" : ticket.goal)
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain)
                .accessibilityLabel("\(ticket.title)，\(ticket.minutes)分钟，\(ticket.goal)")
                .accessibilityAddTraits(active ? .isSelected : [])
        }.padding(12)
            .frame(width: 180, alignment: .leading)
            .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 20))
            .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(active ? departureScene.accent : .white.opacity(0.10), lineWidth: active ? 1.5 : 0.75) }
    }
    private func selectProgram(_ program:FocusProgram) {
        withAnimation(elaborate ? .spring(response:0.35,dampingFraction:0.88):nil) {
            clearBudgetRoute()
            selected=program;ticketID=nil;routeDraft=nil;singlePlan=nil
        }
    }

    private func routineOwnerIsCurrent()->Bool {
        (FocusWorkspaceMode(rawValue:UserDefaults.standard.string(forKey:"workspace.mode") ?? "") ?? .focus) == .focus &&
            scenePhase == .active
    }

    private func requestSingleDuration() {
        guard routineOwnerIsCurrent(),pendingDeparture==nil,singleDurationRequest==nil,routeTicketRequest==nil else {return}
        if budgetRequest != nil {clearBudgetRoute()}
        var request=RoutineSingleDurationRequest(minutes:min(240,max(1,departureMinutes)),
            originalDraft:departureDraft,session:store.session,arrival:store.arrivalSnapshot)
        #if DEBUG && targetEnvironment(simulator)
        if let choice=customSmokeChoice,let owner=RoutineDurationSmokeRequest.currentBoard() {
            request.preview=RoutineDurationSmokeRequest(choice:choice,board:owner)
        }
        #endif
        singleDurationRequest=request
    }

    private func applySingleDuration(_ minutes:Int,request:RoutineSingleDurationRequest) {
        guard let plan=FocusSingleDeparture(minutes:minutes) else {departureRejected=true;return}
        _=applySinglePlan(plan,request:request)
    }

    @discardableResult private func applySinglePlan(_ plan:FocusSingleDeparture,request:RoutineSingleDurationRequest)->Bool {
        let now=Date.now
        #if DEBUG && targetEnvironment(simulator)
        if customSmokeChoice != nil {
            customSmokeApplyDetails="owner=\(routineOwnerIsCurrent()) request=\(singleDurationRequest?.id==request.id) focus=\(request.session==store.session) receipt=\(request.arrival==store.arrivalSnapshot) originalDraft=\(request.originalDraft==departureDraft) future=\(request.session.deadline.map{now<$0} ?? true) planValid=\(plan.permits(at:now))"
        }
        #endif
        guard routineOwnerIsCurrent(),singleDurationRequest?.id==request.id,
              request.session==store.session,request.arrival==store.arrivalSnapshot,
              request.originalDraft==departureDraft,
              request.session.deadline.map({now<$0}) ?? true,
              plan.permits(at:now) else {
            departureRejected=true;return false
        }
        withAnimation(elaborate ? .spring(response:0.35,dampingFraction:0.88):nil) {
            clearBudgetRoute()
            singlePlan=plan;ticketID=nil;routeDraft=nil
            timeOrigin=plan.arrivalReference==nil ? nil:request
        }
        departureRejected=false
        return true
    }

    private func timePreparationCurrent(_ intent:FocusDepartureIntent,at now:Date)->Bool {
        guard case .single(let plan)=intent.draft.destination,plan.arrivalReference != nil else {return true}
        guard let origin=timeOrigin,
              origin.session==store.session,origin.arrival==store.arrivalSnapshot,
              routineOwnerIsCurrent() else {return false}
        return plan.permits(at:now)
    }

    private func programTile(_ program:FocusProgram)->some View {
        let active=routeDraft == nil && ticketID == nil && singlePlan==nil && selected==program
        return Button {selectProgram(program)} label: {
            HStack(spacing:8) {
                Image(systemName:program.symbol).font(.subheadline.weight(.medium)).foregroundStyle(departureScene.accent)
                VStack(alignment:.leading,spacing:3) {
                    Text("\(program.minutes) 分钟").font(.system(.title3,design:.rounded).weight(.medium)).monospacedDigit()
                    Text(program.title).font(.caption.weight(.medium))
                }
                Spacer(minLength:0)
                if active {Image(systemName:"checkmark.circle.fill").font(.caption).foregroundStyle(departureScene.accent)}
            }.frame(maxWidth:.infinity,minHeight:48,alignment:.leading).padding(10)
                .background(.white.opacity(0.045),in:RoundedRectangle(cornerRadius:15))
                .overlay {
                    if active {
                        if elaborate {
                            RoundedRectangle(cornerRadius:15).strokeBorder(departureScene.accent.opacity(0.85),lineWidth:1.5)
                                .matchedGeometryEffect(id:"routine-frame",in:selection)
                        } else {RoundedRectangle(cornerRadius:15).strokeBorder(departureScene.accent,lineWidth:1.5)}
                    } else {RoundedRectangle(cornerRadius:15).strokeBorder(.white.opacity(0.10),lineWidth:1)}
                }.contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityLabel(program.title+"，\(program.minutes)分钟")
            .accessibilityHint(program.mode == .pomodoro ? "专注后有\(program.shortRest)分钟休息；"+program.subtitle:program.subtitle)
            .accessibilityAddTraits(active ? .isSelected:[])
    }
    private func requestDeparture(_ intent:FocusDepartureIntent,displayedScene:AmbientScene,sceneRevision:UUID) {
        let now=Date.now
        store.tick(now:now)
        guard scenePhase == .active,departureWindowRequest==nil,
              sceneRevision==departureSceneRevision,departureScene==displayedScene,actualDepartureScene==displayedScene,
              routeTicketRequest==nil,budgetRequest==nil,timePreparationCurrent(intent,at:now),
              intent.permits(current:store.session,tickets:store.focusTickets,currentDraft:departureDraft,
                             confirmed:true,at:now,tasks:store.tasks) else {
            departureRejected=true;return
        }
        departureRejected=false
        if intent.requiresConfirmation(at:now) {pendingDeparture=RoutinePendingDeparture(intent:intent,scene:displayedScene,sceneRevision:sceneRevision)}
        else {start(intent,displayedScene:displayedScene,sceneRevision:sceneRevision,confirmed:false)}
    }
    private func start(_ intent:FocusDepartureIntent,displayedScene:AmbientScene,sceneRevision:UUID,confirmed:Bool) {
        pendingDeparture=nil
        let now=Date.now
        store.tick(now:now)
        guard scenePhase == .active,departureWindowRequest==nil,
              sceneRevision==departureSceneRevision,departureScene==displayedScene,actualDepartureScene==displayedScene,
              routeTicketRequest==nil,budgetRequest==nil,timePreparationCurrent(intent,at:now),
              store.depart(intent,currentDraft:departureDraft,confirmed:confirmed,at:now) else {
            departureRejected=true;return
        }
        // Only a successfully validated, explicitly requested new departure
        // can use its original sound/fullscreen choices.
        if intent.draft.withSound {sound.startPlaybackIfIdle(scene:displayedScene)}
        onStarted(intent.draft.enterImmersive)
        dismiss()
    }
}

#if DEBUG && targetEnvironment(simulator)
/// Native user controls, actual preview rows and exact request identity.
@MainActor private final class RoutineRouteTicketNativeSmoke {
    static let shared=RoutineRouteTicketNativeSmoke()
    enum Part:Hashable {case saveEntry,reuseEntry,primary,close}
    private struct Control {
        let requestID:UUID?
        let ticketID:UUID?
        let plan:FocusRoutePlan
        weak var view:UIView?
        let action:@MainActor ()->Bool
    }
    private struct Summary {
        let requestID:UUID
        let plan:FocusRoutePlan
        weak var view:UIView?
    }
    private struct Row {
        let requestID:UUID
        let station:Int
        let minutes:Int
        let name:String
        weak var view:UIView?
    }
    private var controls:[Part:[UUID:Control]]=[:]
    private var summaries:[UUID:Summary]=[:]
    private var rows:[UUID:Row]=[:]
    func observe(id:UUID,part:Part,requestID:UUID?,ticketID:UUID?,plan:FocusRoutePlan,
                 view:UIView?,action:@escaping @MainActor ()->Bool) {
        if let view {controls[part,default:[:]][id]=Control(requestID:requestID,ticketID:ticketID,
            plan:plan,view:view,action:action)}
        else {controls[part]?[id]=nil}
    }
    func summary(id:UUID,requestID:UUID,plan:FocusRoutePlan,view:UIView?) {
        if let view {summaries[id]=Summary(requestID:requestID,plan:plan,view:view)} else {summaries[id]=nil}
    }
    func row(id:UUID,requestID:UUID,station:Int,minutes:Int,name:String,view:UIView?) {
        if let view {rows[id]=Row(requestID:requestID,station:station,minutes:minutes,name:name,view:view)}
        else {rows[id]=nil}
    }
    private func visible(_ view:UIView,minimum:CGFloat)->Bool {
        guard let window=view.window,window.isKeyWindow,!window.isHidden,
              window.windowScene?.activationState == .foregroundActive,
              UIApplication.shared.applicationState == .active,
              view.bounds.width>=minimum,view.bounds.height>=minimum else {return false}
        let frame=view.convert(view.bounds,to:window)
        guard window.bounds.insetBy(dx:-1,dy:-1).contains(frame) else {return false}
        var parent:UIView?=view
        while let ancestor=parent {
            guard !ancestor.isHidden,ancestor.alpha>0.01 else {return false}
            if ancestor.clipsToBounds &&
                !ancestor.convert(ancestor.bounds,to:window).insetBy(dx:-1,dy:-1).contains(frame) {return false}
            parent=ancestor.superview
        }
        return true
    }
    func action(_ part:Part,requestID:UUID?=nil,ticketID:UUID?=nil,
                plan:FocusRoutePlan)->(@MainActor ()->Bool)? {
        let entries=(controls[part] ?? [:]).values.filter {
            $0.requestID==requestID && $0.ticketID==ticketID && $0.plan==plan
        }
        guard entries.count==1,let entry=entries.first,let view=entry.view,visible(view,minimum:44) else {return nil}
        return entry.action
    }
    func mounted(_ request:RoutineRouteTicketRequest,board:UIViewController)->Bool {
        guard summaries.count==1,let summary=summaries.values.first,
              summary.requestID==request.id,summary.plan==request.plan,
              let view=summary.view,visible(view,minimum:1),let window=view.window,
              let root=window.rootViewController else {return false}
        var top=root
        var sawBoard=top===board
        while let next=top.presentedViewController {top=next;sawBoard=sawBoard || top===board}
        guard sawBoard,top !== board,let content=top.viewIfLoaded,
              content.window===window,view.isDescendant(of:content),
              top.transitionCoordinator==nil,!top.isBeingPresented,!top.isBeingDismissed,
              rows.count==request.plan.studyMinutes.count,
              action(.primary,requestID:request.id,plan:request.plan) != nil,
              action(.close,requestID:request.id,plan:request.plan) != nil else {return false}
        return request.plan.studyMinutes.indices.allSatisfy {index in
            let matching=rows.values.filter{$0.requestID==request.id && $0.station==index+1}
            guard matching.count==1,let row=matching.first,let rowView=row.view,visible(rowView,minimum:1) else {return false}
            return row.minutes==request.plan.studyMinutes[index] &&
                row.name==(request.plan.stationName(at:index+1) ?? "第\(index+1)站")
        }
    }
    var absent:Bool {summaries.isEmpty && rows.isEmpty &&
        (controls[.primary] ?? [:]).isEmpty && (controls[.close] ?? [:]).isEmpty}
    var diagnostic:String {
        "save=\(controls[.saveEntry]?.count ?? 0) reuse=\(controls[.reuseEntry]?.count ?? 0) primary=\(controls[.primary]?.count ?? 0) close=\(controls[.close]?.count ?? 0) summary=\(summaries.count) rows=\(rows.count)"
    }
}
#endif

/// Static itinerary preview. All station times are plan values, not a
/// running timer or learned minutes. Explicit save/use/delete owns the
/// original board request; Cancel and swipe have no write.
@MainActor private struct FocusRouteTicketSheet:View {
    let request:RoutineRouteTicketRequest
    let accent:Color
    let onPrimary:@MainActor (String)->Bool
    let onCancel:@MainActor ()->Bool
    let onRemove:@MainActor ()->Bool
    @State private var title="多站旅途"
    @State private var rejected=false
    @State private var deleteRequested=false
    private var plan:FocusRoutePlan {request.plan}
    private var saved:FocusRouteTicket? {
        if case .reuse(let ticket)=request.intent.choice {return ticket}
        return nil
    }
    private var canApply:Bool {
        saved != nil || FocusRouteTicket(title:title,plan:plan) != nil
    }
    private func confirm()->Bool {
        guard canApply,onPrimary(title) else {rejected=true;return false}
        return true
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:15) {
                if saved==nil {
                    TextField("多站旅票名称",text:$title)
                        .font(.system(.title3,design:.rounded).weight(.medium))
                        .padding(12).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:15))
                        .accessibilityLabel("多站旅票名称")
                    if !canApply {Text("名称最多24字，不使用换行或控制字符。").font(.caption).foregroundStyle(.secondary)}
                }
                summary
                VStack(alignment:.leading,spacing:12) {
                    ForEach(plan.studyMinutes.indices,id:\.self) {index in station(index)}
                }.padding(14).background(.white.opacity(0.045),in:RoundedRectangle(cornerRadius:20))
                if !plan.goal.isEmpty {
                    Text("默认目的地").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Text(plan.goal).font(.subheadline).fixedSize(horizontal:false,vertical:true)
                }
                Text("这是计划时长。每段结束仍须手动续程；停靠不计专注。\n本地收藏不保存任务关联、历史、声音或窗景，也不进入原学习备份。")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                if saved != nil {
                    Button(role:.destructive) {deleteRequested=true} label: {
                        Label("删除这张多站旅票",systemImage:"trash")
                            .font(.caption).frame(minHeight:44)
                    }
                }
            }.padding(20).frame(maxWidth:550,alignment:.leading).frame(maxWidth:.infinity)
        }.scrollIndicators(.hidden).scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge:.top,spacing:0) {header}
            .safeAreaInset(edge:.bottom,spacing:0) {primary}
            .confirmationDialog("删除这张多站旅票？",isPresented:$deleteRequested,titleVisibility:.visible) {
                Button("删除旅票",role:.destructive) {if !onRemove() {rejected=true}}
                Button("取消",role:.cancel) {}
            } message:{Text("仅移除这份本地收藏，不改变当前草稿或已完成的学习记录。")}
            .alert("当前准备已变化或无法保存",isPresented:$rejected) {
                Button("好",role:.cancel) {}
            } message:{Text("请回到出发准备重新打开旅票。")}
    }
    private var header:some View {
        HStack(spacing:12) {
            Text(saved?.title ?? "收藏多站旅途").font(.system(.headline,design:.rounded))
                .accessibilityAddTraits(.isHeader).fixedSize(horizontal:false,vertical:true)
            Spacer(minLength:4)
            Button {_=onCancel()} label: {
                Text("取消").font(.subheadline.weight(.medium)).frame(minWidth:44,minHeight:44)
            }.buttonStyle(.glass)
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if ProcessInfo.processInfo.arguments.contains("--departure-board-token") {
                        NativeControlMountProbe {id,view in
                            RoutineRouteTicketNativeSmoke.shared.observe(id:id,part:.close,requestID:request.id,
                                ticketID:nil,plan:plan,view:view,action:onCancel)
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
        }.padding(.horizontal,20).padding(.vertical,5).frame(maxWidth:550)
            .frame(maxWidth:.infinity).background(.regularMaterial)
    }
    private var summary:some View {
        let study=plan.studyMinutes.reduce(0,+),stops=plan.totalMinutes-plan.studyMinutes.reduce(0,+)
        return VStack(alignment:.leading,spacing:4) {
            Text("\(plan.studyMinutes.count) 站 · 计划合计").font(.caption.weight(.medium)).foregroundStyle(.secondary)
            HStack(alignment:.firstTextBaseline,spacing:5) {
                Text("\(plan.totalMinutes)").font(.system(.largeTitle,design:.rounded).weight(.light)).monospacedDigit()
                Text("分钟").font(.caption).foregroundStyle(.secondary)
            }.foregroundStyle(accent)
            Text("专注 \(study) 分钟 · 停靠 \(stops) 分钟").font(.subheadline).foregroundStyle(.secondary)
        }.frame(maxWidth:.infinity,alignment:.leading)
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if ProcessInfo.processInfo.arguments.contains("--departure-board-token") {
                    NativeControlMountProbe(minimum:1) {id,view in
                        RoutineRouteTicketNativeSmoke.shared.summary(id:id,requestID:request.id,plan:plan,view:view)
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
    }
    private func station(_ index:Int)->some View {
        let name=plan.stationName(at:index+1) ?? "第\(index+1)站"
        return HStack(alignment:.top,spacing:10) {
            Image(systemName:index==plan.studyMinutes.count-1 ? "flag.checkered":"circle.inset.filled")
                .foregroundStyle(accent).frame(width:22)
            VStack(alignment:.leading,spacing:3) {
                Text(name).font(.subheadline.weight(.medium)).fixedSize(horizontal:false,vertical:true)
                Text("第\(index+1)站 · 专注\(plan.studyMinutes[index])分钟")
                    .font(.caption).foregroundStyle(.secondary)
                if index<plan.studyMinutes.count-1,plan.stopMinutes>0 {
                    Text("之后停靠\(plan.stopMinutes)分钟").font(.caption2).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength:0)
        }.frame(maxWidth:.infinity,alignment:.leading)
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if ProcessInfo.processInfo.arguments.contains("--departure-board-token") {
                    NativeControlMountProbe(minimum:1) {id,view in
                        RoutineRouteTicketNativeSmoke.shared.row(id:id,requestID:request.id,station:index+1,
                            minutes:plan.studyMinutes[index],name:name,view:view)
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
    }
    private var primary:some View {
        Button {_=confirm()} label: {
            Label(saved==nil ? "保存旅票":"使用这份路线",systemImage:saved==nil ? "bookmark":"tram")
                .font(.headline).frame(maxWidth:.infinity,minHeight:44)
        }.buttonStyle(.glassProminent).tint(accent).disabled(!canApply)
            .accessibilityHint(saved==nil ? "只收藏本地路线，不开始计时":"复制为本次准备，不沿用原任务关联，不开始计时")
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if ProcessInfo.processInfo.arguments.contains("--departure-board-token") {
                    NativeControlMountProbe {id,view in
                        RoutineRouteTicketNativeSmoke.shared.observe(id:id,part:.primary,requestID:request.id,
                            ticketID:nil,plan:plan,view:view,action:confirm)
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
            .padding(.horizontal,20).padding(.vertical,8).frame(maxWidth:550)
            .frame(maxWidth:.infinity).background(.regularMaterial)
    }
}

/// The editor works on a private draft. Dismissing it without save is inert.
private struct FocusTicketEditorRequest: Identifiable {
    let id = UUID()
    let ticket: FocusTicket?
}

private struct FocusTicketEditor: View {
    let ticket: FocusTicket?
    let accent: Color
    let save: (FocusTicket) -> Bool
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var minutes: Int
    @State private var goal: String
    @State private var saveError = false

    init(ticket: FocusTicket?, accent: Color, save: @escaping (FocusTicket) -> Bool) {
        self.ticket = ticket
        self.accent = accent
        self.save = save
        _title = State(initialValue: ticket?.title ?? "")
        _minutes = State(initialValue: ticket?.minutes ?? 25)
        _goal = State(initialValue: ticket?.goal ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("旅途名称") {
                    TextField("例如：数学晚自习", text: $title)
                        .onChange(of: title) { _, value in if value.count > 24 { title = String(value.prefix(24)) } }
                }
                Section("专注时长") {
                    Stepper(value: $minutes, in: 1...240) {
                        Text("\(minutes) 分钟").monospacedDigit()
                    }
                    ScrollView(.horizontal) {
                        HStack {
                            ForEach([15, 25, 45, 60, 90], id: \.self) { duration in
                                Button("\(duration)m") { minutes = duration }
                                    .buttonStyle(.bordered).tint(minutes == duration ? accent : Color.secondary)
                            }
                        }
                    }.scrollIndicators(.hidden)
                }
                Section("默认目的地") {
                    TextField("例如：完成三道解析几何题", text: $goal, axis: .vertical)
                        .lineLimit(2...4)
                        .onChange(of: goal) { _, value in if value.count > 80 { goal = String(value.prefix(80)) } }
                    Text("目标仅保存在此设备。出发前仍可修改，保存不会开始计时或播放声音。")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }.scrollDismissesKeyboard(.interactively)
                .navigationTitle(ticket == nil ? "新建旅途票卡" : "编辑旅途票卡")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("保存") {
                            guard let value = FocusTicket(id: ticket?.id ?? UUID(), title: title, minutes: minutes, goal: goal) else { return }
                            if save(value) { dismiss() } else { saveError = true }
                        }.disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
        }.alert("无法保存票卡", isPresented: $saveError) {
            Button("好", role: .cancel) {}
        } message: { Text("最多可保存六张票卡，请先删除不需要的票卡。") }
    }
}

#if DEBUG && targetEnvironment(simulator)
/// Immutable action + exact weak original board/child evidence. The
/// sheet item carries this before SwiftUI presentation, not a separate
/// mutable action State which the first content evaluation could miss.
@MainActor private final class RouteNameSmokeRequest {
    let action:RouteNameSmokeAction
    private weak var board:UIViewController?
    private weak var mountedView:UIView?
    private var mountedID:UUID?
    init(action:RouteNameSmokeAction,board:UIViewController) {
        self.action=action;self.board=board
    }
    func observe(id:UUID,view:UIView?) {
        if let view {mountedID=id;mountedView=view}
        else if mountedID==id {mountedID=nil;mountedView=nil}
    }
    func actualEditor()->UIViewController? {
        guard let board,let view=mountedView,let window=view.window,
              UIApplication.shared.applicationState == .active,
              window.windowScene?.activationState == .foregroundActive,window.isKeyWindow,
              let root=window.rootViewController else {return nil}
        var top=root
        var sawBoard=top===board
        while let next=top.presentedViewController {top=next;sawBoard=sawBoard || top===board}
        guard sawBoard,top !== board,let content=top.viewIfLoaded,content.window===window,
              view.isDescendant(of:content),top.transitionCoordinator==nil,
              !top.isBeingPresented,!top.isBeingDismissed else {return nil}
        return top
    }
    var diagnostic:String {
        "nativeMounted=\(mountedView?.window != nil) originalBoard=\(board?.viewIfLoaded?.window != nil) actualEditor=\(actualEditor() != nil)"
    }
}
private enum RouteNameSmokeAction:Equatable {case cancel,save
    static let example="复习基础题"
    func changedName(from original:String)->String {
        switch self {
        case .cancel:return original=="仅取消的草稿" ? "另一份取消草稿":"仅取消的草稿"
        case .save:return Self.example
        }
    }
}
#endif

/// Route editing is a draft only. Every segment still belongs to one
/// FocusSession and requires an explicit departure.
private struct FocusRouteEditor: View {
    let goal: String
    let accent: Color
    let onSave: (FocusRoutePlan) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var stationMinutes: [Int]
    @State private var stationNames:[String]
    @State private var namesExpanded:Bool
    @FocusState private var focusedStation:Int?
    @State private var stopMinutes: Int
    @State private var estimateReference=Date.now
    #if DEBUG && targetEnvironment(simulator)
    private var nameSmokeRequest:RouteNameSmokeRequest?
    @State private var namesSmokeStarted=false
    func previewNames(_ request:RouteNameSmokeRequest?)->Self {
        var view=self;view.nameSmokeRequest=request;return view
    }
    #endif

    init(plan: FocusRoutePlan?, goal: String, accent: Color, onSave: @escaping (FocusRoutePlan) -> Void) {
        self.goal = goal
        self.accent = accent
        self.onSave = onSave
        let original=plan.flatMap {$0.isValid ? $0:nil}
        let minutes=original?.studyMinutes ?? [25,25]
        _stationMinutes = State(initialValue:minutes)
        _stationNames=State(initialValue:original?.stationNames ?? Array(repeating:"",count:minutes.count))
        _namesExpanded=State(initialValue:original?.stationNames != nil)
        _stopMinutes = State(initialValue:original?.stopMinutes ?? 5)
    }

    private var stationCount: Binding<Int> {
        Binding(get: { stationMinutes.count }, set: { count in
            let bounded = min(4, max(2, count))
            if bounded > stationMinutes.count {
                stationNames.append(contentsOf:Array(repeating:"",count:bounded-stationMinutes.count))
                stationMinutes.append(contentsOf: Array(repeating: 25, count: bounded - stationMinutes.count))
            } else if bounded < stationMinutes.count {
                stationMinutes = Array(stationMinutes.prefix(bounded))
                stationNames=Array(stationNames.prefix(bounded))
                if let focusedStation,focusedStation>=bounded {self.focusedStation=nil}
            }
        })
    }

    private func minutesBinding(_ index: Int) -> Binding<Int> {
        Binding(get: { stationMinutes.indices.contains(index) ? stationMinutes[index] : 25 },
                set: { value in if stationMinutes.indices.contains(index) { stationMinutes[index] = value } })
    }

    private func nameBinding(_ index:Int)->Binding<String> {
        Binding(get:{stationNames.indices.contains(index) ? stationNames[index]:""},
                set:{value in if stationNames.indices.contains(index) {stationNames[index]=value}})
    }
    private var plan: FocusRoutePlan? {
        FocusRoutePlan(goal:goal,studyMinutes:stationMinutes,stopMinutes:stopMinutes,stationNames:stationNames)
    }
    private func cancelEditing() {dismiss()}
    private func saveEditing() {if let plan {onSave(plan);dismiss()}}

    var body: some View {
        NavigationStack {
            ScrollViewReader {scroll in
            Form {
                Section("沿途站点") {
                    Stepper(value: stationCount, in: 2...4) {
                        Text("\(stationMinutes.count) 个专注站点").monospacedDigit()
                    }
                    ForEach(stationMinutes.indices, id: \.self) { index in
                        HStack(spacing: 12) {
                            Stepper(value: minutesBinding(index), in: 1...180) {
                                Text("第 \(index + 1) 站 · \(minutesBinding(index).wrappedValue) 分钟")
                                    .monospacedDigit().minimumScaleFactor(0.8)
                            }
                            Menu {
                                ForEach([15, 25, 45, 60, 90], id: \.self) { value in
                                    Button("\(value) 分钟") { minutesBinding(index).wrappedValue = value }
                                }
                            } label: { Image(systemName: "ellipsis.circle").foregroundStyle(accent) }
                        }
                    }
                }
                Section {
                    DisclosureGroup("给站点命名（可选）",isExpanded:$namesExpanded) {
                        ForEach(stationMinutes.indices,id:\.self) {index in
                            TextField("第 \(index+1) 站名称",text:nameBinding(index))
                                .focused($focusedStation,equals:index)
                                .id("route-name-\(index)")
                                .accessibilityLabel("第 \(index+1) 站名称，可选")
                                .submitLabel(.done)
                        }
                        Text("最多24个字符，留空仍显示站序。名称只保存在本地旅途，不会改变计时、任务或学习记录。")
                            .font(.caption).foregroundStyle(.secondary)
                        if plan == nil {
                            Text("请缩短站名，避免换行或控制字符。")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                Section("中途停靠") {
                    Stepper(value: $stopMinutes, in: 0...30) {
                        Text(stopMinutes == 0 ? "不安排定时停靠" : "每次停靠 \(stopMinutes) 分钟")
                    }
                    Text("停靠不算学习时长。每一站和停靠结束后都会停下来，只有点击续程才前进。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("旅途总览") {
                    if let plan,let summary=FocusRoutePlanningSummary(plan:plan,referenceDeparture:estimateReference) {
                        Label("专注 \(summary.studyMinutes) 分钟",systemImage:"clock")
                        Label("定时停靠 \(summary.stopMinutes) 分钟",systemImage:"pause.circle")
                        Label("计划合计 \(summary.totalMinutes) 分钟",systemImage:"tram.fill")
                        Text(summary.conditionalArrivalLabel())
                            .font(.caption.weight(.medium)).foregroundStyle(accent)
                            .fixedSize(horizontal:false,vertical:true)
                        Text("按打开或最新编辑时刻估算；暂停、等待续程都会推迟抵达。停靠不计专注。这不是正在运行的截止时间。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Text("最后一站实际结束才抵达。本次设置不会立即开始计时。")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .onAppear {estimateReference = .now}
            .onChange(of:stationMinutes) {_,_ in estimateReference = .now}
            .onChange(of:stopMinutes) {_,_ in estimateReference = .now}
            .navigationTitle("多站旅途")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("取消",action:cancelEditing) }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("使用路线",action:saveEditing).disabled(plan == nil)
                    }
                }
            #if DEBUG && targetEnvironment(simulator)
            .background(alignment:.topLeading) {
                if let nameSmokeRequest {
                    NativeControlMountProbe(minimum:1) {id,view in nameSmokeRequest.observe(id:id,view:view)}
                        .frame(width:1,height:1).allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .task {await verifyNativeStationName(scrollToField:{scroll.scrollTo("route-name-0",anchor:.center)})}
            #endif
            }
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func nativeInput(in editor:UIViewController)->(any UITextInput)? {
        func find(_ view:UIView)->(any UITextInput)? {
            if view.isFirstResponder,let input=view as? any UITextInput {return input}
            for child in view.subviews {if let input=find(child) {return input}}
            return nil
        }
        guard nameSmokeRequest?.actualEditor()===editor,
              let view=editor.viewIfLoaded,view.window != nil else {return nil}
        return find(view)
    }
    @MainActor private func nativeText(_ input:any UITextInput)->String? {
        guard let range=input.textRange(from:input.beginningOfDocument,to:input.endOfDocument) else {return nil}
        return input.text(in:range)
    }
    @MainActor private func verifyNativeStationName(scrollToField:@MainActor ()->Void) async {
        guard !namesSmokeStarted,
              let bridge=PureControlsCaptureBridge(argument:"--departure-board-token",directoryPrefix:"departure-board-") else {return}
        namesSmokeStarted=true
        let category="DepartureBoardSmoke"
        guard let request=nameSmokeRequest else {
            bridge.fail("actual native route editor mounted without immutable test request",category:category);return
        }
        guard await bridge.wait(seconds:20,condition:{request.actualEditor() != nil}),
              let editor=request.actualEditor() else {
            bridge.fail("actual requested native route editor/board missing: "+request.diagnostic,category:category);return
        }
        let action=request.action
        let mountedPhase=action == .cancel ? "route-name-cancel-mounted":"route-name-save-mounted"
        guard bridge.publish(mountedPhase) else {return}
        let original=stationNames,originalMinutes=stationMinutes,originalStop=stopMinutes
        let typed=action.changedName(from:original.first ?? "")
        guard original.first != typed else {
            bridge.fail("native station name fixture must edit a genuinely distinct value",category:category);return
        }
        namesExpanded=true
        do {try await Task.sleep(for:.milliseconds(300))} catch {return}
        scrollToField()
        do {try await Task.sleep(for:.milliseconds(300))} catch {return}
        focusedStation=0
        guard await bridge.wait(seconds:12,condition:{
            focusedStation==0 && self.nativeInput(in:editor).flatMap{self.nativeText($0)}==original.first
        }),let input=nativeInput(in:editor),let range=input.textRange(from:input.beginningOfDocument,to:input.endOfDocument) else {
            bridge.fail("actual native station name input was not mounted on requested editor: "+request.diagnostic,category:category);return
        }
        input.selectedTextRange=range
        input.insertText(typed)
        guard await bridge.wait(seconds:12,condition:{
            self.nativeInput(in:editor).flatMap{self.nativeText($0)}==typed && stationNames.first==typed
        }),request.actualEditor()===editor,stationMinutes==originalMinutes,stopMinutes==originalStop,
              Array(stationNames.dropFirst())==Array(original.dropFirst()),
              plan?.stationName(at:1)==typed else {
            bridge.fail("actual station name input altered route timing or failed to update local draft",category:category);return
        }
        focusedStation=nil
        switch action {
        case .cancel:
            guard bridge.publish("route-name-cancelled") else {return}
            cancelEditing()
        case .save:
            guard bridge.publish("route-name-saved") else {return}
            saveEditing()
        }
    }
    #endif
}
