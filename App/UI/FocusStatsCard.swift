import SwiftUI

#if DEBUG && targetEnvironment(simulator)
/// All evidence is emitted by the real mounted controls and read-only sheet.
@MainActor final class DayTraceNativeSmoke {
    static let shared=DayTraceNativeSmoke()
    private struct Entry {let session:FocusSession;let action:@MainActor ()->Void}
    private struct Row {let requestID:UUID;let segment:FocusDayTrace.Segment}
    private struct Close {let requestID:UUID;let action:@MainActor ()->Void}
    private var entries:[UUID:Entry]=[:]
    private var summaries:[UUID:FocusDayTraceRequest]=[:]
    private var rows:[UUID:Row]=[:]
    private var closes:[UUID:Close]=[:]
    private var charts:[UUID:UUID]=[:]
    private var music=Set<UUID>()
    static var requested:Bool {ProcessInfo.processInfo.arguments.contains("--day-trace-token")}
    func entry(id:UUID,session:FocusSession,mounted:Bool,action:@escaping @MainActor ()->Void) {
        entries[id]=mounted ? Entry(session:session,action:action):nil
    }
    func canOpen(_ session:FocusSession)->Bool {entries.count==1 && entries.values.first?.session==session}
    func open(_ session:FocusSession)->Bool {
        guard canOpen(session),let action=entries.values.first?.action else {return false}
        action();return true
    }
    func summary(id:UUID,request:FocusDayTraceRequest,mounted:Bool) {summaries[id]=mounted ? request:nil}
    func row(id:UUID,requestID:UUID,segment:FocusDayTrace.Segment,mounted:Bool) {
        rows[id]=mounted ? Row(requestID:requestID,segment:segment):nil
    }
    func close(id:UUID,requestID:UUID,mounted:Bool,action:@escaping @MainActor ()->Void) {
        closes[id]=mounted ? Close(requestID:requestID,action:action):nil
    }
    func chart(id:UUID,requestID:UUID,mounted:Bool) {charts[id]=mounted ? requestID:nil}
    func musicOwner(id:UUID,mounted:Bool) {if mounted {music.insert(id)} else {music.remove(id)}}
    var musicID:UUID? {music.count==1 ? music.first:nil}
    var mountedRequest:FocusDayTraceRequest? {
        guard summaries.count==1,let request=summaries.values.first,
              closes.count==1,closes.values.first?.requestID==request.id,
              charts.count==1,charts.values.first==request.id else {return nil}
        let expected=Array(request.trace.segments.reversed().prefix(4)).sorted{$0.start<$1.start}
        let actual=rows.values.map{$0.segment}.sorted{$0.start<$1.start}
        guard rows.values.allSatisfy({$0.requestID==request.id}),actual==expected else {return nil}
        return request
    }
    func close(_ request:FocusDayTraceRequest)->Bool {
        guard mountedRequest?.id==request.id,let action=closes.values.first?.action else {return false}
        action();return true
    }
    func diagnostics(_ request:FocusDayTraceRequest?)->String {
        let expected=request.map {Array($0.trace.segments.reversed().prefix(4))} ?? []
        let actual=rows.values.map{$0.segment}.sorted{$0.start<$1.start}
        let rowIDs=request.map {value in rows.values.allSatisfy{$0.requestID==value.id}} ?? false
        return "entries=\(entries.count) summaries=\(summaries.count) rows=\(rows.count)/\(expected.count) closes=\(closes.count) charts=\(charts.count) rowIDs=\(rowIDs) exactRows=\(actual==expected.sorted{$0.start<$1.start}) mountedRequest=\(mountedRequest != nil)"
    }
    var sheetAbsent:Bool {summaries.isEmpty && rows.isEmpty && closes.isEmpty && charts.isEmpty}
}
#endif

struct FocusStatsCard: View {
    var session: FocusSession
    var tasks: [StudyTask] = []
    var goal: Int
    @State private var subjectDays = 1
    @State private var allSubjects = false
    @Environment(\.workspaceReadoutVisible) private var readoutVisible
    @Environment(\.scenePhase) private var phase
    var accent: Color
    var onOpenDayTrace:(@MainActor (FocusSession)->Void)?
    init(session: FocusSession, tasks: [StudyTask] = [], goal: Int, accent: Color,
         onOpenDayTrace:(@MainActor (FocusSession)->Void)?=nil) {
        self.session = session; self.tasks = tasks; self.goal = goal; self.accent = accent
        self.onOpenDayTrace=onOpenDayTrace
    }

