import Foundation

/// Independent of the focus timer. Absolute deadline prevents drift on suspension.
struct SleepTimerState: Equatable {
    private(set) var deadline: Date?
    var isActive: Bool { deadline != nil }

    mutating func start(minutes: Int, at now: Date = .now) {
        deadline = now.addingTimeInterval(Double(min(max(1, minutes), 180) * 60))
    }
    mutating func cancel() { deadline = nil }
    func remaining(at now: Date = .now) -> TimeInterval {
        guard let deadline else { return 0 }
        return max(0, deadline.timeIntervalSince(now))
    }
    func isExpired(at now: Date = .now) -> Bool {
        deadline.map { now >= $0 } ?? false
    }
    /// Ease to silence in the final 30 seconds; no volume jump if cancelled.
    func gain(at now: Date = .now, fadeSeconds: TimeInterval = 30) -> Double {
        guard isActive else { return 1 }
        let x = min(1, max(0, remaining(at: now) / max(1, fadeSeconds)))
        return x * x * (3 - 2 * x)
    }
}


/// Interruption resume is permission from the system, not a new playback request.
/// Cancelling or disconnecting headphones clears the pending request explicitly.
struct AmbientInterruptionState: Equatable {
    enum Resolution: Equatable { case ignore, resume, stop }
    private(set) var isAwaitingResume = false

    mutating func begin(wasRequested: Bool) {
        if wasRequested { isAwaitingResume = true }
    }

    mutating func cancel() { isAwaitingResume = false }

    mutating func end(shouldResume: Bool, sleepExpired: Bool) -> Resolution {
        guard isAwaitingResume else { return .ignore }
        cancel()
        return shouldResume && !sleepExpired ? .resume : .stop
    }
}


/// Environment visuals and audio can be independently selected without resetting timers.
struct AmbientSourceSelection: Equatable {
    private(set) var independentKey: String?
    mutating func choose(_ key:String?) { independentKey=key }
    func resolvedKey(visualKey:String)->String { independentKey ?? visualKey }
}
