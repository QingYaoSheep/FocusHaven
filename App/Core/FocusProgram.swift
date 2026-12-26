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
        !session.isRunning && !session.finishedCountdown && session.elapsedAt(now)>0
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
    init(session: FocusSession, intention: String?, taskTitle: String?, at now: Date) {
        let goal = [intention,taskTitle].compactMap { $0.flatMap(FocusProgram.cleanedIntention) }.first
        if session.mode == .stopwatch {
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

enum ImmersiveDialStyle:String,CaseIterable,Identifiable {
    case journey,orbit,line,minimal
    var id:Self {self}
    var title:String {switch self {case .journey:"专注旅途";case .orbit:"流光光环";case .line:"经典进度";case .minimal:"纯净数字"}}
    var symbol:String {switch self {case .journey:"tram.fill";case .orbit:"circle.dotted";case .line:"line.horizontal.3";case .minimal:"number"}}
}
