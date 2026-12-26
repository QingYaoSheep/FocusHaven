import Foundation

/// Purpose-built focus entry points, not a second timer model.
enum FocusProgram:String,CaseIterable,Identifiable,Codable {
    case sprint,classic,deep,endurance
    var id:Self {self}
    var title:String {
        switch self {case .sprint:"轻量冲刺";case .classic:"番茄专注";case .deep:"深度心流";case .endurance:"长时阅读"}
    }
    var symbol:String {
        switch self {case .sprint:"bolt.fill";case .classic:"clock";case .deep:"scope";case .endurance:"book.fill"}
    }
    var subtitle:String {
        switch self {
        case .sprint:"先完成眼前的一小件事"
        case .classic:"专注与休息交替"
        case .deep:"留出完整的一段思考时间"
        case .endurance:"长时间、不分心的阅读或复习"
        }
    }
    var minutes:Int {switch self {case .sprint:15;case .classic:25;case .deep:50;case .endurance:90}}
    var shortRest:Int {self == .deep ? 10:5}
    var mode:TimerMode {self == .classic || self == .deep ? .pomodoro:.countdown}
    func requiresConfirmation(_ session:FocusSession,at now:Date = .now)->Bool {
        if let route = session.activeRoute, !(session.finishedCountdown && route.isLast) {
            return !session.isRunning
        }
        return !session.isRunning && !session.finishedCountdown && session.elapsedAt(now)>0
    }
    /// Running focus is never replaced. The caller must confirm any paused
    /// progress before invoking this method. Preserve history, attribution and
    /// the existing advance preferences, changing only the relevant duration.
    @discardableResult func start(_ session:inout FocusSession,at now:Date)->Bool {
        guard !session.isRunning else {return false}
        session.changeMode(mode,at:now)
        if mode == .countdown {
            session.configure(focus:session.focusMinutes,rest:session.breakMinutes,countdown:minutes,at:now)
        } else {
            // A completed previous round may be waiting in a rest phase.
            // An explicit new focus routine must always begin its focus phase.
            if session.phase != .focus {session.skipRest(at:now)}
            let current=session.rules
            session.configure(focus:minutes,rest:shortRest,countdown:session.countdownMinutes,at:now)
            session.configurePomodoro(longBreak:self == .deep ? 25:15,
                                     rounds:current.roundsPerLongBreak,autoAdvance:current.autoAdvance)
        }
        session.start(at:now)
        return true
    }
    static func cleanedIntention(_ text:String)->String? {
        let cleaned=text.trimmingCharacters(in:.whitespacesAndNewlines)
        return cleaned.isEmpty ? nil:String(cleaned.prefix(80))
    }
}

/// A reusable, local departure ticket. Saving a ticket never starts time or sound.
struct FocusTicket: Codable, Equatable, Identifiable {
    static let maximumCount = 6
    let id: UUID
    let title: String
    let minutes: Int
    let goal: String

    init?(id: UUID = UUID(), title: String, minutes: Int, goal: String) {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, (1...240).contains(minutes) else { return nil }
        self.id = id
        self.title = String(name.prefix(24))
        self.minutes = minutes
        self.goal = FocusProgram.cleanedIntention(goal) ?? ""
    }

    var normalized: FocusTicket? {
        FocusTicket(id: id, title: title, minutes: minutes, goal: goal)
    }

    /// Decode older/corrupt local records defensively, retaining at most six
    /// distinct valid tickets in the original order.
    static func cleaned(_ tickets: [FocusTicket]) -> [FocusTicket] {
        var seen = Set<UUID>()
        return Array(tickets.compactMap { $0.normalized }
            .filter { seen.insert($0.id).inserted }.prefix(maximumCount))
    }

    static func upsert(_ ticket: FocusTicket, into tickets: inout [FocusTicket]) -> Bool {
        guard let valid = ticket.normalized else { return false }
        if let index = tickets.firstIndex(where: { $0.id == valid.id }) {
            tickets[index] = valid
        } else {
            guard tickets.count < maximumCount else { return false }
            tickets.append(valid)
        }
        return true
    }

