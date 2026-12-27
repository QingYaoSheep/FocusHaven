import SwiftUI
#if DEBUG && targetEnvironment(simulator)
import OSLog
import UIKit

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
    private var selectedTicket: FocusTicket? { store.focusTickets.first { $0.id == ticketID } }
    private var departureMinutes:Int {routeDraft?.totalMinutes ?? selectedTicket?.minutes ?? singlePlan?.minutes ?? selected.minutes}
    @AppStorage("focus.routineImmersive") private var enterImmersive=true
    @AppStorage("focus.routineSound") private var withSound=false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicType
    @State private var journeyOptions=false
    @State private var departureOptions=false
    @State private var pendingDeparture:FocusDepartureIntent?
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
                ScrollView {
                    VStack(alignment:.leading,spacing:16) {
                        goalEntry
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
                                ticketShelf
                            }.padding(.top,10)
                        } label: {
                            Label("多站与我的旅途",systemImage:"ticket")
                                .font(.subheadline.weight(.semibold)).frame(minHeight:44)
                        }.tint(scene.accent)
                        DisclosureGroup(isExpanded:$departureOptions) {
                            VStack(spacing:10) {
                                Toggle("开始后进入沉浸全屏",isOn:$enterImmersive).tint(scene.accent)
                                Toggle("同时播放当前环境音",isOn:$withSound).tint(scene.accent)
                            }.padding(.top,8)
                        } label: {
                            VStack(alignment:.leading,spacing:4) {
                                Label("出发选项",systemImage:"slider.horizontal.3").font(.subheadline.weight(.semibold))
                                Text((enterImmersive ? "沉浸全屏":"保留当前界面")+" · "+(withSound ? "同时播放环境音":"不主动播放环境音"))
                                    .font(.caption2).foregroundStyle(.secondary)
                            }.frame(minHeight:44)
                        }.tint(scene.accent)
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
                #endif
            }
            .navigationTitle("规划旅途").navigationBarTitleDisplayMode(.inline)
            .toolbar {ToolbarItem(placement:.cancellationAction) {Button("取消") {dismiss()}}}
        }.presentationDetents([.large])
            #if DEBUG && targetEnvironment(simulator)
            .task {await verifyDepartureBoard()}
            .task {await verifyDestinationCancellation()}
            #endif
            .confirmationDialog("替换当前专注旅途？",
                isPresented:Binding(get:{pendingDeparture != nil},set:{if !$0 {pendingDeparture=nil}}),
                titleVisibility:.visible,presenting:pendingDeparture) { intent in
                    Button("重新开始专注",role:.destructive) {start(intent,confirmed:true)}
                    Button("保持当前计时",role:.cancel) {pendingDeparture=nil}
                } message: { _ in Text("已记录的专注时长会保留，但当前暂停的计时或尚未走完的路线将重置。") }
            .onChange(of:scenePhase) {_,value in
                if value == .background {pendingDeparture=nil;singleDurationRequest=nil;timeOrigin=nil}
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
                let routeEditor=FocusRouteEditor(plan:request.plan,goal:request.goal,accent:scene.accent) {route in
                    guard routeEditorRequest?.id==request.id else {return}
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
                FocusTicketEditor(ticket: request.ticket, accent: scene.accent) { ticket in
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
                    .foregroundStyle(scene.accent)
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
                Image(systemName:symbol).foregroundStyle(scene.accent)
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
                        .foregroundStyle(scene.accent)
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
        VStack(spacing:6) {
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
                requestDeparture(displayed)
            } label: {
                Label(displayed == nil ? "重新选择旅途":"出发 · \(departureMinutes) 分钟",systemImage:"tram.fill")
                    .font(.headline).frame(maxWidth:.infinity,minHeight:44).padding(.vertical,5)
            }.buttonStyle(.glassProminent).tint(scene.accent).foregroundStyle(.black)
                .disabled(store.session.isRunning || displayed == nil)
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
        intention=originalDraft.intention
        selectProgram(.classic)
        guard await bridge.wait(seconds:15,condition:{ready()}) else {
            bridge.fail("original departure board did not restore after named route",category:category);return
        }
        _=bridge.publish("departure-complete")
    }
    #endif

    private func makeRouteEditorRequest()->RoutineRouteEditorRequest {
        RoutineRouteEditorRequest(plan:routeDraft ?? store.lastRoutePlan,
                                  goal:intention.isEmpty ? (store.lastRoutePlan?.goal ?? ""):intention)
    }

    private var routeChoice: some View {
        Button {
            if routeEditorRequest==nil {routeEditorRequest=makeRouteEditorRequest()}
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "tram.fill")
                    .font(.title2).foregroundStyle(scene.accent)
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
                    .foregroundStyle(scene.accent)
            }.padding(14).frame(maxWidth: .infinity, alignment: .leading)
                .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 20))
                .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(routeDraft != nil ? scene.accent : .white.opacity(0.10), lineWidth: routeDraft != nil ? 1.5 : 0.75) }
        }.buttonStyle(.plain)
            .accessibilityAddTraits(routeDraft != nil ? .isSelected : [])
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
                .buttonStyle(.glass).tint(scene.accent)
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
        }
    }

    private func selectTicket(_ ticket: FocusTicket) {
        withAnimation(elaborate ? .spring(response:0.35,dampingFraction:0.88) : nil) {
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
                    .foregroundStyle(scene.accent)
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
            .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(active ? scene.accent : .white.opacity(0.10), lineWidth: active ? 1.5 : 0.75) }
    }
    private func selectProgram(_ program:FocusProgram) {
        withAnimation(elaborate ? .spring(response:0.35,dampingFraction:0.88):nil) {
            selected=program;ticketID=nil;routeDraft=nil;singlePlan=nil
        }
    }

    private func routineOwnerIsCurrent()->Bool {
        (FocusWorkspaceMode(rawValue:UserDefaults.standard.string(forKey:"workspace.mode") ?? "") ?? .focus) == .focus &&
            scenePhase == .active
    }

    private func requestSingleDuration() {
        guard routineOwnerIsCurrent(),pendingDeparture==nil,singleDurationRequest==nil else {return}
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
                Image(systemName:program.symbol).font(.subheadline.weight(.medium)).foregroundStyle(scene.accent)
                VStack(alignment:.leading,spacing:3) {
                    Text("\(program.minutes) 分钟").font(.system(.title3,design:.rounded).weight(.medium)).monospacedDigit()
                    Text(program.title).font(.caption.weight(.medium))
                }
                Spacer(minLength:0)
                if active {Image(systemName:"checkmark.circle.fill").font(.caption).foregroundStyle(scene.accent)}
            }.frame(maxWidth:.infinity,minHeight:48,alignment:.leading).padding(10)
                .background(.white.opacity(0.045),in:RoundedRectangle(cornerRadius:15))
                .overlay {
                    if active {
                        if elaborate {
                            RoundedRectangle(cornerRadius:15).strokeBorder(scene.accent.opacity(0.85),lineWidth:1.5)
                                .matchedGeometryEffect(id:"routine-frame",in:selection)
                        } else {RoundedRectangle(cornerRadius:15).strokeBorder(scene.accent,lineWidth:1.5)}
                    } else {RoundedRectangle(cornerRadius:15).strokeBorder(.white.opacity(0.10),lineWidth:1)}
                }.contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityLabel(program.title+"，\(program.minutes)分钟")
            .accessibilityHint(program.mode == .pomodoro ? "专注后有\(program.shortRest)分钟休息；"+program.subtitle:program.subtitle)
            .accessibilityAddTraits(active ? .isSelected:[])
    }
    private func requestDeparture(_ intent:FocusDepartureIntent) {
        let now=Date.now
        store.tick(now:now)
        guard scenePhase == .active,timePreparationCurrent(intent,at:now),
              intent.permits(current:store.session,tickets:store.focusTickets,currentDraft:departureDraft,
                             confirmed:true,at:now,tasks:store.tasks) else {
            departureRejected=true;return
        }
        departureRejected=false
        if intent.requiresConfirmation(at:now) {pendingDeparture=intent}
        else {start(intent,confirmed:false)}
    }
    private func start(_ intent:FocusDepartureIntent,confirmed:Bool) {
        pendingDeparture=nil
        let now=Date.now
        store.tick(now:now)
        guard scenePhase == .active,timePreparationCurrent(intent,at:now),
              store.depart(intent,currentDraft:departureDraft,confirmed:confirmed,at:now) else {
            departureRejected=true;return
        }
        // Only a successfully validated, explicitly requested new departure
        // can use its original sound/fullscreen choices.
        if intent.draft.withSound {sound.startPlaybackIfIdle(scene:scene)}
        onStarted(intent.draft.enterImmersive)
        dismiss()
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
