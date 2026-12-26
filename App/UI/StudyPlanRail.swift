import SwiftUI

/// Planner-local filtering, sort and focus state. Dashboard still presents
/// the task editor and supplies the durable StudyStore.
struct WindowlineStudyPlanRail:View {
    @Bindable var store:StudyStore
    @Binding var newTask:String
    @Binding var taskFilter:TaskFilter
    let accent:Color
    let elaborate:Bool
    let onEdit:(StudyTask,Bool)->Void
    @FocusState private var taskInputFocused:Bool
    @State private var confirmClear=false
    @AppStorage("tasks.sort") private var taskSortKey=StudyTaskSort.manual.rawValue
    private var taskSort:StudyTaskSort {StudyTaskSort(rawValue:taskSortKey) ?? .manual}
    private var visibleTasks:[StudyTask] {taskSort.ordered(store.visibleTasks(taskFilter))}
    private var doneCount:Int {visibleTasks.filter(\.isDone).count}

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    WindowlineEyebrow(title:"学习计划",symbol:"list.bullet")
                    Text("下一站的任务").font(.headline.weight(.semibold))
                }
                Spacer()
                Text("\(doneCount)/\(visibleTasks.count)").font(.subheadline.monospacedDigit()).foregroundStyle(accent)
            }
            Picker("任务筛选", selection: $taskFilter) {
                ForEach(TaskFilter.allCases) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.segmented)
            ProgressView(value: visibleTasks.isEmpty ? 0 : Double(doneCount) / Double(visibleTasks.count)).tint(accent)
            if !visibleTasks.isEmpty {
                workloadSummary
            }
            HStack(spacing: 9) {
                TextField("添加作业或目标…", text: $newTask)
                    .focused($taskInputFocused).submitLabel(.done).onSubmit(addTask)
                    .padding(13).background(.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 14))
                Button(action: addTask) {
                    Image(systemName: "plus").font(.title3.weight(.medium)).frame(width: 44, height: 44)
                }.buttonStyle(.glass).disabled(newTask.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty).accessibilityLabel("添加任务")
            }
            Button {
                onEdit(StudyTask(title: newTask.trimmingCharacters(in: .whitespacesAndNewlines)),true)
                taskInputFocused = false
            } label: {
                Label("详细添加计划", systemImage: "list.bullet.rectangle.portrait").font(.caption.weight(.medium))
            }.tint(accent)
            if visibleTasks.isEmpty {
                VStack(spacing: 9) {
                    Image(systemName: "checklist").font(.system(size: 29, weight: .light)).foregroundStyle(accent)
                    Text(taskFilter == .upcoming ? "暂时没有未来计划" : "从第一个小目标开始").font(.subheadline.weight(.medium))
                    Text("比如完成一道物理题").font(.caption).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity).padding(.vertical, 33)
            } else {
                TimelineView(.periodic(from:.now,by:store.session.isRunning ? 30:60)) { timeline in
                    let totals=store.session.taskTotals(asOf:timeline.date)
                    VStack(spacing:0) {
                    ForEach(visibleTasks) { task in
                        HStack(spacing: 8) {
                            Button {
                                withAnimation(elaborate ? .snappy:nil) { store.toggle(task.id) }
                            } label: {
                                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                                    .contentTransition(elaborate ? .symbolEffect(.replace) : .identity)
                                    .font(.title2).foregroundStyle(task.isDone ? accent : .white.opacity(0.55))
                                    .frame(width: 44, height: 44).contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityLabel(task.isDone ? "标记未完成：\(task.title)" : "完成：\(task.title)")
                            VStack(alignment: .leading, spacing: 5) {
                                Text(task.title).strikethrough(task.isDone).foregroundStyle(task.isDone ? .secondary : .primary).font(.subheadline)
                                HStack(spacing: 6) {
                                    if let subject = task.subject {
                                        Text(subject.rawValue).foregroundStyle(accent)
                                    }
                                    if store.session.selectedTaskID == task.id {
                                        Image(systemName: "scope").foregroundStyle(accent).accessibilityLabel("当前专注任务")
                                    }
                                    if task.important == true {
                                        Image(systemName: "flag.fill").foregroundStyle(.orange).accessibilityLabel("重要")
                                    }
                                    if let date = task.dueDate {
                                        Label {
                                            Text(date, format: .dateTime.month().day())
                                        } icon: { Image(systemName: "calendar") }
                                        .foregroundStyle(task.isOverdue() ? Color.orange : Color.white.opacity(0.6))
                                    }
                                }.font(.caption2).lineLimit(1)
                                taskTimeProgress(task,seconds:totals[task.id,default:0])
                                if let notes = task.notes, !notes.isEmpty {
                                    Text(notes).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                                }
                            }
                            Spacer(minLength: 7)
                            Menu {
                                if !task.isDone {
                                    if store.session.selectedTaskID == task.id {
                                        Button("取消专注关联", systemImage: "xmark.circle") { store.selectTask(nil) }
                                    } else {
                                        Button("设为当前专注", systemImage: "scope") { store.selectTask(task.id) }
                                    }
                                }
                                Button("编辑", systemImage: "pencil") { onEdit(task,false) }
                                if taskSort == .manual {
                                    Button("置顶", systemImage: "arrow.up.to.line") {
                                        withAnimation(elaborate ? .snappy:nil) { store.moveToTop(task.id) }
                                    }
                                }
                                Button("删除", systemImage: "trash", role: .destructive) {
                                    withAnimation(elaborate ? .snappy:nil) { store.delete(task.id) }
                                }
                            } label: {
                                Image(systemName: "ellipsis").frame(width: 44, height: 44).contentShape(Rectangle())
                            }.tint(accent).accessibilityLabel("任务选项")
                        }
                        if task.id != visibleTasks.last?.id { Divider().overlay(.white.opacity(0.04)) }
                    }
                    }
                }
            }
            if doneCount > 0 {
                Button("清除当前列表已完成任务") { confirmClear = true }
                    .confirmationDialog("清除当前列表中的已完成任务？", isPresented: $confirmClear, titleVisibility: .visible) {
                        Button("清除", role: .destructive) {
                            let ids = Set(visibleTasks.filter(\.isDone).map(\.id))
                            withAnimation(elaborate ? .snappy:nil) { store.clearCompleted(identifiers: ids) }
                        }
                        Button("取消", role: .cancel) {}
                    }
                    .font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .trailing)
            }
        }.padding(14)
            .background(.black.opacity(0.35),in:RoundedRectangle(cornerRadius:19))
            .overlay {RoundedRectangle(cornerRadius:19).strokeBorder(.white.opacity(0.11),lineWidth:1).allowsHitTesting(false)}
    }
    private var workloadSummary: some View {
        TimelineView(.periodic(from: .now, by: store.session.isRunning ? 30 : 60)) { t in
            let workload = StudyWorkload(tasks: visibleTasks, session: store.session, at: t.date)
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(workloadLabel(workload))
                        .font(.caption.weight(.medium)).foregroundStyle(accent)
                    if workload.unestimatedTasks > 0 {
                        Text("\(workload.unestimatedTasks) 项未估时").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 2)
                Menu {
                    Picker("排序", selection: $taskSortKey) {
                        ForEach(StudyTaskSort.allCases) { sort in Text(sort.rawValue).tag(sort.rawValue) }
                    }
                } label: {
                    Label(taskSort.rawValue, systemImage: "arrow.up.arrow.down").font(.caption)
                }.tint(accent)
            }
        }
    }
    private func workloadLabel(_ workload: StudyWorkload) -> String {
        if workload.estimatedTasks == 0 {
            return workload.unestimatedTasks == 0 ? "当前列表已完成" : "未设置预计时间"
        }
        return workload.remainingMinutes == 0 ? "预计时长已用完" : "预计还需 \(workload.remainingMinutes) 分钟"
    }
    @ViewBuilder
    private func taskTimeProgress(_ task:StudyTask,seconds:TimeInterval) -> some View {
        let minutes=Int(seconds/60)
        if let estimate=task.validEstimatedMinutes {
            VStack(alignment:.leading,spacing:4) {
                Text("已专注 \(minutes) / 预计 \(estimate) 分钟")
                    .font(.caption2).foregroundStyle(accent.opacity(0.9))
                ProgressView(value:min(1,seconds/Double(estimate*60))).tint(accent)
                    .accessibilityLabel("预计专注时长进度")
            }
        } else if minutes > 0 {
            Text("已专注 \(minutes) 分钟").font(.caption2).foregroundStyle(accent.opacity(0.8))
        }
    }
    private func addTask() {
        withAnimation(elaborate ? .snappy:nil) {
            store.addTask(newTask)
            if taskFilter == .upcoming { taskFilter = .today }
        }
        newTask = ""
    }
}
