import Foundation
@main struct FocusSessionChecks {
    static func assertEqual<T: Equatable>(_ actual: T, _ expected: T, _ message: String) {
        guard actual == expected else { fatalError("\(message): got \(actual), expected \(expected)") }
    }
    static func main() throws {
        let t = Date(timeIntervalSince1970: 1000)
        var s = FocusSession()
        assertEqual(s.displaySeconds(at: t), 1500, "default timer")
        s.start(at: t)
        assertEqual(s.displaySeconds(at: t.addingTimeInterval(60)), 1440, "elapsed")
        s.pause(at: t.addingTimeInterval(60))
        assertEqual(s.displaySeconds(at: t.addingTimeInterval(400)), 1440, "pause")
        s.start(at: t.addingTimeInterval(400))
        assertEqual(s.displaySeconds(at: t.addingTimeInterval(401)), 1439, "resume")
        let enc = try JSONEncoder().encode(s)
        var restored = try JSONDecoder().decode(FocusSession.self, from: enc)
        assertEqual(restored, s, "restart persistence")
        assertEqual(restored.reconcile(at: t.addingTimeInterval(1840)), true, "elapsed during suspension")
        assertEqual(restored.phase, .rest, "phase advancement")
        assertEqual(restored.completedFocusSessions, 1, "focus count")
        assertEqual(restored.reconcile(at: t.addingTimeInterval(2000)), false, "completion only once")
        assertEqual(restored.displaySeconds(at: t), 300, "rest duration")
        restored.changeMode(.countdown)
        restored.configure(focus: 25, rest: 5, countdown: 1)
        restored.start(at: t)
        assertEqual(restored.reconcile(at: t.addingTimeInterval(60)), true, "countdown ends")
        assertEqual(restored.finishedCountdown, true, "countdown marked finished")
        restored.start(at: t.addingTimeInterval(100))
        assertEqual(restored.displaySeconds(at: t.addingTimeInterval(100)), 60, "countdown restarts")
        restored.changeMode(.stopwatch)
        restored.start(at: t)
        assertEqual(restored.displaySeconds(at: t.addingTimeInterval(123)), 123, "stopwatch")
        restored.pause(at: t.addingTimeInterval(123))
        assertEqual(restored.displaySeconds(at: t.addingTimeInterval(999)), 123, "paused stopwatch")
        print("FocusSession checks passed")
    }
}