    var body: some View {
        Group {
            // Idle stats still need visible day rollover, but never poll behind
            // an immersive cover or in an inactive scene.
            if ReadoutRefreshPolicy.allowsPeriodicUpdates(visible:readoutVisible,foreground:phase == .active,needsTime:true) {
                TimelineView(.periodic(from: .now, by: session.isRunning ? 15 : 60)) { timeline in
                    statistics(at:timeline.date)
                }
            } else {statistics(at:.now)}
        }
    }

    @ViewBuilder private func statistics(at now:Date)->some View {
            let days = session.focusDays(ending: now)
            let today = session.focusSeconds(on: now, asOf: now)
            let minutes = Int(today / 60)
            let fraction = min(1, today / Double(max(1, goal) * 60))
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("今日专注").font(.headline)
                        HStack(alignment: .firstTextBaseline, spacing: 5) {
                            Text("\(minutes)").font(.system(size: 35, weight: .light, design: .rounded)).monospacedDigit()
                            Text("分钟").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    ZStack {
                        Circle().stroke(.white.opacity(0.1), lineWidth: 5)
                        Circle().trim(from: 0, to: fraction).stroke(accent, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
                        Text("\(Int(fraction * 100))%").font(.caption2.monospacedDigit())
                    }.frame(width: 49, height: 49).accessibilityLabel("每日目标完成度")
                }
                Text("每日目标 \(goal) 分钟 · 不计入休息").font(.caption).foregroundStyle(.secondary)
                if let onOpenDayTrace {
                    Button {onOpenDayTrace(session)} label: {
                        HStack {
                            Label("今天的行车记录",systemImage:"clock.arrow.circlepath")
                            Spacer(minLength:4)
                            Image(systemName:"chevron.right").font(.caption2)
                        }.font(.subheadline.weight(.medium)).frame(minHeight:44).contentShape(Rectangle())
                    }.buttonStyle(.plain).foregroundStyle(accent)
                        .accessibilityHint("查看今日实际覆盖时段的只读快照，不改变计时或声音")
                        #if DEBUG && targetEnvironment(simulator)
                        .background {
                            if DayTraceNativeSmoke.requested,readoutVisible {
                                NativeControlMountProbe {id,view in
                                    DayTraceNativeSmoke.shared.entry(id:id,session:session,
                                        mounted:view != nil,action:{onOpenDayTrace(session)})
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        #endif
                }
                Divider().overlay(.white.opacity(0.04))
                HStack {
                    Text("最近 7 天").font(.subheadline.weight(.medium))
                    Spacer()
                    Text("\(Int(days.reduce(0) { $0 + $1.seconds } / 60)) 分钟")
                        .font(.caption.monospacedDigit()).foregroundStyle(accent)
                }
                let maxSeconds = max(1, max(Double(goal * 60), days.map(\.seconds).max() ?? 0))
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(days) { day in
                        let isToday = Calendar.current.isDate(day.date, inSameDayAs: now)
                        VStack(spacing: 7) {
                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 6).fill(.white.opacity(0.055))
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(isToday ? accent : accent.opacity(0.4))
                                    .frame(height: max(3, 61 * day.seconds / maxSeconds))
                            }.frame(height: 61)
                            Text(day.date, format: .dateTime.weekday(.narrow))
                                .font(.caption2).foregroundStyle(isToday ? accent : Color.white.opacity(0.55))
                        }.frame(maxWidth: .infinity)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(Text(day.date, format: .dateTime.month().day()))
                            .accessibilityValue("\(Int(day.seconds / 60)) 分钟")
                    }
                }
                Divider().overlay(.white.opacity(0.04))
                subjectBreakdown(now: now)
            }.padding(20).modifier(Panel())
    }
    private func subjectBreakdown(now: Date) -> some View {
        let groups = session.subjectBreakdown(tasks: tasks, days: subjectDays, asOf: now)
        let total = groups.reduce(0) { $0 + $1.seconds }
        return VStack(alignment: .leading, spacing: 11) {
            HStack {
                Text("科目专注分布").font(.subheadline.weight(.medium))
                Spacer(minLength: 4)
                Picker("统计范围", selection: $subjectDays) {
                    Text("今天").tag(1); Text("7天").tag(7)
                }.pickerStyle(.segmented).frame(maxWidth: 130)
            }
            if groups.isEmpty {
                Text("关联作业后开始计时，即可查看各科用时。")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                ForEach(allSubjects ? groups : Array(groups.prefix(4))) { group in
                    HStack(spacing: 8) {
                        Text(group.bucket.label).font(.caption).lineLimit(1).frame(minWidth: 68, alignment: .leading)
                        ProgressView(value: group.seconds / max(total, 1)).tint(accent)
                            .accessibilityHidden(true)
                        Text(group.seconds < 60 ? "<1 分钟" : "\(Int(group.seconds / 60)) 分钟")
                            .font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                            .frame(minWidth: 52, alignment: .trailing)
                    }.accessibilityElement(children: .combine)
                }
                if groups.count > 4 {
                    Button(allSubjects ? "收起" : "查看全部 \(groups.count) 项") { allSubjects.toggle() }
                        .font(.caption).foregroundStyle(accent)
                }
            }
            Text("按当前作业科目归类；已删除、未关联和未分类的专注时间仍计入。")
                .font(.caption2).foregroundStyle(.secondary)
        }
    }
}

