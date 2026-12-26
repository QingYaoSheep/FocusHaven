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
        publish(generation)
        perform { [self] in
            guard isLatest(generation) else { return }
            remove()
        }
    }

    func schedule(_ intent: TimerNotificationIntent,
                  completion: @escaping @Sendable (TimerNotificationResult) -> Void) {
        publish(intent.generation)
        perform { [self] in
            guard isLatest(intent.generation) else { return }
            // Clear a previous reminder before replacement, even if its
            // cancellation was coalesced. A failed add must not retain it.
            // The center processes calls in issuance order on this worker.
            remove()
            guard isLatest(intent.generation) else { return }
            guard let seconds = intent.seconds(at: now()) else {
                completion(.expired)
                return
            }
            add(intent.title, seconds) { error in
                completion(error.map(TimerNotificationResult.failed) ?? .scheduled)
            }
        }
    }
}
