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
    /// Preserve the original deadline during a potentially slow player setup,
    /// even if tickSleep has since cleared the expired timer.
    static func permitsAutomaticPlayback(deadline: Date?, at now: Date = .now) -> Bool {
        deadline.map { now < $0 } ?? true
    }
    /// Ease to silence over the selected final interval; zero means stop at deadline.
    func gain(at now: Date = .now, fadeSeconds: TimeInterval = 30) -> Double {
        guard isActive else { return 1 }
        if isExpired(at: now) { return 0 }
        guard fadeSeconds.isFinite, fadeSeconds > 0 else { return 1 }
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


/// A constant-sum blend keeps the selected master level and sleep fade shared
/// by both layers, even when two recordings peak at the same moment.
struct AmbientMixGains: Equatable {
    let primary: Double
    let secondary: Double
    static func unit(_ value:Double)->Double {
        value.isFinite ? min(1,max(0,value)):0
    }
    static func make(master:Double,blend:Double,sleepGain:Double,hasDistinctSecondary:Bool)->Self {
        let total=unit(master)*unit(sleepGain)
        let secondaryShare=hasDistinctSecondary ? unit(blend):0
        return Self(primary:total*(1-secondaryShare),secondary:total*secondaryShare)
    }
}
