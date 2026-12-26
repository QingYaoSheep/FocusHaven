import Foundation

/// One ordered worker for the fixed session-complete notification identifier.
/// The state owner supplies an absolute deadline; this worker never owns a timer.
enum TimerNotificationResult: Equatable, Sendable {
    case scheduled, expired, failed(String)
}

struct TimerNotificationIntent: Sendable {
    let generation: Int
    let deadline: Date
    let title: String
    func seconds(at now: Date) -> TimeInterval? {
        let remaining = deadline.timeIntervalSince(now)
        return remaining.isFinite && remaining > 0 ? remaining : nil
    }
}

final class TimerNotificationWorker: @unchecked Sendable {
    typealias Add = @Sendable (String, TimeInterval, @escaping @Sendable (String?) -> Void) -> Void
    private let queue = DispatchQueue(label: "com.focushaven.timer-notifications", qos: .utility)
    private let lock = NSLock()
    private var latestGeneration = 0
    private let now: @Sendable () -> Date
    private let remove: @Sendable () -> Void
    private let add: Add

    // Queue-confined transport state, not a second timer. A previous process
    // may have left the fixed identifier pending until the first reconciliation.
    private enum Command: Sendable {
        case cancel(Int)
        case schedule(TimerNotificationIntent, @Sendable (TimerNotificationResult) -> Void)
        var generation: Int {
            switch self {
            case .cancel(let generation): return generation
            case .schedule(let intent, _): return intent.generation
            }
        }
    }
    private var pending: Command?
    private var inFlightGeneration: Int?
    private var mayHavePendingAlert = true

    init(now: @escaping @Sendable () -> Date = { Date.now },
         remove: @escaping @Sendable () -> Void, add: @escaping Add) {
        self.now = now; self.remove = remove; self.add = add
    }

    // The short lock only publishes the latest intent. No IPC ever holds it.
    private func publish(_ generation: Int) {
        lock.lock(); latestGeneration = max(latestGeneration, generation); lock.unlock()
    }
    private func isLatest(_ generation: Int) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return generation == latestGeneration
    }

    /// Permission queries also enter the same off-main serial executor.
    func perform(_ operation: @escaping @Sendable () -> Void) {
        queue.async(execute: operation)
    }

    func cancel(generation: Int) {
        submit(.cancel(generation))
    }

    func schedule(_ intent: TimerNotificationIntent,
                  completion: @escaping @Sendable (TimerNotificationResult) -> Void) {
        submit(.schedule(intent, completion))
    }

    private func submit(_ command: Command) {
        publish(command.generation)
        perform { [self] in
            guard isLatest(command.generation) else { return }
            pending = command
            if inFlightGeneration != nil {
                // Stop a possibly pending old alert now. Its add callback may
                // still arrive later; that callback will require a second clear
                // before issuing the latest replacement, never afterward.
                clearIfNeeded()
            } else {
                drain()
            }
        }
    }

    private func clearIfNeeded() {
        guard mayHavePendingAlert else { return }
        remove()
        mayHavePendingAlert = false
    }

    private func drain() {
        guard inFlightGeneration == nil, let command = pending else { return }
        pending = nil
        guard isLatest(command.generation) else { return }
        clearIfNeeded()
        guard isLatest(command.generation) else { return }
        guard case .schedule(let intent, let completion) = command else { return }
        // A delayed previous add or removal must never extend a real session.
        guard let seconds = intent.seconds(at: now()) else {
            completion(.expired)
            return
        }
        inFlightGeneration = intent.generation
        mayHavePendingAlert = true
        add(intent.title, seconds) { [self] error in
            perform { [self] in
                guard inFlightGeneration == intent.generation else { return }
                inFlightGeneration = nil
                // An add could have become pending after the early removal.
                // Even a failure is treated conservatively until cleared.
                mayHavePendingAlert = true
                if isLatest(intent.generation) {
                    completion(error.map(TimerNotificationResult.failed) ?? .scheduled)
                }
                drain()
            }
        }
    }
}