    /// One ticket represents one finite countdown, not an independent clock.
    /// Existing task selection and past records stay on the same FocusSession.
    @discardableResult func start(_ session: inout FocusSession, at now: Date) -> Bool {
        guard let valid = normalized, !session.isRunning else { return false }
        session.changeMode(.countdown, at: now)
        session.configure(focus: session.focusMinutes, rest: session.breakMinutes,
                          countdown: valid.minutes, at: now)
        session.start(at: now)
        return true
    }
}

/// A finite itinerary, not a second timer. Each study station is followed by
/// an optional timed stop, except the final destination.
struct FocusRoutePlan: Codable, Equatable {
    let goal: String
    let studyMinutes: [Int]
    let stopMinutes: Int

    init?(goal: String, studyMinutes: [Int], stopMinutes: Int) {
        guard (2...4).contains(studyMinutes.count),
              studyMinutes.allSatisfy({ (1...180).contains($0) }),
              (0...30).contains(stopMinutes) else { return nil }
        self.goal = FocusProgram.cleanedIntention(goal) ?? ""
        self.studyMinutes = studyMinutes
        self.stopMinutes = stopMinutes
    }

    var isValid: Bool {
        guard let checked = FocusRoutePlan(goal: goal, studyMinutes: studyMinutes, stopMinutes: stopMinutes) else { return false }
        return checked == self
    }

    struct Segment: Equatable {
        let station: Int
        let minutes: Int
        let isStop: Bool
    }

    var segments: [Segment] {
        // Decoded external data is validated before being used.
        guard (2...4).contains(studyMinutes.count),
              studyMinutes.allSatisfy({ (1...180).contains($0) }),
              (0...30).contains(stopMinutes) else { return [] }
        return studyMinutes.enumerated().flatMap { index, minutes -> [Segment] in
            let study = Segment(station: index + 1, minutes: minutes, isStop: false)
            if index < studyMinutes.count - 1, stopMinutes > 0 {
                return [study, Segment(station: index + 1, minutes: stopMinutes, isStop: true)]
            }
            return [study]
        }
    }

    var totalMinutes: Int { segments.reduce(0) { $0 + $1.minutes } }
    /// Actual chronological positions of the study-station ends, including
    /// the time allocated to earlier stopovers.
    var checkpointPositions: [Double] {
        guard totalMinutes > 0 else { return [0,1] }
        var result: [Double] = [0]
        var elapsed = 0
        for segment in segments {
            elapsed += segment.minutes
            if !segment.isStop { result.append(Double(elapsed) / Double(totalMinutes)) }
        }
        return result
    }

}

struct FocusRouteState: Codable, Equatable {
    let plan: FocusRoutePlan
    private(set) var segmentIndex = 0

    init(plan: FocusRoutePlan) { self.plan = plan }

    var current: FocusRoutePlan.Segment? {
        let segments = plan.segments
        guard segments.indices.contains(segmentIndex) else { return nil }
        return segments[segmentIndex]
    }
    var next: FocusRoutePlan.Segment? {
        let segments = plan.segments
        guard segmentIndex >= 0, segmentIndex < segments.count - 1 else { return nil }
        return segments[segmentIndex + 1]
    }
    var isValid: Bool { plan.isValid && current != nil }
    var isLast: Bool { current != nil && next == nil }
    var stationLabel: String {
        guard let current else { return "" }
        return current.isStop ? "第 \(current.station) 站 · 中途停靠" :
            "第 \(current.station) / \(plan.studyMinutes.count) 站"
    }
    var nextLabel: String {
        guard let next else { return "再次出发" }
        return next.isStop ? "开始停靠" : "驶向下一站"
    }
    mutating func advanceOrRestart() {
        if next != nil { segmentIndex += 1 } else { segmentIndex = 0 }
    }
    func progress(elapsed: TimeInterval) -> Double {
        let parts = plan.segments
        guard let current, parts.indices.contains(segmentIndex), plan.totalMinutes > 0 else { return 0 }
        let completed = parts.prefix(segmentIndex).reduce(0) { $0 + $1.minutes * 60 }
        return min(1, (Double(completed) + min(max(0, elapsed), Double(current.minutes * 60))) / Double(plan.totalMinutes * 60))
    }
}

