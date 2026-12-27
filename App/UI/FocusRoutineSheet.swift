import SwiftUI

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
    @State private var ticketID: UUID?
    @State private var routeDraft: FocusRoutePlan?
    // Only the reference at selection/edit, no ticking or future schedule.
    @State private var routeReference=Date.now
    @State private var showRouteEditor = false
    @State private var editor: FocusTicketEditorRequest?
    @State private var pendingDeletion: FocusTicket?
    private var selectedTicket: FocusTicket? { store.focusTickets.first { $0.id == ticketID } }
    private var departureMinutes: Int { routeDraft?.totalMinutes ?? selectedTicket?.minutes ?? selected.minutes }
    @AppStorage("focus.routineImmersive") private var enterImmersive=true
    @AppStorage("focus.routineSound") private var withSound=false
    @Environment(\.scenePhase) private var scenePhase
    @State private var pendingDeparture:FocusDepartureIntent?
    @State private var departureRejected=false
    @Namespace private var selection
    private var departureDraft:FocusDepartureDraft? {
        let destination:FocusDepartureDraft.Destination
        if let routeDraft {
            guard let plan=FocusRoutePlan(goal:intention,studyMinutes:routeDraft.studyMinutes,
                                          stopMinutes:routeDraft.stopMinutes) else {return nil}
            destination = .route(plan)
        } else if ticketID != nil {
            guard let selectedTicket else {return nil}
            destination = .ticket(selectedTicket)
        } else {destination = .program(selected)}
        return FocusDepartureDraft(destination:destination,intention:intention,
                                   withSound:withSound,enterImmersive:enterImmersive)
    }
    var body:some View {
        let displayedDeparture=departureDraft.map {FocusDepartureIntent(session:store.session,draft:$0)}
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:18) {
                    VStack(alignment:.leading,spacing:7) {
                        Text("准备出发").font(.largeTitle.weight(.semibold))
                        Text("为这一段旅途选个目标。你只需要一步一步向终点前进。")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    routeChoice
                    ticketShelf
                    LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:10) {
                        ForEach(FocusProgram.allCases) {program in programTile(program)}
                    }
                    VStack(alignment:.leading,spacing:10) {
                        Text("目的地 · 本次目标").font(.headline)
                        TextField("例如：完成数学练习册这一页",text:$intention,axis:.vertical)
                            .lineLimit(2...3).padding(12)
                            .background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:16))
                            .onChange(of:intention) {_,value in if value.count>80 {intention=String(value.prefix(80))}}
                        Text("可留空。只显示在应用内，不会出现在通知、锁屏或灵动岛。")
                            .font(.caption2).foregroundStyle(.secondary)
                        Toggle("开始后进入沉浸全屏",isOn:$enterImmersive).tint(scene.accent)
                        Toggle("同时播放当前环境音",isOn:$withSound).tint(scene.accent)
                    }.padding(14).modifier(Panel())
                    if store.session.isRunning {
                        Text("已有专注正在进行。先暂停当前计时才能开始新方案。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if departureRejected || (ticketID != nil && selectedTicket == nil) {
                        Text("当前旅途或方案已变化。请确认当前内容后再出发。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Button {
                        guard let displayedDeparture else {return}
                        requestDeparture(displayedDeparture)
                    } label: {
                        Label("出发 · \(departureMinutes) 分钟",systemImage:"tram.fill")
                            .font(.headline).frame(maxWidth:.infinity).padding(.vertical,10)
                    }.buttonStyle(.glassProminent).tint(scene.accent).foregroundStyle(.black)
                        .disabled(store.session.isRunning || displayedDeparture == nil)
                }.padding(16)
            }.scrollDismissesKeyboard(.interactively)
                .navigationTitle("规划旅途").navigationBarTitleDisplayMode(.inline)
                .toolbar {ToolbarItem(placement:.cancellationAction) {Button("取消") {dismiss()}}}
        }.presentationDetents([.large])
            .confirmationDialog("替换当前专注旅途？",
                isPresented:Binding(get:{pendingDeparture != nil},set:{if !$0 {pendingDeparture=nil}}),
                titleVisibility:.visible,presenting:pendingDeparture) { intent in
                    Button("重新开始专注",role:.destructive) {start(intent,confirmed:true)}
                    Button("保持当前计时",role:.cancel) {pendingDeparture=nil}
                } message: { _ in Text("已记录的专注时长会保留，但当前暂停的计时或尚未走完的路线将重置。") }
            .onChange(of:scenePhase) {_,value in
                if value == .background {pendingDeparture=nil}
            }
            .sheet(isPresented: $showRouteEditor) {
                FocusRouteEditor(plan: routeDraft ?? store.lastRoutePlan,
                                 goal: intention.isEmpty ? (store.lastRoutePlan?.goal ?? "") : intention,
                                 accent: scene.accent) { route in
                    routeDraft = route
                    routeReference = .now
                    ticketID = nil
                    intention = route.goal
                    store.rememberRoute(route)
                }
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

    private var routeChoice: some View {
        Button { showRouteEditor = true } label: {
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
    private func programTile(_ program:FocusProgram)->some View {
        Button {
            withAnimation(elaborate ? .spring(response:0.35,dampingFraction:0.88):nil) {selected=program; ticketID=nil; routeDraft=nil}
        } label: {
            VStack(alignment:.leading,spacing:9) {
                HStack {
                    Image(systemName:program.symbol).font(.title3.weight(.medium))
                        .foregroundStyle(scene.accent)
                    Spacer()
                    if routeDraft == nil && ticketID == nil && selected==program {Image(systemName:"checkmark.circle.fill").foregroundStyle(scene.accent)}
                }
                HStack(alignment:.firstTextBaseline,spacing:5) {
                    Text("\(program.minutes)").font(.system(size:39,weight:.light,design:.rounded)).monospacedDigit()
                    Text("分钟").font(.caption).foregroundStyle(.secondary)
                }
                Text(program.title).font(.subheadline.weight(.semibold))
                Text(program.mode == .pomodoro ? "\(program.minutes) + \(program.shortRest) 分钟":"独立倒计时")
                    .font(.caption2).foregroundStyle(.secondary)
                Text(program.subtitle).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
            }.frame(maxWidth:.infinity,alignment:.leading).padding(14)
                .background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:21))
                .overlay {
                    if routeDraft == nil && ticketID == nil && selected==program {
                        if elaborate {
                            RoundedRectangle(cornerRadius:21).strokeBorder(scene.accent.opacity(0.85),lineWidth:1.5)
                                .matchedGeometryEffect(id:"routine-frame",in:selection)
                        } else {RoundedRectangle(cornerRadius:21).strokeBorder(scene.accent,lineWidth:1.5)}
                    } else {RoundedRectangle(cornerRadius:21).strokeBorder(.white.opacity(0.10),lineWidth:0.75)}
                }.contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityLabel(program.title+"，\(program.minutes)分钟")
            .accessibilityAddTraits(routeDraft == nil && ticketID == nil && selected==program ? .isSelected:[])
    }
    private func requestDeparture(_ intent:FocusDepartureIntent) {
        let now=Date.now
        store.tick(now:now)
        guard scenePhase == .active,
              intent.permits(current:store.session,tickets:store.focusTickets,currentDraft:departureDraft,
                             confirmed:true,at:now) else {
            departureRejected=true;return
        }
        departureRejected=false
        if intent.requiresConfirmation(at:now) {pendingDeparture=intent}
        else {start(intent,confirmed:false)}
    }
    private func start(_ intent:FocusDepartureIntent,confirmed:Bool) {
        pendingDeparture=nil
        guard scenePhase == .active,
              store.depart(intent,currentDraft:departureDraft,confirmed:confirmed) else {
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

/// Route editing is a draft only. Every segment still belongs to one
/// FocusSession and requires an explicit departure.
private struct FocusRouteEditor: View {
    let goal: String
    let accent: Color
    let onSave: (FocusRoutePlan) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var stationMinutes: [Int]
    @State private var stopMinutes: Int
    @State private var estimateReference=Date.now

    init(plan: FocusRoutePlan?, goal: String, accent: Color, onSave: @escaping (FocusRoutePlan) -> Void) {
        self.goal = goal
        self.accent = accent
        self.onSave = onSave
        _stationMinutes = State(initialValue: plan?.studyMinutes ?? [25,25])
        _stopMinutes = State(initialValue: plan?.stopMinutes ?? 5)
    }

    private var stationCount: Binding<Int> {
        Binding(get: { stationMinutes.count }, set: { count in
            let bounded = min(4, max(2, count))
            if bounded > stationMinutes.count {
                stationMinutes.append(contentsOf: Array(repeating: 25, count: bounded - stationMinutes.count))
            } else if bounded < stationMinutes.count {
                stationMinutes = Array(stationMinutes.prefix(bounded))
            }
        })
    }

    private func minutesBinding(_ index: Int) -> Binding<Int> {
        Binding(get: { stationMinutes.indices.contains(index) ? stationMinutes[index] : 25 },
                set: { value in if stationMinutes.indices.contains(index) { stationMinutes[index] = value } })
    }

    private var plan: FocusRoutePlan? { FocusRoutePlan(goal: goal, studyMinutes: stationMinutes, stopMinutes: stopMinutes) }

    var body: some View {
        NavigationStack {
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
                    ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("使用路线") { if let plan { onSave(plan); dismiss() } }
                            .disabled(plan == nil)
                    }
                }
        }
    }
}
