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
            liveActivity.sync(session,arrival:arrivalSnapshot,enabled:liveActivityEnabled)
        }
    }
    private(set) var nextStopRevision=UUID()
    var session = FocusSession() {
        didSet {
            if oldValue != session {nextStopRevision=UUID()}
            if let arrivalSnapshot,!arrivalSnapshot.isCurrent(for:session) {clearCompletionPresentation()}
            if let routeTraversal,!routeTraversal.compatible(session) {self.routeTraversal=nil;completedRouteReceipt=nil}
            #if DEBUG
            if session.finishedCountdown { completionLog.notice("finished session setter entered") }
            #endif
            persist(session, key: "session.v1")
            #if DEBUG
            if session.finishedCountdown { completionLog.notice("finished session persisted") }
            #endif
            // A cue-only edit is just local persistence. The same real timer
            // and its public system projection have not changed.
            let cueOnly=oldValue.continuationCue != session.continuationCue && oldValue.hasSameTimerState(as:session)
            if !cueOnly {
                // Session observation publishes synchronously; system integrations
                // run afterwards so their work cannot re-enter the setter.
                Task { @MainActor [weak self] in
                    self?.syncForegroundTicker()
                    self?.refreshLiveActivity()
                }
            }
        }
    }
    var tasks: [StudyTask] = [] { didSet { persist(tasks, key: "tasks.v1") } }
    private(set) var focusTickets: [FocusTicket] = [] {
        didSet { persist(focusTickets, key: "focus.tickets.v1") }
    }
    private(set) var focusRouteTickets:[FocusRouteTicket]=[]
    private(set) var routeTicketStorageAvailable=true
    private(set) var lastRoutePlan: FocusRoutePlan? {
        didSet {
            if let plan = lastRoutePlan { persist(plan, key:"focus.lastRoutePlan.v1") }
            else { defaults.removeObject(forKey:"focus.lastRoutePlan.v1") }
        }
    }
    var completionMessage: String?
    // Current result only; never persisted, backed up, or counted a second time.
    private(set) var arrivalSnapshot:FocusArrivalSnapshot?
    @ObservationIgnored private var routeTraversal:FocusRouteTraversalProof?
    private(set) var completedRouteReceipt:FocusCompletedRouteReceipt?
    var currentCompletedRouteReceipt:FocusCompletedRouteReceipt? {
        guard let completedRouteReceipt,completedRouteReceipt.matches(session:session,arrival:arrivalSnapshot) else {return nil}
        return completedRouteReceipt
    }
    private(set) var focusIntention=UserDefaults.standard.string(forKey:"focus.intention").flatMap(FocusProgram.cleanedIntention) {
        didSet {defaults.set(focusIntention,forKey:"focus.intention")}
    }
    private(set) var completionPulseID: UUID?
    private(set) var completionPulseAt: Date?
    // Only explicit successful departures emit this ephemeral visual token.
    private(set) var departurePulse:FocusDeparturePulse?
    @ObservationIgnored private var tickerID: UUID?
    @ObservationIgnored private var tickerDeadline: Date?
    @ObservationIgnored private var tickerTask: Task<Void, Never>?
    @ObservationIgnored private var isForeground = false
    #if DEBUG
    private let completionLog = Logger(subsystem:"com.focushaven.study",category:"CompletionSmoke")
    @ObservationIgnored var previewContinuationMounted=false
    @ObservationIgnored var previewContinuationModalVerified=false
    // The original fixture, actual sleep cover and newly mounted focus stage
    // share this DEBUG-only snapshot; no captured SwiftUI Binding is evidence.
    @ObservationIgnored var previewLiveActivityReturnBaseline:LiveActivityReturnSmokeSnapshot?
    @ObservationIgnored var previewLiveActivitySleepMounted=false
    @ObservationIgnored var previewLiveActivityReturnNavigated=false
    func reportPreviewContinuationMounted(_ displayed:FocusSession) {
        guard ProcessInfo.processInfo.arguments.contains("--preview-multi-route"),!previewContinuationMounted,
              displayed == session,session.canEditContinuationCue,session.continuationCue != nil,
              session.activeRoute?.segmentIndex == 0,session.finishedCountdown else {return}
        previewContinuationMounted=true
        Logger(subsystem:"com.focushaven.study",category:"MultiRouteSmoke")
            .notice("actual waiting-route continuation cue control mounted")
            #if targetEnvironment(simulator)
            _=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-")?.publish("route-cue-mounted")
            #endif
    }
    #endif
    /// Exactly one timer reconciler for the entire window; presenting or dismissing
    /// the immersive screen should never interrupt deadline reconciliation.
    func setForeground(_ active: Bool) {
        guard isForeground != active else { return }
        isForeground=active
        if active { tick() }
        syncForegroundTicker()
    }
    private func cancelForegroundTicker() {
        tickerID=nil
        tickerDeadline=nil
        tickerTask?.cancel()
        tickerTask=nil
    }
    private func syncForegroundTicker() {
        guard isForeground, let deadline=session.deadline else {
            cancelForegroundTicker()
            return
        }
        guard tickerDeadline != deadline || tickerID == nil else { return }
        cancelForegroundTicker()
        let id=UUID()
        tickerID=id
        tickerDeadline=deadline
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--preview-multi-route") {
            Logger(subsystem:"com.focushaven.study",category:"MultiRouteSmoke")
                .notice("multi-route deadline registered with foreground ticker")
                #if targetEnvironment(simulator)
                _=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-")?.publish("route-ticker")
                #endif
        }
        #endif
        tickerTask=Task { @MainActor [weak self] in
            while !Task.isCancelled, self?.tickerID == id,
                  self?.session.deadline == deadline {
                guard let delay=DeadlineWakePolicy.focusDelay(deadline:deadline,now:.now) else {break}
                do { try await Task.sleep(for:.seconds(delay)) } catch {break}
                guard !Task.isCancelled,self?.tickerID == id,
                      self?.session.deadline == deadline else {break}
                self?.tick(allowAutoAdvance:true)
            }
            if self?.tickerID == id {
                self?.cancelForegroundTicker()
                // A naturally advanced Pomodoro phase owns a new deadline.
                self?.syncForegroundTicker()
            }
        }
    }
    /// Significant system-time changes invalidate a monotonic sleep duration.
    func reconcileClockChange() {
        guard isForeground else { return }
        cancelForegroundTicker()
        tick()
        syncForegroundTicker()
    }
    private(set) var notificationStatus: UNAuthorizationStatus?
    private(set) var notificationDetail = "正在检查系统通知权限"
    private(set) var notificationError: String?
    @ObservationIgnored private var notificationGeneration = 0
    @ObservationIgnored private var scheduledNotificationDeadline: Date?
    @ObservationIgnored private var notificationSettingsGeneration = 0
    @ObservationIgnored private var notificationAuthorizationGeneration = 0
    @ObservationIgnored private let notificationWorker = SystemTimerNotifications.makeWorker()
    var foregroundHapticsEnabled = UserDefaults.standard.object(forKey: "focus.foregroundHaptics") as? Bool ?? true {
        didSet { defaults.set(foregroundHapticsEnabled, forKey: "focus.foregroundHaptics") }
    }
    var selectedTask: StudyTask? {
        tasks.first { $0.id == session.selectedTaskID && !$0.isDone }
    }
    init() {
        if let data = defaults.data(forKey: "session.v1"), let saved = try? JSONDecoder().decode(FocusSession.self, from: data) {
            var restored = saved
            restored.discardInvalidRoute()
            restored.normalizeContinuationCue()
            session = restored
        }
        if let data = defaults.data(forKey: "tasks.v1"), let saved = try? JSONDecoder().decode([StudyTask].self, from: data) { tasks = saved }
        if let data = defaults.data(forKey: "focus.tickets.v1"),
           let saved = try? JSONDecoder().decode([FocusTicket].self, from: data) {
            focusTickets = FocusTicket.cleaned(saved)
        }
        if let stored=defaults.object(forKey:FocusRouteTicket.storageKey) {
            if let data=stored as? Data,let saved=FocusRouteTicket.decodedStorage(data) {
                focusRouteTickets=saved
            } else {
                // Keep unknown or damaged bytes untouched.
                routeTicketStorageAvailable=false
            }
        }
        if let data = defaults.data(forKey:"focus.lastRoutePlan.v1"),
           let plan = try? JSONDecoder().decode(FocusRoutePlan.self, from:data), plan.isValid {
            lastRoutePlan = plan
        }
        let now=Date.now
        tick(now:now)
        if session.selectedTaskID != nil && selectedTask == nil { session.selectTask(nil,at:now) }
    }
    func refreshLiveActivity() {
        liveActivity.sync(session,arrival:arrivalSnapshot,enabled:liveActivityEnabled)
    }
    private func persist<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: key) }
    }
    func addTask(_ title: String) { addTask(StudyTask(title: title)) }
    func addTask(_ task: StudyTask) {
        guard !tasks.contains(where: { $0.id == task.id }) else { return }
        var new = task
        guard let cleaned=StudyTask.cleanedTitle(new.title) else {return}
        new.title=cleaned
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
        let replacement=String(cleaned.prefix(160))
        guard tasks[index].title != replacement else {return}
        if session.selectedTaskID==id {
            // The real cutoff owns the task title that existed before this
            // rename. A due-but-not-yet-published arrival cannot inherit
            // the replacement title.
            let now=Date.now
            tick(now:now)
        }
        tasks[index].title=replacement
    }
    func edit(_ edited: StudyTask) {
        guard let i = tasks.firstIndex(where: { $0.id == edited.id }) else { return }
        let title = edited.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        var updated = tasks[i]
        updated.title = String(title.prefix(160))
        updated.subject = edited.subject
        updated.dueDate = edited.dueDate.map { Calendar.current.startOfDay(for: $0) }
        updated.important = edited.important
        updated.estimatedMinutes = edited.validEstimatedMinutes
        let notes = edited.notes?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        updated.notes = notes.isEmpty ? nil : String(notes.prefix(500))
        if updated != tasks[i] {
            if session.selectedTaskID==edited.id,updated.title != tasks[i].title {
                tick(now:.now)
            }
            tasks[i] = updated
        }
    }
    func moveToTop(_ id: UUID) {
        guard let index = tasks.firstIndex(where: { $0.id == id }), index != 0 else { return }
        var reordered=tasks
        let task=reordered.remove(at:index)
        reordered.insert(task,at:0)
        tasks=reordered
    }
    func selectTask(_ id: UUID?) {
        guard id == nil || tasks.contains(where: { $0.id == id && !$0.isDone }) else { return }
        let now=Date.now
        tick(now:now)
        session.selectTask(id,at:now)
    }
    func toggle(_ id: UUID) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        let now=Date.now
        // Before flipping isDone, the same real timer must reconcile any
        // due arrival while selectedTask can still identify its true goal.
        if session.selectedTaskID==id {tick(now:now)}
        tasks[index].toggleCompletion(at:now)
        if tasks[index].isDone && session.selectedTaskID==id {
            // For early checkoff this closes the actual task interval at the
            // very same instant without replacing the running deadline.
            session.selectTask(nil,at:now)
        }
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
        routeTraversal=nil
        completedRouteReceipt=nil
        var restored=backup.session
        restored.clearContinuationCue()
        session = restored
        tasks = backup.tasks
        defaults.set(backup.dailyGoalMinutes, forKey: "focus.dailyGoalMinutes")
        if session.selectedTaskID != nil && selectedTask == nil { session.selectTask(nil) }
        clearCompletionPresentation()
        focusIntention=nil
    }
    func visibleTasks(_ filter: TaskFilter, now: Date = .now) -> [StudyTask] {
        tasks.filter { filter.includes($0, on: now) }
    }
    private func clearCompletionPresentation() {
        completionMessage=nil;completionPulseID=nil;completionPulseAt=nil;arrivalSnapshot=nil;departurePulse=nil
        completedRouteReceipt=nil
    }

    func tick(now: Date = .now, allowAutoAdvance: Bool = false) {
        let previous=session
        var next=previous
        let previousPhase=previous.phase
        let previousDeadline=previous.deadline
        let previousWasStudy=previous.isStudyPhase

        if next.advanceIfDue(at: now, inForeground: allowAutoAdvance) {
            #if DEBUG
            completionLog.notice("deadline reconciled; running=\(next.isRunning) foreground=\(allowAutoAdvance)")
            #endif
            let arrival=FocusArrivalSnapshot(before:previous,after:next,at:now,
                                             intention:focusIntention,taskTitle:selectedTask?.title)
            var fullReceipt:FocusCompletedRouteReceipt?
            if var evidence=routeTraversal {
                if let arrival,evidence.recordNatural(before:previous,after:next,arrival:arrival) {
                    routeTraversal=evidence
                    fullReceipt=evidence.completed(session:next,arrival:arrival)
                } else {routeTraversal=nil}
            }
            session = next
            arrivalSnapshot=arrival
            completedRouteReceipt=fullReceipt
            #if DEBUG
            completionLog.notice("finished session published")
            if let arrival {
                completionLog.notice("arrival receipt committed; kind=\(arrival.kind.rawValue,privacy:.public) focusSeconds=\(arrival.focusSeconds) deadlineMatches=\(arrival.completedAt == previousDeadline)")
            }
            #endif
            if previousWasStudy && (next.activeRoute == nil || next.activeRoute?.isLast == true) &&
                CompletionFeedbackPolicy.shouldCelebrate(mode:next.mode,previousPhase:previousPhase,
                                                       deadline:previousDeadline,now:now,foreground:allowAutoAdvance) {
                completionPulseAt=now
                completionPulseID=UUID()
            }
            if let route = next.activeRoute {
                completionMessage = route.isLast ? "旅途抵达 · 专注时间已完成" :
                    (!previousWasStudy ? "停靠结束，准备下一站" : (route.next?.isStop == true ? "本站专注结束，准备停靠" : "本站专注结束，准备下一站"))
            } else {
                completionMessage = next.mode == .countdown ? "倒计时结束" :
                    (previousPhase == .focus ? (next.phase == .longRest ? "完成一组番茄钟，准备长休息" : "专注完成，休息一下吧") : "休息结束，准备下一轮")
            }
            #if DEBUG
            completionLog.notice("completion UI state committed; seconds=\(next.displaySeconds(at:now)) pulse=\(self.completionPulseID != nil)")
            #endif
            // Notification calls are not part of the UI-state transaction.
            cancelTimerNotification()
            if next.isRunning { scheduleCurrentTimer(at:now) }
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
    /// The original rendered confirmation belongs only to its actual paused
    /// session and exact draft/ticket. Natural reconciliation wins first.
    @discardableResult func depart(_ intent:FocusDepartureIntent,currentDraft:FocusDepartureDraft?,
                                    confirmed:Bool,at now:Date = .now)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite else {return false}
        tick(now:now)
        guard intent.permits(current:session,tickets:focusTickets,currentDraft:currentDraft,
                             confirmed:confirmed,at:now,tasks:tasks) else {return false}
        let choice=intent.draft.taskSelection
        switch intent.draft.destination {
        case .program(let program):return startProgram(program,intention:intent.draft.intention,at:now,taskSelection:choice)
        case .single(let single):
            return startJourney(intention:intent.draft.intention,at:now,taskSelection:choice) {next in
                single.start(&next,at:now)
            }
        case .ticket(let ticket):return startTicket(ticket.id,intention:intent.draft.intention,at:now,taskSelection:choice)
        case .route(let route):return startRoute(route,at:now,taskSelection:choice)
        }
    }

    var arrivalTaskCompletion:FocusArrivalTaskCompletionIntent? {
        guard let arrivalSnapshot else {return nil}
        return FocusArrivalTaskCompletionIntent(receipt:arrivalSnapshot,session:session,tasks:tasks)
    }
    /// Check off exactly the real current task through the existing task
    /// operation. Never make FocusArrivalSnapshot itself complete homework.
    @discardableResult func completeArrivalTask(_ request:FocusArrivalTaskCompletionIntent,at now:Date = .now)->Bool {
        guard request.permits(current:session,arrival:arrivalSnapshot,tasks:tasks,at:now) else {return false}
        tick(now:now)
        guard request.permits(current:session,arrival:arrivalSnapshot,tasks:tasks,at:now) else {return false}
        var unlinked=session
        unlinked.selectTask(nil,at:now)
        toggle(request.task.id)
        guard let actual=tasks.first(where:{$0.id==request.task.id}),actual.isDone,
              actual.completedAt != nil,session==unlinked,
              arrivalSnapshot==request.receipt,request.receipt.permitsHomeward(for:session) else {return false}
        return true
    }

    var onwardDepartureOptions:[FocusOnwardDepartureIntent] {
        guard let arrivalSnapshot else {return []}
        return FocusOnwardDepartureIntent.choices.compactMap {
            FocusOnwardDepartureIntent(receipt:arrivalSnapshot,session:session,minutes:$0,tasks:tasks)
        }
    }
    /// Only the exact previously displayed terminal action, following the
    /// original reconciliation and explicit departure path. Never bring
    /// along a changed task, another receipt or an old route leg.
    @discardableResult func departAfterArrival(_ request:FocusOnwardDepartureIntent,at now:Date = .now)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite else {return false}
        tick(now:now)
        guard request.permits(current:session,arrival:arrivalSnapshot,tasks:tasks,at:now) else {return false}
        return depart(request.departure,currentDraft:request.departure.draft,confirmed:false,at:now)
    }

    /// Start a deliberate focus ritual from the same timer state machine, not
    /// a new timer. The UI confirms replacement of any paused work beforehand.
    @discardableResult func startProgram(_ program:FocusProgram,intention:String,at now:Date = .now,
                                         taskSelection:FocusDepartureTaskSelection = .preserve)->Bool {
        startJourney(intention:intention,at:now,taskSelection:taskSelection) {next in program.start(&next,at:now)}
    }

    /// Ticket edits do not affect the current journey, audio, or history.
    @discardableResult func saveTicket(_ ticket: FocusTicket) -> Bool {
        var next = focusTickets
        guard FocusTicket.upsert(ticket, into: &next) else { return false }
        focusTickets = next
        return true
    }
    func deleteTicket(_ id: UUID) {
        focusTickets.removeAll { $0.id == id }
    }
    @discardableResult func startTicket(_ id: UUID,intention:String,at now:Date = .now,
                                        taskSelection:FocusDepartureTaskSelection = .preserve)->Bool {
        guard let ticket=focusTickets.first(where:{$0.id==id}) else {return false}
        return startJourney(intention:intention,at:now,taskSelection:taskSelection) {next in ticket.start(&next,at:now)}
    }

    /// Re-read the canonical local collection before any mutation. Refuse
    /// unknown bytes or a newer value rather than overwrite an old snapshot.
    func routeTicketStorageMatchesCurrent()->Bool {
        guard routeTicketStorageAvailable else {return false}
        guard let stored=defaults.object(forKey:FocusRouteTicket.storageKey) else {return focusRouteTickets.isEmpty}
        guard let data=stored as? Data,let decoded=FocusRouteTicket.decodedStorage(data) else {return false}
        return decoded==focusRouteTickets
    }
    private func commitRouteTickets(_ next:[FocusRouteTicket])->Bool {
        guard routeTicketStorageMatchesCurrent(),let encoded=FocusRouteTicket.encodedStorage(next) else {return false}
        defaults.set(encoded,forKey:FocusRouteTicket.storageKey)
        guard defaults.data(forKey:FocusRouteTicket.storageKey)==encoded else {return false}
        focusRouteTickets=next
        return true
    }
    /// Mutate only the explicitly chosen local route ticket collection.
    /// No timer, prepared route, selected task, history or playback write.
    @discardableResult func saveRouteTicket(title:String,request:FocusRouteTicketIntent,
                                           currentDraft:FocusDepartureDraft?)->Bool {
        guard case .save(let plan)=request.choice,
              request.matches(current:session,arrival:arrivalSnapshot,draft:currentDraft,tickets:focusRouteTickets),
              let ticket=FocusRouteTicket(title:title,plan:plan),
              let next=FocusRouteTicket.adding(ticket,to:focusRouteTickets) else {return false}
        return commitRouteTickets(next)
    }
    @discardableResult func removeRouteTicket(request:FocusRouteTicketIntent,
                                             currentDraft:FocusDepartureDraft?)->Bool {
        guard case .reuse(let ticket)=request.choice,
              request.matches(current:session,arrival:arrivalSnapshot,draft:currentDraft,tickets:focusRouteTickets),
              let next=FocusRouteTicket.removing(ticket,from:focusRouteTickets) else {return false}
        return commitRouteTickets(next)
    }

    /// Explicit collection from the still-current genuine completed
    /// receipt, never a fabricated departure draft. Reuses the original
    /// canonical three-ticket storage and all existing write validation.
    func completedRoutePlanTicketIntent(receipt:FocusCompletedRouteReceipt)->CompletedRoutePlanTicketIntent? {
        guard currentCompletedRouteReceipt==receipt,routeTicketStorageMatchesCurrent() else {return nil}
        return CompletedRoutePlanTicketIntent(session:session,arrival:arrivalSnapshot,receipt:receipt,tickets:focusRouteTickets)
    }
    @discardableResult func saveCompletedRoutePlan(_ request:CompletedRoutePlanTicketIntent)->Bool {
        guard let next=request.savedCollection(current:session,arrival:arrivalSnapshot,
                completed:currentCompletedRouteReceipt,tickets:focusRouteTickets) else {return false}
        return commitRouteTickets(next)
    }
    @discardableResult func undoCompletedRoutePlan(_ request:CompletedRoutePlanTicketIntent)->Bool {
        guard let next=request.undoneCollection(current:session,arrival:arrivalSnapshot,
                completed:currentCompletedRouteReceipt,tickets:focusRouteTickets) else {return false}
        return commitRouteTickets(next)
    }

    /// Remember the last planned route offline without triggering playback.
    func rememberRoute(_ plan: FocusRoutePlan) {
        guard plan.isValid else { return }
        lastRoutePlan = plan
    }
    @discardableResult func startRoute(_ plan:FocusRoutePlan,at now:Date = .now,
                                       taskSelection:FocusDepartureTaskSelection = .preserve)->Bool {
        let started=startJourney(intention:plan.goal,at:now,taskSelection:taskSelection) {next in next.startRoute(plan,at:now)}
        if started { rememberRoute(plan) }
        return started
    }

    private func startJourney(intention:String,at now:Date,
                              taskSelection:FocusDepartureTaskSelection,
                              configure:(inout FocusSession)->Bool)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite else {return false}
        tick(now:now)
        var next=session
        guard !next.isRunning,taskSelection.permits(tasks:tasks) else {return false}
        // A paused interval has already committed its old task record.
        // Change attribution in the local copy only, before starting any
        // new interval; a refused configuration never commits the copy.
        guard taskSelection.apply(to:&next,at:now),configure(&next) else {return false}
        focusIntention=FocusProgram.cleanedIntention(intention)
        clearCompletionPresentation()
        routeTraversal=FocusRouteTraversalProof(session:next,at:now)
        session=next
        departurePulse=FocusDeparturePulse(session:next,at:now)
        cancelTimerNotification()
        scheduleCurrentTimer(at:now)
        return true
    }
    /// Programmatic clients get the same explicit real snapshot guard even
    /// when their action is immediate; user-facing views capture it at render.
    func toggleTimer(now: Date = .now) {
        _ = performPrimaryControl(FocusPrimaryControlIntent(session:session),at:now)
    }
    /// Reconcile once using the actual action time, then execute only the
    /// operation previously displayed. Natural completion owns its receipt.
    @discardableResult func performPrimaryControl(_ intent:FocusPrimaryControlIntent,at now:Date = .now)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite else {return false}
        tick(now:now)
        guard intent.permits(current:session,at:now) else {return false}
        if intent.action == .pause {
            session.pause(at:now)
            cancelTimerNotification()
        } else {
            if session.activeRoute == nil && (session.finishedCountdown || session.elapsedAt(now)==0 && session.phase == .focus) {focusIntention=nil}
            clearCompletionPresentation()
            let before=session
            var next=before
            next.start(at:now)
            if intent.action == .restartRoute {
                routeTraversal=FocusRouteTraversalProof(session:next,at:now)
            } else if intent.action == .nextStop || intent.action == .nextStudy {
                if var evidence=routeTraversal,evidence.beginFollowing(before:before,after:next,at:now) {
                    routeTraversal=evidence
                } else {routeTraversal=nil}
            }
            session=next
            if FocusDeparturePulse.celebrates(intent.action) {
                departurePulse=FocusDeparturePulse(session:session,at:now)
            }
            scheduleCurrentTimer(at:now)
        }
        return true
    }
    /// As for any other old timer action, natural reconciliation wins.
    /// Invalidate the original notification generation before using the
    /// already-authorized existing scheduling path for the same clock.
    @discardableResult func extendCountdown(_ request:FocusCountdownExtensionIntent,minutes:Int,at now:Date = .now)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite else {return false}
        tick(now:now)
        guard arrivalSnapshot==nil else {return false}
        var next=session
        guard next.extendCountdown(request,minutes:minutes,at:now) else {return false}
        cancelTimerNotification()
        session=next
        scheduleCurrentTimer(at:now)
        return true
    }

    /// The actual paused session owns this edit; exact store revision
    /// rejects callbacks even after an A→B→A total change.
    @discardableResult func adjustPausedCountdown(_ request:FocusPausedCountdownAdjustmentIntent,
        delta:Int,expectedRevision:UUID,expectedTask:StudyTask?,expectedIntention:String?,at now:Date = .now)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite,expectedRevision==nextStopRevision else {return false}
        tick(now:now)
        guard expectedRevision==nextStopRevision,arrivalSnapshot==nil,selectedTask==expectedTask,
              session.selectedTaskID==expectedTask?.id,focusIntention==expectedIntention else {return false}
        var next=session
        guard next.adjustPausedCountdown(request,delta:delta,at:now) else {return false}
        // A paused interval has no pending running deadline. Neither
        // the sound store nor the timer notification scheduler is called.
        session=next
        return true
    }

    /// Pure UI can still expose only a validated Pause/Resume, never an
    /// idle departure or an unconfirmed next route segment.
    @discardableResult func performPureControl(_ intent:FocusPureControlIntent,at now:Date = .now)->Bool {
        performPrimaryControl(intent.primary,at:now)
    }
    @discardableResult func updateContinuationCue(_ text:String?,ifUnchanged expected:FocusSession,at now:Date = .now)->Bool {
        tick(now:now)
        var next=session
        guard next.updateContinuationCue(text,ifUnchanged:expected) else {return false}
        if next != session {session=next}
        return true
    }

    func resetTimer() {
        let now=Date.now
        tick(now:now)
        resetReconciledTimer(at:now)
    }

    /// The UI can confirm only the session it actually saw. Reconcile first,
    /// so a natural deadline that occurs while the dialog is open is never
    /// erased by a delayed destructive action.
    @discardableResult func resetTimer(ifUnchanged request:FocusResetIntent,confirmed:Bool,at now:Date = .now)->Bool {
        tick(now:now)
        guard request.permitsReset(current:session,confirmed:confirmed) else {return false}
        resetReconciledTimer(at:now)
        return true
    }

    private func resetReconciledTimer(at now:Date) {
        routeTraversal=nil
        session.reset(at:now)
        focusIntention=nil
        clearCompletionPresentation()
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
    @discardableResult func applyTimerSettings(_ intent:TimerSettingsSaveIntent,confirmed:Bool,
                                               at now:Date = .now)->Bool {
        // Visual-only settings are independent. An untouched timer draft is
        // not a request to restore old durations or change the current clock.
        if !intent.hasEdits {return true}
        guard now.timeIntervalSinceReferenceDate.isFinite else {return false}
        tick(now:now)
        switch intent.resolution(current:session,arrival:arrivalSnapshot,at:now) {
        case .unchanged:return true
        case .stale:return false
        case .apply(let draft,let reset,let confirmation):
            guard !confirmation || confirmed else {return false}
            var next=session
            if reset {
                // Existing reset semantics, committed once at the same real
                // instant. Keep all actual prior records and task identity.
                next.configure(focus:draft.focus,rest:draft.rest,countdown:draft.countdown,at:now)
            }
            next.configurePomodoro(longBreak:draft.longRest,rounds:draft.rounds,autoAdvance:draft.autoAdvance)
            publishTimerConfiguration(next,reset:reset)
            return true
        }
    }

    private func publishTimerConfiguration(_ next:FocusSession,reset:Bool) {
        if reset {routeTraversal=nil;focusIntention=nil;clearCompletionPresentation()}
        session=next
        if reset {cancelTimerNotification()}
    }

    @discardableResult func applyQuickTimerConfiguration(_ intent:TimerQuickConfigurationIntent,
                                                          confirmed:Bool,at now:Date = .now)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite else {return false}
        tick(now:now)
        guard intent.permits(current:session,arrival:arrivalSnapshot,confirmed:confirmed,at:now) else {return false}
        var next=session
        switch intent.change {
        case .mode(let mode):
            next.changeMode(mode,at:now)
        case .duration(let minutes):
            if next.mode == .countdown {
                next.configure(focus:next.focusMinutes,rest:next.breakMinutes,countdown:minutes,at:now)
            } else if next.phase == .focus {
                next.configure(focus:minutes,rest:next.breakMinutes,countdown:next.countdownMinutes,at:now)
            } else if next.phase == .longRest {
                next.reset(at:now)
                next.configurePomodoro(longBreak:minutes,rounds:next.rules.roundsPerLongBreak,autoAdvance:next.rules.autoAdvance)
            } else {
                next.configure(focus:next.focusMinutes,rest:minutes,countdown:next.countdownMinutes,at:now)
            }
        }
        publishTimerConfiguration(next,reset:true)
        return true
    }

    func configureRules(longBreak: Int, rounds: Int, autoAdvance: Bool) {
        session.configurePomodoro(longBreak: longBreak, rounds: rounds, autoAdvance: autoAdvance)
    }
    @discardableResult func adjustUpcomingStop(_ request:FocusNextStopAdjustmentIntent,minutes:Int,expectedRevision:UUID,at now:Date = .now)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite,expectedRevision==nextStopRevision else {return false}
        tick(now:now)
        guard expectedRevision==nextStopRevision else {return false}
        let before=session
        var next=before
        // No inferred or reconstructed receipt after a process restart.
        guard let receipt=arrivalSnapshot,next.adjustNextStop(ifUnchanged:request,minutes:minutes,at:now),
              let retained=receipt.afterUpcomingStopAdjustment(before:before,after:next,request:request,minutes:minutes,at:now) else {return false}
        if var evidence=routeTraversal,evidence.acceptUpcomingStopEdit(before:before,after:next,request:request,minutes:minutes,at:now) {
            routeTraversal=evidence
        } else {routeTraversal=nil}
        arrivalSnapshot=retained
        session=next
        return true
    }
    @discardableResult func prepareNextJourneyFromStopwatch(_ request:FocusStopwatchNextJourneyIntent,
            expectedRevision:UUID,expectedTask:StudyTask?,expectedIntention:String?,at now:Date = .now)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite,expectedRevision==nextStopRevision else {return false}
        tick(now:now)
        guard expectedRevision==nextStopRevision,arrivalSnapshot==nil,selectedTask==expectedTask,
              session.selectedTaskID==expectedTask?.id,focusIntention==expectedIntention else {return false}
        var next=session
        guard next.prepareNextJourneyFromStopwatch(request,confirmed:true,at:now) else {return false}
        publishTimerConfiguration(next,reset:true)
        return true
    }
    var upcomingStationSwapAvailable:Bool {
        arrivalSnapshot==nil && FocusUpcomingStationSwapIntent(session:session) != nil &&
            routeTraversal?.compatible(session)==true
    }
    @discardableResult func swapUpcomingStations(_ request:FocusUpcomingStationSwapIntent,
                                                 expectedRevision:UUID,at now:Date = .now)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite,expectedRevision==nextStopRevision else {return false}
        tick(now:now)
        guard expectedRevision==nextStopRevision,arrivalSnapshot==nil,
              var proof=routeTraversal else {return false}
        let before=session
        var next=before
        guard next.swapUpcomingStations(ifUnchanged:request,at:now),
              proof.acceptUpcomingStationSwap(before:before,after:next,request:request,at:now) else {return false}
        // The same running stop and its one absolute deadline continue.
        // Keep actual prior proof and the separately saved departure plan.
        routeTraversal=proof
        session=next
        return true
    }
    @discardableResult func adjustUpcomingStudy(_ request:FocusNextStudyAdjustmentIntent,minutes:Int,at now:Date = .now)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite else {return false}
        tick(now:now)
        let before=session
        var next=before
        guard next.adjustNextStudy(ifUnchanged:request,minutes:minutes,at:now) else {return false}
        // A waiting completed leg keeps its real receipt, but binds it to
        // this exact newly adjusted route. In-flight stop deadline, history,
        // active task and the saved departure template are untouched.
        if let receipt=arrivalSnapshot {
            guard let retained=receipt.afterUpcomingStudyAdjustment(before:before,after:next,
                request:request,minutes:minutes,at:now) else {return false}
            arrivalSnapshot=retained
        }
        if var evidence=routeTraversal,evidence.acceptUpcomingEdit(before:before,after:next) {
            routeTraversal=evidence
        } else {routeTraversal=nil}
        session=next
        // Same absolute deadline: existing worker reuses it, and there is
        // no cancellation, reschedule, reset, or audio action here.
        return true
    }

    @discardableResult func endStopoverEarly(ifUnchanged request:FocusStopoverAdvanceIntent,confirmed:Bool,at now:Date = .now)->Bool {
        tick(now:now)
        var next=session
        guard next.endStopoverEarly(ifUnchanged:request,confirmed:confirmed,at:now) else {return false}
        if var evidence=routeTraversal,evidence.recordEarlyStop(before:session,after:next,at:now) {
            routeTraversal=evidence
        } else {routeTraversal=nil}
        clearCompletionPresentation()
        session=next
        departurePulse=FocusDeparturePulse(session:next,at:now)
        cancelTimerNotification()
        scheduleCurrentTimer(at:now)
        return true
    }
    func skipRest() {
        guard let displayed=FocusRestSkipIntent(session:session) else {return}
        _ = performRestSkip(displayed)
    }
    @discardableResult func performRestSkip(_ intent:FocusRestSkipIntent,at now:Date = .now)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite else {return false}
        tick(now:now)
        guard intent.permits(current:session,at:now) else {return false}
        session.skipRest(at:now)
        arrivalSnapshot=nil
        completionMessage = "已跳过休息，准备下一轮"
        cancelTimerNotification()
        return true
    }
    private var notificationsAuthorized: Bool {
        guard let status = notificationStatus else { return false }
        return status == .authorized || status == .provisional || status == .ephemeral
    }
    private func cancelTimerNotification() {
        notificationGeneration += 1
        scheduledNotificationDeadline = nil
        // Always invalidate queued adds. The worker owns whether the fixed
        // identifier can still be pending; known-empty repeated cancels do no IPC.
        notificationWorker.cancel(generation:notificationGeneration)
        notificationError = nil
    }
    private func scheduleCurrentTimer(at now: Date) {
        guard notificationsAuthorized, let deadline = session.deadline, deadline > now else { return }
        if let scheduled = scheduledNotificationDeadline, abs(scheduled.timeIntervalSince(deadline)) < 0.1 { return }
        scheduledNotificationDeadline = deadline
        let title: String
        if let route = session.activeRoute {
            // Notifications contain only a generic timer status, not the route goal.
            title = route.isLast ? "专注旅途抵达" : (route.current?.isStop == true ? "停靠结束" : "本站专注结束")
        } else {
            title = session.mode == .countdown ? "倒计时结束" :
                (session.phase == .focus ? "专注完成" : "休息结束")
        }
        scheduleNotification(deadline:deadline,title:title)
    }
    private func scheduleNotification(deadline: Date,title: String) {
        notificationGeneration += 1
        let generation = notificationGeneration
        notificationError = nil
        notificationWorker.schedule(.init(generation:generation,deadline:deadline,title:title)) { [weak self] result in
            Task { @MainActor [weak self] in
                guard let self, self.notificationGeneration == generation else { return }
                switch result {
                case .scheduled: self.notificationError=nil
                case .expired: self.scheduledNotificationDeadline=nil
                case .failed(let message):
                    self.scheduledNotificationDeadline=nil
                    self.notificationError="提醒未能安排：\(message)"
                }
            }
        }
    }
    /// Re-read settings on entry and after authorization; resume the current deadline if permitted.
    func refreshNotificationSettings() async {
        notificationSettingsGeneration += 1
        let generation=notificationSettingsGeneration
        let settings = await SystemTimerNotifications.settings(using:notificationWorker)
        guard generation == notificationSettingsGeneration else {return}
        notificationStatus = settings.authorizationStatus
        switch settings.authorizationStatus {
        case .notDetermined: notificationDetail = "尚未请求权限 · 后台计时需要通知授权"
        case .denied: notificationDetail = "未允许通知 · 可前往系统设置开启"
        case .authorized, .ephemeral:
            notificationDetail = settings.soundEnabled ? "已授权计时通知" : "已授权通知 · 系统通知声音已关闭"
        case .provisional: notificationDetail = "已授权静默通知 · 可在系统设置开启声音与横幅"
        @unknown default: notificationDetail = "系统通知权限未知"
        }
        let now = Date.now
        if notificationsAuthorized, let deadline = session.deadline, deadline > now {
            scheduleCurrentTimer(at: now)
        } else {
            // Includes an authorized idle restore: clear any legacy reminder
            // once rather than leaving a previous process's request pending.
            cancelTimerNotification()
        }
    }
    func requestNotifications() async {
        notificationAuthorizationGeneration += 1
        let generation = notificationAuthorizationGeneration
        let error=await SystemTimerNotifications.requestAuthorization(using:notificationWorker)
        guard generation == notificationAuthorizationGeneration else { return }
        let expectedSettingsGeneration = notificationSettingsGeneration + 1
        await refreshNotificationSettings()
        guard generation == notificationAuthorizationGeneration,
              notificationSettingsGeneration == expectedSettingsGeneration,
              !notificationsAuthorized else { return }
        if let error {notificationError="无法请求通知权限：\(error)"}
    }
}