/// Read-only projection: the trip is the existing timer, not a second clock.
struct FocusJourney: Equatable {
    enum Stage: String, Equatable {
        case ready = "准备出发"
        case traveling = "正在途中"
        case paused = "旅途暂停"
        case arrived = "已抵达"
        case stopover = "中途停靠"
        case free = "自由旅程"
    }
    let stage: Stage
    let destination: String
    let progress: Double?
    let remainingSeconds: Int?
    let checkpointPositions: [Double]
    init(session: FocusSession, intention: String?, taskTitle: String?, at now: Date) {
        checkpointPositions = session.activeRoute?.plan.checkpointPositions ?? [0,0.5,1]
        let goal = [intention,taskTitle].compactMap { $0.flatMap(FocusProgram.cleanedIntention) }.first
        if let route = session.activeRoute, let current = route.current, route.isValid {
            progress = route.progress(elapsed: session.elapsedAt(now))
            remainingSeconds = session.displaySeconds(at: now)
            destination = FocusProgram.cleanedIntention(route.plan.goal) ?? goal ?? "完成本次旅途"
            if session.finishedCountdown && route.isLast { stage = .arrived }
            else if current.isStop || session.finishedCountdown { stage = .stopover }
            else if session.isRunning { stage = .traveling }
            else if session.elapsedAt(now) > 0 { stage = .paused }
            else { stage = .ready }
        } else if session.mode == .stopwatch {
            stage = session.isRunning || session.elapsedAt(now) == 0 ? .free : .paused
            destination = goal ?? "随心专注"
            progress = nil
            remainingSeconds = nil
        } else {
            progress = session.progress(at:now)
            remainingSeconds = session.displaySeconds(at:now)
            if session.mode == .pomodoro && session.phase != .focus {
                stage = .stopover
                destination = "下一段专注"
            } else {
                destination = goal ?? "完成本段专注"
                if session.finishedCountdown { stage = .arrived }
                else if session.isRunning { stage = .traveling }
                else if session.elapsedAt(now) > 0 { stage = .paused }
                else { stage = .ready }
            }
        }
    }
}

/// System shortcuts contain only generic actions, never a student's goal.
enum FocusShortcutAction: Equatable { case plan, startClassic, showJourney }
enum FocusShortcutDecision: Equatable { case plan, startClassic, keepCurrent }

struct FocusShortcutRequest: Identifiable, Equatable {
    let id = UUID()
    let action: FocusShortcutAction
    let issuedAt: Date

    func decision(for session: FocusSession, now: Date) -> FocusShortcutDecision? {
        // A delayed launch or clock jump must not trigger a stale departure.
        guard (0...120).contains(now.timeIntervalSince(issuedAt)) else { return nil }
        let unfinished = session.isRunning || FocusProgram.classic.requiresConfirmation(session,at:now)
        switch action {
        case .plan: return .plan
        case .showJourney: return unfinished ? .keepCurrent : .plan
        case .startClassic: return unfinished ? .keepCurrent : .startClassic
        }
    }
}

enum ImmersiveDialStyle:String,CaseIterable,Identifiable {
    case journey,orbit,line,minimal
    var id:Self {self}
    var title:String {switch self {case .journey:"专注旅途";case .orbit:"流光光环";case .line:"经典进度";case .minimal:"纯净数字"}}
    var symbol:String {switch self {case .journey:"tram.fill";case .orbit:"circle.dotted";case .line:"line.horizontal.3";case .minimal:"number"}}
}
