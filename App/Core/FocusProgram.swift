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

enum ImmersiveDialStyle:String,CaseIterable,Identifiable {
    case orbit,line,minimal
    var id:Self {self}
    var title:String {switch self {case .orbit:"流光光环";case .line:"经典进度";case .minimal:"纯净数字"}}
    var symbol:String {switch self {case .orbit:"circle.dotted";case .line:"line.horizontal.3";case .minimal:"number"}}
}
