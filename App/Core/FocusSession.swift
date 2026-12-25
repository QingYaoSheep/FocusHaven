import Foundation

enum TimerMode: String, Codable, CaseIterable, Identifiable {
    case pomodoro, countdown, stopwatch
    var id: Self { self }
    var title: String {
        switch self { case .pomodoro: "番茄钟"; case .countdown: "倒计时"; case .stopwatch: "正计时" }
    }
}
enum FocusPhase: String, Codable { case focus, rest }

/// Pure value-type state machine. Uses absolute dates, not accumulated UI ticks.
struct FocusSession: Codable, Equatable {
    var mode: TimerMode = .pomodoro
    var phase: FocusPhase = .focus
    var focusMinutes: Int = 25
    var breakMinutes: Int = 5
    var countdownMinutes: Int = 45
    private(set) var elapsed: TimeInterval = 0
    private(set) var startedAt: Date?
    private(set) var completedFocusSessions = 0
    private(set) var finishedCountdown = false

    var isRunning: Bool { startedAt != nil }
    var duration: TimeInterval {
        switch mode {
        case .pomodoro: Double(phase == .focus ? focusMinutes : breakMinutes) * 60
        case .countdown: Double(countdownMinutes) * 60
        case .stopwatch: 0
        }
    }
    func elapsedAt(_ now: Date) -> TimeInterval {
        max(0, elapsed + (startedAt.map { max(0, now.timeIntervalSince($0)) } ?? 0))
    }
    func displaySeconds(at now: Date) -> Int {
        if mode == .stopwatch { return Int(elapsedAt(now).rounded(.down)) }
        return Int(max(0, duration - elapsedAt(now)).rounded(.up))
    }
    func progress(at now: Date) -> Double {
        guard duration > 0 else { return 0 }
        return min(1, elapsedAt(now) / duration)
    }
    mutating func start(at now: Date) {
        guard !isRunning else { return }
        if mode == .countdown && finishedCountdown { reset() }
        startedAt = now
    }
    mutating func pause(at now: Date) {
        guard isRunning else { return }
        if reconcile(at: now) { return }
        elapsed = elapsedAt(now)
        startedAt = nil
    }
    mutating func reset() {
        elapsed = 0
        startedAt = nil
        finishedCountdown = false
    }
    mutating func changeMode(_ newMode: TimerMode) {
        guard newMode != mode else { return }
        mode = newMode
        phase = .focus
        reset()
    }
    mutating func configure(focus: Int, rest: Int, countdown: Int) {
        focusMinutes = min(max(focus, 1), 180)
        breakMinutes = min(max(rest, 1), 60)
        countdownMinutes = min(max(countdown, 1), 240)
        reset()
    }
    /// End a phase only once, even after a suspended app resumes.
    @discardableResult mutating func reconcile(at now: Date) -> Bool {
        guard isRunning, mode != .stopwatch, elapsedAt(now) >= duration else { return false }
        startedAt = nil
        if mode == .pomodoro {
            if phase == .focus { completedFocusSessions += 1; phase = .rest }
            else { phase = .focus }
            elapsed = 0
        } else {
            elapsed = duration
            finishedCountdown = true
        }
        return true
    }
}

struct StudyTask: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var isDone = false
    var createdAt = Date()
}
