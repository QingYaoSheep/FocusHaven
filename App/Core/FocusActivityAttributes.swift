import ActivityKit
import Foundation

/// Shared with the WidgetKit extension; no homework titles or personal notes are
/// shown on the Lock Screen, and no network/push token is requested.
struct FocusActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var phaseTitle: String
        var rangeStart: Date?
        var deadline: Date?
        var countUpOrigin: Date?
        var seconds: Int
        var isRunning: Bool
        var isFinished: Bool
    }
    var appName: String
}