/// Stable presentation value owned by the Dashboard rather than the
/// responsive/original statistics TimelineView.
struct FocusDayTraceRequest:Identifiable {
    let id=UUID()
    let trace:FocusDayTrace
}

struct FocusDayTraceSheet:View {
    let request:FocusDayTraceRequest
    let accent:Color
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicType
    @State private var showAll=false
    private var trace:FocusDayTrace {request.trace}
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    VStack(alignment:.leading,spacing:8) {
                        Text(trace.dayLabel).font(.system(.title2,design:.rounded).weight(.medium))
                        Text("查看于 "+trace.timeLabel(trace.reference)+" · 非实时").font(.caption).foregroundStyle(.secondary)
                        Text("已记录覆盖 "+FocusDayTrace.duration(trace.recordedSeconds))
                            .font(.system(.title3,design:.rounded)).monospacedDigit()
                        if trace.currentSeconds>0 {
                            Label("当前尚未保存的已发生覆盖 "+FocusDayTrace.duration(trace.currentSeconds),systemImage:"circle.dotted")
                                .font(.caption.weight(.medium)).foregroundStyle(accent)
                        }
                        if trace.overlappingRecords {
                            Text("原记录有重叠，此图仅合并时间覆盖，不替代原专注统计。")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    #if DEBUG && targetEnvironment(simulator)
                    .background {
                        if DayTraceNativeSmoke.requested {
                            NativeControlMountProbe(minimum:1) {id,view in
                                DayTraceNativeSmoke.shared.summary(id:id,request:request,mounted:view != nil)
                            }
                        }
                    }
                    #endif
                    if !dynamicType.isAccessibilitySize {timeline}
                    Text("有颜色的时段才有真实专注记录或已发生的专注；空白表示无记录，不代表休息或未学习。")
                        .font(.caption).foregroundStyle(.secondary)
                    Divider()
                    Text("实际覆盖时段 · 由近及远").font(.headline)
                    if trace.segments.isEmpty {
                        Text("今天还没有记录。").font(.subheadline).foregroundStyle(.secondary)
                    } else {
                        let ordered=Array(trace.segments.reversed())
                        VStack(alignment:.leading,spacing:13) {
                            ForEach(showAll ? ordered:Array(ordered.prefix(4))) {item in row(item)}
                        }
                        if ordered.count>4 {
                            Button(showAll ? "收起其余时段":"查看全部覆盖时段") {showAll.toggle()}
                                .font(.caption.weight(.medium)).frame(minHeight:44).foregroundStyle(accent)
                        }
                    }
                    Text("相邻或重叠的记录在轨迹中合并，不代表专注次数。原历史、科目与今日统计保持不变。")
                        .font(.caption2).foregroundStyle(.secondary)
                }.padding(22).frame(maxWidth:580).frame(maxWidth:.infinity)
            }
            // UIKit navigation toolbars can constrain or replace a SwiftUI
            // label's background. Use one genuinely sized, pinned native
            // 44pt Close in the scrolling sheet's own content instead.
            .safeAreaInset(edge:.top,spacing:0) {traceHeader}
            .toolbar(.hidden,for:.navigationBar)
        }
    }
    private var traceHeader:some View {
        HStack(spacing:12) {
            Text("今天的行车记录").font(.headline)
                .fixedSize(horizontal:false,vertical:true).accessibilityAddTraits(.isHeader)
            Spacer(minLength:4)
            Button {dismiss()} label: {
                Text("完成").font(.subheadline.weight(.medium))
                    .frame(minWidth:44,minHeight:44).contentShape(Rectangle())
            }.buttonStyle(.glass)
                .accessibilityLabel("关闭今日记录快照")
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if DayTraceNativeSmoke.requested {
                        NativeControlMountProbe {id,view in
                            DayTraceNativeSmoke.shared.close(id:id,requestID:request.id,
                                mounted:view != nil,action:{dismiss()})
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
        }.padding(.horizontal,22).padding(.vertical,3).frame(maxWidth:580)
            .frame(maxWidth:.infinity).background(.regularMaterial)
    }
    private var timeline:some View {
        VStack(spacing:8) {
            GeometryReader {geometry in
                let width=geometry.size.width
                ZStack(alignment:.leading) {
                    Capsule().fill(Color.secondary.opacity(0.13))
                    ForEach(trace.segments) {item in
                        let start=trace.fraction(item.start),end=trace.fraction(item.end)
                        Rectangle().fill(item.kind == .recorded ? accent.opacity(0.75):accent)
                            .frame(width:max(0,width*CGFloat(end-start)),height:14).offset(x:width*CGFloat(start))
                    }
                    Rectangle().fill(Color.primary.opacity(0.6)).frame(width:1,height:18)
                        .offset(x:min(max(0,width-1),width*CGFloat(trace.fraction(trace.reference))))
                }.frame(height:18).clipShape(Capsule())
            }.frame(height:18)
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if DayTraceNativeSmoke.requested {
                        NativeControlMountProbe(minimum:14) {id,view in
                            DayTraceNativeSmoke.shared.chart(id:id,requestID:request.id,
                                mounted:(view?.bounds.width ?? 0)>=44)
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
            HStack {
                Text(trace.timeLabel(trace.day.start))
                Spacer()
                Text(trace.timeLabel(trace.day.end))
            }.font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
        }.accessibilityHidden(true)
    }
    private func row(_ item:FocusDayTrace.Segment)->some View {
        HStack(alignment:.top,spacing:10) {
            Image(systemName:item.kind == .recorded ? "circle.fill":"circle.dotted").foregroundStyle(accent)
                .accessibilityHidden(true)
            VStack(alignment:.leading,spacing:4) {
                Text(trace.timeLabel(item.start)+" – "+trace.timeLabel(item.end))
                    .font(.subheadline.weight(.medium)).monospacedDigit()
                Text((item.kind == .recorded ? "已记录":"当前已发生")+" · "+FocusDayTrace.duration(item.seconds))
                    .font(.caption).foregroundStyle(.secondary)
            }.fixedSize(horizontal:false,vertical:true)
            Spacer(minLength:0)
        }
        #if DEBUG && targetEnvironment(simulator)
        .background {
            if DayTraceNativeSmoke.requested {
                NativeControlMountProbe(minimum:1) {id,view in
                    DayTraceNativeSmoke.shared.row(id:id,requestID:request.id,segment:item,mounted:view != nil)
                }
            }
        }
        #endif
        .accessibilityElement(children:.combine)
    }
}

struct TaskEditor: View {
    let task: StudyTask
    var creating: Bool
    let save: (StudyTask) -> Void
    @State private var draft: StudyTask
    @State private var hasDate: Bool
    @State private var selectedDate: Date
    @Environment(\.dismiss) private var dismiss

    init(task: StudyTask, creating: Bool = false, save: @escaping (StudyTask) -> Void) {
        self.task = task
        self.creating = creating
        self.save = save
        _draft = State(initialValue: task)
        _hasDate = State(initialValue: task.dueDate != nil)
        _selectedDate = State(initialValue: task.dueDate ?? .now)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("任务内容") {
                    TextField("任务", text: $draft.title, axis: .vertical).lineLimit(2...5)
                    TextField("备注（选填）", text: Binding(get: { draft.notes ?? "" }, set: { draft.notes = $0 }), axis: .vertical).lineLimit(2...5)
                }
                Section("学习规划") {
                    Picker("科目", selection: $draft.subject) {
                        Text("不分类").tag(nil as StudySubject?)
                        ForEach(StudySubject.allCases) { Text($0.rawValue).tag(Optional($0)) }
                    }
                    Toggle("重要任务", isOn: Binding(get: { draft.important ?? false }, set: { draft.important = $0 }))
                    Toggle("预计用时", isOn: Binding(get: { draft.validEstimatedMinutes != nil }, set: { draft.estimatedMinutes = $0 ? 25 : nil }))
                    if draft.validEstimatedMinutes != nil {
                        Stepper("\(draft.validEstimatedMinutes ?? 25) 分钟", value: Binding(get: { draft.validEstimatedMinutes ?? 25 }, set: { draft.estimatedMinutes = $0 }), in: 5...480, step: 5)
                        Text("只统计真实专注时长，达到预计时间不自动完成作业。").font(.caption).foregroundStyle(.secondary)
                    }
                    Toggle("设置截止日期", isOn: $hasDate)
                    if hasDate {
                        DatePicker("截止日期", selection: $selectedDate, displayedComponents: .date)
                    }
                }
            }.navigationTitle(creating ? "新建计划" : "编辑计划").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("保存") {
                            draft.dueDate = hasDate ? selectedDate : nil
                            save(draft)
                            dismiss()
                        }.disabled(draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
        }
    }
}
