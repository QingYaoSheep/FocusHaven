import SwiftUI

struct FocusStatsCard: View {
    var session: FocusSession
    var goal: Int
    var accent: Color

    var body: some View {
        TimelineView(.periodic(from: .now, by: 15)) { timeline in
            let now = timeline.date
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
            }.padding(20).modifier(Panel())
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
