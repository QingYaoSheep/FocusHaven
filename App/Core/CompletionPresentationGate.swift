import Foundation

/// One short, presentation-only claim for a real completion event. Neither
/// eligibility nor the bounded seen set can create, advance or stop a timer.
struct CompletionPresentationGate {
    private var recent:[UUID] = []

    mutating func claim(token:UUID?,occurredAt:Date?,now:Date,eligible:Bool)->Bool {
        guard eligible,let token,let occurredAt,
              (0...1).contains(now.timeIntervalSince(occurredAt)),
              !recent.contains(token) else {return false}
        recent.append(token)
        if recent.count>8 {recent.removeFirst(recent.count-8)}
        return true
    }
}

/// Non-persistent presentation evidence of an accepted, real study departure.
/// This owns neither a timer nor progress and is independent of arrival feedback.
struct FocusDeparturePulse: Equatable {
    let id=UUID()
    let startedAt:Date
    private let deadline:Date?
    private let mode:TimerMode

    init?(session:FocusSession,at now:Date) {
        guard now.timeIntervalSinceReferenceDate.isFinite,session.isRunning,
              session.isStudyPhase,session.startedAt==now else {return nil}
        startedAt=now;deadline=session.deadline;mode=session.mode
    }

    static func celebrates(_ action:FocusPrimaryControlIntent.Action)->Bool {
        switch action {
        case .depart,.repeatCountdown,.nextStudy,.restartRoute:return true
        case .pause,.resume,.startRest,.nextStop:return false
        }
    }

    func matches(_ session:FocusSession)->Bool {
        session.isRunning && session.isStudyPhase && session.startedAt==startedAt &&
            session.deadline==deadline && session.mode==mode
    }

    static func allowsMotion(elaborate:Bool,quiet:Bool,visible:Bool,foreground:Bool,
                             context:Bool,glance:Bool,accessibility:Bool)->Bool {
        elaborate && !quiet && visible && foreground && context && !glance && !accessibility
    }
}
