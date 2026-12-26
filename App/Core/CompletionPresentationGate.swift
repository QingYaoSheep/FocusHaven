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
