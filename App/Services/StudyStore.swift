import Foundation
import SwiftUI
import Observation
import UserNotifications
import UIKit
#if DEBUG
import OSLog
#endif

@MainActor @Observable final class StudyStore {
    private let defaults = UserDefaults.standard
    let liveActivity = FocusLiveActivityManager()
    var liveActivityEnabled = UserDefaults.standard.bool(forKey: "appearance.liveActivity") {
        didSet {
            defaults.set(liveActivityEnabled, forKey: "appearance.liveActivity")
            refreshLiveActivity()
        }
    }
    var session = FocusSession() {
        didSet {
            persist(session, key: "session.v1")
            refreshLiveActivity()
            syncForegroundTicker()
        }
    }
    var tasks: [StudyTask] = [] { didSet { persist(tasks, key: "tasks.v1") } }
    var completionMessage: String?
    private(set) var completionPulseID: UUID?
    private(set) var completionPulseAt: Date?
    @ObservationIgnored private var foregroundTicker: Task<Void,Never>?
    @ObservationIgnored private var isForeground = false
    #if DEBUG
    private let completionLog = Logger(subsystem:"com.focushaven.study",category:"CompletionSmoke")
    #endif
    /// Exactly one timer reconciler for the entire window; presenting or dismissing
    /// the immersive screen should never interrupt deadline reconciliation.
    func setForeground(_ active: Bool) {
        guard isForeground != active else { return }
        isForeground=active
        if active { tick() }
        syncForegroundTicker()
    }
    private func syncForegroundTicker() {
        guard isForeground, session.isRunning else {
            foregroundTicker?.cancel()
            foregroundTicker=nil
            return
        }
        guard foregroundTicker == nil else { return }
        foregroundTicker=Task { @MainActor [weak self] in
            while !Task.isCancelled, self?.session.isRunning == true {
                self?.tick(allowAutoAdvance:true)
                guard !Task.isCancelled, self?.session.isRunning == true else { return }
                do { try await Task.sleep(for:.milliseconds(200)) } catch { return }
            }
        }
    }
    private(set) var notificationStatus: UNAuthorizationStatus?
    private(set) var notificationDetail = "正在检查系统通知权限"
    private(set) var notificationError: String?
    @ObservationIgnored private var notificationGeneration = 0
    @ObservationIgnored private var scheduledNotificationDeadline: Date?
    var foregroundHapticsEnabled = UserDefaults.standard.object(forKey: "focus.foregroundHaptics") as? Bool ?? true {
        didSet { defaults.set(foregroundHapticsEnabled, forKey: "focus.foregroundHaptics") }
    }
    var selectedTask: StudyTask? {
        tasks.first { $0.id == session.selectedTaskID && !$0.isDone }
    }
    init() {
        if let data = defaults.data(forKey: "session.v1"), let saved = try? JSONDecoder().decode(FocusSession.self, from: data) { session = saved }
        if let data = defaults.data(forKey: "tasks.v1"), let saved = try? JSONDecoder().decode([StudyTask].self, from: data) { tasks = saved }
        tick()
        if session.selectedTaskID != nil && selectedTask == nil { session.selectTask(nil) }
    }
    func refreshLiveActivity() {
        liveActivity.sync(session, enabled: liveActivityEnabled)
    }
    private func persist<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: key) }
    }
    func addTask(_ title: String) { addTask(StudyTask(title: title)) }
    func addTask(_ task: StudyTask) {
        guard !tasks.contains(where: { $0.id == task.id }) else { return }
        var new = task
        let cleaned = new.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        new.title = String(cleaned.prefix(160))
        new.dueDate = new.dueDate.map { Calendar.current.startOfDay(for: $0) }
        new.estimatedMinutes = new.validEstimatedMinutes
        let notes = new.notes?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        new.notes = notes.isEmpty ? nil : String(notes.prefix(500))
        new.isDone = false; new.completedAt = nil
        tasks.append(new)
    }
    func rename(_ id: UUID, to title: String) {
        let cleaned = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[index].title = String(cleaned.prefix(160))
    }
    func edit(_ edited: StudyTask) {
        guard let i = tasks.firstIndex(where: { $0.id == edited.id }) else { return }
        let title = edited.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        tasks[i].title = String(title.prefix(160))
        tasks[i].subject = edited.subject
        tasks[i].dueDate = edited.dueDate.map { Calendar.current.startOfDay(for: $0) }
        tasks[i].important = edited.important
        tasks[i].estimatedMinutes = edited.validEstimatedMinutes
        let notes = edited.notes?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        tasks[i].notes = notes.isEmpty ? nil : String(notes.prefix(500))
    }
    func moveToTop(_ id: UUID) {
        guard let index = tasks.firstIndex(where: { $0.id == id }), index != 0 else { return }
        let task = tasks.remove(at: index)
        tasks.insert(task, at: 0)
    }
    func selectTask(_ id: UUID?) {
        guard id == nil || tasks.contains(where: { $0.id == id && !$0.isDone }) else { return }
        tick()
        session.selectTask(id)
    }
    func toggle(_ id: UUID) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[index].toggleCompletion()
        if tasks[index].isDone && session.selectedTaskID == id { selectTask(nil) }
    }
    func delete(_ id: UUID) {
        if session.selectedTaskID == id { selectTask(nil) }
        tasks.removeAll { $0.id == id }
    }
    func clearCompleted(identifiers: Set<UUID>) {
        tasks.removeAll { $0.isDone && identifiers.contains($0.id) }
    }
    func restoreBackup(_ backup: StudyBackup) {
        // User explicitly confirms this replacement in DataToolsView.
        cancelTimerNotification()
        session = backup.session
        tasks = backup.tasks
        defaults.set(backup.dailyGoalMinutes, forKey: "focus.dailyGoalMinutes")
        if session.selectedTaskID != nil && selectedTask == nil { session.selectTask(nil) }
        completionMessage = nil
        completionPulseID = nil
        completionPulseAt = nil
    }
    func visibleTasks(_ filter: TaskFilter, now: Date = .now) -> [StudyTask] {
        tasks.filter { filter.includes($0, on: now) }
    }
    func tick(now: Date = .now, allowAutoAdvance: Bool = false) {
        var next = session
        let previousPhase = next.phase
        let previousDeadline = next.deadline
        if next.advanceIfDue(at: now, inForeground: allowAutoAdvance) {
            #if DEBUG
            completionLog.notice("deadline reconciled; running=\(next.isRunning) foreground=\(allowAutoAdvance)")
            #endif
            session = next
            if CompletionFeedbackPolicy.shouldCelebrate(mode:next.mode,previousPhase:previousPhase,
                                                       deadline:previousDeadline,now:now,foreground:allowAutoAdvance) {
                completionPulseAt=now
                completionPulseID=UUID()
            }
            completionMessage = next.mode == .countdown ? "倒计时结束" :
                (previousPhase == .focus ? (next.phase == .longRest ? "完成一组番茄钟，准备长休息" : "专注完成，休息一下吧") : "休息结束，准备下一轮")
            cancelTimerNotification()
            if next.isRunning { scheduleCurrentTimer(at: now) }
            #if DEBUG
            completionLog.notice("completion UI state committed; seconds=\(next.displaySeconds(at:now)) pulse=\(self.completionPulseID != nil)")
            #endif
            if foregroundHapticsEnabled, allowAutoAdvance, let deadline = previousDeadline,
               (0...3).contains(now.timeIntervalSince(deadline)) {
                // Deliver haptic feedback after publishing the completed timer state.
                Task { @MainActor in
                    await Task.yield()
                    #if !targetEnvironment(simulator)
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    #endif
                }
            }
        }
    }
    func toggleTimer(now: Date = .now) {
        tick(now: now)
        if session.isRunning {
            session.pause(at: now)
            cancelTimerNotification()
        } else {
            completionMessage = nil
            completionPulseID = nil
            completionPulseAt = nil
            session.start(at: now)
            scheduleCurrentTimer(at: now)
        }
    }
    func resetTimer() {
        tick()
        session.reset()
        completionMessage = nil
        completionPulseID = nil
        completionPulseAt = nil
        cancelTimerNotification()
    }
    func setMode(_ mode: TimerMode) {
        if mode != session.mode {
            resetTimer()
            session.changeMode(mode)
        }
    }
    func configure(focus: Int, rest: Int, countdown: Int) {
        resetTimer()
        session.configure(focus: focus, rest: rest, countdown: countdown)
    }
    func applyTimerSettings(_ draft: TimerSettingsDraft) {
        guard draft != TimerSettingsDraft(session: session) else { return }
        if draft.requiresTimerReset(comparedTo: session) {
            configure(focus: draft.focus, rest: draft.rest, countdown: draft.countdown)
        }
        configureRules(longBreak: draft.longRest, rounds: draft.rounds, autoAdvance: draft.autoAdvance)
    }
    func configureRules(longBreak: Int, rounds: Int, autoAdvance: Bool) {
        session.configurePomodoro(longBreak: longBreak, rounds: rounds, autoAdvance: autoAdvance)
    }
    func skipRest() {
        session.skipRest()
        completionMessage = "已跳过休息，准备下一轮"
        cancelTimerNotification()
    }
    func applyPreset(minutes: Int) {
        guard session.acceptsPreset(minutes) else { return }
        var focus = session.focusMinutes
        var rest = session.breakMinutes
        var countdown = session.countdownMinutes
        if session.mode == .countdown { countdown = minutes }
        else if session.phase == .focus { focus = minutes }
        else if session.phase == .longRest {
            resetTimer()
            configureRules(longBreak: minutes, rounds: session.rules.roundsPerLongBreak, autoAdvance: session.rules.autoAdvance)
            return
        }
        else { rest = minutes }
        configure(focus: focus, rest: rest, countdown: countdown)
    }
    private var notificationsAuthorized: Bool {
        guard let status = notificationStatus else { return false }
        return status == .authorized || status == .provisional || status == .ephemeral
    }
    private func cancelTimerNotification() {
        notificationGeneration += 1
        scheduledNotificationDeadline = nil
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["session-complete"])
        notificationError = nil
    }
    private func scheduleCurrentTimer(at now: Date) {
        guard notificationsAuthorized, let deadline = session.deadline, deadline > now else { return }
        if let scheduled = scheduledNotificationDeadline, abs(scheduled.timeIntervalSince(deadline)) < 0.1 { return }
        scheduledNotificationDeadline = deadline
        let title = session.mode == .countdown ? "倒计时结束" :
            (session.phase == .focus ? "专注完成" : "休息结束")
        scheduleNotification(seconds: max(1, deadline.timeIntervalSince(now)), title: title)
    }
    private func scheduleNotification(seconds: TimeInterval, title: String) {
        notificationGeneration += 1
        let generation = notificationGeneration
        notificationError = nil
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = "静屿 · 留一点时间给自己"
        content.sound = .default
        let request = UNNotificationRequest(identifier: "session-complete", content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false))
        UNUserNotificationCenter.current().add(request) { [weak self] error in
            let message = error?.localizedDescription
            Task { @MainActor [weak self] in
                guard let self, self.notificationGeneration == generation else { return }
                if message != nil { self.scheduledNotificationDeadline = nil }
                self.notificationError = message.map { "提醒未能安排：\($0)" }
            }
        }
    }
    /// Re-read settings on entry and after authorization; resume the current deadline if permitted.
    func refreshNotificationSettings() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationStatus = settings.authorizationStatus
        switch settings.authorizationStatus {
        case .notDetermined: notificationDetail = "尚未请求权限 · 后台计时需要通知授权"
        case .denied: notificationDetail = "未允许通知 · 可前往系统设置开启"
        case .authorized, .ephemeral:
            notificationDetail = settings.soundSetting == .enabled ? "已授权计时通知" : "已授权通知 · 系统通知声音已关闭"
        case .provisional: notificationDetail = "已授权静默通知 · 可在系统设置开启声音与横幅"
        @unknown default: notificationDetail = "系统通知权限未知"
        }
        if notificationsAuthorized { scheduleCurrentTimer(at: .now) }
        else { cancelTimerNotification() }
    }
    func requestNotifications() async {
        do {
            _ = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
            await refreshNotificationSettings()
        } catch {
            await refreshNotificationSettings()
            notificationError = "无法请求通知权限：\(error.localizedDescription)"
        }
    }
}
