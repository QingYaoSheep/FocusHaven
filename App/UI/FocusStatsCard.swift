import SwiftUI

struct FocusStatsCard: View {
    var session: FocusSession
    var tasks: [StudyTask] = []
    var goal: Int
    @State private var subjectDays = 1
    @State private var allSubjects = false
    @Environment(\.workspaceReadoutVisible) private var readoutVisible
    @Environment(\.scenePhase) private var phase
    var accent: Color
    init(session: FocusSession, tasks: [StudyTask] = [], goal: Int, accent: Color) {
        self.session = session; self.tasks = tasks; self.goal = goal; self.accent = accent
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
